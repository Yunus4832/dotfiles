vim9script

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
        files[path] = old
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

# 从当前窗口布局判断分栏方向，不在不同标签页或审阅之间共享状态。
def IsVertical(panes: list<number>): bool
    return len(panes) == 2
        && win_screenpos(win_id2win(panes[0]))[1] != win_screenpos(win_id2win(panes[1]))[1]
enddef

def Layout(panes: list<number>, vertical: bool)
    if len(panes) == 2 && IsVertical(panes) != vertical
        win_splitmove(panes[0], panes[1], {vertical: vertical, rightbelow: false})
    endif
enddef

export def ToggleLayout()
    var panes = DiffWindows()
    Layout(panes, !IsVertical(panes))
enddef

export def Close()
    var panes = DiffWindows()
    var pair = ReviewPair(panes)
    if !empty(pair)
        if win_gotoid(pair[0])
            fugitive#DiffClose()
        endif
        return
    endif
    # 只收起 :Ds 新开的对照窗。原有分栏、多方合并以及已换文件的窗口都保留。
    var split = get(t:, 'diffSplit', {})
    unlet! t:diffSplit
    diffoff!
    if empty(split) || len(panes) != 2 || index(panes, split.origin) < 0 || index(panes, split.other) < 0
        return
    endif
    var buf = winbufnr(split.other)
    if split.buffers == [winbufnr(split.origin), buf] && win_gotoid(split.origin)
        execute ':' .. win_id2win(split.other) .. 'hide'
        if bufexists(buf) && getbufvar(buf, '&modified')
            echo '对照文件的修改已保留在缓冲区 ' .. buf
        endif
    endif
enddef

def CanReview(): bool
    var panes = DiffWindows()
    if empty(panes) || !empty(ReviewPair(panes))
        return true
    endif
    echo '请先在比较窗口按 q 退出 Diff'
    return false
enddef

def IsBinary(path: string): bool
    return index(readblob(path, 0, 8192), 0) >= 0
enddef

# 在切换文件时确定顺序，状态栏重绘不访问 Git 或工作区文件。
def NextPath(order: list<string>, path: string, step: number): string
    var i = index(order, path)
    if i < 0 && step < 0
        i = 0
    endif
    for _ in order
        i = (i + step + len(order)) % len(order)
        if filereadable(order[i]) && !IsBinary(order[i])
            return order[i]
        endif
    endfor
    return ''
enddef

# Vim 更新 Diff 时计算一次，两侧分别记录差异块起始行。纯删除可落在 EOF 之后。
export def UpdateHunks()
    var panes = DiffWindows()
    if len(panes) != 2
        unlet! t:reviewDiff t:diffSplit
        return
    endif
    var [a, b] = mapnew(panes, (_, id) => winbufnr(id))
    var key = [panes, a, b, getbufvar(a, 'changedtick'), getbufvar(b, 'changedtick'), &diffopt]
    if exists('t:reviewDiff') && t:reviewDiff.key == key
        return
    endif
    var opts: dict<any> = {output: 'indices'}
    for flag in split(&diffopt, ',')
        if index(['indent-heuristic', 'iblank', 'icase', 'iwhite', 'iwhiteall', 'iwhiteeol'], flag) >= 0
            opts[flag] = true
        elseif flag =~# '^algorithm:'
            opts.algorithm = { [split(flag, ':')[1]]: true }
        endif
    endfor
    var before = getbufline(a, 1, '$')
    var after = getbufline(b, 1, '$')
    var hunks = diff(before, after, opts)
    var starts: dict<list<number>> = {}
    starts[panes[0]] = mapnew(hunks, (_, h) => min([h.from_idx + 1, len(before)]))
    starts[panes[1]] = mapnew(hunks, (_, h) => min([h.to_idx + 1, len(after)]))
    var path = ''
    if bufname(a) =~# '^fugitive:' || bufname(b) =~# '^fugitive:'
        path = fugitive#Real(bufname(b))
    endif
    t:reviewDiff = {key: key, starts: starts, path: path, fallback: panes[1]}
