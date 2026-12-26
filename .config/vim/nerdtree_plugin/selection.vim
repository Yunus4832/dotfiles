vim9script

# Git 插件从 Method 提取 Clean 的前景色，部分主题没有定义该组。
g:NERDTreeGitStatusHighlightingCustom = extend(
    get(g:, 'NERDTreeGitStatusHighlightingCustom', {}), {Clean: 'ctermfg=245 guifg=#838E8F'}, 'keep')

# 只改变目录树的选中行，失焦时沿用主题的 CursorLine。
def SelectionColor()
    highlight NERDTreeSelection cterm=NONE ctermbg=24 gui=NONE guibg=#354D62
enddef

# t_ve 是整个终端的选项，离开目录树或进入命令行时还原。
var savedVisible = ''

def Cursor(hide: bool)
    if has('gui_running') || empty(&t_vi)
        return
    endif
    if hide && &filetype ==# 'nerdtree'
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
    if &filetype ==# 'nerdtree'
        setlocal cursorline nocursorcolumn
        if exists('+winhighlight')
            setlocal winhighlight-=CursorLine:NERDTreeSelection
            if active
                setlocal winhighlight+=CursorLine:NERDTreeSelection
            endif
        endif
    endif
    Cursor(active)
enddef

def Collapse(node: dict<any>)
    if !node.isRoot() && node.isOpen
        node.activate()
    endif
enddef

def Expand(node: dict<any>)
    if !node.isOpen
        node.activate()
    endif
enddef

g:NERDTreeAddKeyMap({key: 'h', scope: 'DirNode', callback: Collapse, quickhelpText: 'Collapse directory'})
g:NERDTreeAddKeyMap({key: 'l', scope: 'DirNode', callback: Expand, quickhelpText: 'Expand directory'})

SelectionColor()
augroup NERDTreeSelection
    autocmd!
    autocmd ColorScheme * SelectionColor()
    autocmd FileType nerdtree Focus(true)
    autocmd WinEnter,BufEnter * Focus(true)
    autocmd WinLeave,BufLeave * Focus(false)
    autocmd CmdlineEnter,VimSuspend,ExitPre,VimLeavePre * Cursor(false)
    autocmd CmdlineLeave,VimResume * Cursor(true)
augroup END
