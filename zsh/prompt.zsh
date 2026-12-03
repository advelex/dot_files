# ~/.config/zsh/prompt.zsh — a minimal, fast, dependency-free zsh prompt
#
#     ~/code/project main* ⇡1⇣2 (venv) ✦1 12s ✘1
#     ❯
#
#   path ........ bold blue, shortened to ~/…/a/b/c when deep
#   git ......... green when clean, yellow + * when dirty, ⇡⇣ ahead/behind,
#                 plus rebase/merge/cherry-pick/... while one is in progress
#   (venv) ...... active Python virtualenv
#   ✦N .......... background jobs
#   12s ......... how long the last command took (if >= PROMPT_MIN_DURATION)
#   ✘N .......... exit code of the last command (only when it failed)
#   ❯ ........... orange, red when the last command failed
#   user@host ... shown only over SSH (red when root)
#
# Git status runs in the background (zle -F), so the prompt never waits on
# git, even in huge repos. The branch name is read straight from .git/HEAD,
# so it shows instantly. No plugins, no Nerd Font, ~1 ms of startup time.
#
# Options — set these in ~/.zshrc *before* sourcing this file:
#   PROMPT_TRANSIENT=1      collapse old prompts to just "❯ cmd" in scrollback
#   PROMPT_MIN_DURATION=3   seconds before a command's duration is shown

zmodload zsh/datetime                       # $EPOCHSECONDS
autoload -Uz add-zsh-hook add-zle-hook-widget

: ${PROMPT_MIN_DURATION:=3}
export VIRTUAL_ENV_DISABLE_PROMPT=1         # we draw the venv ourselves

# 256-colour palette numbers; tweak to taste.
typeset -gA _pc=(
  path   12     # bright blue  (from your old bash prompt)
  clean  2      # green        (from your old fish prompt)
  dirty  3      # yellow
  ahead  6      # cyan
  action 5      # magenta
  venv   242    # grey
  jobs   141    # purple       (from your old fish prompt)
  time   242    # grey
  host   242    # grey
  ok     208    # orange       (from your old bash prompt)
  err    196    # red
)

typeset -g  _p_git_root _p_git_dir _p_git_branch _p_git_action _p_duration
typeset -gi _p_git_dirty=0 _p_git_ahead=0 _p_git_behind=0
typeset -gi _p_git_fd=0 _p_cmd_start=0 _p_first=1

# --- git: cheap, synchronous part (no forks) --------------------------------

