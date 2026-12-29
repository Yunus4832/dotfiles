# path to oh-my-zsh installation
export ZSH="$HOME/.oh-my-zsh"

# path to custom configuration
export CONFIG="$HOME/.config"

# Keep completion dumps out of HOME on older Oh My Zsh versions too.
ZSH_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/oh-my-zsh"
ZSH_COMPDUMP="$ZSH_CACHE_DIR/.zcompdump-${HOST%%.*}-$ZSH_VERSION"

# theme
ZSH_THEME="half-life"

# plugins
plugins=(
    git
    sudo
    extract
    copypath
    colored-man-pages
)
if (( $+commands[fzf] )); then
    plugins+=(fzf)
fi

# disable annoying auto update
export DISABLE_AUTO_UPDATE="true"

source $ZSH/oh-my-zsh.sh

# user custom config
if [ -e "$CONFIG/zsh/custom.zsh" ]; then
    source $CONFIG/zsh/custom.zsh
else
    mkdir -p $CONFIG/zsh
    touch $CONFIG/zsh/custom.zsh
fi

# tools path
TOOLS_DIR="$HOME/tools"
# desktop path
DESKTOP_DIR="$HOME/Desktop"
# code path
CODE_PATH="$DESKTOP_DIR/code"
# temp path
TEMP_PATH="$DESKTOP_DIR/temp"

# if exist, add tools to system path
if [ -d $TOOLS_DIR ]; then
    for tool in "$TOOLS_DIR"/*/; do
       if [[ -d "$tool" ]]; then
           export PATH="$PATH:$tool"
           # add tools to path from  bin directory
           if [[ -d "$tool/bin" ]] then
               export PATH="$PATH:${tool}bin"
           fi
       fi
    done
fi

# Shell completions
if command -v cctl >/dev/null; then
    source <(cctl cmp zsh)
fi

if command -v sctl >/dev/null; then
    source <(sctl cmp zsh)
fi

# tmux shows the SSH host in its client status line.
if [[ -z $TMUX && -n $SSH_TTY && $SSH_TTY == $TTY ]]; then
    PS1=${PS1/\%n/%n%F{yellow}@%m}
fi

# Linux virtual consoles may lack CJK glyphs. Keep UTF-8 with English messages.
if [[ $TTY == /dev/tty<-> ]]; then
    unset LC_ALL
    export LANG=en_US.UTF-8 LC_MESSAGES=en_US.UTF-8 LANGUAGE=en
fi

# Aliases
# edit custom config file
alias custom="vim $CONFIG/zsh/custom.zsh && source $CONFIG/zsh/custom.zsh"

# common directory aliases
if [ -d $DESKTOP_DIR ]; then
    alias desktop="$DESKTOP_DIR"
    hash -d desktop="$DESKTOP_DIR"
    if [ -d $TEMP_PATH ]; then
        alias temp="$DESKTOP_DIR/temp"
        hash -d temp="$DESKTOP_DIR/temp"
        alias draft="vim $TEMP_PATH/draft.temp"
    fi
    if [ -d $CODE_PATH ]; then
        alias code="$DESKTOP_DIR/code"
        hash -d code="$DESKTOP_DIR/code"
    fi
    if [ -d $DESKTOP_DIR/Document/Markdown ]; then
        alias markdown="$DESKTOP_DIR/Document/Markdown"
        hash -d markdown="$DESKTOP_DIR/Document/Markdown"
    fi
fi

# Yazi: q 保留当前目录，Q 切换到最后浏览的目录。
if command -v yazi >/dev/null; then
    y() {
        local file cwd
        file=$(mktemp "${TEMP_PATH}/.yazi-cwd.XXXXXXXX") || return 1
        {
            yazi "$@" --cwd-file="$file" || return $?
            cwd=$(<"$file")
            if [[ -d $cwd && $cwd != "$PWD" ]]; then
                builtin cd -- "$cwd"
            fi
        } always {
            command rm -f -- "$file"
        }
    }
fi

# editor aliases
if command -v emacs >/dev/null; then
    alias emacs='emacs -nw'
    if [[ -d "${XDG_CONFIG_HOME:-$HOME/.config}/emacs/org" ]]; then
        alias todo='\emacs -nw "${XDG_CONFIG_HOME:-$HOME/.config}/emacs/org/todo-list.org"'
    fi
    if [[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/emacs/lite-emacs.el" ]]; then
        alias lemacs='\emacs -nw -q --load "${XDG_CONFIG_HOME:-$HOME/.config}/emacs/lite-emacs.el"'
    fi
fi

if command -v vim >/dev/null && [[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/vim/lite.vimrc" ]]; then
    alias lvim='vim -u "${XDG_CONFIG_HOME:-$HOME/.config}/vim/lite.vimrc"'
fi

# xh aliases
if command -v xh >/dev/null; then
    alias hpg="xh get"
    alias hpp="xh post"
    alias hpgv="xh -v get"
    alias hppv="xh -v post"
fi

# git extension alias
# shallow clone
alias gcls="git clone --depth 1"

# Custom functions
# use grep & fzf to find content in dir
if command -v fzf >/dev/null; then
    grepf() {
        grep -REIHns --exclude-dir=.git "$1" . | \
            fzf --delimiter : \
            --preview "bat --color=always --style=numbers -r {2}: {1}" \
            --bind "enter:execute(vim {1} +{2} < /dev/tty > /dev/tty)" \
            --bind "j:down" \
            --bind "k:up" \
            --layout=reverse
        }
fi

# use rg & fzf to find content in dir
if command -v fzf >/dev/null && command -v rg >/dev/null; then
rgf() {
    rg -F --no-heading --line-number --color=never --follow "$1" . | \
        fzf --delimiter : \
        --preview "bat --color=always --style=numbers -r {2}: {1}" \
        --bind "enter:execute(vim {1} +{2} < /dev/tty > /dev/tty)" \
        --bind "j:down" \
        --bind "k:up" \
        --layout=reverse
}
fi

# use ag & fzf to find content in dir
if command -v fzf >/dev/null && command -v ag >/dev/null; then
agf() {
    ag --literal --nobreak --noheading --numbers --ignore-dir=.git "$1" . | \
        fzf --delimiter : \
        --preview "bat --color=always --style=numbers -r {2}: {1}" \
        --bind "enter:execute(vim {1} +{2} < /dev/tty > /dev/tty)" \
        --bind "j:down" \
        --bind "k:up" \
        --layout=reverse
}
fi

# use git & fzf to find edited file
if command -v fzf >/dev/null; then
    gdf() {
        git diff --name-only | \
            fzf \
            --preview "git diff {1} | bat --style=numbers --color=always" \
            --bind "enter:execute(vim {1} < /dev/tty > /dev/tty)" \
            --bind "j:down" \
            --bind "k:up" \
            --layout=reverse
        }
fi

# use fd & fzf to find file
if command -v fzf >/dev/null && command -v fd>/dev/null; then
    fdf() {
        fd -H "$1" | \
            fzf \
            --preview "bat --color=always --style=numbers {1}" \
            --bind "enter:execute(vim {1} < /dev/tty > /dev/tty)" \
            --bind "j:down" \
            --bind "k:up" \
            --layout=reverse
        }
fi

# set do not raise error when can't match
setopt nonomatch

