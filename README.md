# devenv-tools

Personal dev environment bootstrap. Bundles CLI tools, shell config, git config, and neovim setup into a single portable install.

## Install

Clone this repository (the installers read their versions from [`tools.env`](tools.env) located next to the script):

```sh
git clone https://github.com/BenjaminKern/devenv-tools
cd devenv-tools

# macOS / Linux (target is auto-detected from the host)
./get_devenv_tools.sh ~/devenv

# Optional explicit target: aarch64-macos, aarch64-linux, x86_64-linux
./get_devenv_tools.sh ~/devenv aarch64-macos

# Windows (x86_64 only)
get_devenv_tools.bat C:\devenv
```

The install directory is created if it does not exist. Prerequisites: `curl` and `tar` (on Linux, `unzip` or bsdtar for zip assets); Windows ships busybox wrappers instead.

## After installing

The installer prints the setup lines to add; they look like:

```sh
# ~/.zshrc
source ~/devenv/devenv_tools.zsh

# ~/.bashrc
source ~/devenv/devenv_tools.bash

# ~/.config/nvim/init.lua
require('devenv_config')
```

On Windows, start shells with:

```
cmd.exe /k "C:\devenv\devenv_tools.bat"
```

Visual Studio is optional on Windows: the portable tools run without it, and the MSVC developer environment is used automatically when present.

## Layout

| Path | Purpose |
| --- | --- |
| `tools.env` | Single source of truth for all tool versions and pinned revisions |
| `get_devenv_tools.sh` | POSIX installer (macOS/Linux) |
| `get_devenv_tools.bat` | Windows installer |
| `devenv_tools.bash` / `.zsh` | Shell initialization (sources `devenv_tools_common.sh`) |
| `devenv_tools_common.sh` | Shared aliases/functions (`ff`, `ffe`, `gv`, aliases) |
| `devenv_tools.bat` | Windows session setup (PATH, doskey macros, clink) |
| `gitconfig` | Shared Git configuration |
| `.github/workflows/ci.yml` | Manual-only CI: lint → build (4 platforms) → smoke → release |

## CI

The workflow is triggered manually (`gh workflow run CI` or the Actions tab). It runs fast lint checks (shellcheck, shfmt, actionlint, `bash -n`, `zsh -n`), builds the tool bundle for all four platforms, smoke-tests the artifacts, and updates the rolling `latest` release. All build inputs are pinned in [`tools.env`](tools.env); bump a version there and open a PR.
