@echo off
set "_XU_LABEL=%~1"
if not defined _XU_LABEL goto :eof
shift /1
goto %_XU_LABEL%
REM -------------------------------------------------------------
REM WNMMP shared release-version helper.
REM
REM This file is deliberately kept 100% ASCII. It is CALLed from inside
REM parenthesized blocks and from two different front ends
REM (bin\check-update.bat and upgrade.bat); non-ASCII REM lines in such a
REM helper can be mis-tokenized by cmd.exe and run as commands, and every
REM message belongs to the caller that prints it, not to a helper.
REM
REM Prerequisite: the caller must have run setlocal enabledelayedexpansion.
REM This file must NOT setlocal, so the variables it fills in are returned.
REM
REM Dispatch: arg 1 is the target label. It is captured first, then
REM shift /1 removes it, so inside each helper args start at 1.
REM
REM Usage:
REM   call bin\update-util.bat :remote XU_REMOTE XU_STATE XU_SOURCE XU_TRIED
REM       Reads %HOME_DIR%\VERSION into XU_LOCAL (raw first line, may be
REM       empty) and probes the repository VERSION, then exports:
REM         XU_REMOTE  canonical major.minor.patch from the repository,
REM                    empty when no source answered
REM         XU_STATE   same, update, ahead, unknown or nofetch.
REM                    unknown  = a remote version was read but this install
REM                    has no parsable VERSION file
REM                    nofetch  = every source failed or answered junk
REM         XU_SOURCE  the URL that answered
REM         XU_TRIED   every URL attempted, quoted, for verbose reporting
REM     One attempt per source with a 3 second timeout, so an unreachable
REM     network costs seconds and never an error. Pass a URL as the fourth
REM     argument to probe that one source only:
REM       call bin\update-util.bat :remote A B C "http://host/VERSION"
REM   call bin\update-util.bat :parse OUT_FLAG IN_VALUE OUT_PREFIX
REM       Splits a version into fields and validates it. Sets
REM       OUT_PREFIX_0 to the canonical major.minor.patch string and
REM       OUT_PREFIX_1..3 to numeric fields (missing field = 0, so 1.3.1
REM       outranks 1.3), and OUT_FLAG to 1 only when every field is digits.
REM       The digit test rejects the anti-bot HTML these hosts serve, and it
REM       is done without set /a, whose failure text reaches the console even
REM       with 2>nul attached.
REM -------------------------------------------------------------

REM ===================== helper :remote =====================
REM Args: 1=out remote  2=out state  3=out source  4=optional single url
REM The proxy ladder is the one bin\download-rr.bat already uses: an operator
REM mirror from WNMMP_UPDATE_URL first, then ghproxy.net, ghfast.top, github
REM direct. The first source that answers with a well-formed version wins, so a
REM mirror that returns an error page cannot outrank the origin.
:remote
set "XU_REMOTE="
set "XU_STATE="
set "XU_SOURCE="
set "XU_TRIED="
set "XU_LOCAL="
if not defined HOME_DIR set "HOME_DIR=%CD%"
set "XU_RAW=https://github.com/xqkeji/wnmmp/raw/main/VERSION"
set "XU_WGET=wget.exe"
if exist "%HOME_DIR%\bin\wget.exe" set "XU_WGET=%HOME_DIR%\bin\wget.exe"
if exist "%HOME_DIR%\VERSION" set /p XU_LOCAL=<"%HOME_DIR%\VERSION"
if not "%~4"=="" (
	set "XU_URLS="%~4""
) else (
	set "XU_URLS="
	if defined WNMMP_UPDATE_URL set "XU_URLS="!WNMMP_UPDATE_URL!""
	set "XU_URLS=!XU_URLS! "https://ghproxy.net/!XU_RAW!" "https://ghfast.top/!XU_RAW!" "!XU_RAW!""
)
if defined TMP_DIR ( set "XU_TMP=%TMP_DIR%" ) else ( set "XU_TMP=%TEMP%" )
if not exist "!XU_TMP!" md "!XU_TMP!" >nul 2>&1
if not exist "!XU_TMP!" goto xu_nofetch
set "XU_FILE=!XU_TMP!\xu_version.txt"
for %%u in (!XU_URLS!) do call :xu_one "%%~u"
if exist "%XU_FILE%" del "%XU_FILE%" >nul 2>nul
if not defined XU_REMOTE goto xu_nofetch
call :parse XU_POK "!XU_REMOTE!" XU_R
set "XU_REMOTE=!XU_R_0!"
call :parse XU_LOK "!XU_LOCAL!" XU_L
if not "!XU_LOK!"=="1" (
	set "XU_STATE=unknown"
	goto :eof
)
set "XU_STATE=same"
call :level 1
if not "!XU_STATE!"=="same" goto :eof
call :level 2
if not "!XU_STATE!"=="same" goto :eof
call :level 3
goto :eof

