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
REM upgrade.bat -- install a newer wnmmp release into a sibling directory and
REM migrate this machine's data and configuration into it.
REM
REM Why a new directory instead of an in-place overwrite: etc\php\php.ini and
REM the vhosts under etc\nginx\conf.d are both tracked by git and rewritten in
REM place by install.bat and start.bat, so any in-place overwrite (git pull or
REM unzipping over it) collides with the local changes. New directory + old
REM directory kept = a way back: if the new release will not run, the old
REM directory's start.bat and its Windows services still work as before.
REM
REM What this script does: read VERSION from the repository to decide the
REM target release; confirm no wnmmp process is running (a data directory
REM copied while mysqld or mongod holds it open is corrupt data); download the
REM zip of that tag and verify it with unzip -tqq; write the release files into
REM the sibling directory named after this one with the recorded version
REM replaced by the target version; migrate data\mysql, data\mongodb, etc\,
REM www\ and tmp\skipped.lst; rewrite the old install root inside the migrated
REM configs with bin\upgrade-paths.ps1; recreate the directory junctions inside
REM the migrated sites with bin\upgrade-links.ps1; print the next steps at the end.
REM
REM What this script does not do: it does not delete the old directory, it does
REM not touch database contents, it does not overwrite the new release's own
REM wnmmp.ini with the old one, and it does not run install.bat for you (that
REM step needs administrator rights and downloads components, so it stays under
REM your control). etc\ migrates with the old config winning: if the new release
REM changes a default, merge it by hand against CHANGELOG.md in the new dir.
REM
REM Non-interactive: WNMMP_UPGRADE_YES=1 skips the confirmation;
REM WNMMP_UPGRADE_VER=1.3.21 pins the target release; WNMMP_UPGRADE_URL is a
REM full zip URL tried first, for an intranet mirror.
REM ===========================================================================

cd /d %~dp0
set "script_dir_with_slash=%~dp0"
set "HOME_DIR=%script_dir_with_slash:~0,-1%"
set PATH=C:\Windows\System32;%HOME_DIR%\bin;%HOME_DIR%\php;%PATH%
set DATA_DIR=%HOME_DIR%\data
set CONFIG_DIR=%HOME_DIR%\etc
set TMP_DIR=%HOME_DIR%\tmp
set "UG_LOG=%TMP_DIR%\upgrade.progress.log"
set "XU_UTIL=bin\update-util.bat"
if not exist "%XU_UTIL%" set "XU_UTIL=%~dp0update-util.bat"
set "UG_STEP=preflight"

REM ---- preflight: a finished install that records its own version ----
if not exist "%HOME_DIR%\bin\wget.exe" goto ug_nowget
if not exist "%HOME_DIR%\bin\unzip.exe" goto ug_nowget
if not exist "%XU_UTIL%" goto ug_nowget
if not exist "%TMP_DIR%\install.lock" goto ug_notinstalled
if not exist "%HOME_DIR%\VERSION" goto ug_noversion
set "UG_LOCAL="
set /p UG_LOCAL=<"%HOME_DIR%\VERSION"
if not defined UG_LOCAL goto ug_noversion
set "MSG1=[升级] 当前安装目录 %HOME_DIR%"
echo !MSG1!
set "MSG2=[升级] 本机版本 !UG_LOCAL!"
echo !MSG2!

REM ---- target version ----
set "UG_STEP=version"
set "UG_VER=%WNMMP_UPGRADE_VER%"
if not defined UG_VER goto ug_detect
set "MSG1=[升级] 目标版本 !UG_VER!，由 WNMMP_UPGRADE_VER 指定"
echo !MSG1!
goto ug_target
:ug_detect
call "%XU_UTIL%" :remote XU_REMOTE XU_STATE XU_SOURCE
if "!XU_STATE!"=="nofetch" goto ug_noremote
if "!XU_STATE!"=="same" goto ug_latest
if "!XU_STATE!"=="ahead" goto ug_latest
set "UG_VER=!XU_REMOTE!"
set "MSG1=[升级] 仓库最新版本 !UG_VER!"
echo !MSG1!

