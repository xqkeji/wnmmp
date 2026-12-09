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

REM ===================== 管理员权限检查 =====================
net session >nul 2>&1
if %errorlevel% neq 0 (
	echo.
	set "MSG1=%C_WARN%[警告] 安装/注册 Windows 服务需要管理员权限！%C_RST%"
	echo !MSG1!
	set "MSG1=请右键单击 install_service.bat，选择以管理员身份运行。"
	echo !MSG1!
	echo.
	set "MSG1=按任意键关闭本窗口..."
	echo !MSG1!
	pause >nul
	exit /b 1
)

set "script_dir_with_slash=%~dp0"
set "HOME_DIR=%script_dir_with_slash:~0,-1%"
set PATH=C:\Windows\System32;%HOME_DIR%\bin;%HOME_DIR%\mongodb\bin;%HOME_DIR%\mysql\bin;%HOME_DIR%\php;%HOME_DIR%\nginx;%PATH%
set DATA_DIR=%HOME_DIR%\data
set CONFIG_DIR=%HOME_DIR%\etc
set LOGS_DIR=%HOME_DIR%\logs
set TMP_DIR=!HOME_DIR!\tmp
set INSTALL_FILE=%TMP_DIR%\install.lock
REM skipped-install record (each line: nginx / mysql / mongodb / php-cgi)
set "SKIP_FILE=%TMP_DIR%\skipped.lst"

REM ---- 预检：确认本脚本所在目录是真正完成安装的目录 ----
REM 常见误操作：在源码目录（尚未下载组件）里直接运行本脚本，会把服务注册到
REM 不存在的路径，表现为"安装成功但启动失败：Unexpected status SERVICE_STOPPED"。
REM 这里统计缺失的组件数，只有四个全缺才判定为目录不对（避免误伤被跳过的组件）。
set "PC_MISS=0"
if not exist "%HOME_DIR%\nginx\nginx.exe" set /a "PC_MISS+=1"
if not exist "%HOME_DIR%\mongodb\bin\mongod.exe" set /a "PC_MISS+=1"
if not exist "%HOME_DIR%\mysql\bin\mysqld.exe" set /a "PC_MISS+=1"
if not exist "%HOME_DIR%\php\php-cgi.exe" set /a "PC_MISS+=1"
if !PC_MISS! equ 4 (
	echo.
	echo **************************************************************
	set "MSG1=* %C_SKIP%[错误] 当前目录不是有效的 wnmmp 安装目录！%C_RST%"
	set "MSG2=* 四个组件程序 nginx / mongod / mysqld / php-cgi 均未找到，"
	set "MSG3=* 说明组件尚未下载，或你运行的是源码目录而不是安装目录。"
	set "MSG4=* 当前目录：%HOME_DIR%"
	set "MSG5=* 请先在目标目录运行 install.bat 完成安装，或切换到已安装的目录"
	set "MSG6=* 后，再右键以管理员身份运行本脚本。"
	echo !MSG1!
	echo !MSG2!
	echo !MSG3!
	echo !MSG4!
	echo !MSG5!
	echo !MSG6!
	echo **************************************************************
	echo.
	pause
	exit /b 1
)

set "NSSM_PATH=%HOME_DIR%\bin\nssm.exe"

if exist !INSTALL_FILE! (

	if not exist "%NSSM_PATH%" (
		set "MSG1=%C_SKIP%[错误] 未找到 nssm.exe%C_RST%"
		echo !MSG1!
		set "MSG1=按任意键关闭本窗口..."
		echo !MSG1!
		pause >nul
		exit /b 1
	)

	REM ---- 汇总将要注册的组件（依据 skipped.lst）----
	REM RoadRunner sites are keyed by project name instead of by component, so
	REM their list comes from the conf.d marks and is read once here; it is what
	REM :install_rr_services registers below.
	set "RR_SITES="
	call "bin\rr-util.bat" :sites RR_SITES
	echo ==============================================================
	set "MSG1=将要安装/注册以下 WNMMP 服务（已记录在跳过清单中的组件不会被处理）："
	echo !MSG1!
	for %%K in (nginx mongodb mysql php-cgi) do (
		findstr /x /i /c:"%%K" "%SKIP_FILE%" >nul 2>&1
		if errorlevel 1 (
			set "MSG1=- %%K  将安装"
			echo !MSG1!
		) else (
			set "MSG1=- %%K  跳过（已在 tmp\skipped.lst）"
			echo !MSG1!
		)
	)
	if defined RR_SITES (
		set "MSG1=- rr    将注册（conf.d 登记的站点：!RR_SITES!）"
		echo !MSG1!
	)
	echo ==============================================================

	REM ---- nginx ----
	findstr /x /i /c:"nginx" "%SKIP_FILE%" >nul 2>&1
	if not errorlevel 1 (
		set "MSG1=%C_SKIP%[×] [skip] nginx：已在跳过清单，不注册服务%C_RST%"
		echo !MSG1!
	) else (
		call "bin\service-nginx.bat"
		call :check_svc_started "wnmmp-nginx" "Nginx"
	)

	REM ---- mongodb ----
	findstr /x /i /c:"mongodb" "%SKIP_FILE%" >nul 2>&1
	if not errorlevel 1 (
		set "MSG1=%C_SKIP%[×] [skip] mongodb：已在跳过清单，不注册服务%C_RST%"
		echo !MSG1!
	) else (
		call "bin\service-mongodb.bat"
		call :check_svc_started "wnmmp-mongodb" "MongoDB"
	)

	REM ---- mysql ----
	findstr /x /i /c:"mysql" "%SKIP_FILE%" >nul 2>&1
	if not errorlevel 1 (
		set "MSG1=%C_SKIP%[×] [skip] mysql：已在跳过清单，不注册服务%C_RST%"
		echo !MSG1!
	) else (
		call "bin\service-mysql.bat"
		call :check_svc_started "wnmmp-mysql" "MySQL"
	)

	REM ---- php-cgi ----
	findstr /x /i /c:"php-cgi" "%SKIP_FILE%" >nul 2>&1
	if not errorlevel 1 (
		set "MSG1=%C_SKIP%[×] [skip] php-cgi：已在跳过清单，不注册服务%C_RST%"
		echo !MSG1!
	) else (
		call :install_php_cgi
	)

	REM ---- RoadRunner 站点（可选 PHP 后端）----
	call :install_rr_services

	set "MSG1=%C_OK%[√] 所有 wnmmp 服务已安装完成。%C_RST%"
	echo !MSG1!
	set "MSG1=可在 Windows 服务面板（services.msc）中查看和管理这些服务。"
	echo !MSG1!

	set HOME_DIR=
	set PATH=
	set "MSG1=按任意键关闭本窗口..."
	echo !MSG1!
	pause >nul

) else (
    set "MSG1=请先运行 install.bat！"
	echo !MSG1!
	set "MSG1=按任意键关闭本窗口..."
	echo !MSG1!
	pause >nul
)
goto :eof

