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

def SetupIndex()
    if get(b:, 'fugitive_type', '') ==# 'index'
        setlocal nobuflisted signcolumn=no foldcolumn=1
        HideTree()
        if get(w:, 'gitReviewSidebar', false)
            GroupFiles()
        endif
    endif
enddef

# 目录仅作为虚拟行显示。Fugitive 仍然使用原始行号和完整路径处理暂存、补丁和 Diff。
def DirectoryTitle(lnum: number, title: string)
    prop_add(lnum, 0, {type: 'ReviewDirectory', text: title, text_align: 'above'})
enddef

# CursorLine 会同时覆盖文件和附着在它上面的虚拟行。选中时把标题
# 临时挂在前一行下方，移动光标后还原，屏幕上的标题位置保持不变。
def ShiftTitles(lnum: number, selected: bool)
    if lnum <= 1 || lnum > line('$')
        return
    endif
    var source = selected ? lnum : lnum - 1
    var kind = selected ? 'ReviewDirectory' : 'ReviewAboveSelection'
    var titles = prop_list(source, {types: [kind]})
    if empty(titles)
        return
    endif
    prop_remove({type: kind, all: true}, source)
    for title in reverse(titles)
        if selected
            prop_add(lnum - 1, 0, {type: 'ReviewAboveSelection', text: title.text, text_align: 'below'})
        else
            DirectoryTitle(lnum, title.text)
        endif
    endfor
enddef

def SelectFile()
    Cursor(true)
    var current = line('.')
    var last = get(b:, 'reviewSelected', 0)
    if current != last && get(w:, 'gitReviewSidebar', false)
        ShiftTitles(last, false)
        ShiftTitles(current, true)
        b:reviewSelected = current
    endif
enddef

def GroupFiles(): number
    if empty(prop_type_get('ReviewDirectory', {bufnr: bufnr()}))
        prop_type_add('ReviewDirectory', {bufnr: bufnr(), highlight: 'Directory'})
        prop_type_add('ReviewAboveSelection', {bufnr: bufnr(), highlight: 'Directory'})
        prop_type_add('ReviewIndent', {bufnr: bufnr()})
    else
        prop_remove({types: ['ReviewDirectory', 'ReviewAboveSelection', 'ReviewIndent'], all: true})
    endif
    b:reviewSelected = 0
    t:reviewFiles = {}
    var width = g:NERDTreeWinSize
    var limit = min([52, &columns / 3])
    var previous = ''
    var project = ''
    for lnum in range(1, line('$'))
        var entry = getline(lnum)
        if empty(entry) || entry =~# '^\%(Untracked\|Unstaged\|Staged\) ('
            previous = ''
            project = ''
        endif
        if entry !~# '^[A-Z?] '
            continue
        endif
        # 重命名按目标目录分组。未展开的未跟踪目录保留末尾斜杠。
        var path = entry =~# '^[RC] ' ? substitute(entry, '^.* -> ', '', '') : entry[2 :]
        var name = substitute(path, '/$', '', '')
        var full = b:fugitive_status.work_tree .. '/' .. name
        if path !~# '/$' && !has_key(t:reviewFiles, full)
            t:reviewFiles[full] = len(t:reviewFiles) + 1
        endif
        var dir = fnamemodify(name, ':h')
        var indent = dir ==# '.' ? '' : (dir =~# '/' ? '  ' : ' ')
        if !empty(indent)
            prop_add(lnum, 2, {type: 'ReviewIndent', text: indent})
        endif
        if width < limit
            var cells = strdisplaywidth(fnamemodify(name, ':t')) + len(indent) + 3
            width = max([width, min([limit, cells])])
        endif
        if dir ==# previous
            continue
        endif
        var root = split(dir, '/')[0]
        if root !=# project || dir ==# root
            DirectoryTitle(lnum, '▾ ' .. root .. '/')
        endif
        if dir !=# root
            DirectoryTitle(lnum, '  ▾ ' .. strpart(dir, strlen(root) + 1) .. '/')
        endif
        previous = dir
        project = root
    endfor
    return width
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
    execute 'vertical resize' GroupFiles()
    setlocal nowrap conceallevel=3 concealcursor=nc
    matchadd('Conceal', '\C^[A-Z?] \zs.*/\ze[^/]\+/*$')
    normal! 0
    setlocal winfixwidth nocursorcolumn cursorline nonumber norelativenumber
    w:gitReviewSidebar = true
    nnoremap <buffer> <silent> q <Cmd>close<CR>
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
    autocmd BufWinEnter NERD_tree_tab_* HideGit()
    autocmd User FugitiveIndex SetupIndex()
    autocmd FileType nerdtree setlocal nobuflisted signcolumn=no
    autocmd FileType nerdtree,fugitive Focus(true)
    autocmd CursorMoved fugitive://* if GitPanel() | SelectFile() | endif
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
