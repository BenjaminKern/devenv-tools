#!/usr/bin/env bash
set -euo pipefail

SCRIPT_NAME="$(basename "$0")"

usage() {
  cat <<EOF
Usage: $SCRIPT_NAME <install-dir> [target]

Installs the devenv-tools bundle into <install-dir> (created if missing).
The target defaults to auto-detection from the host platform.

Valid targets: aarch64-macos, aarch64-linux, x86_64-linux
Prerequisites: curl, tar (bsdtar or GNU tar), unzip (or bsdtar for zip assets)
EOF
}

die() {
  echo "Error: $*" >&2
  exit 1
}

case "${1:-}" in
-h | --help)
  usage
  exit 0
  ;;
esac
[[ -n "${1:-}" ]] || {
  usage >&2
  exit 1
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
MANIFEST="$SCRIPT_DIR/tools.env"
[[ -f "$MANIFEST" ]] || die "Manifest not found next to script: $MANIFEST (run from a clone of the repository)"
# shellcheck source=tools.env
. "$MANIFEST"

host_platform() {
  local os arch
  os="$(uname -s)"
  arch="$(uname -m)"
  # Rosetta-translated x86_64 shells on Apple Silicon still report arm64 hardware.
  if [[ "$os" == "Darwin" && "$arch" == "x86_64" ]] &&
    [[ "$(sysctl -n sysctl.proc_translated 2>/dev/null || true)" == "1" ]]; then
    arch="arm64"
  fi
  echo "$os/$arch"
}

detect_target() {
  case "$(host_platform)" in
  Darwin/arm64) echo aarch64-macos ;;
  Darwin/x86_64) die "No macOS build exists for Intel (x86_64) hosts" ;;
  Linux/aarch64) echo aarch64-linux ;;
  Linux/x86_64) echo x86_64-linux ;;
  *) die "Unsupported host platform: $(host_platform)" ;;
  esac
}

target_host_compatible() {
  case "$1" in
  aarch64-macos) [[ "$(host_platform)" == "Darwin/arm64" ]] ;;
  aarch64-linux) [[ "$(host_platform)" == "Linux/aarch64" ]] ;;
  x86_64-linux) [[ "$(host_platform)" == "Linux/x86_64" ]] ;;
  *) return 1 ;;
  esac
}

TARGET="${2:-$(detect_target)}"
case "$TARGET" in
aarch64-macos | aarch64-linux | x86_64-linux) ;;
*)
  usage >&2
  die "Unknown target: $TARGET"
  ;;
esac
target_host_compatible "$TARGET" ||
  die "Target '$TARGET' is incompatible with this host ($(host_platform))"

case "$TARGET" in
aarch64-macos)
  DEVENV_SUFFIX="aarch64-macos"
  SHELLCHECK_ARCH="darwin.aarch64"
  HADOLINT_SUFFIX="macos-arm64"
  ZMX_SUFFIX="macos-aarch64"
  PI_AGENT_SUFFIX="darwin-arm64"
  BUN_SUFFIX="darwin-aarch64"
  ;;
aarch64-linux)
  DEVENV_SUFFIX="aarch64-linux"
  SHELLCHECK_ARCH="linux.aarch64"
  HADOLINT_SUFFIX="linux-arm64"
  ZMX_SUFFIX="linux-aarch64"
  PI_AGENT_SUFFIX="linux-arm64"
  BUN_SUFFIX="linux-aarch64"
  ;;
x86_64-linux)
  DEVENV_SUFFIX="x86_64-linux"
  SHELLCHECK_ARCH="linux.x86_64"
  HADOLINT_SUFFIX="linux-x86_64"
  ZMX_SUFFIX="linux-x86_64"
  PI_AGENT_SUFFIX="linux-x64"
  BUN_SUFFIX="linux-x64"
  ;;
esac

# Create the destination before canonicalizing, so installs into new directories work.
mkdir -p "$1"
DESTDIR="$(cd "$1" && pwd -P)"
NVIM_CONFIG_DIR="${DESTDIR}"

TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT

CURL=(curl -fsSL --retry 3 --retry-connrefused --retry-delay 1)