REM Args: 1=url. One candidate source. An earlier rung that answered is never
REM overwritten by a later one, and a wget that exits 0 on an HTML error page
REM is caught by the digit validation in :parse.
:xu_one
if defined XU_REMOTE goto :eof
set "XU_TRY=%~1"
set "XU_TRIED=!XU_TRIED! "!XU_TRY!""
"%XU_WGET%" --no-hsts --hsts-file="%XU_TMP%\.wget-hsts" --no-config -q --timeout=3 --tries=1 -O "%XU_FILE%" "%XU_TRY%"
if not exist "%XU_FILE%" goto :eof
set "XU_LINE="
for /f "usebackq tokens=1 delims=" %%l in ("%XU_FILE%") do if not defined XU_LINE set "XU_LINE=%%l"
if not defined XU_LINE goto :eof
call :parse XU_OK "!XU_LINE!" XU_X
if not "!XU_OK!"=="1" goto :eof
set "XU_REMOTE=!XU_X_0!"
set "XU_SOURCE=%XU_TRY%"
del "%XU_FILE%" >nul 2>nul
goto :eof

:xu_nofetch
if defined XU_FILE if exist "%XU_FILE%" del "%XU_FILE%" >nul 2>nul
set "XU_STATE=nofetch"
goto :eof

REM ===================== helper :parse =====================
REM Args: 1=out flag  2=version string  3=out variable prefix.
REM delims covers dot, dash and space, so a release id such as 8.6.1-1 parses to
REM the release it belongs to.
:parse
set "%~1=0"
set "XU_P1="
set "XU_P2=0"
set "XU_P3=0"
for /f "tokens=1,2,3 delims=.- " %%a in ("%~2") do (
	set "XU_P1=%%a"
	if not "%%b"=="" set "XU_P2=%%b"
	if not "%%c"=="" set "XU_P3=%%c"
)
if not defined XU_P1 goto :eof
for /f "delims=0123456789" %%x in ("!XU_P1!") do goto :eof
for /f "delims=0123456789" %%x in ("!XU_P2!") do goto :eof
for /f "delims=0123456789" %%x in ("!XU_P3!") do goto :eof
set "%~3_0=!XU_P1!.!XU_P2!.!XU_P3!"
set "%~3_1=!XU_P1!"
set "%~3_2=!XU_P2!"
set "%~3_3=!XU_P3!"
set "%~1=1"
goto :eof

REM ===================== helper :level =====================
REM Args: 1=field index (1=major, 2=minor, 3=patch). Compares that field of
REM XU_L against XU_R and sets XU_STATE. Both sides are integers by the time
REM they get here, and cmd.exe compares digit-only operands numerically, so
REM 1.3.9 against 1.3.19 goes the right way.
:level
set "XU_A=!XU_L_%~1!"
set "XU_B=!XU_R_%~1!"
if !XU_A! gtr !XU_B! (
	set "XU_STATE=ahead"
	goto :eof
)
if !XU_A! lss !XU_B! (
	set "XU_STATE=update"
	goto :eof
)
goto :eof
