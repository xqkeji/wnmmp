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
setlocal enabledelayedexpansion
REM ---- ANSI status colours (harmless if the console lacks VT support):
REM ---- C_OK=green(success) C_SKIP=red(skip/error) C_WARN=yellow(warning) C_RST=reset
set "C_OK=[92m"
set "C_SKIP=[91m"
set "C_WARN=[93m"
set "C_RST=[0m"
cd /d %~dp0

REM set variable
set "script_dir_with_slash=%~dp0"
set "HOME_DIR=%script_dir_with_slash:~0,-1%"
set PATH=C:\Windows\System32;%HOME_DIR%\bin;%HOME_DIR%\mongodb\bin;%HOME_DIR%\mysql\bin;%HOME_DIR%\php;%HOME_DIR%\nginx;%PATH%
set DATA_DIR=%HOME_DIR%\data
set CONFIG_DIR=%HOME_DIR%\etc
set LOGS_DIR=%HOME_DIR%\logs
set TMP_DIR=%HOME_DIR%\tmp
REM mingw32 wget resolves ~/.wgetrc and ~/.wget-hsts from HOME. When install.bat
REM is double-clicked (cmd.exe), HOME is usually unset and that '~' expansion
REM fails with "Invalid argument". Point HOME at our writable tmp dir so wget
REM never hits an invalid path. This is inherited by every call'd child script.
if not defined HOME set "HOME=%TMP_DIR%"
set DOWNLOAD_DIR=%TMP_DIR%\download
REM skipped-install record: each line is a component key (nginx / mysql / mongodb / php-cgi)
set "SKIP_FILE=%TMP_DIR%\skipped.lst"
REM the shipped config listens on 443, so a fresh install is probed on 443 too;
REM after bin\make-ssl.bat disable the sites are back on 80 and so is this probe.
call bin\ssl-util.bat :nginx_port NGINX_PORT

REM ---- admin (elevation) check: required to stop Windows services ----
REM net session needs admin; on non-admin it errors -> PC_ADMIN=0
net session >nul 2>&1
if errorlevel 1 ( set "PC_ADMIN=0" ) else ( set "PC_ADMIN=1" )

if exist "%TMP_DIR%\install.errors.log" del "%TMP_DIR%\install.errors.log"
echo === wnmmp install started %DATE% %TIME% === >> "%TMP_DIR%\install.progress.log"