enddef

export def Progress(): string
    if !&diff || !exists('t:reviewDiff') || !has_key(t:reviewDiff.starts, win_getid())
        return ''
    endif
    # 插入和删除会让两侧行号错开，统一以焦点窗为准。侧栏获焦时取第二窗。
    var id = exists('g:actual_curwin') ? str2nr(g:actual_curwin) : win_getid()
    if !has_key(t:reviewDiff.starts, id)
        id = t:reviewDiff.fallback
    endif
    var starts = t:reviewDiff.starts[id]
    var pos = line('.', id)
    var next = indexof(starts, (_, start) => start > pos)
    var files = get(t:, 'reviewFiles', {})
    var file = get(files, t:reviewDiff.path, 0)
    var prefix = file > 0 ? printf('F %d/%d  ', file, len(files)) : ''
    return prefix .. printf('Δ %d/%d ', next < 0 ? len(starts) : next, len(starts))
enddef

def OpenPath(path: string, old: string, compare: bool, vertical: bool)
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
    if compare
        var work = win_getid()
        execute 'silent leftabove' (vertical ? 'Gvdiffsplit' : 'Ghdiffsplit') fnameescape('HEAD:' .. old)
        win_gotoid(work)
    endif
enddef

def Review(file: string, step: number, vertical: bool)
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
    var compare = step == 0 || &diff || &ft ==# 'nerdtree'
    var order = sort(keys(changes.files))
    if step != 0
        path = NextPath(order, path, step)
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
    # 侧栏已有自己的文件顺序（含删除项），普通编辑跳转不能覆盖它。
    if compare && Sidebar(g:FugitiveGitDir()) == 0
        t:reviewFiles = {}
        for f in order
            if filereadable(f) && !IsBinary(f)
                t:reviewFiles[f] = len(t:reviewFiles) + 1
            endif
        endfor
    endif
    OpenPath(path, changes.files[path], compare, vertical)
enddef

# Git 状态变化时 NERDTree 仍会临时切窗，不能依赖浮窗的 moved: 'any'。
def HidePreview(moved: bool = false)
    if exists('w:hunkPreview') && (!moved || w:hunkPreview.pos != getpos('.'))
        popup_close(w:hunkPreview.id)
        unlet w:hunkPreview
    endif
enddef

# popup 的 firstline 只能按逻辑行滚动，超长行先按显示列拆开，续行保留差异标记。
def WrapPreview(id: number, width: number)
    var lines = getbufline(winbufnr(id), 1, '$')
    var rows: list<string> = []
    for text in lines
        if strdisplaywidth(text) <= width
            add(rows, text)
            continue
        endif
        var mark = text =~# '^[+-]' ? text[0] : ' '
        var row = ''
        var col = 0
        for ch in split(text, '\zs')
            if col > 1 && col + strdisplaywidth(ch, col) > width
                add(rows, row)
                row = mark
                col = 1
            endif
            row ..= ch
            col += strdisplaywidth(ch, col)
        endfor
        add(rows, row)
    endfor
    if len(rows) > len(lines)
        # GitGutter 的行内高亮坐标基于原始行，折行后只保留 diff 语法着色。
        clearmatches(id)
        popup_settext(id, rows)
    endif
enddef

