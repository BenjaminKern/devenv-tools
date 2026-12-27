# devenv_tools.zsh - sourced only

devenv_tools_dir="$(cd "$(dirname "${(%):-%N}")" &>/dev/null && pwd)"

if [[ ! -f "$devenv_tools_dir/devenv_tools.zsh" ]]; then
  echo "Warning: devenv_tools.zsh not found in $devenv_tools_dir, skipping sourcing."
  return
fi

if [[ -f "$devenv_tools_dir/devenv_tools_common.sh" ]]; then
  source "$devenv_tools_dir/devenv_tools_common.sh"
else
  echo "Warning: devenv_tools_common.sh not found in $devenv_tools_dir, shared helpers skipped."
fi

PATH="$devenv_tools_dir/bin:$PATH"
[[ -d "$devenv_tools_dir/pi" ]] && PATH="$devenv_tools_dir/pi:$PATH"
export PATH

export CLICOLOR=1

setopt nobeep autocd share_history

autoload -Uz compinit
# Stable, user-owned completion dump (not a per-PID file in a temp dir).
_gdt_cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
mkdir -p "$_gdt_cache_dir"
compinit -d "$_gdt_cache_dir/.zcompdump-devenv-tools"

if [[ -f "$devenv_tools_dir/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
  source "$devenv_tools_dir/zsh-autosuggestions/zsh-autosuggestions.zsh"
  export ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#82aaff,bg=#222436,bold,underline"
fi

alias which='whence -p'

command -v zoxide &>/dev/null && eval "$(zoxide init --cmd j zsh)"
command -v fzf &>/dev/null && eval "$(fzf --zsh)"
command -v fd &>/dev/null && eval "$(fd --gen-completions zsh)"
command -v oh-my-posh &>/dev/null && eval "$(oh-my-posh init zsh --config "$devenv_tools_dir/config/xyz.omp.json")"