REM ===================== helper :check_svc_started =====================
REM Args: 1=service name  2=display name
REM Check if the service started successfully after installation.
:check_svc_started
set "SVC_NAME=%~1"
set "SVC_DISP=%~2"
set "MSG1=正在检查 !SVC_DISP! 服务状态..."
echo !MSG1!
timeout /t 2 /nobreak >nul
REM Cleared first: the loop below checks one service after another, and a
REM service that is not registered leaves the previous state in place.
set "SVC_STATE=UNKNOWN"
for /f "tokens=3" %%s in ('sc query "!SVC_NAME!" ^| findstr /i "STATE"') do set "SVC_STATE=%%s"
if /i "!SVC_STATE!"=="RUNNING" (
	set "MSG1=%C_OK%[√] !SVC_DISP! 服务已成功启动%C_RST%"
	echo !MSG1!
) else (
	set "MSG1=%C_WARN%[警告] !SVC_DISP! 服务启动失败或状态异常（当前状态：!SVC_STATE!）%C_RST%"
	echo !MSG1!
	set "MSG2=请检查日志文件或使用 services.msc 查看详细信息"
	echo !MSG2!
)
goto :eof

REM ===================== helper :install_php_cgi =====================
REM One Windows service per php-cgi process: wnmmp-php-cgi-i listens on
REM PHP_CGI_PORT+i-1, so the process count also decides how many services are
REM registered. The count comes from etc\php\php-cgi.conf and the nginx
REM upstream list is rebuilt from it here, so a changed count is picked up at
REM the next start.
:install_php_cgi
call bin\php-cgi-util.bat :load
call bin\php-cgi-util.bat :gen_nginx
call "bin\service-php-cgi.bat"
for /L %%i in (1,1,%PHP_CGI_PROCESSES%) do call :check_php_cgi_one "%%i"
goto :eof

REM Args: 1=instance index.
:check_php_cgi_one
set "PCGI_SVC=wnmmp-php-cgi-%~1"
set "PCGI_DISP=PHP-CGI #%~1"
call :check_svc_started "%PCGI_SVC%" "%PCGI_DISP%"
goto :eof

REM ===================== helper :install_rr_services =====================
REM One Windows service per site marked "# PHP backend: rr ..." in
REM etc\nginx\conf.d, because one RoadRunner process owns exactly one http pool
REM and cannot serve two projects. The marks are the registry: a site whose vhost
REM was deleted is not registered again, and a site whose .rr.yaml / psr-worker.php
REM / rr.exe is missing is reported instead of registered (bin\rr-util.bat
REM :install_service refuses, so a service that could only fail at boot is never
REM created). When wnmmp.ini has no rr= line there are no marks and nothing runs.
:install_rr_services
if not defined RR_SITES call "bin\rr-util.bat" :sites RR_SITES
if not defined RR_SITES goto :eof
for %%s in (!RR_SITES!) do call :install_rr_one "%%s"
goto :eof

REM Args: 1=site name.
:install_rr_one
set "RR_SITE=%~1"
set "RR_SVC=wnmmp-rr-%RR_SITE%"
call "bin\rr-util.bat" :install_service "%RR_SITE%"
if errorlevel 1 goto :install_rr_failed
call :check_svc_started "%RR_SVC%" "RoadRunner %RR_SITE%"
goto :eof

REM Args: none. The site still works through start.bat; only the boot-time
REM autostart is missing, so this is a warning and never an aborted run.
:install_rr_failed
set "MSG1=%C_WARN%[警告] wnmmp-rr-%RR_SITE% 注册或启动失败：rr.exe、php.exe、.rr.yaml、psr-worker.php 或端口登记有一不满足。%C_RST%"
set "MSG2=[提示] 该站点仍可用 start.bat 启动；排查见 bin\rr-util.bat 与 logs\rr\ 目录。"
echo !MSG1!
echo !MSG2!
goto :eof


