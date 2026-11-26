# ~/.bashrc — FuzeOS Edition
# If not running interactively, don't do anything
case $- in
    *i*) ;;
      *) return;;
esac

# Historique
HISTCONTROL=ignoreboth
HISTSIZE=1000
HISTFILESIZE=2000
shopt -s histappend
shopt -s checkwinsize

# Aliases
alias ll='ls -alF --color=auto'
alias la='ls -A --color=auto'
alias l='ls -CF --color=auto'
alias fuze='xdg-open https://www.youtube.com/@FuzeIII >/dev/null 2>&1'
alias recube='recube-launch'

# Invite personnalisée FuzeOS (Violet Obsidienne + Cyan + Pioche Orange)
PS1='\[\e[1;38;2;123;44;191m\]\u@\h\[\e[0m\] \[\e[38;2;0;229;255m\]\w\[\e[1;38;2;255;69;0m\] ⛏ \[\e[0m\]'

# Message de bienvenue FuzeOS
if command -v fuzeos-welcome >/dev/null 2>&1; then
    fuzeos-welcome
fi
