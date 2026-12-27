@echo off
setlocal enableextensions enabledelayedexpansion

if "%~1"=="" (
    echo Usage: %~nx0 ^<install-dir^>
    echo Installs the devenv-tools bundle for x86_64-windows.
    exit /b 1
)
set "DESTDIR=%~1"

where curl >nul 2>&1 || (
    echo Error: curl not found in PATH
    exit /b 1
)

where tar >nul 2>&1 || (
    echo Error: tar not found in PATH
    exit /b 1
)

rem Load the shared tool manifest: prefer the copy next to this script
rem (repo clone), otherwise fetch it from the repository.
set "MANIFEST=%~dp0tools.env"
if not exist "%MANIFEST%" (
    echo Manifest not found next to script, downloading it...
    set "MANIFEST=%TEMP%\devenv-tools-tools-%RANDOM%.env"
    curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/devenv-tools/main/tools.env -o "!MANIFEST!"
)
for /f "usebackq eol=# tokens=1,* delims==" %%K in ("%MANIFEST%") do set "%%K=%%L"

rem Unique temp dir so concurrent/repeated runs cannot collide.
set "TMPD=%TEMP%\devenv-tools-%RANDOM%%RANDOM%"
mkdir "%TMPD%" || goto :error

if not exist "%DESTDIR%" mkdir "%DESTDIR%" || goto :error

echo [1/12] Downloading devenv tools...
curl -fsSL --retry 3 https://github.com/BenjaminKern/devenv-tools/releases/download/latest/devenv-tools-x86_64-windows.tar.xz -o "%TMPD%\devenv.tar.xz" || goto :error
tar tf "%TMPD%\devenv.tar.xz" >nul || goto :error
tar xf "%TMPD%\devenv.tar.xz" --strip=1 -C "%DESTDIR%" || goto :error

echo [2/12] Verifying bundled files...
rem Older release archives may not contain these; fetch only what is missing.
if not exist "%DESTDIR%\devenv_tools.bash" (
    echo   warning: devenv_tools.bash missing from release archive; fetching from main
    curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/devenv-tools/main/devenv_tools.bash -o "%DESTDIR%\devenv_tools.bash" || goto :error
)
if not exist "%DESTDIR%\devenv_tools.zsh" (
    echo   warning: devenv_tools.zsh missing from release archive; fetching from main
    curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/devenv-tools/main/devenv_tools.zsh -o "%DESTDIR%\devenv_tools.zsh" || goto :error
)
if not exist "%DESTDIR%\devenv_tools_common.sh" (
    echo   warning: devenv_tools_common.sh missing from release archive; fetching from main
    curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/devenv-tools/main/devenv_tools_common.sh -o "%DESTDIR%\devenv_tools_common.sh" || goto :error
)
if not exist "%DESTDIR%\devenv_tools.bat" (
    echo   warning: devenv_tools.bat missing from release archive; fetching from main
    curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/devenv-tools/main/devenv_tools.bat -o "%DESTDIR%\devenv_tools.bat" || goto :error
)
if not exist "%DESTDIR%\gitconfig" (
    echo   warning: gitconfig missing from release archive; fetching from main
    curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/devenv-tools/main/gitconfig -o "%DESTDIR%\gitconfig" || goto :error
)

echo [3/12] Downloading configs...
if not exist "%DESTDIR%\config" mkdir "%DESTDIR%\config"
if not exist "%DESTDIR%\nvim-win64\share\nvim\runtime\lua" mkdir "%DESTDIR%\nvim-win64\share\nvim\runtime\lua"
if not exist "%DESTDIR%\nvim-win64\share\nvim\runtime\snippets" mkdir "%DESTDIR%\nvim-win64\share\nvim\runtime\snippets"
curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/dotfiles/%DOTFILES_REV%/.config/nvim/devenv_config.lua -o "%DESTDIR%\nvim-win64\share\nvim\runtime\lua\devenv_config.lua" || goto :error
curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/dotfiles/%DOTFILES_REV%/.config/nvim/snippets/all.json -o "%DESTDIR%\nvim-win64\share\nvim\runtime\snippets\all.json" || goto :error
curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/dotfiles/%DOTFILES_REV%/.config/nvim/snippets/cpp.json -o "%DESTDIR%\nvim-win64\share\nvim\runtime\snippets\cpp.json" || goto :error
curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/dotfiles/%DOTFILES_REV%/.config/.fd-ignore -o "%DESTDIR%\nvim-win64\share\nvim\.fd-ignore" || goto :error
curl -fsSL --retry 3 https://raw.githubusercontent.com/BenjaminKern/dotfiles/%DOTFILES_REV%/.config/xyz.omp.json -o "%DESTDIR%\config\xyz.omp.json" || goto :error

if not exist "%DESTDIR%\mingit" mkdir "%DESTDIR%\mingit"
echo [4/12] Downloading mingit...
curl -fsSL --retry 3 https://github.com/git-for-windows/git/releases/download/v%MINGIT_VERSION%/MinGit-%MINGIT_ASSET_VERSION%-busybox-64-bit.zip -o "%TMPD%\mingit.zip" || goto :error
tar tf "%TMPD%\mingit.zip" >nul || goto :error
tar xf "%TMPD%\mingit.zip" -C "%DESTDIR%\mingit" || goto :error

