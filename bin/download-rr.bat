@echo off
chcp 65001 >nul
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
if not defined TMP_DIR set "TMP_DIR=%~dp0tmp"
if not defined DOWNLOAD_DIR set "DOWNLOAD_DIR=%TMP_DIR%\download"
if not defined HOME_DIR (
	for %%i in ("%~dp0..") do set "HOME_DIR=%%~fi"
)

REM ===========================================================================
REM bin/download-rr.bat -- fetch the RoadRunner binary (optional PHP backend).
REM
REM Unlike nginx / mysql / mongodb this component is opt-in and has no port to
REM pre-check, so there is no SKIP_RR switch: wnmmp.ini decides alone. Without
REM an rr= line nothing here runs (RR_ENABLED stays 0) and every site keeps
REM using php-cgi FastCGI.
REM
REM What lands on disk is a single rr.exe in %HOME_DIR%\rr plus an _installed
REM sentinel holding the version (same sentinel shape as download-mysql.bat).
REM The archive's other members (CHANGELOG, LICENSE, the .asc signature) are
REM not copied.
REM
REM Sources are tried in order, because GitHub release downloads stall or 403
REM from inside China and a stalled transfer is the one thing that must not
REM decide an install: an optional rr_url= override (wnmmp.ini, your own mirror),
REM then two public GitHub proxies, then GitHub direct. A mirror that rewrites
REM bytes is caught by the digest check when rr_sha256 is pinned, and by
REM "unzip -t plus an rr.exe inside the archive" when it is not.
REM ===========================================================================

if not "%RR_ENABLED%"=="1" goto :rr_skip

set "RR_DIR=%HOME_DIR%\rr"
set "RR_ZIP=%DOWNLOAD_DIR%\rr.zip"
set "RR_UNZIP=%DOWNLOAD_DIR%\rr-unzip"

REM ---- already the wanted version? ----
if not exist "%RR_DIR%\rr.exe" goto :rr_clean
call :sentinel RR_HAVE
if "!RR_HAVE!"=="%RR_VER%" goto :rr_up_to_date
REM The sentinel can be older than the binary (a hand-placed rr.exe, or an
REM install interrupted between the copy and the sentinel): ask the binary.
call :installed_match "%RR_VER%" RR_MATCH
if not "!RR_MATCH!"=="1" goto :rr_update
call :write_sentinel
goto :rr_up_to_date

:rr_update
set "MSG1=[rr] 当前 RoadRunner 版本不是 %RR_VER%，更新中 ..."
echo !MSG1!
rd /s /q "%RR_DIR%" 2>nul

:rr_clean
if exist "%RR_DIR%" (
	echo [rr] incomplete previous install detected, cleaning...
	rd /s /q "%RR_DIR%" 2>nul
)
mkdir "%RR_DIR%"

call :fetch
if not "!RR_OK!"=="1" goto :rr_fail
call :extract
if not "!RR_OK!"=="1" goto :rr_missing_in_zip
call :write_sentinel
set "MSG1=[rr] RoadRunner %RR_VER% 已安装到 %RR_DIR%"
echo !MSG1!
echo %DATE% %TIME% [rr] installed (RoadRunner %RR_VER%) >> "%TMP_DIR%\install.progress.log"
goto :rr_skip

:rr_up_to_date
set "MSG1=[rr] RoadRunner %RR_VER% 已就位，无需重新下载"
echo !MSG1!

:rr_skip
goto :eof

REM ===================== helper :fetch =====================
REM Downloads and verifies. Sets RR_OK=1 only for an archive that unpacks and,
REM when wnmmp.ini pins one, matches the digest of the official release asset.
REM The GitHub release carries no SHA256SUMS file, but its API reports a sha256
REM digest per asset, and that is the value rr_sha256 is meant to hold -- it is
REM only checked, never fetched from.
:fetch
set "RR_OK=0"
set "RR_URLS="
if not "%RR_URL%"=="" (
	set "RR_URLS="%RR_URL%""
	goto :fetch_loop
)
set "RR_REL=roadrunner-server/roadrunner/releases/download/%RR_TAG%/%RR_ASSET%"
set "RR_URLS="https://ghproxy.net/https://github.com/!RR_REL!" "https://ghfast.top/https://github.com/!RR_REL!" "%RR_DOWNLOAD_URL%""
:fetch_loop
for %%u in (!RR_URLS!) do call :try_url "%%~u"
goto :eof

REM Args: 1=url. One candidate source: resume into the shared archive, verify,
REM and on a broken archive drop -c once before giving up on this source.
:try_url
if "!RR_OK!"=="1" goto :eof
set "RR_TRY=%~1"
set "MSG1=[rr] 下载源：%~1"
echo !MSG1!
wget.exe --no-hsts --hsts-file="%TMP_DIR%\.wget-hsts" --no-config -c -O "%RR_ZIP%" "!RR_TRY!"
call :check_zip RR_ZIP_OK
if "!RR_ZIP_OK!"=="1" goto :try_url_ok
REM A resumed transfer is precisely where a broken archive comes from: -c over
REM GitHub's redirect can append the tail twice, leaving a file larger than
REM content-length whose central directory is gone (measured with rr 3.3.2),
REM while unzip -t and the digest both then fail. The retry drops -c.
set "MSG1=[rr] 归档校验未通过，删除后完整重下一遍 ..."
echo !MSG1!
del "%RR_ZIP%" >nul 2>&1
wget.exe --no-hsts --hsts-file="%TMP_DIR%\.wget-hsts" --no-config -O "%RR_ZIP%" "!RR_TRY!"
call :check_zip RR_ZIP_OK
if not "!RR_ZIP_OK!"=="1" goto :eof
:try_url_ok
set "RR_OK=1"
goto :eof

