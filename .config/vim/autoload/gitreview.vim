vim9script

# 仅在当前 Vim 进程中记忆。Fugitive 侧栏和直接比较共用这个选择。
var vertical = false

# 每次操作只读一次状态，过滤节点时只查表。-z 的重命名记录先给新路径。
export def Changes(dir: string): dict<any>
    var root = trim(system('git -C ' .. shellescape(dir) .. ' rev-parse --show-toplevel'))
    if v:shell_error != 0
        echo '当前目录不在 Git 仓库中'
        return {}
    endif
    var raw = system('git -C ' .. shellescape(root) .. ' status --porcelain=v1 -z -uall --renames')
    if v:shell_error != 0
        echo '读取 Git 状态失败'
        return {}
    endif
    var files: dict<string> = {}
    var paths: dict<bool> = {}
    var entries = split(raw, "\x01")
    var i = 0
    while i < len(entries)
        var xy = entries[i][: 1]
        var name = entries[i][3 :]
        i += 1
        var old = name
        if xy =~ '[RC]'
            old = entries[i]
            i += 1
        endif
        var path = root .. '/' .. name
        if getftype(path) !=# 'file'
            continue
        endif
        files[path] = xy == '??' || xy[0] == 'A' ? '' : old
        while path != root && !has_key(paths, path)
            paths[path] = true
            path = fnamemodify(path, ':h')
        endwhile
    endwhile
    return {files: files, paths: paths}
enddef

export def Sidebar(repo: string): number
    for id in gettabinfo(tabpagenr())[0].windows
        if getbufvar(winbufnr(id), 'fugitive_type', '') ==# 'index'
                && (empty(repo) || getwinvar(id, 'fugitive_status', '') ==# repo)
            return id
        endif
    endfor
    return 0
enddef

def DiffWindows(): list<number>
    return filter(gettabinfo(tabpagenr())[0].windows, (_, id) => getwinvar(id, '&diff'))
enddef

# 仅接管 Fugitive 自己创建的双栏比较，优先保留工作区，其次是索引。
def ReviewPair(panes: list<number> = DiffWindows()): list<number>
    if len(panes) != 2 || !exists(':Ghdiffsplit')
        return []
    endif
    var keep = 0
    for id in panes
        var buf = winbufnr(id)
        if !fugitive#CanDiffoff(buf)
            return []
        endif
        if bufname(buf) !~# '^fugitive:' || (keep == 0 && bufname(buf) =~# '^fugitive:.*//0/')
            keep = id
        endif
    endfor
    return keep == panes[1] ? [panes[1], panes[0]] : panes
enddef

export def ToggleLayout()
    var pair = ReviewPair()
    if empty(pair)
        if !&diff
            vertical = !vertical
            echo vertical ? 'Diff：左右分栏' : 'Diff：上下分栏'
        endif
        return
    endif
    # 移动现有窗口，保留暂存区、未保存的内容和当前焦点。
    var [work, base] = pair
    var toVertical = win_screenpos(win_id2win(work))[1] == win_screenpos(win_id2win(base))[1]
    if win_splitmove(base, work, {vertical: toVertical, rightbelow: false}) == 0
        vertical = toVertical
    endif
enddef

export def Close()
    var panes = DiffWindows()
    var pair = ReviewPair(panes)
    if !empty(pair)
        if win_gotoid(pair[0])
            fugitive#DiffClose()
        endif
    elseif !empty(panes)
        # 手动比较或多方合并只关闭 Diff 模式，保留所有文件窗口。
        diffoff!
    endif
enddef

def CanReview(): bool
    var panes = DiffWindows()
    if empty(panes) || !empty(ReviewPair(panes))
        return true
    endif
    echo '请先用 Space vq 退出当前 Diff'
    return false
enddef

def IsBinary(path: string): bool
    return index(readblob(path, 0, 8192), 0) >= 0
enddef

# 最多走一圈，避免遇到二进制文件后一直停在同一个位置。
def NextPath(files: dict<string>, path: string, step: number): string
    var order = sort(keys(files))
    var i = index(order, path)
    if i < 0 && step < 0
        i = 0
    endif
    for _ in order
        i = (i + step + len(order)) % len(order)
        if !IsBinary(order[i])
            return order[i]
        endif
    endfor
    return ''
enddef

def Compare(path: string, old: string)
    if &ft ==# 'nerdtree'
        wincmd p
    endif
    if &diff
        Close()
    endif
    if &buftype != '' || &winfixbuf
        echo '请从普通编辑窗口查看差异'
        return
    endif
    if expand('%:p') !=# path
        execute 'silent keepalt hide buffer' bufadd(path)
    endif
    if !empty(old)
        var work = win_getid()
        execute 'silent leftabove' (vertical ? 'Gvdiffsplit' : 'Ghdiffsplit') fnameescape('HEAD:' .. old)
        win_gotoid(work)
    endif
enddef

def Review(file: string, step: number)
    if !exists(':Ghdiffsplit')
        echo '请先安装 vim-fugitive'
        return
    endif
    var path = file
    if empty(path) && &ft ==# 'nerdtree'
        var node = g:NERDTreeFileNode.GetSelected()
        path = empty(node) ? '' : node.path.str()
    elseif empty(path)
        var pair = &diff ? ReviewPair() : []
        path = fugitive#Real(empty(pair) ? expand('%:p') : bufname(winbufnr(pair[0])))
    endif
    var dir = &ft ==# 'nerdtree' ? b:NERDTree.root.path.str() : (empty(path) ? getcwd() : fnamemodify(path, ':h'))
    var changes = Changes(dir)
    if empty(changes)
        return
    endif
    if step != 0
        path = NextPath(changes.files, path, step)
        if empty(path)
            echo '没有可打开的变更文件'
            return
        endif
    elseif !has_key(changes.files, path)
        echo '当前文件没有 Git 变更'
        return
    elseif IsBinary(path)
        echo '二进制文件不作文本比较'
        return
    endif
    Compare(path, changes.files[path])
enddef

export def Open(file: string = '')
    if CanReview()
        Review(file, 0)
    endif
enddef

export def Move(step: number)
    if !CanReview()
        return
    endif
    # 有侧栏时沿用 Fugitive 的列表顺序和暂存区、工作区语义。
    var sidebar = exists(':Git') == 2 ? Sidebar(g:FugitiveGitDir()) : 0
    if sidebar == 0 || !win_gotoid(sidebar)
        Review('', step)
        return
    endif
    normal! 0
    if search('^[A-Z?] .*[^/]$', step > 0 ? 'w' : 'bw') == 0
        echo '没有可打开的变更文件'
    elseif getline('.') =~# '^[?A] '
        execute "normal \<CR>"
    else
        execute vertical ? 'normal dv' : 'normal dh'
    endif
enddef