REM ---- target directory ----
REM Stripping the recorded local version from the directory name keeps the whole
REM prefix, so xq-stack-1.3.19 becomes xq-stack-<new> and a plain wnmmp directory
REM becomes wnmmp-<new> beside it. The substitution is written with delayed
REM expansion on purpose: %UG_BASE:-%UG_LOCAL%=% nests one expansion inside
REM another and cmd.exe cuts the reference at the first percent sign.
REM
REM cmd.exe resolves a label by byte offset inside this file, and CJK text above
REM the label makes that offset land early, so the lines in front of every label
REM below are plain ASCII.
:ug_target
set "UG_STEP=target"
for %%d in ("%HOME_DIR%") do (
	set "UG_BASE=%%~nxd"
	set "UG_PARENT=%%~dpd"
)
set "UG_DASH=-!UG_LOCAL!"
set "UG_PREFIX=!UG_BASE:%UG_DASH%=!"
set "UG_NEW=!UG_PARENT!!UG_PREFIX!-!UG_VER!"
if /i "!UG_NEW!"=="!HOME_DIR!" goto ug_same_dir
if exist "!UG_NEW!\" goto ug_dir_taken

REM ---- plan and one confirmation ----
set "UG_STEP=confirm"
echo ==============================================================
set "MSG1=本机 !UG_LOCAL!  ->  目标 !UG_VER!"
echo !MSG1!
set "MSG2=新目录 !UG_NEW!"
echo !MSG2!
set "MSG3=会迁移：data\mysql、data\mongodb、etc\、www\、tmp\skipped.lst"
echo !MSG3!
set "MSG4=不会动：当前目录（回退用）、新版自带的 wnmmp.ini、数据库内容"
echo !MSG4!
set "MSG5=zip 包约 32MB；组件仍由新目录的 install.bat 按 wnmmp.ini 下载"
echo !MSG5!
echo ==============================================================
if "%WNMMP_UPGRADE_YES%"=="1" goto ug_stop
set "UG_ANS="
set "MSG1=[升级] 开始吗？输入 Y 继续，其他任意键取消："
echo !MSG1!
set /p UG_ANS=
if /i "!UG_ANS!"=="Y" goto ug_stop
set "MSG1=[升级] 已取消，未改动任何文件"
echo !MSG1!
exit /b 0

REM ---- no wnmmp process may hold the data directory ----
:ug_stop
set "UG_STEP=stop"
set "UG_RUNNING="
call :running UG_RUNNING
if not "!UG_RUNNING!"=="0" goto ug_running
set "UG_SNAP=%TMP_DIR%\upgrade-ports.lst"
netstat -ano 2>nul | findstr "LISTENING" > "!UG_SNAP!" 2>nul
set "UG_PORTMSG="
call bin\ssl-util.bat :nginx_port UG_NGINX_PORT
for %%p in (!UG_NGINX_PORT! 3306 27017) do call :port_left %%p
if defined UG_PORTMSG goto ug_port_left
if exist "!UG_SNAP!" del "!UG_SNAP!" >nul 2>nul

REM ---- download the release archive ----
set "UG_STEP=download"
set "MSG1=[升级] 下载 wnmmp !UG_VER! 的 zip 包，四个源依次尝试..."
echo !MSG1!
if not exist "%TMP_DIR%\download" mkdir "%TMP_DIR%\download" >nul 2>&1
set "UG_RAWURL=https://github.com/xqkeji/wnmmp/archive/refs/tags/!UG_VER!.zip"
set "UG_ZIP=%TMP_DIR%\download\wnmmp-!UG_VER!.zip"
set "UG_URLS="
if defined WNMMP_UPGRADE_URL set "UG_URLS="!WNMMP_UPGRADE_URL!""
set "UG_URLS=!UG_URLS! "https://ghproxy.net/!UG_RAWURL!" "https://ghfast.top/!UG_RAWURL!" "!UG_RAWURL!""
set "UG_FROMURL="
for %%u in (!UG_URLS!) do call :fetch "%%~u"
if not defined UG_FROMURL goto ug_getfail
set "MSG1=[升级] 包已就绪，来源 !UG_FROMURL!"
echo !MSG1!

REM ---- unpack, then locate the release tree that github nests one level ----
REM dir /b /s is used instead of a FOR /R because "for /r dir %%f in (name)"
REM emits one candidate path per directory whether or not that file exists, so
REM the first hit would be the scratch root itself and the release directory
REM would never be found. bin\download-rr.bat:183 looks up rr.exe the same way.
REM The trailing backslash %%~dpf leaves behind is cut off before the copy,
REM because a quoted path ending in a backslash makes robocopy merge its two
REM path arguments into one and then reject them.
set "UG_STEP=extract"
set "UG_TMPX=%TMP_DIR%\upgrade"
if exist "!UG_TMPX!" rmdir /s /q "!UG_TMPX!" >nul 2>&1
mkdir "!UG_TMPX!" >nul 2>&1
unzip -oqq "!UG_ZIP!" -d "!UG_TMPX!"
if errorlevel 1 goto ug_unzipfail
set "UG_SRC="
for /f "delims=" %%f in ('dir /b /s "!UG_TMPX!\install.bat" 2^>nul') do if not defined UG_SRC set "UG_SRC=%%~dpf"
if not defined UG_SRC goto ug_unzipfail
if "x!UG_SRC:~-1!"=="x\" set "UG_SRC=!UG_SRC:~0,-1!"
if not exist "!UG_SRC!\install.bat" goto ug_unzipfail