# fetch URL NAME -> downloads to "$TMPD/NAME", failing on HTTP errors
fetch() {
  "${CURL[@]}" "$1" -o "$TMPD/$2" || die "Download failed: $1"
}

# extract NAME DEST [STRIP] -> verifies the archive, then extracts it
extract() {
  local archive="$TMPD/$1" strip="${3:-1}"
  tar tf "$archive" >/dev/null 2>&1 || die "Archive verification failed (corrupt or partial download?): $1"
  tar xf "$archive" --strip="$strip" -C "$2"
}

# extract_zip NAME DEST MEMBER -> extracts one member, stripping the top-level directory
extract_zip() {
  local archive="$TMPD/$1" dest="$2" member="$3"
  if command -v unzip >/dev/null 2>&1; then
    unzip -oq -j "$archive" "*/$member" -d "$dest" || die "Extraction failed: $1"
  else
    tar xf "$archive" --strip=1 -C "$dest" || die "Extraction failed: $1"
  fi
}

STEP=1
TOTAL=15

progress() {
  echo "[$STEP/$TOTAL] $1"
  STEP=$((STEP + 1))
}

progress "devenv-tools (${DEVENV_SUFFIX})"
fetch "https://github.com/BenjaminKern/devenv-tools/releases/download/latest/devenv-tools-${DEVENV_SUFFIX}.tar.xz" devenv-tools.tar.xz
extract devenv-tools.tar.xz "$DESTDIR"

progress "shellcheck ${SHELLCHECK_VERSION}"
fetch "https://github.com/koalaman/shellcheck/releases/download/${SHELLCHECK_VERSION}/shellcheck-${SHELLCHECK_VERSION}.${SHELLCHECK_ARCH}.tar.xz" shellcheck.tar.xz
extract shellcheck.tar.xz "$DESTDIR/bin"

progress "hadolint ${HADOLINT_VERSION}"
fetch "https://github.com/hadolint/hadolint/releases/download/${HADOLINT_VERSION}/hadolint-${HADOLINT_SUFFIX}" hadolint
install -m 755 "$TMPD/hadolint" "$DESTDIR/bin/hadolint"

progress "zmx ${ZMX_VERSION}"
fetch "https://zmx.sh/a/zmx-${ZMX_VERSION}-${ZMX_SUFFIX}.tar.gz" zmx.tar.gz
extract zmx.tar.gz "$DESTDIR/bin" 0

progress "pi-agent ${PI_AGENT_VERSION}"
fetch "https://github.com/earendil-works/pi/releases/download/${PI_AGENT_VERSION}/pi-${PI_AGENT_SUFFIX}.tar.gz" pi.tar.gz
extract pi.tar.gz "$DESTDIR" 0

progress "pi agent settings (npmCommand=bun)"
mkdir -p "$DESTDIR/.pi"
if [[ ! -f "$DESTDIR/.pi/settings.json" ]]; then
  cat >"$DESTDIR/.pi/settings.json" <<'EOF'
{
  "npmCommand": ["bun"]
}
EOF
fi

progress "bun ${BUN_VERSION}"
fetch "https://github.com/oven-sh/bun/releases/download/bun-${BUN_VERSION}/bun-${BUN_SUFFIX}.zip" bun.zip
extract_zip bun.zip "$DESTDIR/bin" bun
chmod u+x "$DESTDIR/bin/bun"

progress "openspec ${OPENSPEC_VERSION} (bun x wrapper)"
sed "s/__VERSION__/${OPENSPEC_VERSION}/" >"$DESTDIR/bin/openspec" <<'EOF'
#!/bin/sh
exec "$(dirname "$0")/bun" x @fission-ai/openspec@__VERSION__ openspec "$@"
EOF
chmod u+x "$DESTDIR/bin/openspec"

progress "devcontainer ${DEVCONTAINER_CLI_VERSION} (bun x wrapper)"
sed "s/__VERSION__/${DEVCONTAINER_CLI_VERSION}/" >"$DESTDIR/bin/devcontainer" <<'EOF'
#!/bin/sh
exec "$(dirname "$0")/bun" x @devcontainers/cli@__VERSION__ devcontainer "$@"
EOF
chmod u+x "$DESTDIR/bin/devcontainer"

