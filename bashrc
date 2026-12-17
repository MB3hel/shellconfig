# Source global definitions
if [ -f /etc/bashrc ]; then
    . /etc/bashrc
fi
if [ -f /etc/bash.bashrc ]; then
    . /etc/bash.bashrc
fi

# Enable system provided completions
if ! shopt -oq posix; then
  if [ -f /usr/share/bash-completion/bash_completion ]; then
    . /usr/share/bash-completion/bash_completion
  elif [ -f /etc/bash_completion ]; then
    . /etc/bash_completion
  fi
fi

# In case system configs set anything here
unset CDPATH

# Use arrow keys to search history
bind '"\e[A": history-search-backward' 2>&1
bind '"\e[B": history-search-forward' 2>&1

# Controls behavior of pasting multiple lines
bind 'set enable-bracketed-paste on' 2>&1

# Case insensitive tab completion
bind 'set completion-ignore-case on' 2>&1

# --------------------------------------------------------------------------------------------------
# Custom prompt
# --------------------------------------------------------------------------------------------------

# General settings
unset PROMPT
unset PROMPT_COMMAND # see bash_profile template
PS1='${__PROMPT_ARROW}'

# Alternative to cygpath -w b/c it can be slow if windows defender doesn't exclude msys2 install
# but shell implementation doesn't spawn new processes
__msys_to_winpath(){
    local winpath="${1:1}"                  # remove leading slash
    winpath="${winpath//\//\\}"             # convert '/' to '\\'
    winpath="${winpath^}"                   # Capitalize first letter (drive letter)
    echo "${winpath:0:1}:${winpath:1}"      # First char (drive letter) ':' rest of path
}

# Make duplicate tab work in windows terminal using WSL
if type "wslpath" > /dev/null 2>&1; then
    PROMPT_COMMAND=${PROMPT_COMMAND:+"$PROMPT_COMMAND; "}'printf "\e]9;9;%s\e\\" "$(wslpath -w "$PWD")"'
fi

# Make duplicate tab work in windows terminal using MSYS2
if [ "$(uname -o)" = "Msys" ]; then
    PROMPT_COMMAND=${PROMPT_COMMAND:+"$PROMPT_COMMAND; "}'printf "\e]9;9;%s\e\\" "$(__msys_to_winpath "$PWD")"'
fi

__prompt_venv(){
    [ "${VIRTUAL_ENV_DISABLE_PROMPT:-}" != "disablebyshellconfig" ] && return 0
    if [ -n "$VIRTUAL_ENV_PROMPT" ]; then
        local p="$VIRTUAL_ENV_PROMPT"
        p="${p#*\(}"                        # Remove before first '('
        p="${p%%)*}"                        # Remove after first ')'
        printf "($p)"
    elif [ -n "$VIRTUAL_ENV" ]; then
        local p="${VIRTUAL_ENV//'\'//}"     # backslash into forward slash
        p="${p##*/}"                        # remove trailing slash
        printf "($p)"
    fi
}


__prompt_construct(){
    # Set __PROMPT_ARROW based on exit status of last command
    # Green arrow on exit status 0, else red
    if [ $? -ne 0 ]; then
        __PROMPT_ARROW="$(printf "\001\e[00;91m\002→\001\e[00m\002")"
    else
        __PROMPT_ARROW="$(printf "\001\e[00;92m\002→\001\e[00m\002")"
    fi
}
PROMPT_COMMAND="__prompt_construct${PROMPT_COMMAND:+; $PROMPT_COMMAND}"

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
PS1+='$(__prompt_venv)'
# Custom prompt puts the venv name after the arrow
# But don't set this to something generic that a user might set
# this allows the user to still disable by eg setting to 1
VIRTUAL_ENV_DISABLE_PROMPT=disablebyshellconfig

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
    [ ! -z "$git_branch" ] && printf "(\001\e[00;96m\002${git_branch}\001\e[00;91m\002${git_dirty}\001\e[00m\002)"
}


# Different color for native windows prompts
PCOLOR="\001\e[00;92m\002"
[ -n "$USE_RED_PROMPT" ] && PCOLOR="\001\e[00;91m\002"
if [ "$(uname -o)" = "Msys" ]; then
    PCOLOR="\001\e[00;33m\002"
    [ -n "$USE_RED_PROMPT" ] && PCOLOR="\001\e[38;5;173m\002"
fi
PS1+="[$PCOLOR\u@\h:\001\e[00;94m\002\W\001\e[00m\002]"
PS1+="\$(__prompt_git)"
PS1+="\$ "

# --------------------------------------------------------------------------------------------------


# --------------------------------------------------------------------------------------------------
# preexec hook using DEBUG trap
# --------------------------------------------------------------------------------------------------
__in_prompt_command=1   # Set to 1 until first prompt to avoid hook running in rest of bashrc
__preexec_armed=0       # Used to avoid duplication in commands with semicolon
__preexec_start() {
    local rc=$?
    __in_prompt_command=1
    __preexec_armed=0
    return $rc          # So the arrow function gets the right rc
}
__preexec_end() {
    __in_prompt_command=0
    __preexec_armed=1
}
__preexec() {
    # WARNING: THIS FUNCTION IS A DEBUG TRAP! IT WILL BE CALLED AN ABSURD NUMBER OF TIMES
    #          - KEEP IT LIGHT!
    #          - CHECK AND EXIT EARLY WHEN POSSIBLE

    # Avoid PROMPT_COMMAND
    [ "$__preexec_armed" -eq 0 ] && return
    [ -n "$COMP_LINE" ] && return
    [ "$__in_prompt_command" -eq 1 ] && return

    # Actual preexec hooks below
    __preexec_armed=0

    # In tmux sessions, refresh env vars before running a command in case we re-attached
    [ -n "$TMUX" ] && refreshenv-tmux
}

# THIS MUST BE THE LAST MODIFICATION TO PROMPT_COMMAND OR __preexec_start and __preexec_end WILL NOT
# PROPERLY WRAP THE ENTIRE PROMPT_COMMAND SEQUENCE!
PROMPT_COMMAND="__preexec_start;${PROMPT_COMMAND:+${PROMPT_COMMAND};}__preexec_end"
trap '__preexec' DEBUG
# --------------------------------------------------------------------------------------------------

# Configure ls colors
if type dircolors > /dev/null 2>&1; then
    eval `dircolors ~/.shellconfig/dir_colors`
fi

# Load aliases / functions used in both zsh and bash
. ~/.shellconfig/aliases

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

# Run this once first time bashrc is sourced since prompt command
# is changed in this and arrow is not initially valid
__prompt_construct