REM ===================== helper :check_zip =====================
REM Args: 1=out var. Integrity first (unzip -t), digest second when pinned: a
REM wrong pin must not hide a corrupt file, and the two checks cost one process
REM each.
:check_zip
set "%~1=0"
if not exist "%RR_ZIP%" goto :eof
unzip -tqq "%RR_ZIP%" >nul 2>&1
if errorlevel 1 goto :eof
if not "%RR_SHA256%"=="" (
	call :hashfile RR_GOT "%RR_ZIP%" SHA256
	if /i not "!RR_GOT!"=="%RR_SHA256%" (
		set "MSG1=[rr] sha256 与 wnmmp.ini 的 rr_sha256 不一致"
		echo !MSG1!
		set "MSG2=[rr] 期望 %RR_SHA256%"
		echo !MSG2!
		set "MSG3=[rr] 实际 !RR_GOT!"
		echo !MSG3!
		set "MSG4=[rr] 换一个下载源重试；该版本发布包确认无误后再更新 rr_sha256。"
		echo !MSG4!
		goto :eof
	)
)
set "%~1=1"
goto :eof

REM ===================== helper :hashfile =====================
REM Args: 1=out var  2=file  3=algorithm. certutil writes the value on the
REM second line, and its header/footer lines are localized (so they are GBK
REM bytes under chcp 65001 and never parse as hex), which is why only a line
REM whose first token is kept matters here.
:hashfile
set "%~1="
for /f "skip=1 tokens=1" %%h in ('certutil -hashfile "%~2" %~3 2^>nul') do if not defined %~1 set "%~1=%%h"
goto :eof

REM ===================== helper :extract =====================
REM rr.exe is copied, not the whole archive. The release is unpacked into its own
REM folder because unzip writes the archive members relative to it; the binary is
REM then searched at any depth, so a future layout change in the archive cannot
REM break this script -- only a renamed binary can, and that is what the error
REM below reports.
:extract
set "RR_OK=0"
if exist "%RR_UNZIP%" rd /s /q "%RR_UNZIP%"
mkdir "%RR_UNZIP%" >nul 2>&1
unzip -oqq "%RR_ZIP%" -d "%RR_UNZIP%"
if errorlevel 1 goto :eof
set "RR_SRC="
for /f "delims=" %%f in ('dir /b /s "%RR_UNZIP%\rr.exe" 2^>nul') do if not defined RR_SRC set "RR_SRC=%%f"
if not defined RR_SRC goto :eof
copy /y "!RR_SRC!" "%RR_DIR%\rr.exe" >nul
if not exist "%RR_DIR%\rr.exe" goto :eof
rd /s /q "%RR_UNZIP%" 2>nul
set "RR_OK=1"
goto :eof

REM ===================== helper :sentinel =====================
REM Args: 1=out var. bin\download-mysql.bat uses a _installed marker file for the
REM same reason; here it also carries the version, because unlike mysqld a
REM hand-checked rr.exe may not answer to -v in a predictable format.
:sentinel
set "%~1="
if not exist "%RR_DIR%\_installed" goto :eof
set /p "%~1="<"%RR_DIR%\_installed"
goto :eof

:write_sentinel
echo %RR_VER%> "%RR_DIR%\_installed"
goto :eof

REM ===================== helper :installed_match =====================
REM Args: 1=version (no leading v)  2=out var (1 when the binary reports it).
REM Substring match on purpose: rr -v has printed both "Version: 3.3.2" and a
REM banner around it, and the wanted version is pinned exactly, so an exact-line
REM comparison would only make re-runs download 26 MB again.
:installed_match
set "%~2=0"
if not exist "%RR_DIR%\rr.exe" goto :eof
"%RR_DIR%\rr.exe" -v 2>&1 | findstr /c:"%~1" >nul 2>&1
if not errorlevel 1 set "%~2=1"
goto :eof

REM ===================== errors =====================
:rr_fail
set "MSG1=[错误] RoadRunner 下载或校验失败，安装未完成。"
echo !MSG1!
echo [ERROR] URL: %RR_DOWNLOAD_URL%
set "MSG1=[错误] 站点后端仍可用 php-cgi，不影响其它组件；可重新运行 install.bat 重试（支持断点续传）。"
echo !MSG1!
set "MSG1=[提示] 不想下载 RoadRunner，把 wnmmp.ini 里的 rr= 一行删掉或注释即可。"
echo !MSG1!
echo %DATE% %TIME% [rr] download FAILED >> "%TMP_DIR%\install.errors.log"
goto :eof

REM The archive unpacks but holds no rr.exe: the pinned version does not match
REM what GitHub published (the asset naming changed, or the rr= line in
REM wnmmp.ini is wrong). rr-util.bat keeps such a site on php-cgi, so nothing is
REM broken -- the site simply is not registered as an rr backend until this is
REM fixed.
:rr_missing_in_zip
set "MSG1=[错误] 下载包里没有 rr.exe：%RR_ZIP%"
echo !MSG1!
set "MSG1=[错误] 请核对 wnmmp.ini 的 rr= 版本是否存在该发布包。"
echo !MSG1!
echo %DATE% %TIME% [rr] rr.exe missing in the archive >> "%TMP_DIR%\install.errors.log"
goto :eof