REM find and stop service (so wnmmp's own running services free their ports first)
tasklist | findstr /i mongod.exe && taskkill /f /im mongod.exe
tasklist | findstr /i mysqld.exe && taskkill /f /im mysqld.exe
tasklist | findstr /i php-cgi.exe && taskkill /f /im php-cgi.exe
tasklist | findstr /i nginx.exe && taskkill /f /im nginx.exe


REM ============== PORT PRE-CHECK (detect already-running / installed services) ==============
set "MSG1=== 端口占用预检（检测 nginx/mysql/mongodb/php-cgi 是否已被占用）==="
echo !MSG1!
if "%WNMMP_SKIP_PORTCHECK%"=="1" (
	set "MSG1=[port] 已设置 WNMMP_SKIP_PORTCHECK=1，跳过端口预检"
	echo !MSG1!
	goto :portcheck_done
)
call :portcheck nginx !NGINX_PORT! "Nginx" SKIP_NGINX
call :portcheck mysql 3306 "MySQL" SKIP_MYSQL
call :portcheck mongodb 27017 "MongoDB" SKIP_MONGODB
call :portcheck_php_cgi SKIP_PHP_CGI
:portcheck_done


REM ============== VC++ RUNTIME ==============
REM What php.exe needs is the runtime registered under VC\Runtimes\X64, not a run
REM of the installer. When that key says installed, calling the exe only opens its
REM repair dialog and this script waits there for a click -- the one step an
REM unattended upgrade cannot answer. When it is missing, the same installer runs
REM with /install /quiet /norestart so nobody has to accept a page by hand.
REM 1638 means another version is registered and 3010 means installed but needs a
REM reboot; neither keeps php from starting, so only other codes are a warning.
set "VC_HAS="
for %%k in ("HKLM\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\X64" "HKLM\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\X64") do (
	reg query %%k /v Installed 2>nul | find "0x1" >nul 2>&1
	if not errorlevel 1 set "VC_HAS=1"
)
if not "x!VC_HAS!"=="x" (
	set "MSG1=[vc] 检测到系统已装 VC++ 运行库 x64，跳过 bin\VC_redist.x64.exe"
	echo !MSG1!
) else if not exist "bin\VC_redist.x64.exe" (
	set "MSG1=%C_WARN%[警告] 系统没有 VC++ 运行库 x64，且缺 bin\VC_redist.x64.exe，php 可能无法启动%C_RST%"
	echo !MSG1!
) else (
	set "MSG1=[vc] 未检测到 VC++ 运行库 x64，静默安装 bin\VC_redist.x64.exe（需要管理员权限）"
	echo !MSG1!
	"bin\VC_redist.x64.exe" /install /quiet /norestart
	set "VC_RC=!errorlevel!"
	set "MSG2=[vc] VC++ 运行库已安装（退出码 !VC_RC!）"
	if not "x!VC_RC!"=="x0" if not "x!VC_RC!"=="x1638" if not "x!VC_RC!"=="x3010" set "MSG2=%C_WARN%[警告] VC_redist 退出码 !VC_RC!，php 报缺少 vcruntime140.dll 时请手动运行 bin\VC_redist.x64.exe%C_RST%"
	echo !MSG2!
	>>"%TMP_DIR%\install.progress.log" echo %DATE% %TIME% [vc] VC_redist exit !VC_RC!
)
call "bin\download.bat"
set "MSG1=== 初始化数据库（MySQL / MongoDB）==="
echo !MSG1!
REM mongodb init (skip if mongodb was skipped)
if not "%SKIP_MONGODB%"=="1" call "bin\init-mongodb.bat"
REM mysql init (skip if mysql was skipped)
if not "%SKIP_MYSQL%"=="1" call "bin\init-mysql.bat"
copy nul %TMP_DIR%\install.lock > nul
REM The shipped config already listens on 443 and leaves 80 as a 301 to https;
REM what a fresh download still lacks is a certificate. bin\make-ssl.bat creates
REM the local CA for the current user and signs it for localhost / 127.0.0.1 /
REM ::1 / *.xqkeji.dev, then runs nginx -t. Without those files nginx cannot
REM start, so on failure that tool puts the sites back on 80 before exiting.
set "MSG1=== 签发 https 本地证书（站点出厂就是 443，80 只做 301 跳转）==="
echo !MSG1!
call "bin\make-ssl.bat"
if errorlevel 1 (
	set "MSG1=%C_WARN%[警告] https 未就绪，站点按上面的提示退回或留在 80；处理完后单独运行 bin\make-ssl.bat 即可切到 443%C_RST%"
	echo !MSG1!
	echo %DATE% %TIME% [https] make-ssl.bat did not enable https >> "%TMP_DIR%\install.progress.log"
) else (
	echo %DATE% %TIME% [https] enabled by install >> "%TMP_DIR%\install.progress.log"
)
set "MSG1=%C_OK%[√] 安装完成！%C_RST%"
echo !MSG1!
echo %DATE% %TIME% [bootstrap] vc-redist + downloads + init done >> "%TMP_DIR%\install.progress.log"
echo === wnmmp install complete %DATE% %TIME% === >> "%TMP_DIR%\install.progress.log"

REM ---- failure summary (if any component failed during download/install) ----
set "ERR_FILE=%TMP_DIR%\install.errors.log"
if exist "%ERR_FILE%" (
	for %%F in ("%ERR_FILE%") do set "ERR_SIZE=%%~zF"
	if !ERR_SIZE! gtr 0 (
		echo.
		echo **************************************************************
		set "MSG1=%C_WARN%* [警告] 以下组件在安装过程中下载/安装失败：%C_RST%"
		echo !MSG1!
		echo **************************************************************
		type "%ERR_FILE%"
		set "MSG1=* 可重新运行 install.bat 进行断点续传重试。"
		echo !MSG1!
		echo.
	)
)

REM ---- skipped-install summary ----
if exist "%SKIP_FILE%" (
	echo.
	echo ==============================================================
	set "MSG1=* [跳过安装记录] 本次以下组件未安装（端口被占用，用户选择跳过）："
	echo !MSG1!
	for /f "usebackq tokens=*" %%L in ("%SKIP_FILE%") do (
		set "MSG2=*   - %%L"
		echo !MSG2!
	)
	set "MSG1=* 说明：nginx / mysql / mongodb 跳过 = 不下载、不初始化、不注册服务；"
	set "MSG2=*       php-cgi 跳过 = 不注册 FastCGI 服务（PHP 运行时仍正常安装）。"
	set "MSG3=* 如需补装被跳过的组件：释放对应端口后，删除 tmp\skipped.lst 中对应行，"
	set "MSG4=* 再重新运行 install.bat 即可。"
	echo !MSG1!
	echo !MSG2!
	echo !MSG3!
	echo !MSG4!
	echo ==============================================================
)

echo Progress log: %TMP_DIR%\install.progress.log
REM clear variable
set HOME_DIR=
set PATH=

set "MSG1=%C_OK%[√] 安装完成。按任意键关闭本窗口...%C_RST%"
echo !MSG1!
pause >nul
goto :eof


REM ===================== helper :portcheck =====================
REM Args: %1=component key  %2=port  %3=display name  %4=output skip-flag var
:portcheck
set "PC_KEY=%~1"
set "PC_PORT=%~2"
set "PC_NAME=%~3"
set "PC_SKIPVAR=%~4"
set "%PC_SKIPVAR%=0"
REM honor a previously recorded skip (do not re-prompt on re-run)
if exist "%SKIP_FILE%" (
	findstr /x /i /c:"%PC_KEY%" "%SKIP_FILE%" >nul 2>&1
	if not errorlevel 1 (
		set "MSG1=%C_SKIP%[×] [skip] %PC_NAME% 已在跳过清单（tmp\skipped.lst），本次不安装/不检测%C_RST%"
		echo !MSG1!
		set "%PC_SKIPVAR%=1"
		goto :eof
	)
)
REM is the port occupied by a LISTENING process? capture the owning PID.
set "PC_BUSY=0"
set "PC_PID="
for /f "tokens=*" %%L in ('netstat -ano 2^>nul ^| findstr /c:":%PC_PORT% " ^| findstr "LISTENING"') do (
	set "PC_BUSY=1"
	for /f "tokens=5" %%P in ("%%L") do set "PC_PID=%%P"
)
if "%PC_BUSY%"=="0" (
	set "MSG1=[port] %PC_NAME% 端口 %PC_PORT% 空闲，可继续安装"
	echo !MSG1!
	goto :eof
)
REM ---- port busy: reverse-lookup owner image + service; decide if it is ours ----
set "PC_IMG="
set "PC_SVC=N/A"
call :pid_lookup "%PC_PID%" PC_IMG PC_SVC
set "PC_SVC=!PC_SVC:Services: =!"
REM tasklist writes its output in the SYSTEM ANSI code page (936 on Chinese
REM Windows), NOT the 65001 page we switched to. When a process hosts no
REM service, column 3 is that page's bytes for the N/A marker, which are
REM invalid UTF-8 here and echo back as garbage. Service names are plain
REM ASCII, so anything outside the safe set is reported as N/A instead.
if not defined PC_SVC set "PC_SVC=N/A"
if not "!PC_SVC!"=="N/A" (
	> "%TMP_DIR%\pc_svc.txt" echo(!PC_SVC!
	findstr /r "^[a-zA-Z0-9_.,-][a-zA-Z0-9_.,-]*$" "%TMP_DIR%\pc_svc.txt" >nul 2>&1
	if errorlevel 1 set "PC_SVC=N/A"
)
if /i "!PC_IMG!"=="nginx.exe" ( set "PC_OURS=1" ) else ( set "PC_OURS=0" )
if /i "!PC_IMG!"=="mysqld.exe" set "PC_OURS=1"
if /i "!PC_IMG!"=="mongod.exe" set "PC_OURS=1"
if /i "!PC_IMG!"=="php-cgi.exe" set "PC_OURS=1"
if "!PC_OURS!"=="1" (
	set "MSG1=%C_WARN%[port] !PC_NAME! 端口被 wnmmp 自身组件占用（!PC_IMG! PID=!PC_PID!, 服务=!PC_SVC!）%C_RST%"
	echo !MSG1!
	if "!PC_ADMIN!"=="1" (
		if not "!PC_SVC!"=="N/A" (
			for /f "tokens=1 delims=," %%s in ("!PC_SVC!") do (
				set "MSG1=[port] 尝试停止服务 %%s ..."
				echo !MSG1!
				net stop "%%s" /y >nul 2>&1
			)
		)
		taskkill /f /pid !PC_PID! >nul 2>&1
	) else (
		set "MSG1=[port] 非管理员权限，尝试结束进程 PID=!PC_PID! ..."
		echo !MSG1!
		taskkill /f /pid !PC_PID! >nul 2>&1
	)
	REM re-check whether the port is now free
	set "PC_BUSY=0"
	for /f "tokens=*" %%L in ('netstat -ano 2^>nul ^| findstr /c:":%PC_PORT% " ^| findstr "LISTENING"') do set "PC_BUSY=1"
	if "!PC_BUSY!"=="0" (
		set "MSG1=[port] !PC_NAME! 端口 !PC_PORT! 已释放，继续安装"
		echo !MSG1!
		goto :eof
	)
	set "MSG1=%C_WARN%[port] 自动释放失败（服务可能设了自动重启或权限不足），转为手动处理。%C_RST%"
	echo !MSG1!
)
echo.
echo **************************************************************
set "MSG1=%C_WARN%* [警告] !PC_NAME! 的端口 !PC_PORT! 已被占用！%C_RST%"
echo !MSG1!
REM PC_IMG/PC_PID/PC_SVC/PC_OURS all derive from tasklist or decisions and are
REM NOT under our control. Interpolating them with %var% would expand at PARSE
REM time, so any quote / paren / ampersand in the value would break the block
REM and make cmd treat the tail of a line as a new command. !var! expands at
REM RUN time, after parsing, so it cannot do that. The whole port-busy section
REM therefore uses !var! everywhere a tasklist-derived/decision value is echoed
REM or branched on -- including the ( ... ) block at :portcheck and this block.
set "MSG1=* 占用者：!PC_IMG!，PID=!PC_PID!，服务=!PC_SVC!"
echo !MSG1!
if "!PC_OURS!"=="1" (
	set "MSG1=* 属于 wnmmp 自身组件，可安全停止。"
	echo !MSG1!
) else (
	set "MSG1=* 非 wnmmp 组件，安装程序不会自动停止它，以免误停你依赖的关键服务，例如 IIS、SQL Server 等。"
	echo !MSG1!
)
set "MSG1=* 建议：在 Windows 服务 services.msc 中找到上述服务/进程并停止，再运行 install.bat。"
echo !MSG1!
echo **************************************************************
set "MSG1=请选择 [A] 中止安装稍后手动处理  或  [S] 跳过 !PC_NAME! 安装："
echo !MSG1!
choice /C AS /N
if errorlevel 2 (
	echo %DATE% %TIME% [skip] !PC_NAME! 安装被用户跳过（端口 !PC_PORT! 被占用） >> "%TMP_DIR%\install.progress.log"
	>>"%SKIP_FILE%" echo %PC_KEY%
	set "MSG1=%C_SKIP%[×] [skip] 已记录：跳过 %PC_NAME% 安装（详见 tmp\skipped.lst）%C_RST%"
	echo !MSG1!
	set "%PC_SKIPVAR%=1"
	goto :eof
)
set "MSG1=%C_SKIP%[错误] 安装已中止。请处理端口 %PC_PORT% 占用后，重新运行 install.bat。%C_RST%"
echo !MSG1!
echo %DATE% %TIME% [port-check] ABORTED: !PC_NAME! port !PC_PORT! occupied >> "%TMP_DIR%\install.progress.log"
set "MSG1=%C_SKIP%安装已中止。按任意键关闭本窗口...%C_RST%"
echo !MSG1!
pause >nul
exit
goto :eof

REM ===================== helper :pid_lookup =====================
REM Args: %1=PID  %2=out image-var  %3=out service-var
REM Sets %2=<image.exe>; %3="Services: <svc>" or "N/A"
:pid_lookup
set "%~2="
set "%~3=N/A"
REM tokens=1,2* and not 1,3: the service column may itself contain commas
REM (e.g. "svchost.exe","1780","BrokerInfrastructure,DcomLaunch,PlugPlay"),
REM so field 3 must be captured as *rest of line* into %%c. With tokens=1,3
REM only %%a/%%b are allocated and the column is chopped at the first comma.
for /f "tokens=1,2* delims=," %%a in ('tasklist /svc /fi "PID eq %~1" /fo csv /nh 2^>nul') do (
	set "%~2=%%~a"
	set "%~3=%%~c"
)
goto :eof


REM ===================== helper :portcheck_php_cgi =====================
REM Args: %1=output skip-flag var
REM php-cgi runs PHP_CGI_PROCESSES instances on consecutive ports (see
REM etc\php\php-cgi.conf), so probing 9000 alone is not enough -- every
REM instance port is checked. The skipped.lst key stays the single component
REM key "php-cgi", because start.bat / stop.bat / install_service.bat gate the
REM whole component on that one line, so a skipped instance skips php-cgi.
:portcheck_php_cgi
set "PC_SKIPVAR=%~1"
set "%PC_SKIPVAR%=0"
if not exist "%SKIP_FILE%" goto :pc_php_scan
findstr /x /i /c:"php-cgi" "%SKIP_FILE%" >nul 2>&1
if errorlevel 1 goto :pc_php_scan
set "MSG1=%C_SKIP%[×] [skip] PHP-CGI 已在跳过清单（tmp\skipped.lst），本次不安装/不检测%C_RST%"
echo !MSG1!
set "%PC_SKIPVAR%=1"
goto :eof
:pc_php_scan
call bin\php-cgi-util.bat :load
for /L %%i in (1,1,!PHP_CGI_PROCESSES!) do call :pc_php_cgi_one "%%i"
goto :eof

REM Args: 1=instance index. One :portcheck call per instance port. Once the
REM component is skipped the remaining ports are not probed -- a skip is a
REM whole-component decision, so asking again would only repeat the answer.
:pc_php_cgi_one
set "PC_SKIPPED=!%PC_SKIPVAR%!"
if "!PC_SKIPPED!"=="1" goto :eof
set /a "PCGI_PORT=PHP_CGI_PORT+%~1-1"
call :portcheck php-cgi "!PCGI_PORT!" "PHP-CGI #%~1" "!PC_SKIPVAR!"
set "PC_SKIPPED=!%PC_SKIPVAR%!"
if not "!PC_SKIPPED!"=="1" goto :eof
set "MSG1=[port] PHP-CGI 组件已整体跳过，不再检查其余实例端口。"
echo !MSG1!
goto :eof


