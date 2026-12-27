# shellcheck shell=bash
# shellcheck disable=SC2154 # devenv_tools_dir is assigned by the sourcing shell file
# devenv_tools_common.sh - shared aliases and functions.
# Sourced by devenv_tools.bash and devenv_tools.zsh; must stay compatible
# with both shells. Expects $devenv_tools_dir to be set by the caller.

export EDITOR=nvim
export PI_CODING_AGENT_DIR="$devenv_tools_dir/.pi"

# Include the shared gitconfig via GIT_CONFIG_* without clobbering entries
# the user may already have set, and without duplicating on re-sourcing.
_gdt_git_include() {
  local i n="${GIT_CONFIG_COUNT:-0}" current
  for ((i = 0; i < n; i++)); do
    # shellcheck disable=SC2163
    eval "current=\${GIT_CONFIG_VALUE_$i:-}"
    [[ "$current" == "$1" ]] && return 0
  done
  export "GIT_CONFIG_KEY_$n=include.path"
  export "GIT_CONFIG_VALUE_$n=$1"
  export GIT_CONFIG_COUNT=$((n + 1))
}
_gdt_git_include "$devenv_tools_dir/gitconfig"

command -v fd &>/dev/null && export FZF_DEFAULT_COMMAND="fd --color never --type f --hidden --ignore-file '$devenv_tools_dir/share/nvim/.fd-ignore'"
command -v lsd &>/dev/null && alias ls='lsd'
command -v bat &>/dev/null && alias cat='bat --paging=never'
command -v fd &>/dev/null && alias for_all_files='fd --type f -x'
command -v fd &>/dev/null && command -v sd &>/dev/null && alias find_and_replace='fd --type f -x sd'
command -v fd &>/dev/null && alias clang_format_files='fd -e h -e cpp -e c -x clang-format -i'

alias gds='git diff --cached | nvim -'
alias gdm='git diff origin/main | nvim -'

is_in_git_repo() {
  # Works in repositories without any commit yet (unlike `rev-parse HEAD`).
  git rev-parse --git-dir >/dev/null 2>&1
}

ff() {
  fzf \
    --ansi --no-sort --reverse --tiebreak=index \
    --preview "bat --theme 1337 --style=numbers --color=always --line-range :500 \"{}\"" \
    --bind "alt-j:preview-down,alt-k:preview-up,q:abort" \
    --preview-window=right:60%
}

gv() {
  is_in_git_repo || return

  # Restrict to a file if the first argument is one. printf %q keeps the
  # path shell-safe when it is interpolated into the fzf preview command.
  local filter=""
  if [[ -n "${1:-}" && -f "$1" ]]; then
    filter=" -- $(printf '%q' "$1")"
  fi

  # --graph glyphs precede the hash, so use a delimiter that skips the
  # leading glyph run: field 2 is then always the commit hash, on linear,
  # side-branch, and merge lines alike (fzf computes fields on
  # ANSI-stripped text). Connector lines yield no hash; the guard keeps
  # their preview quiet.
  git lg "$@" |
    fzf \
      --ansi --no-sort --reverse --tiebreak=index \
      --delimiter '^[*|/\\ ]+' \
      --preview "commit=\"{2}\"; if [ -n \"\$commit\" ]; then git show --color=always --format=fuller \"\$commit\"$filter | delta --line-numbers --syntax-theme=OneHalfDark; fi" \
      --bind "alt-j:preview-down,alt-k:preview-up,q:abort" \
      --preview-window=right:60%
}

ffe() {
  # ffe [pattern] [path...] - arguments are forwarded to rg as separate
  # words (pattern, then search paths). With no arguments, everything
  # is listed and fzf filters interactively.
  [[ $# -eq 0 ]] && set -- ""
  rg --color=always --line-number --no-heading --smart-case -- "$@" |
    fzf --ansi \
      --color "hl:-1:underline,hl+:-1:underline:reverse" \
      --delimiter : \
      --preview 'bat --color=always "{1}" --highlight-line {2}' \
      --preview-window 'up,60%,border-bottom,+{2}+3/3,~3' \
      --bind 'enter:become(nvim "{1}":{2})'
}
