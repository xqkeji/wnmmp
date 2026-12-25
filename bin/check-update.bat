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
REM Read-only by design. The fetching and the comparison live in
REM bin\update-util.bat, which upgrade.bat calls too, so the two entry points can
REM never disagree about what "there is a newer version" means. Nothing is
REM downloaded here and nothing is replaced: one text file per source, one attempt
REM each with a 3 second timeout, and an unreachable network reports [skip] instead
REM of an error, so the hook in start.bat can never hold the boot sequence hostage.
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
REM Silence it without editing anything: set WNMMP_SKIP_UPDATE_CHECK=1, or create
REM an empty tmp\update-off file. Set WNMMP_UPDATE_VERBOSE=1 to see every source
REM that was tried, which is the only way to tell a blocked mirror from an
REM unpublished VERSION file.
REM ===========================================================================

REM Args: none. Prints which sources were probed, through the helper in
REM Nothing is fetched here: bin\update-util.bat owns the source ladder, the
REM validation and the comparison, so upgrade.bat cannot disagree with this file
REM about what "a newer release exists" means.
if not defined HOME_DIR set "HOME_DIR=%CD%"
if not defined TMP_DIR set "TMP_DIR=%HOME_DIR%\tmp"
set "XU_UTIL=bin\update-util.bat"
if not exist "%XU_UTIL%" set "XU_UTIL=%~dp0update-util.bat"

if "%WNMMP_SKIP_UPDATE_CHECK%"=="1" goto :eof
if exist "%TMP_DIR%\update-off" goto :eof

call "%XU_UTIL%" :remote XU_REMOTE XU_STATE XU_SOURCE
if "%WNMMP_UPDATE_VERBOSE%"=="1" call :cu_report

if "!XU_STATE!"=="nofetch" goto cu_netfail
if "!XU_STATE!"=="unknown" goto cu_print_unknown
if "!XU_STATE!"=="update" goto cu_print_update
if "!XU_STATE!"=="ahead" goto cu_print_ahead

set "MSG1=[update] 已是最新版本 [!XU_L_0!]"
echo !MSG1!
goto :eof

REM Args: none. The install has no readable VERSION file, which is the case for
REM every package built before that convention existed.
:cu_print_unknown
set "MSG1=[update] 本机版本未记录 [安装目录里没有 VERSION 文件], 仓库最新为 !XU_REMOTE!"
set "MSG2=[update] 要获得版本记录与升级提示：解压新版包到一个新目录，在该目录运行 install.bat。"
echo !MSG1!
echo !MSG2!
goto :eof

REM Args: none. A newer release exists; upgrade.bat is what acts on it.
:cu_print_update
set "MSG1=[update] wnmmp 有新版本：本机 [!XU_L_0!] -> 可用 [!XU_REMOTE!]"
set "MSG2=[update] 运行 upgrade.bat 可下载新版并迁移数据到同级新目录（当前目录保留不动）。"
set "MSG3=[update] 新版包 https://github.com/xqkeji/wnmmp/archive/refs/tags/!XU_REMOTE!.zip"
set "MSG4=[update] 不再提示：set WNMMP_SKIP_UPDATE_CHECK=1，或在 tmp 目录里新建 update-off 文件。"
echo !MSG1!
echo !MSG2!
echo !MSG3!
echo !MSG4!
goto :eof

REM Args: none. This install is newer than the repository, e.g. a dev checkout.
:cu_print_ahead
set "MSG1=[update] 本机版本 [!XU_L_0!] 比仓库的 [!XU_REMOTE!] 更新，跳过提示"
echo !MSG1!
goto :eof

REM Args: none. No source returned a usable version.
:cu_netfail
set "MSG1=[update] [skip] 未取到远端版本号（网络不可达或源返回了非版本内容），本次不提示"
echo !MSG1!
goto :eof

REM ===================== helper :cu_report =====================
REM Args: none. Verbose trace: the local version, then one line per attempted
REM source, marking the one that answered. The messages are built with ASCII
REM brackets because a full-width parenthesis directly beside an expansion stops
REM cmd.exe from expanding it.
:cu_report
set "MSG0=[update] 本机版本文件 [!HOME_DIR!\VERSION] = [!XU_LOCAL!]"
echo !MSG0!
for %%s in (!XU_TRIED!) do call :cu_probe "%%~s"
goto :eof

REM Args: 1=url. One verbose line per attempted source. It is a label instead of
REM an inline echo because the text carries a URL, and a raw Chinese echo inside
REM a parenthesized FOR gets cut at a character-count boundary by cmd.exe.
:cu_probe
set "XU_ONE=%~1"
set "MSG1=[update] 探测更新源 [!XU_ONE!]"
set "MSG2="
if /i "%~1"=="!XU_SOURCE!" set "MSG2=[update]   该源返回了版本号"
echo !MSG1!
if defined MSG2 echo !MSG2!
goto :eof
