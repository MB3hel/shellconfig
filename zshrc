# Source global definitions
if [ -f /etc/zsh/zshrc ]; then
    . /etc/zsh/zshrc
fi
if [ -f /etc/zshrc ]; then
    . /etc/zshrc
fi

# Preserve history
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt appendhistory

# Hook management
autoload -Uz add-zsh-hook

# Tab completion (using oh-my-zsh's completion.zsh)
autoload -Uz compinit && compinit
source ~/.shellconfig/completion.zsh

# Fix tab completion of msys unix style paths
if [ "$(uname -o)" = "Msys" ]; then
    zstyle ':completion:*' fake-files /: "/:$(mount | sed -rn 's#^[A-Z]: on /([a-z]).*#\1#p' | tr '\n' ' ')"
fi

# Used to search history with up/down keys
autoload -U up-line-or-beginning-search
autoload -U down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search

# Keybinds (mostly based on debian's settings)
bindkey "${terminfo[kcuu1]}" up-line-or-beginning-search    2>/dev/null # Up
bindkey "${terminfo[kcud1]}" down-line-or-beginning-search  2>/dev/null # Down
bindkey "${terminfo[kcub1]}" backward-char                  2>/dev/null # Left
bindkey "${terminfo[kcuf1]}" forward-char                   2>/dev/null # Right
bindkey "${terminfo[kbs]}"   backward-delete-char           2>/dev/null # Backspace
bindkey "${terminfo[kdch1]}" delete-char                    2>/dev/null # Del
bindkey "${terminfo[kich1]}" overwrite-mode                 2>/dev/null # Insert
bindkey "${terminfo[khome]}" beginning-of-line              2>/dev/null # Home
bindkey "${terminfo[kend]}"  end-of-line                    2>/dev/null # End
bindkey "${terminfo[kLFT5]}" backward-word                  2>/dev/null # Ctrl+Left
bindkey "${terminfo[kRIT5]}" forward-word                   2>/dev/null # Ctrl+Right

# Put terminal in application mode while zle active so that terminfo values valid
function zle-line-init () {
    emulate -L zsh
    printf '%s' ${terminfo[smkx]}
}
function zle-line-finish () {
    emulate -L zsh
    printf '%s' ${terminfo[rmkx]}
}
zle -N zle-line-init
zle -N zle-line-finish


# --------------------------------------------------------------------------------------------------
# Custom prompt
# --------------------------------------------------------------------------------------------------

# General settings
autoload -U colors && colors
setopt PROMPT_SUBST
unset PROMPT # In case system profile/rc sets this
PS1=""


# Alternative to cygpath -w b/c it can be slow if windows defender doesn't exclude msys2 install
# but shell implementation doesn't spawn new processes
__msys_to_winpath(){
    local winpath="${1:1}"                  # remove leading slash
    winpath="${winpath//\//\\\\}"           # convert '/' to '\\'
    echo "${(C)winpath:0:1}:${winpath:1}" # First char (drive letter caps) ':' rest of path
}

# Make duplicate tab work in windows terminal using WSL
if type "wslpath" > /dev/null 2>&1; then
    __wt_dup_path() {
        printf "\e]9;9;%s\e\\" "$(wslpath -w "$PWD")"
    }
    precmd_functions+=(__wt_dup_path)
fi

# Make duplicate tab work in windows terminal using MSYS2
if [ "$(uname -o)" = "Msys" ]; then
    __wt_dup_path() {
        printf "\e]9;9;%s\e\\" "$(__msys_to_winpath "$PWD")"
    }
    precmd_functions+=(__wt_dup_path)
fi