REM ---- write the release into the new directory ----
set "UG_STEP=install-dir"
robocopy "!UG_SRC!" "!UG_NEW!" /E /COPY:DAT /R:1 /W:1 /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 goto ug_copyfail
set "MSG1=[升级] 发布文件已写入 !UG_NEW!"
echo !MSG1!

REM ---- migrate per-install state, old config winning over shipped defaults ----
set "UG_STEP=migrate"
set "UG_MIGFAIL="
for %%d in (data\mysql data\mongodb etc www) do call :migrate "%%d"
if not exist "%TMP_DIR%\skipped.lst" goto ug_skip_done
if not exist "!UG_NEW!\tmp" mkdir "!UG_NEW!\tmp" >nul 2>&1
copy /y "%TMP_DIR%\skipped.lst" "!UG_NEW!\tmp\skipped.lst" >nul 2>&1
if errorlevel 1 set "UG_MIGFAIL=!UG_MIGFAIL! tmp\skipped.lst"
:ug_skip_done
if defined UG_MIGFAIL goto ug_migfail
set "UG_REWRITTEN="
for /f "usebackq delims=" %%n in (`powershell -NoProfile -ExecutionPolicy Bypass -File "bin\upgrade-paths.ps1" "%HOME_DIR%" "!UG_NEW!"`) do set "UG_REWRITTEN=%%n"
if exist "!UG_TMPX!" rmdir /s /q "!UG_TMPX!" >nul 2>&1
set "MSG1=[升级] 数据与配置已迁移完成"
echo !MSG1!
if not defined UG_REWRITTEN goto ug_handoff
set "MSG2=[升级] 配置里的旧安装路径改写了 !UG_REWRITTEN! 处"
echo !MSG2!

