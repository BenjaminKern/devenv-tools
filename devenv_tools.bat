@echo off

set "BASE=%~dp0"

rem Visual Studio is optional: it provides the MSVC developer environment,
rem but the portable tools work without it.
if exist "C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe" (
  for /f "usebackq delims=" %%i in (`"C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe" -prerelease -latest -property installationPath`) do (
    if exist "%%i\Common7\Tools\vsdevcmd.bat" (
      call "%%i\Common7\Tools\vsdevcmd.bat"
      goto :clink
    )
  )
)
echo Note: Visual Studio developer environment not found; continuing without it.

:clink
rem Prepend custom tools to PATH
set PATH=%BASE%bin;%BASE%pi;%BASE%nvim-win64\bin;%BASE%mingit\cmd;%BASE%clink;%BASE%busybox;%BASE%mingit\ucrt64\bin;%BASE%zig;%PATH%
set "CLINK_PATH=%BASE%clink\scripts"

rem Git config
set "GIT_CONFIG_COUNT=1"
set "GIT_CONFIG_KEY_0=include.path"
set "GIT_CONFIG_VALUE_0=%BASE%gitconfig"

rem Pi agent directory
set "PI_CODING_AGENT_DIR=%BASE%.pi"

rem Editor and FZF
set "EDITOR=nvim"
set FZF_DEFAULT_COMMAND=fd --color never --type f --hidden --ignore-file "%BASE%nvim-win64\share\nvim\.fd-ignore"

rem Define doskey macros for the session (aligned with the POSIX aliases/functions)
doskey j=zoxide query $*
doskey ls=lsd $*
doskey cat=bat --paging=never $*
doskey gds=git diff --cached ^| nvim -
doskey gdm=git diff origin/main ^| nvim -

rem Inject clink and configure prompt
"%BASE%clink\clink_x64.exe" inject || echo Warning: clink inject failed
"%BASE%clink\clink_x64.exe" config prompt use oh-my-posh || echo Warning: setting clink prompt failed
"%BASE%clink\clink_x64.exe" set ohmyposh.theme "%BASE%config\xyz.omp.json" || echo Warning: setting clink theme failed

echo Developer environment ready!
goto :eof