__prompt_construct(){
    local ec=$?
    local red_arrow=$'%{\e[00;91m%}→%{\e[00m%}'
    local green_arrow=$'%{\e[00;92m%}→%{\e[00m%}'
 
    # Remove the arrows anywhere they appeared in the old PS1
    PS1="${PS1//"$red_arrow"/}"
    PS1="${PS1//"$green_arrow"/}"
    
    # Get anything before the base PS1 saved by this script (which has no arrow but also no venv, 
    # or anything similar added later) and modify the additions slightly
    # NOTE: This assumes nothing is ever appended to the prompt as that would not really make sense
    local ps1_additions="${PS1%%"$__SHELLCONFIG_PS1"*}"
    if [ -n "$ps1_additions" ]; then
        # Remove trailing spaces on any additions so there is no space before the [user@hostname]
        local trailing_spaces="${ps1_additions##*[![:blank:]]}"
        local ps1_additions_no_space="${ps1_additions%"$trailing_spaces"}"
        PS1="$ps1_additions_no_space$__SHELLCONFIG_PS1"
    fi 

    # Finally add the correct arrow at the very left (even if something like a venv prepended)
    if [ $ec -ne 0 ]; then
        PS1="${red_arrow}${PS1}"
    else
        PS1="${green_arrow}${PS1}"
    fi
}
precmd_functions=(__prompt_construct $precmd_functions)


# Environment prefixes
# MSYS2
if [ -n "$MSYSTEM" ] && [[ "$(cygpath -m '/')" == *scoop* ]]; then
    PS1+="(${MSYSTEM:l})"
fi
# docker / podman containers
if [ -n "$CONTAINER_ID" ]; then
    PS1+="($CONTAINER_ID)"
fi
# schroots
if [[ -f /etc/debian_chroot ]]; then
    chroot_name=$(cat /etc/debian_chroot)
    PS1+="($chroot_name)"
fi

# Git status for prompt
__prompt_git(){
    # Note: minimize git command invocations because launching git on windows is slow
    # enough to be noticeable. Use one git status command to get all info needed for prompt
    local git_branch=""
    local git_dirty=""
    while read -r line_type line_contents line_contents2; do
        case "$line_type" in 
            '#'*)
                case "$line_contents" in
                    'branch.oid')
                        # First 12 chars of hash
                        git_branch="${line_contents2:0:7}"
                        ;;
                    'branch.head')
                        # Branch name, unless in detached head state (in which case hash is kept)
                        [ "$line_contents2" = "(detached)" ] || git_branch="$line_contents2"
                        ;;
                esac
                ;;
            '1'*|'2'*|'u'*|'?'*)
                git_dirty=" ✗"
                break
                ;;
        esac
    done < <(git status --porcelain=v2 --branch 2>/dev/null)
    [ ! -z "$git_branch" ] && printf "(%%{\e[00;96m%%}${git_branch}%%{\e[00;91m%%}${git_dirty}%%{\e[00m%%})"
}


# Different color for native windows prompts
PCOLOR=$'\e[0;92m'
[ -n "$USE_RED_PROMPT" ] && PCOLOR=$'\e[0;91m'
if [ "$(uname -o)" = "Msys" ]; then
    PCOLOR=$'\e[0;33m'
    [ -n "$USE_RED_PROMPT" ] && PCOLOR=$'\e[38;5;173m'
fi
PS1+="[%{$PCOLOR%}%n@%m:%{"$'\e[0;94m'"%}%1~%{$reset_color%}]"
PS1+="\$(__prompt_git)"
PS1+="%% "

# Internal copy of the unmodified PS1 used by this script
__SHELLCONFIG_PS1="$PS1"

# --------------------------------------------------------------------------------------------------


# Configure ls colors
if type dircolors > /dev/null 2>&1; then
    eval `dircolors ~/.shellconfig/dir_colors`
fi

# Load aliases / functions used in both zsh and bash
. ~/.shellconfig/aliases

# In tmux sessions, refresh env vars before running a command in case we re-attached
if [ -n "$TMUX" ]; then
    add-zsh-hook preexec refreshenv-tmux
fi

# Set variable if we detect we are in PuTTY (allows vimconfig and tmuxconfig to adapt)
if [ -z "$IN_PUTTY" ]; then
    if __in_putty; then
        export IN_PUTTY=1
    else
        export IN_PUTTY=0
    fi
fi
if [ $IN_PUTTY -eq 1 ]; then
    # I often configure PuTTY to use a line cursor so escapes can be used by (eg vim) to switch
    # between "normal" cursor mode (whatever is in PuTTY GUI) and "big" cursor mode (always block)
    # This is the only form of dynamic cursor changing PuTTY seems to support.
    # However, I prefer a block cursor normally. So "fake" that being the default by changing it now
    printf '\e[=2c'
fi

