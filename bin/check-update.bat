@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion
REM Copyright (c) xqkeji.cn. All rights reserved.
REM Author: Zhang Wenhao
REM This program is free software: you can redistribute it and/or modify
REM it under the terms of the GNU Affero General Public License as
REM published by the Free Software Foundation, version 3 only.
REM SPDX-License-Identifier: AGPL-3.0-only
REM
REM This program is distributed in the hope that it will be useful, but
REM WITHOUT ANY WARRANTY; without even the implied warranty of
REM MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
REM Affero General Public License for more details.
REM
REM You should have received a copy of the GNU Affero General Public
REM License along with this program. If not, see
REM     https://www.gnu.org/licenses/

REM ===========================================================================
REM bin/check-update.bat -- prints whether a newer wnmmp release exists.
REM
REM Read-only by design. It fetches ONE text file (the repository's VERSION),
REM compares it with the VERSION that ships inside this install, and prints one
REM status line. No archive is downloaded, nothing is replaced, and an
REM unreachable network reports [skip] instead of an error, so the hook in
REM start.bat can never hold the boot sequence hostage: one attempt per source
REM with a 3 second timeout.
REM
REM Why this is NOT part of install.bat / bin\download-ini.bat: those are
REM deliberately network-blind, wnmmp.ini is their only source of truth (see the
REM header of bin\download-ini.bat). Detecting a newer release is a separate
REM concern with a separate entry point, so a vendor outage can never affect an
REM install or a start.
REM
REM Local version: %HOME_DIR%\VERSION. bin\release.sh updates that file on every
REM tagged release, so a package cut from then on carries it. An install
REM extracted from an older package has no VERSION file: that is reported as
REM "not recorded" rather than guessed at.
REM
REM Remote version: WNMMP_UPDATE_URL first (point it at your own mirror), then
REM the two github proxies already used by bin\download-rr.bat, then github
REM direct. The first source that answers with a well-formed version wins.
REM
REM Validation: an answer must parse into numeric major.minor.patch. wget exits
REM 0 on the anti-bot HTML pages these hosts serve, so "looks like a version" is
REM the only test that means anything here.
REM
REM Silence it without editing anything: set WNMMP_SKIP_UPDATE_CHECK=1, or create
REM an empty tmp\update-off file. Set WNMMP_UPDATE_VERBOSE=1 to see every source
REM that was tried, which is the only way to tell a blocked mirror from an
REM unpublished VERSION file.
REM ===========================================================================

if not defined HOME_DIR set "HOME_DIR=%CD%"
if not defined TMP_DIR set "TMP_DIR=%HOME_DIR%\tmp"
if not exist "%TMP_DIR%" mkdir "%TMP_DIR%" 2>nul
if not exist "%TMP_DIR%" goto cu_optout

set "CU_FILE=%TMP_DIR%\version.remote.txt"
set "CU_RAW=https://github.com/xqkeji/wnmmp/raw/main/VERSION"
set "CU_LOCAL="
set "CU_REMOTE="
set "CU_WGET=wget.exe"
if exist "%HOME_DIR%\bin\wget.exe" set "CU_WGET=%HOME_DIR%\bin\wget.exe"

if "%WNMMP_SKIP_UPDATE_CHECK%"=="1" goto cu_optout
if exist "%TMP_DIR%\update-off" goto cu_optout
if exist "%HOME_DIR%\VERSION" set /p CU_LOCAL=<"%HOME_DIR%\VERSION"

set "CU_URLS="
if defined WNMMP_UPDATE_URL set "CU_URLS="!WNMMP_UPDATE_URL!""
set "CU_URLS=!CU_URLS! "https://ghproxy.net/!CU_RAW!" "https://ghfast.top/!CU_RAW!" "!CU_RAW!""
for %%u in (!CU_URLS!) do call :cu_fetch "%%~u"
if not defined CU_REMOTE goto cu_netfail

set "CU_STATE=same"
call :cu_parse CU_OKR "%CU_REMOTE%" CU_R
if not "!CU_OKR!"=="1" goto cu_netfail
call :cu_parse CU_OKL "%CU_LOCAL%" CU_L
if not "!CU_OKL!"=="1" goto cu_print
call :cu_level 1
if not "!CU_STATE!"=="same" goto cu_print
call :cu_level 2
if not "!CU_STATE!"=="same" goto cu_print
call :cu_level 3

:cu_print
if not "!CU_OKL!"=="1" goto cu_print_unknown
if "!CU_STATE!"=="update" goto cu_print_update
if not "!CU_STATE!"=="same" goto cu_print_ahead
set "MSG1=[update] 已是最新版本 [!CU_LOCAL!]"
echo !MSG1!
goto cu_done

:cu_print_unknown
set "MSG1=[update] 本机版本未记录 [安装目录里没有 VERSION 文件], 仓库最新为 !CU_REMOTE!"
set "MSG2=[update] 要获得版本记录与升级提示：解压新版包到一个新目录，在该目录运行 install.bat。"
echo !MSG1!
echo !MSG2!
goto cu_done

:cu_print_update
set "MSG1=[update] wnmmp 有新版本：本机 [!CU_LOCAL!] -> 可用 [!CU_REMOTE!]"
set "MSG2=[update] 新版包 https://github.com/xqkeji/wnmmp/archive/refs/tags/!CU_REMOTE!.zip"
set "MSG3=[update] 解压到一个新目录，再在那个目录里运行 install.bat（数据与配置不会被改动）。"
set "MSG4=[update] 不再提示：set WNMMP_SKIP_UPDATE_CHECK=1，或在 tmp\ 里新建 update-off 文件。"
echo !MSG1!
echo !MSG2!
echo !MSG3!
echo !MSG4!
goto cu_done

:cu_print_ahead
set "MSG1=[update] 本机版本 [!CU_LOCAL!] 比仓库的 [!CU_REMOTE!] 更新，跳过提示"
echo !MSG1!
goto cu_done

:cu_netfail
set "MSG1=[update] [skip] 未取到远端版本号（网络不可达或源返回了非版本内容），本次不提示"
echo !MSG1!
goto cu_done

:cu_optout
goto cu_done

:cu_done
if exist "%CU_FILE%" del "%CU_FILE%" >nul 2>nul
exit /b 0


REM ===================== helper :cu_fetch =====================
REM Args: 1=url. One candidate source, kept only if it yields a well-formed
REM version: a later rung can never overwrite an answer from an earlier one.
REM ---- keep the lines above this label 100% ASCII: cmd.exe locates a
REM ---- CALL/GOTO target label by byte offset inside a UTF-8 batch file, and
REM ---- the Chinese text above makes that offset drift, so execution can land
REM ---- a few lines earlier than the label.
:cu_fetch
if defined CU_REMOTE goto :eof
set "CU_TRY=%~1"
set "CU_MSG="
if "%WNMMP_UPDATE_VERBOSE%"=="1" set "CU_MSG=[update] 探测更新源 [!CU_TRY!]"
if defined CU_MSG echo !CU_MSG!
"%CU_WGET%" --no-hsts --hsts-file="%TMP_DIR%\.wget-hsts" --no-config -q --timeout=3 --tries=1 -O "%CU_FILE%" "!CU_TRY!"
if not exist "%CU_FILE%" goto :eof
set "CU_LINE="
for /f "usebackq tokens=1 delims=" %%l in ("%CU_FILE%") do if not defined CU_LINE set "CU_LINE=%%l"
if not defined CU_LINE goto :eof
call :cu_parse CU_OK "!CU_LINE!" CU_X
if not "!CU_OK!"=="1" goto :eof
set "CU_REMOTE=!CU_X_0!"
goto :eof


REM ===================== helper :cu_parse =====================
REM Args: 1=out ok-flag  2=version string  3=out variable prefix.
REM Sets <prefix>1/2/3 to numeric major/minor/patch, <prefix>0 to the canonical
REM "major.minor.patch" -- that is what gets printed and put into a URL, so
REM trailing noise on the line can reach neither. The flag stays 1 only when all
REM three fields parse; a missing field stays 0, so 1.3.1 outranks 1.3.
REM delims covers dot, dash and space, so a suffix such as 8.6.1-1 parses to the
REM release it belongs to. The flag stays 0 unless every field is pure digits,
REM which is what rejects an HTML error page that wget happily wrote to disk --
REM and it does so without set /a, whose failure message reaches the console
REM even with 2>nul attached.
:cu_parse
set "%~1=0"
set "CU_P1="
set "CU_P2=0"
set "CU_P3=0"
for /f "tokens=1,2,3 delims=.- " %%a in ("%~2") do (
	set "CU_P1=%%a"
	if not "%%b"=="" set "CU_P2=%%b"
	if not "%%c"=="" set "CU_P3=%%c"
)
if not defined CU_P1 goto :eof
for /f "delims=0123456789" %%x in ("!CU_P1!") do goto :eof
for /f "delims=0123456789" %%x in ("!CU_P2!") do goto :eof
for /f "delims=0123456789" %%x in ("!CU_P3!") do goto :eof
set "%~3_0=!CU_P1!.!CU_P2!.!CU_P3!"
set "%~3_1=!CU_P1!"
set "%~3_2=!CU_P2!"
set "%~3_3=!CU_P3!"
set "%~1=1"
goto :eof


REM ===================== helper :cu_level =====================
REM Args: 1=field index (1=major, 2=minor, 3=patch). Compares that field of the
REM local version (CU_L) against the remote one (CU_R) and sets CU_STATE. Both
REM sides are integers by the time they get here, and cmd.exe compares
REM digit-only operands numerically, so 1.3.9 against 1.3.19 goes the right way.
:cu_level
set "CU_A=!CU_L_%~1!"
set "CU_B=!CU_R_%~1!"
if !CU_A! gtr !CU_B! (
	set "CU_STATE=ahead"
	goto :eof
)
if !CU_A! lss !CU_B! (
	set "CU_STATE=update"
	goto :eof
)
goto :eof
