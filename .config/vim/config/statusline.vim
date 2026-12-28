vim9script

# 加强版状态栏
g:airline_theme = 'monarcula'
# 跳过空的诊断区段，避免右侧边缘前多出分隔符。
g:airline_skip_empty_sections = 1
g:airline_powerline_fonts = 1

g:airline#extensions#whitespace#enabled = 0
g:airline#extensions#whitespace#symbol = '!'

g:airline#extensions#tabline#enabled = 1
g:airline#extensions#tabline#buffer_nr_show = 1
g:airline#extensions#tabline#formatter = 'unique_tail'

if !exists('g:airline_symbols')
    g:airline_symbols = {}
endif

g:airline_left_sep = ''
g:airline_left_alt_sep = ''
g:airline_right_sep = ''
g:airline_right_alt_sep = ''
g:airline_symbols.branch = ''
g:airline_symbols.linenr = ''
g:airline_symbols.readonly = ''

def BesideSidebar(w: number): bool
    var side = winnr('$')
    if w == side
        return false
    endif
    var buf = winbufnr(side)
    if getbufvar(buf, '&ft') !=# 'nerdtree' && getbufvar(buf, 'fugitive_type', '') !=# 'index'
        return false
    endif
    var [row, col] = win_screenpos(w)
    var [top, left] = win_screenpos(side)
    return col + winwidth(w) + 1 == left && row + winheight(w) == top + winheight(side)
enddef

# 工具侧栏提示常用操作，Diff 两侧使用相同的精简状态栏。
def! g:ReviewStatus(builder: any, context: dict<any>): number
    var w = context.winnr
    var ft = getbufvar(context.bufnr, '&filetype')
    var edge = '%#SidebarEdge#█'
    if ft ==# 'nerdtree'
        setwinvar(w, '&statusline', edge .. '%#airline_c# Files %= gd 过滤  d 比较  ? 帮助 ')
        return -1
    elseif getbufvar(context.bufnr, 'fugitive_type', '') ==# 'index'
        setwinvar(w, '&statusline', edge .. '%#airline_c# Git %= Enter 比较  e 编辑  = 展开 ')
        return -1
    endif
    var beside = BesideSidebar(w)
    if ft ==# 'startify'
        # 保留深色填充段，避免空区段过滤让标题背景铺满整行。
        builder.add_section_spaced('airline_a', 'startify')
        builder.add_section('airline_c', ' ')
        builder.split()
        if beside
            builder.add_raw(edge)
        endif
        return 1
    endif
    if getwinvar(w, '&diff')
        # 分栏时用边缘字符代替外侧空格，让灰色分隔线贯穿状态栏。
        var col = win_screenpos(w)[1]
        var left = col > 1
        var right = col + winwidth(w) <= &columns
        if left
            builder.add_raw('%#EditorEdge#█')
        endif
        builder.add_section('airline_a', (left ? '' : ' ') .. DiffLabel(bufname(context.bufnr)) .. ' ')
        builder.add_section_spaced('airline_c', '%<%t%{&modified ? " [+]" : ""}')
        builder.split()
        builder.add_raw('%{gitreview#Progress()}')
        builder.add_section('airline_z', ' ' .. g:airline_symbols.linenr .. ' %l/%L' .. (right ? '' : ' '))
        if right
            builder.add_raw('%#EditorEdge#█')
        endif
        return 1
    endif
    if beside
        airline#extensions#apply(builder, context)
        airline#extensions#default#apply(builder, context)
        builder.add_raw('%#EditorEdge#█')
        return 1
    endif
    return 0
enddef

def DiffLabel(name: string): string
    if name =~# '^disk://\d\+/'
        return 'DISK'
    elseif name !~# '^fugitive:'
        return 'WORK'
    endif
    var rev = matchstr(name, '\C^fugitive://.\{-}//\zs\x\+\ze/')
    var stages = { '0': 'INDEX', '1': 'BASE', '2': 'OURS', '3': 'THEIRS' }
    return get(stages, rev, empty(rev) ? 'GIT' : strpart(rev, 0, 7))
enddef

# 终端扩展会提前完成绘制，只在终端紧邻侧栏时先调用它并补上边缘。
def TerminalEdge(builder: any, context: dict<any>): number
    if getbufvar(context.bufnr, '&buftype') !=# 'terminal' || !BesideSidebar(context.winnr)
        return 0
    endif
    if context.active
        airline#extensions#term#apply(builder, context)
    else
        airline#extensions#term#inactive_apply(builder, context)
    endif
    builder.add_raw('%#EditorEdge#█')
    return 1
enddef

def SetupReviewAirline()
    if exists(':AirlineRefresh') == 2
        airline#add_statusline_func('ReviewStatus', 0)
        airline#add_inactive_statusline_func('ReviewStatus', 0)
        for hooks in [g:airline_statusline_funcrefs, g:airline_inactive_funcrefs]
            if index(hooks, TerminalEdge) < 0
                insert(hooks, TerminalEdge)
            endif
        endfor
    endif
enddef

augroup ReviewAirline
    autocmd!
    autocmd VimEnter * SetupReviewAirline()
    autocmd DiffUpdated * gitreview#UpdateHunks()
    autocmd OptionSet diff if exists(':AirlineRefresh') == 2 | call airline#update_statusline() | endif
augroup END
