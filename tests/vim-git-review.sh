#!/usr/bin/env bash
# Uses local vim-plug installations, without installing plugins or deploying dotfiles.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
plugins=${XDG_CONFIG_HOME:-"$HOME/.config"}/vim/plugged
test -d "$plugins/nerdtree" || { echo "NERDTree required" >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/config" "$tmp/sample repo/src" "$tmp/sample repo/new dir"
cp -R "$root/.config/vim" "$tmp/config/vim"
ln -s "$plugins" "$tmp/config/vim/plugged"
git init -q "$tmp/other"
echo other > "$tmp/other/demo.txt"
cd "$tmp/sample repo"
git init -q
git config status.showUntrackedFiles normal
echo clean > clean.txt
seq 40 > hunks.txt
echo original > src/edited.txt
echo before > src/old.txt
echo removed > src/gone.txt
git add .
git -c user.email=test@example.invalid -c user.name=test commit -qm initial
git mv src/old.txt 'src/新 name.txt'
echo edited >> src/edited.txt
echo new > 'new dir/added.txt'
rm src/gone.txt
export XDG_CONFIG_HOME="$tmp/config" REVIEW_TEST="$tmp"
run_vim() {
    VIM_TEST="$tmp/$1.vim" TERM=xterm-256color timeout 20 script -qec \
        'stty rows 40 cols 160; vim -n -i NONE -S "$VIM_TEST" clean.txt' /dev/null >/dev/null
}

cat > "$tmp/check.vim" <<'VIM'
set nomore
" -S 在 VimEnter 之前执行，单独触发本配置的注册事件。
doautocmd ReviewAirline VimEnter
function! PathHints(lnum)
    return map(prop_list(a:lnum, {'types': ['ReviewPath']}), 'v:val.text')
endfunction
function! CheckSidebarWidths()
    call assert_equal(3, winnr('$'))
    call assert_equal(g:NERDTreeWinSize, winwidth(0))
    call assert_true(abs(winwidth(1) - winwidth(2)) <= 1)
    call assert_true(getwinvar(1, '&diff') && getwinvar(2, '&diff'))
endfunction
function! CheckStatus()
    call airline#update_statusline()
    let other = winnr('k') == winnr() ? winnr('h') : winnr('k')
    let work = airline#statusline(winnr())
    let base = airline#statusline(other)
    call assert_match('%#airline_a# *WORK ', work)
    call assert_match('%#airline_a_inactive# INDEX ', base)
    for bar in [work, base]
        call assert_match('.*%<%t.*&modified.*%=.*.*airline_z.*%l/%L', bar)
    endfor
    call assert_equal(1, count(base, 'EditorEdge'))
    call assert_equal(winnr('k') == winnr() ? 2 : 1, count(work, 'EditorEdge'))
endfunction
function! CheckDiff(file, lines)
    call assert_equal(1, tabpagenr('$'))
    call assert_equal(a:file, expand('%:t'))
    call assert_true(&diff)
    let base = winnr('k') == winnr() ? winnr('h') : winnr('k')
    call assert_notequal(winnr(), base)
    call assert_equal(a:lines, getbufline(winbufnr(base), 1, '$'))
endfunction
try
    call assert_equal({}, gitreview#Changes($REVIEW_TEST))
    silent edit hunks.txt
    call assert_equal('', maparg(' vn', 'n'))
    call assert_equal('', maparg(' vp', 'n'))
    call setline(5, 'first change')
    call setline(30, 'second change')
    silent write
    GitGutter
    for wait in range(100)
        if gitgutter#utility#has_repo_path(bufnr()) | break | endif
        sleep 20m
    endfor
    call feedkeys(" fgg\<C-w>p", 'xt')
    call assert_true(g:NERDTree.IsOpen())
    call cursor(5, 2)
    let orig = [winlayout(), bufnr(), getline(1, '$'), &modified, undotree().seq_cur]
    call feedkeys(' vd', 'xt')
    call assert_equal(orig, [winlayout(), bufnr(), getline(1, '$'), &modified, undotree().seq_cur])
    call assert_equal(1, len(popup_list()))
    call assert_equal(['-5', '+first change'], getbufline(winbufnr(popup_list()[0]), 1, '$'))
    let preview = popup_list()[0]
    let treeTick = getbufvar(t:NERDTreeBufName, 'changedtick')
    doautocmd CursorHold
    doautocmd CursorMoved
    call assert_equal(treeTick, getbufvar(t:NERDTreeBufName, 'changedtick'))
    call assert_equal([preview], popup_list())
    call feedkeys(' vd', 'xt')
    call assert_equal([], popup_list())
    for closeKey in ["q", "\<CR>", "\<Esc>"]
        call feedkeys(' vd', 'xt')
        call feedkeys('j', 'xt')
        call assert_equal([5, 2], getpos('.')[1:2])
        call assert_equal(1, len(popup_list()))
        call feedkeys('k' .. closeKey, 'xt')
        call assert_equal([], popup_list())
        call assert_equal([5, 2], getpos('.')[1:2])
    endfor
    call feedkeys(' vd', 'xt')
    normal! l
    doautocmd CursorMoved
    call assert_equal([], popup_list())
    let longline = repeat("测试abc", 850) .. 'END'
    call setline(5, longline)
    call feedkeys(' vd', 'xt')
    let popup = popup_list()[0]
    let rows = getbufline(winbufnr(popup), 2, '$')
    call assert_true(len(rows) > 14)
    call assert_equal(longline, join(map(copy(rows), 'v:val[1:]'), ''))
    call feedkeys('j', 'xt')
    call assert_equal(2, popup_getpos(popup).firstline)
    call feedkeys('q', 'xt')
    call setline(5, 'first change')
    NERDTreeClose
    normal! gg
    call feedkeys(' vD', 'xt')
    diffupdate
    call assert_match('F 1/4  Δ 0/2', gitreview#Progress())
    for side in [1, 2]
        normal! gg
        call feedkeys(' vj', 'xt')
        call assert_equal(5, line('.'))
        call assert_match('F 1/4  Δ 1/2', gitreview#Progress())
        call feedkeys('j', 'xt')
        call assert_equal(30, line('.'))
        call assert_match('Δ 2/2', gitreview#Progress())
        call feedkeys('k', 'xt')
        call assert_equal(5, line('.'))
        normal! G
        call feedkeys(' vk', 'xt')
        call assert_equal(30, line('.'))
        wincmd p
    endfor
    call setline(15, 'extra change')
    diffupdate
    call assert_match('Δ 3/3', gitreview#Progress())
    call feedkeys('q', 'xt')
    call assert_equal('', gitreview#Progress())
    normal! gg
    call feedkeys('qzjkq', 'xt')
    call assert_equal('jk', @z)
    call assert_equal('', reg_recording())
    call feedkeys('J2|', 'xt')
    call assert_equal('1 2', getline(1))
    call assert_equal(2, col('.'))
    silent undo
    call setline(1, range(1, 40))
    silent write
    silent edit src/edited.txt
    bwipeout hunks.txt
    call feedkeys(' vD', 'xt')
    call assert_equal('row', winlayout()[0])
    call feedkeys(' f', 'xt')
    call assert_equal('nerdtree', &ft)
    call CheckSidebarWidths()
    call feedkeys(' vv', 'xt')
    call assert_equal('fugitive', &ft)
    call CheckSidebarWidths()
    call feedkeys(' f', 'xt')
    call CheckSidebarWidths()
    call feedkeys('q', 'xt')
    call assert_true(abs(winwidth(1) - winwidth(2)) <= 1)
    call feedkeys('q vD|', 'xt')
    call assert_equal('col', winlayout()[0])
    let pair = gettabinfo(tabpagenr())[0].windows
    call feedkeys('|', 'xt')
    call assert_equal('row', winlayout()[0])
    call assert_equal(pair, gettabinfo(tabpagenr())[0].windows)
    call feedkeys('q', 'xt')
    silent edit clean.txt
    bwipeout src/edited.txt
    let longdir = 'Survivalcraft.Client/Network/Handling/Presentation'
    let longfile = longdir .. '/ClientComponentVitalStatPackageHandler.cs'
    call mkdir(longdir, 'p')
    call writefile(['demo'], longfile)
    call feedkeys(' vv', 'xt')
    call assert_true(search('^? Survivalcraft.Client/', 'w') > 0)
    call assert_equal('? ' .. longfile, getline('.'))
    call assert_equal(44, winwidth(0))
    call assert_equal([], PathHints(line('.')))
    let pattern = filter(getmatches(), 'v:val.group ==# "Conceal"')[0].pattern
    call assert_equal(longdir .. '/', matchstr(getline('.'), pattern))
    call assert_equal('src/', matchstr('M src/edited.txt', pattern))
    call assert_equal('', matchstr('+ ' .. longfile, pattern))
    call assert_equal('src/old.txt -> ', matchstr('R src/old.txt -> new.txt', pattern))
    call assert_equal('old.txt -> src/', matchstr('R old.txt -> src/new.txt', pattern))
    call feedkeys('s', 'xt')
    call assert_true(search('^A Survivalcraft.Client/', 'w') > 0)
    call assert_equal([], PathHints(line('.')))
    call feedkeys("\<CR>", 'xt')
    call assert_true(&diff)
    call assert_notequal(winnr(), winnr('h'))
    call feedkeys(' vve', 'xt')
    call assert_equal(longfile, expand('%:.'))
    call assert_false(&diff)
    call feedkeys(' vv', 'xt')
    call assert_equal([longfile], systemlist('git diff --cached --name-only -- Survivalcraft.Client'))
    call feedkeys('u', 'xt')
    call assert_true(search('^? Survivalcraft.Client/', 'w') > 0)
    call assert_equal([], PathHints(line('.')))
    call assert_equal([], systemlist('git diff --cached --name-only -- Survivalcraft.Client'))
    call assert_true(search('^M src/edited.txt$', 'w') > 0)
    call assert_equal([], PathHints(line('.')))
    call feedkeys('=', 'xt')
    call assert_true(search('^@@ ', 'nw') > 0)
    call assert_equal([], PathHints(line('.')))
    call assert_true(search('^+edited$', 'w') > 0)
    call feedkeys("\<CR>", 'xt')
    call assert_true(&diff)
    call feedkeys(' vve', 'xt')
    call assert_false(&diff)
    call assert_equal('edited.txt', expand('%:t'))
    call assert_equal(2, line('.'))
    call feedkeys(' vv', 'xt')
    call assert_true(search('^M src/edited.txt$', 'w') > 0)
    call feedkeys('=', 'xt')
    call assert_true(search('^D src/gone.txt$', 'w') > 0)
    call assert_equal([], PathHints(line('.')))
    call assert_true(search('^R src/old.txt', 'w') > 0)
    call assert_equal([], PathHints(line('.')))
    call assert_true(search('^? Survivalcraft.Client/', 'w') > 0)
    for key in ['dh', 'dv', 'ds', 'dd']
        call assert_false(empty(maparg(key, 'n')))
        call assert_notmatch('gitreview#', maparg(key, 'n'))
    endfor
    normal! k
    call feedkeys(' vJ', 'xt')
    call CheckDiff(fnamemodify(longfile, ':t'), [''])
    call assert_equal(longfile, expand('%:.'))
    call feedkeys('q vvq', 'xt')
    silent edit clean.txt
    execute 'bwipeout' bufnr(longfile)
    call delete(longfile)
    " 同一路径跨区只计一次。同名文件只补到能区分的那一级目录。
    call mkdir('client/shared', 'p')
    call mkdir('server/shared', 'p')
    call writefile(['base'], 'client/shared/info.txt')
    call system('git add -- client/shared/info.txt')
    call writefile(['edit'], 'client/shared/info.txt')
    call feedkeys(' vv', 'xt')
    for flag in ['M', 'A']
        call assert_true(search('^' .. flag .. ' client/shared/info.txt$', 'w') > 0)
        call assert_equal([], PathHints(line('.')))
    endfor
    call writefile(['root'], 'info.txt')
    call writefile(['other'], 'server/shared/info.txt')
    silent edit
    for [path, hint] in [['info.txt', '.'], ['client/shared/info.txt', 'client/shared'], ['server/shared/info.txt', 'server/shared']]
        call assert_true(search('^[?MA] ' .. path .. '$', 'w') > 0)
        call assert_equal(['  [' .. hint .. ']'], PathHints(line('.')))
    endfor
    call feedkeys('s', 'xt')
    call assert_true(search('^A server/shared/info.txt$', 'w') > 0)
    call assert_equal(['  [server/shared]'], PathHints(line('.')))
    call system('git restore --staged -- server/shared/info.txt client/shared/info.txt')
    call delete('info.txt')
    call delete('server/shared/info.txt')
    silent edit
    call assert_true(search('^? client/shared/info.txt$', 'w') > 0)
    call assert_equal([], PathHints(line('.')))
    call feedkeys('q', 'xt')
    call delete('client/shared/info.txt')

    Startify
    call airline#update_statusline()
    call assert_match('startify.*%#airline_c#', airline#statusline(1))
    for keys in [' vv', ' f']
        call feedkeys(keys, 'xt')
        call assert_equal(keys == ' vv' ? 'fugitive' : 'nerdtree', &ft)
        call airline#update_statusline()
        call assert_match('startify.*SidebarEdge', airline#statusline(1))
        call assert_notmatch('EditorEdge', airline#statusline(1))
        call feedkeys('q', 'xt')
        call assert_equal('startify', &ft)
        call airline#update_statusline()
        call assert_notmatch('SidebarEdge', airline#statusline(1))
    endfor
    silent edit clean.txt
    let origin = win_getid()
    call feedkeys(' f', 'xt')
    call assert_equal('nerdtree', &ft)
    call airline#update_statusline()
    call assert_match('^%#SidebarEdge#█%#airline_c# Files ', &l:statusline)
    call assert_equal(0, getwininfo(win_getid())[0].textoff)
    call assert_true(&cursorline)
    call assert_false(&cursorcolumn)
    call assert_equal(&t_vi, &t_ve)
    call assert_true(search('clean.txt', 'w') > 0)
    call feedkeys("\<CR>", 'xt')
    call assert_equal('clean.txt', expand('%:t'))
    call assert_true(g:NERDTree.IsOpen())
    call assert_equal(2, winnr('$'))
    call feedkeys(' vv', 'xt')
    call assert_false(g:NERDTree.IsOpen())
    call assert_equal('fugitive', &ft)
    call feedkeys(' f', 'xt')
    call assert_equal('nerdtree', &ft)
    call assert_equal(2, winnr('$'))
    call feedkeys(' vv', 'xt')
    call assert_false(g:NERDTree.IsOpen())
    call assert_equal(2, winnr('$'))
    let sidebar = win_getid()
    call airline#update_statusline()
    call assert_match('^%#SidebarEdge#█%#airline_c# Git ', &l:statusline)
    call assert_equal(1, getwininfo(win_getid())[0].textoff)
    call assert_true(&cursorline)
    call assert_false(&cursorcolumn)
    call assert_equal(&t_vi, &t_ve)
    call assert_equal('fugitive', &ft)
    call assert_false(buflisted(bufnr()))
    call win_gotoid(origin)
    badd src/edited.txt
    call feedkeys(' bn', 'xt')
    call assert_equal('edited.txt', expand('%:t'))
    call feedkeys(' bn', 'xt')
    call assert_equal('clean.txt', expand('%:t'))
    call feedkeys(' bp', 'xt')
    call assert_equal('edited.txt', expand('%:t'))
    call feedkeys(' vv', 'xt')
    call assert_equal(sidebar, win_getid())
    call assert_false(buflisted(bufnr()))
    call assert_equal(winnr('$'), winnr())
    call assert_true(search('^? new dir/', 'w') > 0)
    normal! k
    call feedkeys(' vJ', 'xt')
    call CheckDiff('added.txt', [''])
    diffupdate
    call assert_match('F 1/4  Δ 1/1', gitreview#Progress())
    call assert_equal(3, winnr('$'))
    call feedkeys('q vJ', 'xt')
    call assert_equal('edited.txt', expand('%:t'))
    call assert_false(&diff)
    call assert_equal(2, winnr('$'))
    call feedkeys(' vv', 'xt')
    call assert_true(search('^M src/edited.txt$', 'w') > 0)
    let selected = line('.')
    call feedkeys('dv', 'xt')
    call assert_true(&diff)
    call assert_equal(3, winnr('$'))
    call CheckStatus()
    call assert_equal(g:NERDTreeWinSize, winwidth(win_id2win(sidebar)))
    call feedkeys("\<C-w>hq", 'xt')
    call assert_false(&diff)
    call assert_equal('edited.txt', expand('%:t'))
    call assert_equal(2, winnr('$'))
    call feedkeys(' vv', 'xt')
    call assert_equal(sidebar, win_getid())
    call assert_equal(selected, line('.'))
    call feedkeys("\<CR>", 'xt')
    call assert_equal('edited.txt', expand('%:t'))
    call feedkeys('J', 'xt')
    call assert_equal('gone.txt', expand('%:t'))
    diffupdate
    call assert_match('F 3/4  Δ 1/1', gitreview#Progress())
    call assert_equal([''], getline(1, '$'))
    call assert_false(filereadable('src/gone.txt'))
    call assert_notequal(winnr(), winnr('h'))
    let focus = win_getid()
    let windows = sort(gettabinfo(tabpagenr())[0].windows)
    call feedkeys('|', 'xt')
    call assert_equal(windows, sort(gettabinfo(tabpagenr())[0].windows))
    call assert_equal(focus, win_getid())
    call assert_equal('col', winlayout()[1][0][0])
    call assert_equal(1, &diff)
    call CheckStatus()
    call assert_equal(g:NERDTreeWinSize, winwidth(win_id2win(sidebar)))
    call feedkeys("\<C-w>kK", 'xt')
    call assert_equal('edited.txt', expand('%:t'))
    call assert_true(&diff)
    call feedkeys(' vJ', 'xt')
    call assert_equal(3, winnr('$'))
    call feedkeys(' vv', 'xt')
    call assert_equal(sidebar, win_getid())
    let panes = filter(gettabinfo(tabpagenr())[0].windows, 'v:val != sidebar')
    call feedkeys(' f', 'xt')
    call assert_equal('nerdtree', &ft)
    call assert_equal(3, winnr('$'))
    call assert_equal(0, win_id2win(sidebar))
    call feedkeys(' vv', 'xt')
    call assert_equal('fugitive', &ft)
    call assert_equal(3, winnr('$'))
    call feedkeys('q', 'xt')
    call assert_equal(panes, gettabinfo(tabpagenr())[0].windows)
    for id in panes
        call assert_true(getwinvar(id, '&diff'))
    endfor
    call feedkeys('q', 'xt')
    call assert_equal(1, winnr('$'))
    call assert_false(&diff)
    call feedkeys(' vv', 'xt')
    call assert_true(search('^M src/edited.txt$', 'w') > 0)
    call feedkeys(' vD vq', 'xt')
    call assert_equal(2, winnr('$'))
    call assert_true(&diff)
    call feedkeys(' vq', 'xt')
    call assert_true(&diff)
    call feedkeys(' vK', 'xt')
    call CheckDiff('added.txt', [''])
    call feedkeys('q', 'xt')
    silent edit clean.txt
    vertical diffsplit src/edited.txt
    let manual = gettabinfo(tabpagenr())[0].windows
    call feedkeys(' vv vJ vK', 'xt')
    call assert_equal('fugitive', &ft)
    call feedkeys('q', 'xt')
    call assert_equal(manual, gettabinfo(tabpagenr())[0].windows)
    split src/新\ name.txt
    diffoff
    call feedkeys(' vD', 'xt')
    call assert_equal(3, winnr('$'))
    close
    for id in manual
        call assert_true(getwinvar(id, '&diff'))
    endfor
    call feedkeys('q', 'xt')
    call assert_equal(manual, gettabinfo(tabpagenr())[0].windows)
    for id in manual
        call assert_false(getwinvar(id, '&diff'))
    endfor
    only
    silent edit clean.txt
    call writefile(0z000102, 'src/middle.bin')
    let origin = win_getid()
    call feedkeys(' vD', 'xt')
    call assert_equal(1, winnr('$'))
    call feedkeys(' vK', 'xt')
    call assert_equal('新 name.txt', expand('%:t'))
    call assert_false(&diff)
    call feedkeys(' vJ vK', 'xt')
    call assert_equal('新 name.txt', expand('%:t'))
    call feedkeys(' vJ', 'xt')
    call assert_equal('added.txt', expand('%:t'))
    call assert_false(&diff)
    call assert_equal(1, winnr('$'))
    call feedkeys(' vD', 'xt')
    call CheckDiff('added.txt', [''])
    call feedkeys(' vJ', 'xt')
    call CheckDiff('edited.txt', ['original'])
    diffupdate
    call assert_match('F 2/3  Δ', gitreview#Progress())
    call setline(1, 'unsaved')
    let edited = bufnr()
    call feedkeys(' vD', 'xt')
    call assert_equal('row', winlayout()[0])
    call feedkeys('J', 'xt')
    call assert_equal('row', winlayout()[0])
    call feedkeys('K', 'xt')
    call assert_equal('unsaved', getline(1))
    call feedkeys('|', 'xt')
    call CheckDiff('edited.txt', ['original'])
    call feedkeys(' vJ', 'xt')
    call CheckDiff('新 name.txt', ['before'])
    call feedkeys(' vJ', 'xt')
    call CheckDiff('added.txt', [''])
    call feedkeys(' vK', 'xt')
    call CheckDiff('新 name.txt', ['before'])
    call feedkeys(' vK', 'xt')
    call CheckDiff('edited.txt', ['original'])
    call assert_equal('unsaved', getline(1))
    call assert_equal(2, winnr('$'))
    call feedkeys("\<C-w>kq", 'xt')
    call assert_false(&diff)
    call assert_equal(edited, bufnr())
    call assert_equal('unsaved', getline(1))
    call assert_equal(1, winnr('$'))
    NERDTree .
    let tree = bufnr()
    call assert_false(buflisted(tree))
    call feedkeys('gd', 'xt')
    call assert_equal('nerdtree', &ft)
    call assert_equal(tree, bufnr())
    call assert_false(search('clean.txt', 'nw'))
    call writefile(['agent'], 'fresh.txt')
    call feedkeys('R', 'xt')
    call assert_true(search('fresh.txt', 'nw') > 0)
    call assert_true(search('src/', 'w') > 0)
    call feedkeys('l', 'xt')
    call assert_true(search('edited.txt', 'w') > 0)
    call feedkeys('d', 'xt')
    call assert_equal(origin, win_getid())
    call CheckDiff('edited.txt', ['original'])
    call assert_equal('unsaved', getline(1))
    NERDTreeFocus
    call feedkeys('gd', 'xt')
    call assert_true(search('clean.txt', 'nw') > 0)
    call assert_equal(tree, bufnr())
    call assert_equal(['unsaved'], getbufline(edited, 1))
    call feedkeys('qq vv', 'xt')
    let firstSide = win_getid()
    wincmd p
    execute 'hide edit ' .. fnameescape($REVIEW_TEST .. '/other/demo.txt')
    let otherRepo = FugitiveGitDir()
    call feedkeys(' vv', 'xt')
    call assert_equal('fugitive', &ft)
    call assert_equal(2, winnr('$'))
    call assert_equal(0, win_id2win(firstSide))
    call assert_equal(otherRepo, FugitiveGitDir())
    call assert_equal(win_getid(), gitreview#Sidebar(otherRepo))
    call assert_true(search('^? demo.txt$', 'nw') > 0)
catch
    call add(v:errors, v:exception .. ' at ' .. v:throwpoint)
endtry
call writefile(v:errors, $REVIEW_TEST .. '/result')
qa!
VIM
run_vim check
cat "$tmp/result"
test ! -s "$tmp/result"
# :Ds 只收起自己创建的窗口，不要求文件位于 Git 仓库内。
mkdir "$tmp/plain"
cp hunks.txt "$tmp/plain/clean.txt"
sed '5s/$/ changed/;30s/$/ changed/' hunks.txt > "$tmp/plain/other file.txt"
cat > "$tmp/ds.vim" <<'VIM'
set nomore noautowriteall noautowrite
try
    split
    let windows = gettabinfo(tabpagenr())[0].windows
    let origin = win_getid()
    call assert_equal(0, exists(':Vds'))
    call assert_equal(0, exists(':DiffOrig'))
    call setline(5, 'not saved')
    Ds
    call assert_equal(origin, win_getid())
    call assert_true(&diff)
    call assert_true(&modified)
    call assert_equal('not saved', getline(5))
    call assert_equal('5', readfile('clean.txt')[4])
    let snapshot = winbufnr(winnr('k'))
    call assert_equal(readfile('clean.txt'), getbufline(snapshot, 1, '$'))
    call assert_false(getbufvar(snapshot, '&modifiable'))
    call feedkeys('|', 'xt')
    wincmd p
    call feedkeys('q', 'xt')
    call assert_false(bufexists(snapshot))
    call assert_equal(windows, gettabinfo(tabpagenr())[0].windows)
    call assert_equal(origin, win_getid())
    call assert_equal('not saved', getline(5))
    edit!
    for side in ['other', 'origin']
        Ds other\ file.txt
        let other = bufnr()
        call assert_equal(win_screenpos(0)[1], win_screenpos(win_id2win(origin))[1])
        call assert_true(&diff)
        call assert_equal('other file.txt', expand('%:t'))
        diffupdate
        normal! gg
        call feedkeys('jjk', 'xt')
        call assert_equal(5, line('.'))
        call setline(5, 'unsaved ' .. side)
        if side == 'origin'
            call feedkeys('|', 'xt')
            call win_gotoid(origin)
        endif
        call feedkeys('q', 'xt')
        call assert_equal(origin, win_getid())
        call assert_equal(windows, gettabinfo(tabpagenr())[0].windows)
        call assert_false(&diff)
        call assert_true(getbufvar(other, '&modified'))
        call assert_equal(['unsaved ' .. side], getbufline(other, 5))
    endfor
    execute 'bwipeout!' other
catch
    call add(v:errors, v:exception .. ' at ' .. v:throwpoint)
endtry
call writefile(v:errors, $REVIEW_TEST .. '/ds-result')
qa!
VIM
(cd "$tmp/plain" && run_vim ds)
cat "$tmp/ds-result"
test ! -s "$tmp/ds-result"
echo 'Ds tests passed'
echo 'lite test did not finish' > "$tmp/ds-result"
(cd "$tmp/plain" && TERM=xterm-256color timeout 15 script -qec 'stty rows 40 cols 160; vim -u "$XDG_CONFIG_HOME/vim/lite.vimrc" -i NONE -n -S "$REVIEW_TEST/ds.vim" clean.txt' /dev/null >/dev/null)
cat "$tmp/ds-result"
test ! -s "$tmp/ds-result"
echo 'Lite Ds tests passed'
# Run each :quit case in a separate Vim. A successful final :quit never returns.
cat > "$tmp/quit.vim" <<'VIM'
set nomore noautowriteall noautowrite
if $CASE == 'tab' | tabnew clean.txt | endif
if $CASE == 'split' | split clean.txt | endif
call feedkeys(' vv', 'xt')
call assert_equal('fugitive', &ft)
call assert_true(search('^M src/edited.txt$', 'w') > 0)
call feedkeys('e', 'xt')
call assert_equal('edited.txt', expand('%:t'))
if $CASE == 'finished'
    let done = term_start(['true'], {'hidden': 1})
    call term_wait(done, 200)
    call assert_match('finished', term_getstatus(done))
endif
if $CASE == 'tree'
    call feedkeys(' f', 'xt')
    call assert_equal('nerdtree', &ft)
endif
let use_zsh = index(['finished', 'autowrite', 'tree'], $CASE) >= 0
if use_zsh || index(['modified', 'exit'], $CASE) >= 0
    let g:terminal_shell = use_zsh ? 'zsh -f' : '/bin/sh'
    call TerminalToggle()
    if use_zsh | sleep 150m | endif
    let shell = term_getjob(bufnr())
    call TerminalToggle()
    if $CASE == 'tree'
        call assert_equal('nerdtree', &ft)
        call assert_equal('run', job_status(shell))
        wincmd p
        call assert_equal('edited.txt', expand('%:t'))
    endif
endif
if $CASE == 'autowrite'
    set autowriteall
    call setline(1, 'saved on quit')
endif
call writefile(v:errors + ['opened'], $REVIEW_TEST .. '/quit-result')
if $CASE == 'modified'
    call setline(1, 'keep this change')
    silent! quit
    call assert_true(v:errmsg =~# 'E37:' || v:errmsg =~# 'E162:')
    call assert_equal('keep this change', getline(1))
    call assert_equal('run', job_status(shell))
    edit!
else
    quit
    if $CASE == 'exit' || use_zsh
        call assert_report('Vim stayed open')
    elseif $CASE == 'tab'
        call assert_equal(1, tabpagenr('$'))
        call assert_equal('clean.txt', expand('%:t'))
    else
        call assert_equal(2, winnr('$'))
        call assert_true(gitreview#Sidebar(FugitiveGitDir()) > 0)
    endif
endif
call writefile(v:errors + ['returned'], $REVIEW_TEST .. '/quit-result')
qa!
VIM
cases=(split tab modified exit)
if command -v zsh >/dev/null; then cases+=(finished autowrite tree); fi
for scenario in "${cases[@]}"; do
    : > "$tmp/quit-result"
    CASE=$scenario run_vim quit
    expected=returned
    case $scenario in
        exit|finished|autowrite|tree) expected=opened ;;
    esac
    if [[ $scenario == autowrite ]]; then grep -qx 'saved on quit' src/edited.txt; fi
    diff -u <(echo "$expected") "$tmp/quit-result"
done
echo 'Git review tests passed'
cat > "$tmp/terminal.vim" <<'VIM'
set nomore noautowriteall noautowrite
let g:terminal_shell = '/bin/sh'
function! ExitShell(buf)
    call term_sendkeys(a:buf, "exit\<CR>")
    for i in range(100)
        sleep 20m
        if !bufexists(a:buf) | return | endif
    endfor
    call assert_report('Shell buffer was not removed')
endfunction
try
    call TerminalOpen()
    let first = t:__terminal_bid__
    call assert_false(buflisted(first))
    tabnew
    call TerminalOpen()
    let second = t:__terminal_bid__
    let shell = term_getjob(second)
    call TerminalClose()
    call ExitShell(first)
    call assert_equal('run', job_status(shell))
    call TerminalToggle()
    call assert_equal(second, bufnr())
    call ExitShell(second)
    call TerminalToggle()
    call assert_notequal(second, bufnr())
    call assert_equal('run', job_status(term_getjob(bufnr())))
    call TerminalClose()
    tabonly
    silent edit clean.txt
    let before = maparg('q', 'n')
    let task = term_start(['sleep', '10'], {'hidden': 1, 'term_kill': 'kill'})
    call assert_equal(before, maparg('q', 'n'))
    let taskjob = term_getjob(task)
    call setline(1, 'unsaved')
    silent! quit
    call assert_match('E\(37\|162\):', v:errmsg)
    call assert_equal('run', job_status(taskjob))
    edit!
catch
    call add(v:errors, v:exception .. ' at ' .. v:throwpoint)
endtry
call writefile(v:errors, $REVIEW_TEST .. '/result')
qa!
VIM
rm -f "$tmp/result"
run_vim terminal
cat "$tmp/result"
test ! -s "$tmp/result"
echo 'Terminal tests passed'