# Walk up from $PWD to find the repo root and its git dir.
_p_git_locate() {
  local d=$PWD line
  until [[ -e $d/.git ]]; do
    [[ $d == / ]] && { _p_git_root= _p_git_dir=; return 1 }
    d=${d:h}
  done
  _p_git_root=$d _p_git_dir=$d/.git
  if [[ -f $d/.git ]]; then                 # worktree / submodule
    read -r line < $d/.git
    _p_git_dir=${line#gitdir: }
    [[ $_p_git_dir == /* ]] || _p_git_dir=$d/$_p_git_dir
  fi
}

# Branch name and in-progress operation, straight from the git dir.
_p_git_head() {
  local g=$_p_git_dir head
  _p_git_action=
  [[ -r $g/HEAD ]] && read -r head < $g/HEAD
  if [[ $head == 'ref: '* ]]; then
    _p_git_branch=${head#ref: refs/heads/}
  else
    _p_git_branch=${head[1,7]}              # detached: short sha
  fi
  if [[ -d $g/rebase-merge || -d $g/rebase-apply ]]; then
    _p_git_action=rebase
    [[ -r $g/rebase-merge/head-name ]] && read -r head < $g/rebase-merge/head-name &&
      _p_git_branch=${head#refs/heads/}
  elif [[ -f $g/MERGE_HEAD ]];       then _p_git_action=merge
  elif [[ -f $g/CHERRY_PICK_HEAD ]]; then _p_git_action=cherry-pick
  elif [[ -f $g/REVERT_HEAD ]];      then _p_git_action=revert
  elif [[ -f $g/BISECT_LOG ]];       then _p_git_action=bisect
  fi
}

# --- git: slow part, run in the background ----------------------------------

# Prints "<branch> <dirty 0|1> <ahead> <behind>", or nothing outside a repo.
_p_git_status_job() {
  emulate -L zsh
  local line head dirty=0 ahead=0 behind=0
  git --no-optional-locks status --porcelain=v2 --branch \
      --ignore-submodules=dirty 2>/dev/null |
  while IFS= read -r line; do
    case $line in
      '# branch.head '*) head=${line#\# branch.head } ;;
      '# branch.ab '*)   ahead=${${line#*+}%% *} behind=${line##*-} ;;
      '#'*)              ;;
      *)                 dirty=1; break ;;  # first changed file is enough
    esac
  done
  [[ -n $head ]] && print -r -- "$head $dirty $ahead $behind"
}

_p_git_async() {
  if (( _p_git_fd )); then                  # drop a still-running older job
    zle -F $_p_git_fd 2>/dev/null
    exec {_p_git_fd}<&-
    _p_git_fd=0
  fi
  exec {_p_git_fd}< <(_p_git_status_job)
  zle -F -w $_p_git_fd _p_git_done
}

_p_git_done() {
  emulate -L zsh
  local fd=$1 data
  read -r -u $fd data
  zle -F $fd
  exec {fd}<&-
  (( fd == _p_git_fd )) && _p_git_fd=0
  local -a f=( ${=data} )
  if (( $#f == 4 )); then
    [[ $f[1] != '(detached)' && -z $_p_git_action ]] && _p_git_branch=$f[1]
    _p_git_dirty=$f[2] _p_git_ahead=$f[3] _p_git_behind=$f[4]
  else                                      # not a repo after all
    _p_git_branch= _p_git_action= _p_git_dirty=0 _p_git_ahead=0 _p_git_behind=0
  fi
  local old=$PROMPT
  _p_render
  [[ $PROMPT != $old ]] && zle reset-prompt  # redraw only if something changed
}
zle -N _p_git_done

# --- rendering ---------------------------------------------------------------

_p_render() {
  emulate -L zsh
  local p= c ab v

  # user@host, only when it tells you something
  [[ -n $SSH_CONNECTION || $EUID == 0 ]] && p+="%(!.%F{$_pc[err]}.%F{$_pc[host]})%n@%m%f "

  p+="%B%F{$_pc[path]}%(6~|%-1~/…/%3~|%~)%f%b"

  if [[ -n $_p_git_branch ]]; then
    if (( _p_git_dirty )); then c=$_pc[dirty]; else c=$_pc[clean]; fi
    p+=" %F{$c}${_p_git_branch//\%/%%}${${_p_git_dirty:#0}:+*}%f"
    [[ -n $_p_git_action ]] && p+=" %F{$_pc[action]}$_p_git_action%f"
    (( _p_git_ahead ))  && ab+="⇡$_p_git_ahead"
    (( _p_git_behind )) && ab+="⇣$_p_git_behind"
    [[ -n $ab ]] && p+=" %F{$_pc[ahead]}$ab%f"
  fi

  if [[ -n $VIRTUAL_ENV ]]; then
    v=${${VIRTUAL_ENV_PROMPT:-${VIRTUAL_ENV:t}}//[() ]/}
    [[ $v == (.venv|venv) ]] && v=${VIRTUAL_ENV:h:t}   # uv/poetry: use project name
    p+=" %F{$_pc[venv]}(${v//\%/%%})%f"
  fi

  p+="%(1j. %F{$_pc[jobs]}✦%j%f.)"
  [[ -n $_p_duration ]] && p+=" %F{$_pc[time]}$_p_duration%f"
  p+="%(?.. %F{$_pc[err]}✘%?%f)"

  p+=$'\n'"%(?.%F{$_pc[ok]}.%F{$_pc[err]})❯%f "
  PROMPT=$p
}

# --- hooks --------------------------------------------------------------------

_p_preexec() {
  _p_cmd_start=$EPOCHSECONDS
  [[ $1 == (clear|reset) ]] && _p_first=1   # no blank line at the top after clear
}

_p_precmd() {
  emulate -L zsh

  # how long did the last command take?
  _p_duration=
  if (( _p_cmd_start )); then
    local -i s=$(( EPOCHSECONDS - _p_cmd_start ))
    _p_cmd_start=0
    if (( s >= PROMPT_MIN_DURATION )); then
      if   (( s >= 3600 )); then _p_duration="$(( s / 3600 ))h$(( s % 3600 / 60 ))m"
      elif (( s >= 60 ));   then _p_duration="$(( s / 60 ))m$(( s % 60 ))s"
      else                       _p_duration="${s}s"
      fi
    fi
  fi

  # breathing room between commands (but not above the very first prompt)
  if (( _p_first )); then _p_first=0; else print; fi

  local old_root=$_p_git_root
  if _p_git_locate; then
    # new repo: forget the old one's status until the background job reports
    [[ $_p_git_root != $old_root ]] && _p_git_dirty=0 _p_git_ahead=0 _p_git_behind=0
    _p_git_head
    _p_git_async
  else
    _p_git_branch= _p_git_action= _p_git_dirty=0 _p_git_ahead=0 _p_git_behind=0
  fi

  _p_render
}

add-zsh-hook preexec _p_preexec
add-zsh-hook precmd  _p_precmd

PROMPT2="%F{$_pc[time]}%_ ❯%f "
RPROMPT=

if (( ${PROMPT_TRANSIENT:-0} )); then
  _p_transient() {
    PROMPT="%(?.%F{$_pc[ok]}.%F{$_pc[err]})❯%f "
    zle reset-prompt
  }
  zle -N _p_transient
  add-zle-hook-widget zle-line-finish _p_transient
fi
