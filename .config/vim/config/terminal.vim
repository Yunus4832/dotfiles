vim9script

g:terminal_height = 16
g:terminal_list = 0
# 插件的退出回调读取当前标签页，后台 Shell 退出时可能误关其他终端。
g:terminal_close = 0

def Finish(buf: number, job: job, status: number)
    if bufexists(buf) && job_status(job) ==# 'dead'
        execute 'bwipeout!' buf
    endif
enddef

def Attach(buf: number)
    # TerminalWinOpen 返回后 vim-terminal-help 才会写入任务标记。
    var shell = getbufvar(buf, '__terminal_jid__')
    if type(shell) != v:t_job
        return
    endif
    if job_status(shell) ==# 'dead'
        Finish(buf, shell, 0)
    else
        job_setoptions(shell, {exit_cb: function(Finish, [buf])})
    endif
enddef

def Setup()
    var buf = bufnr()
    timer_start(0, (_) => Attach(buf))
    nnoremap <buffer> <silent> q <Cmd>if term_getstatus(bufnr()) ==# 'finished' <Bar> quit! <Bar> endif<CR>
enddef

# 交互式 zsh 会忽略默认的 TERM。让 Vim 在退出时挂断插件 Shell，
# 不强制删除缓冲区。已结束的任务仍可能出现在 term_list() 中。
def PrepareExit()
    var shells = filter(term_list(), (_, buf) => type(getbufvar(buf, '__terminal_jid__')) == v:t_job)
    if empty(shells)
        return
    endif
    # 退出可能被未保存文件或其他运行中的任务阻止，此时保留 Shell。
    var signal = 'hup'
    for info in getbufinfo({bufmodified: 1})
        # NERDTree 等 nofile 缓冲区可能通过 bufmodified 筛选，但 changed 仍为 0。
        if info.changed && index(shells, info.bufnr) < 0
            signal = ''
            break
        endif
    endfor
    for buf in shells
        term_setkill(buf, signal)
    endfor
enddef

augroup TerminalHelp
    autocmd!
    # :q 的自动保存发生在 ExitPre 之后，写入成功后重新检查。
    autocmd ExitPre,BufWritePost * PrepareExit()
    autocmd TerminalWinOpen * Setup()
augroup END