if not exist "%DESTDIR%\busybox" mkdir "%DESTDIR%\busybox"

if not exist "%DESTDIR%\clink" mkdir "%DESTDIR%\clink"
echo [5/12] Downloading clink...
curl -fsSL --retry 3 https://github.com/chrisant996/clink/releases/download/v%CLINK_VERSION%/clink.%CLINK_VERSION%.%CLINK_HASH%.zip -o "%TMPD%\clink.zip" || goto :error
tar tf "%TMPD%\clink.zip" >nul || goto :error
tar xf "%TMPD%\clink.zip" -C "%DESTDIR%\clink" || goto :error

if not exist "%DESTDIR%\zig" mkdir "%DESTDIR%\zig"
echo [6/12] Downloading zig...
curl -fsSL --retry 3 https://ziglang.org/download/%ZIG_VERSION%/zig-x86_64-windows-%ZIG_VERSION%.zip -o "%TMPD%\zig.zip" || goto :error
tar tf "%TMPD%\zig.zip" >nul || goto :error
tar xf "%TMPD%\zig.zip" --strip=1 -C "%DESTDIR%\zig" || goto :error

if not exist "%DESTDIR%\bin" mkdir "%DESTDIR%\bin"
echo [7/12] Downloading hadolint...
curl -fsSL --retry 3 https://github.com/hadolint/hadolint/releases/download/%HADOLINT_VERSION%/hadolint-windows-x86_64.exe -o "%DESTDIR%\bin\hadolint.exe" || goto :error

echo [8/12] Downloading bun...
curl -fsSL --retry 3 https://github.com/oven-sh/bun/releases/download/bun-%BUN_VERSION%/bun-windows-x64.zip -o "%TMPD%\bun-win.zip" || goto :error
tar tf "%TMPD%\bun-win.zip" >nul || goto :error
tar xf "%TMPD%\bun-win.zip" --strip=1 -C "%DESTDIR%\bin" || goto :error

if not exist "%DESTDIR%\pi" mkdir "%DESTDIR%\pi"
echo [9/12] Downloading pi-agent...
curl -fsSL --retry 3 https://github.com/earendil-works/pi/releases/download/%PI_AGENT_VERSION%/pi-windows-x64.zip -o "%TMPD%\pi-agent.zip" || goto :error
tar tf "%TMPD%\pi-agent.zip" >nul || goto :error
tar xf "%TMPD%\pi-agent.zip" -C "%DESTDIR%\pi" || goto :error

echo [10/12] Configuring pi (npmCommand=bun)...
if not exist "%DESTDIR%\.pi" mkdir "%DESTDIR%\.pi"
if not exist "%DESTDIR%\.pi\settings.json" echo { "npmCommand": ["bun"] } > "%DESTDIR%\.pi\settings.json"

echo [11/12] Creating command wrappers...
(
    echo @echo off
    echo "%%~dp0bun.exe" x @fission-ai/openspec@%OPENSPEC_VERSION% openspec %%*
) > "%DESTDIR%\bin\openspec.bat"
(
    echo @echo off
    echo "%%~dp0bun.exe" x @devcontainers/cli@%DEVCONTAINER_CLI_VERSION% devcontainer %%*
) > "%DESTDIR%\bin\devcontainer.bat"
(
    echo @echo off
    echo "%%~dp0uvx.exe" pre-commit@%PRECOMMIT_VERSION% %%*
) > "%DESTDIR%\bin\pre-commit.bat"

set CMDLIST=cat cksum clear cp ls mv rm base64 cut env head tail md5sum mktemp realpath readlink sha256sum sleep split tee touch whoami yes wc pwd unzip

for %%C in (%CMDLIST%) do (
    (
        echo @echo off
        echo setlocal
        echo busybox.exe %%~n0 %%*
    ) > "%DESTDIR%\busybox\%%C.bat"
)

echo [12/12] Writing install manifest...
(
    echo # devenv-tools installation record
    for /f "usebackq" %%V in (`powershell -NoProfile -Command "Get-Date -Format o"`) do echo installed_at=%%V
    echo target=x86_64-windows
    for /f "usebackq eol=# tokens=1,* delims==" %%K in ("%MANIFEST%") do echo %%K=%%L
) > "%DESTDIR%\.install-manifest"

rmdir /s /q "%TMPD%" 2>nul

echo.
echo Setup complete! Tools installed to: "%DESTDIR%"
echo Add 'cmd.exe /k "%DESTDIR%\devenv_tools.bat"' to Command Line command
echo Add the following line to %LOCALAPPDATA%\nvim\init.lua
echo require('devenv_config'^)
echo Consider installing pi extensions
echo   pi install npm:pi-subagents
echo   pi install npm:@sting8k/pi-vcc
echo   pi install npm:@sting8k/pi-droid-styling
echo   pi install npm:@sting8k/pi-utils
echo   pi install npm:pi-simplify
exit /b 0

:error
echo ERROR: A download or extraction step failed. The installation may be incomplete; re-run this script after fixing the cause.
if defined TMPD if exist "%TMPD%" rmdir /s /q "%TMPD%"
exit /b 1