progress "pre-commit ${PRECOMMIT_VERSION} (uvx wrapper)"
sed "s/__VERSION__/${PRECOMMIT_VERSION}/" >"$DESTDIR/bin/pre-commit" <<'EOF'
#!/bin/sh
exec "$(dirname "$0")/uvx" "pre-commit@__VERSION__" "$@"
EOF
chmod u+x "$DESTDIR/bin/pre-commit"

mkdir -p "$DESTDIR/config" "$DESTDIR/zsh-autosuggestions"
mkdir -p "$NVIM_CONFIG_DIR/share/nvim/runtime/lua" "$NVIM_CONFIG_DIR/share/nvim/runtime/snippets"

DOTFILES_BASE="https://raw.githubusercontent.com/BenjaminKern/dotfiles/${DOTFILES_REV}/.config"

progress "nvim config (dotfiles @ ${DOTFILES_REV:0:7})"
fetch "$DOTFILES_BASE/nvim/devenv_config.lua" devenv_config.lua
mv "$TMPD/devenv_config.lua" "$NVIM_CONFIG_DIR/share/nvim/runtime/lua/devenv_config.lua"
fetch "$DOTFILES_BASE/nvim/snippets/all.json" all.json
mv "$TMPD/all.json" "$NVIM_CONFIG_DIR/share/nvim/runtime/snippets/all.json"
fetch "$DOTFILES_BASE/nvim/snippets/cpp.json" cpp.json
mv "$TMPD/cpp.json" "$NVIM_CONFIG_DIR/share/nvim/runtime/snippets/cpp.json"
fetch "$DOTFILES_BASE/.fd-ignore" .fd-ignore
mv "$TMPD/.fd-ignore" "$DESTDIR/share/nvim/.fd-ignore"
fetch "$DOTFILES_BASE/xyz.omp.json" xyz.omp.json
mv "$TMPD/xyz.omp.json" "$DESTDIR/config/xyz.omp.json"

progress "zsh-autosuggestions ${ZSH_AUTOSUGGESTIONS_VERSION}"
fetch "https://github.com/zsh-users/zsh-autosuggestions/archive/refs/tags/${ZSH_AUTOSUGGESTIONS_VERSION}.tar.gz" zsh-autosuggestions.tar.gz
extract zsh-autosuggestions.tar.gz "$DESTDIR/zsh-autosuggestions"

progress "verify bundled files"
# The release archive ships devenv_tools.* and gitconfig; older releases may
# not. Fetch only what is missing so a complete install never overwrites the
# matching files with different ones.
RAW_BASE="https://raw.githubusercontent.com/BenjaminKern/devenv-tools/main"
for bundled in devenv_tools.bash devenv_tools.zsh devenv_tools_common.sh devenv_tools.bat gitconfig; do
  if [[ ! -f "$DESTDIR/$bundled" ]]; then
    echo "  warning: $bundled missing from release archive; fetching from main"
    fetch "$RAW_BASE/$bundled" "$bundled"
    mv "$TMPD/$bundled" "$DESTDIR/$bundled"
  fi
  [[ -f "$DESTDIR/$bundled" ]] || die "$bundled missing after verification; release archive is incomplete"
done

progress "install manifest"
{
  echo "# devenv-tools installation record"
  echo "installed_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "target=${TARGET}"
  echo "host=$(host_platform)"
  grep -E '^[A-Z0-9_]+=' "$MANIFEST"
} >"$DESTDIR/.install-manifest"

progress "done"

echo ""
echo "Add the following line to ~/.zshrc"
echo "  source $DESTDIR/devenv_tools.zsh"
echo "Add the following line to ~/.bashrc"
echo "  source $DESTDIR/devenv_tools.bash"
echo "Add the following line to ~/.config/nvim/init.lua"
echo "  require('devenv_config')"
echo "Consider installing pi extensions"
echo "  pi install npm:pi-subagents"
echo "  pi install npm:@sting8k/pi-vcc"
echo "  pi install npm:@sting8k/pi-droid-styling"
echo "  pi install npm:@sting8k/pi-utils"
echo "  pi install npm:pi-simplify"
