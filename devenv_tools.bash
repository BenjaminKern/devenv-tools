devenv_tools_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
[[ -f "$devenv_tools_dir/devenv_tools.bash" ]] || return

if [[ -f "$devenv_tools_dir/devenv_tools_common.sh" ]]; then
  # shellcheck source=devenv_tools_common.sh
  source "$devenv_tools_dir/devenv_tools_common.sh"
fi

if [[ -d "$devenv_tools_dir/git/libexec/git-core" ]]; then
  export GIT_EXEC_PATH="$devenv_tools_dir/git/libexec/git-core"
  export GIT_TEMPLATE_DIR="$devenv_tools_dir/git/share/git-core/templates"
  PATH="$devenv_tools_dir/bin:$devenv_tools_dir/git/bin:$PATH"
else
  PATH="$devenv_tools_dir/bin:$PATH"
fi
[[ -d "$devenv_tools_dir/pi" ]] && PATH="$devenv_tools_dir/pi:$PATH"

# tab completion
bind "set completion-ignore-case on"
bind "set completion-map-case on"
bind "set show-all-if-ambiguous on"
bind "set mark-symlinked-directories on"
# history
shopt -s histappend
shopt -s cmdhist
# Append to PROMPT_COMMAND instead of replacing an existing one.
if [[ -n "${PROMPT_COMMAND:-}" ]]; then
  PROMPT_COMMAND="history -a;${PROMPT_COMMAND}"
else
  PROMPT_COMMAND='history -a'
fi
HISTSIZE=500000
HISTFILESIZE=100000
HISTCONTROL="erasedups:ignoreboth"
export HISTIGNORE="&:[ ]*:exit:ls:bg:fg:history:clear"
HISTTIMEFORMAT='%F %T '

if [[ ! -w "${HISTFILE:-$HOME/.bash_history}" ]]; then
  export HISTFILE="${TMPDIR:-/tmp}/.bash_history_$$"
fi

command -v bat &>/dev/null && eval "$(bat --completion bash)"
command -v fzf &>/dev/null && eval "$(fzf --bash)"
command -v fd &>/dev/null && eval "$(fd --gen-completions bash)"
command -v oh-my-posh &>/dev/null && eval "$(oh-my-posh init bash --config "$devenv_tools_dir/config/xyz.omp.json")"
command -v zoxide &>/dev/null && eval "$(zoxide init --cmd j bash)"