REM ---- carry the per-site directory junctions over ----
REM Only reached after the copy succeeded, so a half-migrated tree never gets
REM links pointing into the old install.
set "UG_STEP=links"
set "UG_LINKS="
set "UG_DEAD="
if not exist "bin\upgrade-links.ps1" goto ug_handoff
for /f "usebackq tokens=1,2" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "bin\upgrade-links.ps1" "%HOME_DIR%" "!UG_NEW!"`) do (set "UG_LINKS=%%a" & set "UG_DEAD=%%b")
if not defined UG_LINKS goto ug_handoff
set "MSG1=[升级] 站点的目录联接已重建 !UG_LINKS! 个"
echo !MSG1!
if "!UG_DEAD!"=="0" goto ug_handoff
set "MSG2=[升级] 其中 !UG_DEAD! 个的目标已经不存在：源码树挪过位置的，把站点 composer.json 里的 path 仓库改成新位置，再在站点目录跑 composer install。"
echo !MSG2!

REM ---- hand off ----
:ug_handoff
set "UG_STEP=done"
set "MSG1=[升级] 接下来都在新目录里做："
echo !MSG1!
>>"%UG_LOG%" echo %DATE% %TIME% !MSG1!
set "MSG2=[升级]   1 右键以管理员身份运行 install.bat"
echo !MSG2!
>>"%UG_LOG%" echo %DATE% %TIME% !MSG2!
set "MSG3=[升级]   2 需要开机自启：先在旧目录运行 uninstall_service.bat 释放 wnmmp-* 服务，再在新目录运行 install_service.bat"
echo !MSG3!
>>"%UG_LOG%" echo %DATE% %TIME% !MSG3!
set "MSG4=[升级]   3 start.bat 启动；站点、证书、数据库都已带过来"
echo !MSG4!
>>"%UG_LOG%" echo %DATE% %TIME% !MSG4!
set "MSG5=[升级] 回退：旧目录 %HOME_DIR% 一字未改，随时继续用它的 start.bat。"
echo !MSG5!
>>"%UG_LOG%" echo %DATE% %TIME% !MSG5!
set "MSG6=[升级] 若你改过 wnmmp.ini（例如 rr=），新目录用的是仓库那份，请对照旧目录补回去。"
echo !MSG6!
>>"%UG_LOG%" echo %DATE% %TIME% !MSG6!
>>"%UG_LOG%" echo %DATE% %TIME% [upgrade] ok !UG_LOCAL! -^> !UG_VER! into !UG_NEW!
exit /b 0

REM ===================== helper :running =====================
REM Args: 1=out flag. 1 means a wnmmp image is still up, which is a hard gate and
REM not a warning: a data directory that mysqld or mongod holds open copies into a
REM tree that will not start. A service with AppExit Restart respawns its process,
REM so the image list covers the services too. The names passed to the message
REM helper are ASCII on purpose: a CALL argument carrying CJK bytes is what makes
REM cmd.exe lose its place in a UTF-8 batch file.
:running
set "UG_RUNFLAG=0"
for %%i in (nginx.exe mysqld.exe mongod.exe php-cgi.exe rr.exe) do (
	tasklist /fi "IMAGENAME eq %%i" /nh 2>nul | findstr /i /c:"%%i" >nul 2>&1
	if not errorlevel 1 call :running_one "%%i"
)
set "%~1=!UG_RUNFLAG!"
goto :eof

:running_one
set "UG_RUNFLAG=1"
set "MSG1=[升级] 仍有 %~1 在运行"
echo !MSG1!
goto :eof

REM ===================== helper :port_left =====================
REM Args: 1=port. Reports a port that a wnmmp image still holds after the stop,
REM answered from the single netstat capture taken above.
:port_left
set "PB=0"
set "PPID="
set "PIMG="
set "PSVC=N/A"
call bin\port-util.bat :port_owner_snap "%UG_SNAP%" %~1 PB PPID PIMG PSVC
if not "!PB!"=="1" goto :eof
if /i not "!PIMG!"=="nginx.exe" if /i not "!PIMG!"=="mysqld.exe" if /i not "!PIMG!"=="mongod.exe" if /i not "!PIMG!"=="php-cgi.exe" if /i not "!PIMG!"=="rr.exe" goto :eof
set "UG_PORTMSG=[升级] 端口 %~1 仍被 !PIMG! [PID=!PPID! 服务=!PSVC!] 占用，先运行 stop.bat 再重跑。"
goto :eof

REM ===================== helper :fetch =====================
REM Args: 1=url. One archive candidate: wget resumes, unzip -tqq decides whether
REM the result is usable. A bad file is deleted so the next source starts from
REM scratch instead of appending onto a partial download.
REM
REM The bounded --timeout/--tries are not an optimization: wget defaults to a 900
REM second read timeout with 20 retries, so one mirror that accepts the connect
REM and then stalls held this step for longer than the whole download should
REM take. Two tries of 25 seconds per source is the worst case here.
:fetch
if defined UG_FROMURL goto :eof
set "UG_TRYURL=%~1"
wget.exe --no-hsts --hsts-file="%TMP_DIR%\.wget-hsts" --no-config --timeout=25 --tries=2 -c -O "!UG_ZIP!" "!UG_TRYURL!"
if not errorlevel 1 goto ug_test_archive
if exist "!UG_ZIP!" del "!UG_ZIP!" >nul 2>nul
goto :eof
:ug_test_archive
unzip -tqq "!UG_ZIP!" >nul 2>nul
if errorlevel 1 (
	if exist "!UG_ZIP!" del "!UG_ZIP!" >nul 2>nul
	goto :eof
)
set "UG_FROMURL=!UG_TRYURL!"
goto :eof

REM ===================== helper :migrate =====================
REM Args: 1=path relative to the install root. Absent means the component was
REM skipped at install time, which is not a failure. php_processes.conf is
REM regenerated by start.bat, so it is left to the new release.
REM /XJ keeps a composer path-repository junction out of the copy: robocopy
REM otherwise follows it and duplicates the whole source tree into the new site,
REM and returns 8 when the target is gone, which would read as a failed migrate.
REM bin\upgrade-links.ps1 makes the link again afterwards.
:migrate
if not exist "%HOME_DIR%\%~1" goto :eof
robocopy "%HOME_DIR%\%~1" "!UG_NEW!\%~1" /E /COPY:DAT /XJ /R:1 /W:1 /NFL /NDL /NJH /NJS /NP /XF php_processes.conf >nul
if errorlevel 8 set "UG_MIGFAIL=!UG_MIGFAIL! %~1"
goto :eof

REM ===================== failure exits =====================
REM Every failure stops before anything is written, or names the half-done
REM directory so it can be removed and the whole run repeated.
:ug_notinstalled
set "MSG1=[升级] 当前目录还没装好（缺 tmp\install.lock），请先运行 install.bat。"
echo !MSG1!
exit /b 1

:ug_noversion
set "MSG1=[升级] 当前目录没有 VERSION 文件，无法确定本机版本，因此不做升级。"
set "MSG2=[升级] 1.3.20 之前的安装包里没有这个文件。请从 https://github.com/xqkeji/wnmmp"
set "MSG3=[升级] 下载新版 zip 解压到一个新目录，在那目录里运行 install.bat，"
set "MSG4=[升级] 再把旧目录的 data\、etc\、www\ 复制过去。"
echo !MSG1!
echo !MSG2!
echo !MSG3!
echo !MSG4!
exit /b 1

:ug_nowget
set "MSG1=[升级] 缺 bin\wget.exe、bin\unzip.exe 或 bin\update-util.bat，无法下载发布包。"
set "MSG2=[升级] 这三个文件都随仓库跟踪；被本地删过就先恢复，或改用手动下载 zip 的方式升级。"
echo !MSG1!
echo !MSG2!
exit /b 1

:ug_latest
set "MSG1=[升级] 本机 !UG_LOCAL! 已是仓库最新版本，无需升级。"
echo !MSG1!
exit /b 0

:ug_same_dir
set "MSG1=[升级] 目标目录与当前安装目录相同（!UG_NEW!），不做任何改动。"
set "MSG2=[升级] 要重装同一个版本就换个目标版本号，或者直接在这个目录重跑 install.bat。"
echo !MSG1!
echo !MSG2!
exit /b 1

:ug_dir_taken
set "MSG1=[升级] 目标目录已存在：!UG_NEW!"
set "MSG2=[升级] 上一次升级没做完，或者版本撞名。确认它没在用之后删除该目录再重跑。"
echo !MSG1!
echo !MSG2!
exit /b 1

:ug_noremote
set "MSG1=[升级] 取不到仓库版本号（网络不可达或源返回了非版本内容），本次不升级。"
set "MSG2=[升级] 内网环境：set WNMMP_UPDATE_URL=指向 VERSION 文件的地址，或 set WNMMP_UPGRADE_VER=目标版本。"
echo !MSG1!
echo !MSG2!
exit /b 1

:ug_running
set "MSG1=[升级] 请先停止服务再升级：数据目录被占用时复制出来的是坏数据。"
set "MSG2=[升级] 运行 stop.bat；服务设了自动重启就用 services.msc 或 net stop 停掉。"
echo !MSG1!
echo !MSG2!
>>"%UG_LOG%" echo %DATE% %TIME% [upgrade] FAILED at !UG_STEP! processes running
exit /b 1

:ug_port_left
echo !UG_PORTMSG!
>>"%UG_LOG%" echo %DATE% %TIME% [upgrade] FAILED at !UG_STEP! port busy
exit /b 1

:ug_getfail
set "MSG1=[升级] 四个源都没拿到可用的 zip 包，未改动任何文件。"
set "MSG2=[升级] 可手动下载 https://github.com/xqkeji/wnmmp/archive/refs/tags/!UG_VER!.zip"
set "MSG3=[升级] 放到 !UG_ZIP! 后重跑，或用 WNMMP_UPGRADE_URL 指定你自己的镜像。"
echo !MSG1!
echo !MSG2!
echo !MSG3!
>>"%UG_LOG%" echo %DATE% %TIME% [upgrade] FAILED at !UG_STEP! download
exit /b 1

:ug_unzipfail
set "MSG1=[升级] zip 包解压失败或包里没有 install.bat，未改动任何文件。"
set "MSG2=[升级] 删除 !UG_ZIP! 后重跑会强制重新下载。"
echo !MSG1!
echo !MSG2!
>>"%UG_LOG%" echo %DATE% %TIME% [upgrade] FAILED at !UG_STEP! archive
exit /b 1

:ug_copyfail
set "MSG1=[升级] 复制发布文件到新目录失败（磁盘空间或权限）。"
set "MSG2=[升级] 旧目录未受影响；请删除半成品目录 !UG_NEW! 后重试。"
echo !MSG1!
echo !MSG2!
>>"%UG_LOG%" echo %DATE% %TIME% [upgrade] FAILED at !UG_STEP! copy release
exit /b 1

:ug_migfail
set "MSG1=[升级] 这些数据没复制完整：!UG_MIGFAIL!"
set "MSG2=[升级] 请检查磁盘空间与占用进程，删除 !UG_NEW! 后重跑；旧目录仍然完好。"
echo !MSG1!
echo !MSG2!
>>"%UG_LOG%" echo %DATE% %TIME% [upgrade] FAILED at !UG_STEP! migrate
exit /b 1
