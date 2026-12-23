@echo off
rem Windows version of run_tests.sh, runs all tests, or a single file when given
rem Usage: run_tests.bat [commands_test.vim]
rem Uses gvim from PATH, set VIM_EXE to use another Vim, e.g. the full path

setlocal
pushd "%~dp0"

if not defined VIM_EXE set "VIM_EXE=gvim"
set "TEST_FILE=%~1"
set "STATUS=0"

if exist results.txt del results.txt
rem --nofork is needed to wait when gvim is the gvim.bat added by the installer
call "%VIM_EXE%" --nofork -u vimrc -U NONE -i NONE --not-a-term -S runner.vim -c qa

if not exist results.txt (
    echo FAILED: no results, check that "%VIM_EXE%" can be run> results.txt
)

rem results are UTF-8, change the code page to show them, then change it back
for /f "tokens=2 delims=:." %%c in ('chcp') do set "CODEPAGE=%%c"
chcp 65001 >nul
rem print line by line, type can split a multibyte character when reading the file
for /f "delims=" %%l in (results.txt) do echo(%%l
chcp %CODEPAGE% >nul

findstr /C:"FAILED" results.txt >nul && set "STATUS=1"

popd
exit /b %STATUS%
