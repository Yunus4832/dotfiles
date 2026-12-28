vim9script

# 普通文件比较也能使用这些按键，无需 Git 或 Fugitive。
nnoremap <expr> j &diff ? ']c' : 'j'
nnoremap <expr> k &diff ? '[c' : 'k'
nnoremap <expr> q &diff && empty(reg_recording()) ? "\<Cmd>call gitreview#Close()\<CR>" : 'q'
nnoremap <expr> <Bar> &diff ? "\<Cmd>call gitreview#ToggleLayout()\<CR>" : nr2char(124)

# 无参数时单独读取磁盘快照，不能用 :edit! 替换有未保存修改的原缓冲区。
def DiffSplit(file: string)
    var origin = win_getid()
    if empty(file)
        var path = expand('%:p')
        if &buftype != '' || !filereadable(path)
            echo 'Ds: 当前缓冲区没有可读取的磁盘文件'
            return
        endif
        keepalt horizontal new
        setlocal buftype=nofile bufhidden=wipe noswapfile nobuflisted
        silent execute 'read ++edit ' .. fnameescape(path)
        :0delete _
        silent execute 'file ' .. fnameescape('disk://' .. bufnr() .. '/' .. fnamemodify(path, ':t'))
        setlocal nomodified nomodifiable
        diffthis
        var snapshot = win_getid()
        win_gotoid(origin)
        diffthis
        t:diffSplit = {origin: origin, other: snapshot, buffers: [bufnr(), winbufnr(snapshot)]}
    else
        execute 'horizontal diffsplit ' .. file
        if &diff && win_getid() != origin
            t:diffSplit = {origin: origin, other: win_getid(), buffers: [winbufnr(origin), bufnr()]}
        endif
    endif
enddef

command! -nargs=? -complete=file Ds DiffSplit(<q-args>)
