vim9script

g:NERDTreeChDirMode = 2
g:NERDTreeWinSize = 40
g:NERDTreeWinPos = 'right'
g:NERDTreeShowHidden = 1
g:NERDTreeMinimalUI = 1
g:NERDTreeAutoDeleteBuffer = 1
g:NERDTreeIgnore = ['\.o$[[file]]', '\.class$[[file]]']
g:NERDTreeDirArrowExpandable = ' '
g:NERDTreeDirArrowCollapsible = ' '
g:NERDTreeGitStatusUseNerdFonts = 1
# 禁用 vim-devicons 在 CursorHold 时的全树重绘，Git 标记仍由 nerdtree-git-plugin 按需刷新。
g:NERDTreeUpdateOnCursorHold = 0

# 只让 Fugitive 列出未跟踪目录中的文件，保留用户自定义的 Git 命令。
if !exists('g:fugitive_git_executable')
    g:fugitive_git_executable = ['git', '-c', 'status.showUntrackedFiles=all']
endif

# t_ve 是整个终端的选项，离开侧栏或进入命令行时还原。
var savedVisible = ''

def GitPanel(): bool
    return &ft ==# 'fugitive' && get(b:, 'fugitive_type', '') ==# 'index'
enddef

def Cursor(hide: bool)
    if has('gui_running') || empty(&t_vi)
        return
    endif
    # 内联补丁需要定位到具体字符，列表只需整行高亮。
    if hide && (&ft ==# 'nerdtree' || (GitPanel() && getline('.') !~# '^[-+ @\\]'))
        if empty(savedVisible) && !empty(&t_ve)
            savedVisible = &t_ve
            &t_ve = &t_vi
        endif
    elseif !empty(savedVisible)
        &t_ve = savedVisible
        # 从树中直接退出时没有下一帧重绘，显式恢复终端光标。
        echoraw(savedVisible)
        savedVisible = ''
    endif
enddef

def Focus(active: bool)
    if &ft ==# 'nerdtree' || GitPanel()
        # 搜索长路径后，回到列表时仍显示状态字母和文件名。
        if GitPanel() && getline('.') =~# '^[A-Z?] ' && winsaveview().leftcol > 0
            winrestview({col: 0, curswant: 0, leftcol: 0})
        endif
        setlocal cursorline nocursorcolumn
        if exists('+winhighlight')
            if GitPanel()
                # 用一格折叠列留白，选中时与正文共用行背景。
                setlocal winhighlight+=CursorLineFold:CursorLine
            endif
            setlocal winhighlight-=CursorLine:SidebarSelection
            if active
                setlocal winhighlight+=CursorLine:SidebarSelection
            endif
        endif
    endif
    Cursor(active)
enddef

def HideGit()
    var id = gitreview#Sidebar('')
    if id > 0 && winnr('$') > 1
        execute ':' .. win_id2win(id) .. 'close'
    endif
enddef

def HideTree()
    if exists('g:NERDTree') && g:NERDTree.IsOpen()
        NERDTreeClose
    endif
enddef

# Fugitive 在暂存或刷新时重新创建局部映射。
def GitKeys()
    nnoremap <buffer> <silent> q <Cmd>close<CR>
    nnoremap <buffer> <silent> <expr> <CR> gitreview#SidebarKey(v:false)
    nnoremap <buffer> <silent> <expr> e gitreview#SidebarKey(v:true)
enddef

def SetupIndex()
    if get(b:, 'fugitive_type', '') ==# 'index'
        setlocal nobuflisted signcolumn=no foldcolumn=1
        HideTree()
        if get(w:, 'gitReviewSidebar', false)
            FormatFiles()
            GitKeys()
        endif
    endif
enddef

# 按完整路径去重，避免同一文件的暂存和未暂存记录互相误判。
def FormatFiles(): number
    if empty(prop_type_get('ReviewPath', {bufnr: bufnr()}))
        prop_type_add('ReviewPath', {bufnr: bufnr(), highlight: 'Comment'})
    else
        prop_remove({type: 'ReviewPath', all: true})
    endif
    t:reviewFiles = {}
    var rows: dict<string> = {}
    var counts: dict<number> = {}
    for lnum in range(1, line('$'))
        var entry = getline(lnum)
        if entry !~# '^[A-Z?] ' || entry =~# '/$'
            continue
        endif
        var path = entry =~# '^[RC] ' ? substitute(entry, '^.* -> ', '', '') : entry[2 :]
        rows[lnum] = path
        var full = b:fugitive_status.work_tree .. '/' .. path
        if !has_key(t:reviewFiles, full)
            t:reviewFiles[full] = len(t:reviewFiles) + 1
            var suffix = ''
            for part in reverse(split(path, '/'))
                suffix = empty(suffix) ? part : part .. '/' .. suffix
                counts[suffix] = get(counts, suffix, 0) + 1
            endfor
        endif
    endfor

    # 仅同名时补最短可区分的父目录，不改 Fugitive 读取的原始行。
    var width = g:NERDTreeWinSize
    var limit = min([52, &columns / 3])
    for [lnum, path] in items(rows)
        var parts = split(path, '/')
        var name = remove(parts, -1)
        if counts[name] > 1
            var suffix = name
            while !empty(parts) && counts[suffix] > 1
                suffix = remove(parts, -1) .. '/' .. suffix
            endwhile
            var hint = '  [' .. fnamemodify(suffix, ':h') .. ']'
            prop_add(str2nr(lnum), 0, {type: 'ReviewPath', text: hint})
            name ..= hint
        endif
        width = max([width, min([limit, strdisplaywidth(name) + 3])])
    endfor
    return width
enddef

# 只移动左右 Diff 之间的分隔线，保留侧栏宽度和其他分栏的尺寸。
def BalanceDiff()
    var panes = filter(gettabinfo(tabpagenr())[0].windows, (_, id) => getwinvar(id, '&diff'))
    if len(panes) != 2
        return
    endif
    var [left, right] = mapnew(panes, (_, id) => getwininfo(id)[0])
    if left.winrow == right.winrow && left.height == right.height
            && left.wincol + left.width + 1 == right.wincol
        win_move_separator(left.winid, (right.width - left.width) / 2)
    endif
enddef

def ShowGit()
    if !exists(':Git')
        echo '请先安装 vim-fugitive'
        return
    endif
    var repo = g:FugitiveGitDir()
    var sidebar = gitreview#Sidebar(repo)
    if sidebar > 0
        win_gotoid(sidebar)
        return
    endif
    if empty(repo)
        echo '当前目录不在 Git 仓库中'
        return
    endif
    HideTree()
    # 切换仓库时先收起旧侧栏，同仓库已在上方直接聚焦。
    HideGit()
    botright vertical Git
    execute 'vertical resize' FormatFiles()
    setlocal nowrap conceallevel=3 concealcursor=nc
    matchadd('Conceal', '\C^\%([RC] \zs.* -> \%(.*/\)\?\|[A-Z?] \zs.*/\)\ze[^/]\+/*$')
    normal! 0
    setlocal winfixwidth nocursorcolumn cursorline nonumber norelativenumber
    w:gitReviewSidebar = true
    BalanceDiff()
    GitKeys()
enddef

# 在 Vim 判断是否退出前收起最后一个辅助窗口，保留 :q 的修改检查和标签页行为。
def CloseLastSidebar()
    if winnr('$') != 2
        return
    endif
    var other = 3 - winnr()
    if (getwinvar(other, 'gitReviewSidebar', false)
            && getbufvar(winbufnr(other), 'fugitive_type', '') ==# 'index')
            || (exists('t:NERDTreeBufName') && bufname(winbufnr(other)) ==# t:NERDTreeBufName)
        execute ':' .. other .. 'close'
    endif
enddef

def ShowTree()
    HideGit()
    if &ft ==# 'nerdtree'
        return
    elseif &diff || &buftype != ''
        NERDTreeFocus
    elseif empty(expand('%')) && !&modifiable
        # MSYS2 和 Cygwin 上查找仓库根目录较慢。
        if index(['msys', 'cygwin'], g:os_type) >= 0
            NERDTree
        else
            NERDTreeVCS
        endif
    else
        NERDTreeFind
    endif
enddef

augroup ReviewSidebar
    autocmd!
    autocmd QuitPre * CloseLastSidebar()
    autocmd BufWinEnter NERD_tree_tab_* HideGit() | BalanceDiff()
    autocmd User FugitiveIndex SetupIndex()
    autocmd FileType nerdtree setlocal nobuflisted signcolumn=no
    autocmd FileType nerdtree,fugitive Focus(true)
    autocmd CursorMoved fugitive://* if GitPanel() | Cursor(true) | endif
    autocmd WinEnter,BufEnter * Focus(true)
    autocmd WinLeave,BufLeave * Focus(false)
    autocmd CmdlineEnter,VimSuspend,ExitPre,VimLeavePre * Cursor(false)
    autocmd CmdlineLeave,VimResume * Cursor(true)
augroup END

nnoremap <silent> <leader>f <ScriptCmd>ShowTree()<CR>
if g:my_git_extension_enable
    nnoremap <silent> <leader>vv <ScriptCmd>ShowGit()<CR>
    nnoremap <silent> <leader>vq <ScriptCmd>HideGit()<CR>
endif
