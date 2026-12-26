vim9script

# Git 插件从 Method 提取 Clean 的前景色，部分主题没有定义该组。
g:NERDTreeGitStatusHighlightingCustom = extend(
    get(g:, 'NERDTreeGitStatusHighlightingCustom', {}), {Clean: 'ctermfg=245 guifg=#838E8F'}, 'keep')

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
