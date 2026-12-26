vim9script

if !executable('git')
    finish
endif

def Filter(params: dict<any>): bool
    return has_key(params.nerdtree, 'gitPaths')
        && !has_key(params.nerdtree.gitPaths, params.path.str())
enddef

# R 刷新树根时重建一次路径表，不对每个子节点调用 Git。
def Refresh(event: dict<any>)
    var tree = event.nerdtree
    if has_key(tree, 'gitPaths') && event.subject is tree.root.path
        tree.gitPaths = get(gitreview#Changes(tree.root.path.str()), 'paths', {})
    endif
enddef

def Toggle()
    var tree = b:NERDTree
    if has_key(tree, 'gitPaths')
        remove(tree, 'gitPaths')
    else
        var changes = gitreview#Changes(tree.root.path.str())
        if empty(changes)
            return
        endif
        tree.gitPaths = changes.paths
        if !tree.ui.isIgnoreFilterEnabled()
            tree.ui.toggleIgnoreFilter()
        endif
    endif
    tree.ui.renderViewSavingPosition()
enddef

def Compare(node: dict<any>)
    gitreview#Open(node.path.str())
enddef

g:NERDTreeAddPathFilter(Filter)
g:NERDTreePathNotifier.AddListener('refresh', Refresh)
g:NERDTreeAddKeyMap({key: 'gd', callback: Toggle, quickhelpText: 'Toggle Git changes only'})
g:NERDTreeAddKeyMap({key: 'd', scope: 'FileNode', callback: Compare, quickhelpText: 'Diff against HEAD'})