def PreviewKey(id: number, key: string): bool
    if index(["\<Esc>", "\<CR>", "q"], key) >= 0
        HidePreview()
    elseif index(["j", "k", "\<PageDown>", "\<PageUp>"], key) >= 0
        var view = popup_getpos(id)
        var step = key ==# 'j' || key ==# 'k' ? 1 : max([1, view.lastline - view.firstline])
        var target = view.firstline + (key ==# 'j' || key ==# "\<PageDown>" ? step : -step)
        var total = getbufinfo(winbufnr(id))[0].linecount
        if target < view.firstline || view.lastline < total
            popup_setoptions(id, {firstline: max([1, min([total, target])])})
        endif
    else
        return false
    endif
    return true
enddef

augroup GitHunkPreview
    autocmd!
    autocmd CursorMoved * HidePreview(true)
    autocmd BufLeave,WinLeave,InsertEnter,TextChanged * HidePreview()
augroup END

# GitGutter 同步计算当前缓冲区与索引的差异，不改变正文或焦点。
export def Preview()
    if &buftype != '' || !exists(':GitGutterPreviewHunk')
        return
    endif
    var popups = popup_list()
    if exists('w:hunkPreview') && index(popups, w:hunkPreview.id) >= 0
        HidePreview()
        return
    endif
    var row = win_screenpos(0)[0] + winline() - 1
    var above = winline() > winheight(0) / 2
    var saved = g:gitgutter_floating_window_options
    try
        g:gitgutter_floating_window_options = {
            line: row + (above ? -1 : 1), col: win_screenpos(0)[1],
            pos: above ? 'botleft' : 'topleft',
            border: [], padding: [0, 1, 0, 1],
            maxwidth: max([1, winwidth(0) - 5]),
            maxheight: max([1, min([14, winheight(0) / 2 - 2])])
        }
        GitGutterPreviewHunk
        for id in popup_list()
            if index(popups, id) < 0 && getwinvar(id, '&filetype') ==# 'diff'
                w:hunkPreview = {id: id, pos: getpos('.')}
                popup_setoptions(id, {filter: PreviewKey})
                WrapPreview(id, max([2, g:gitgutter_floating_window_options.maxwidth - 1]))
                setwinvar(id, '&wrap', true)
                break
            endif
        endfor
    finally
        g:gitgutter_floating_window_options = saved
    endtry
enddef

export def Open(file: string = '')
    if &diff || !CanReview()
        return
    endif
    if get(b:, 'fugitive_type', '') ==# 'index'
        normal dv
    else
        Review(file, 0, true)
    endif
enddef

# 只在文件和内联补丁上改 Enter/e，保留分支、提交等行的原生行为。
export def SidebarKey(edit: bool): string
    var row = search('^[^ @+-]', 'bncW')
    if empty(getline('.')) || getline(row) !~# '^[A-Z?] '
        return edit ? 'e' : "\<Plug>fugitive:\<CR>"
    endif
    return edit ? "\<Cmd>call gitreview#Edit()\<CR>" : "\<Cmd>call gitreview#Open()\<CR>"
enddef

export def Edit()
    if !CanReview()
        return
    endif
    execute "normal \<Plug>fugitive:\<CR>"
    # 在索引或删除行上，原生跳转可能打开 Git 对象，转回工作区文件。
    if bufname() =~# '^fugitive:' && get(b:, 'fugitive_type', '') ==# 'blob'
        var lnum = line('.')
        execute 'silent keepalt hide buffer' bufadd(fugitive#Real(bufname()))
        cursor(lnum, 1)
    endif
enddef

export def Move(step: number)
    if !CanReview()
        return
    endif
    # 从编辑区跳文件不改变布局。只有在比较或操作 Git 栏时才按侧栏导航。
    var inReview = &diff || get(b:, 'fugitive_type', '') ==# 'index'
    var sidebar = inReview ? Sidebar(g:FugitiveGitDir()) : 0
    var panes = DiffWindows()
    var vertical = empty(panes) || IsVertical(panes)
    if sidebar == 0 || !win_gotoid(sidebar)
        Review('', step, vertical)
        return
    endif
    normal! 0
    if search('^[A-Z?] .*[^/]$', step > 0 ? 'w' : 'bw') == 0
        echo '没有可打开的变更文件'
    else
        execute vertical ? 'normal dv' : 'normal dh'
    endif
enddef
