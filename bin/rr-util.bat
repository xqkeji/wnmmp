@echo off
set "_RR_LABEL=%~1"
if not defined _RR_LABEL goto :eof
shift /1
goto %_RR_LABEL%
REM -------------------------------------------------------------
REM WNMMP shared RoadRunner helper (optional PHP backend).
REM
REM Keep this file 100% ASCII and DO NOT add setlocal. It is CALLed
REM from inside parenthesized blocks and returns its answers through
REM caller-named out-vars -- same contract as bin\port-util.bat.
REM
REM Prerequisite: the caller runs setlocal enabledelayedexpansion and
REM has HOME_DIR pointing at the wnmmp root. Call :init first once per
REM script; every other entry point calls it on demand.
REM
REM WHERE THE STATE LIVES
REM There is no registry file. Each site's own
REM etc\nginx\conf.d\<site>.conf carries one machine-readable comment,
REM written by bin\add-site.bat and never by hand:
REM
REM   # PHP backend: rr http=127.0.0.1:8081 rpc=tcp://127.0.0.1:8181 dir=F:\wnmmp\www\<site>
REM
REM http / rpc are the addresses this site's rr process listens on and
REM dir is the PROJECT ROOT (the folder holding .rr.yaml and
REM psr-worker.php, one level above the nginx root). A conf without
REM that line is a plain php-cgi site. Because the mark sits in the
REM vhost, deleting a site with nginx -s reload + del of the conf also
REM deletes its backend registration -- nothing can be left orphaned.
REM
REM ONE PROCESS PER SITE
REM RoadRunner binds a single http pool per process (the http plugin is
REM instantiated once), so a machine with 3 rr sites runs 3 rr.exe
REM processes. Two of them cannot share an rpc listen address either:
REM rr exits with "bind: Only one usage of each socket address". Hence
REM http comes from the 8080-8099 pool and rpc is always http+100, so
REM one allocation decides both and the two ranges never overlap.
REM
REM WHAT WNMMP SUPPLIES AND WHAT THE PROJECT OWNS
REM .rr.yaml and psr-worker.php come with the project skeleton (fast-admin);
REM no wnmmp script writes or edits either one. The environment contributes the
REM five variables .rr.yaml substitutes as ${VAR:-default} (defaults are the
REM container form, so the same file runs in dnmmp unchanged) -- see :env.
REM Measured with rr 3.3.2 on Windows 11 while writing this:
REM   * ${VAR:-default} expands identically on Windows;
REM   * rpc.listen accepts unix:// here too, but a socket file left behind by a
REM     killed rr makes the next start fail, so a tcp address is used instead;
REM   * two rr processes cannot share tcp://127.0.0.1:6001 (rr exits with
REM     "bind: Only one usage of each socket address"), hence the per-site pair;
REM   * server.command is split on spaces with the quotes kept, so every path in
REM     RR_COMMAND goes through :spath (8.3 short names) before it is used.
REM
REM Usage:
REM   call bin\rr-util.bat :init
REM       exports RR_DIR RR_EXE RR_PHP RR_CONFD RR_LOGD RR_MARK
REM       RR_SVC_PREFIX RR_PORT_START RR_PORT_END RR_RPC_GAP
REM   call bin\rr-util.bat :sites OUT
REM       OUT = space separated site names marked as rr (empty if none)
REM   call bin\rr-util.bat :backend SITE OUT
REM       OUT = rr | fcgi
REM   call bin\rr-util.bat :field SITE KEY OUT
REM       KEY = http | rpc | dir
REM   call bin\rr-util.bat :mark SITE OUT
REM       OUT = the whole mark line (empty when unmarked)
REM   call bin\rr-util.bat :free_pair OUT_HTTP OUT_RPC
REM       first port pair whose http, rpc and ledger entries are all
REM       free; both out-vars stay empty when 8080-8099 is exhausted
REM   call bin\rr-util.bat :env SITE
REM       exports RR_ADDRESS RR_RPC_LISTEN RR_UPLOADS_DIR RR_COMMAND
REM       XQ_TRUSTED_PROXIES (the five keys the project's .rr.yaml reads)
REM       plus RR_ROOT RR_YAML RR_WORKER RR_LOG RR_SVC_LOG RR_BAD RR_OK
REM   call bin\rr-util.bat :spath PATH OUT_SHORT OUT_BAD
REM       space-free form of PATH through the 8.3 short names; OUT_BAD=1
REM       when even the short form still contains a space
REM   call bin\rr-util.bat :service_name SITE OUT
REM       OUT = wnmmp-rr-<site>
REM   call bin\rr-util.bat :install_service SITE
REM       registers and starts the service (needs admin)
REM   call bin\rr-util.bat :remove_service SITE
REM       stops and unregisters it; silent when it does not exist
REM   call bin\rr-util.bat :running OUT
REM       OUT = number of rr.exe processes on the machine
REM -------------------------------------------------------------

REM ===================== helper :init =====================
:init
if defined RR_CONFD goto :eof
if not defined HOME_DIR (
	for %%i in ("%~dp0..") do set "HOME_DIR=%%~fi"
)
set "RR_UTIL_DIR=%~dp0"
if not exist "%RR_UTIL_DIR%port-util.bat" set "RR_UTIL_DIR=bin\"
set "RR_DIR=%HOME_DIR%\rr"
set "RR_EXE=%RR_DIR%\rr.exe"
set "RR_PHP=%HOME_DIR%\php\php.exe"
set "RR_NSSM=%HOME_DIR%\bin\nssm.exe"
set "RR_CONFD=%HOME_DIR%\etc\nginx\conf.d"
set "RR_LOGD=%HOME_DIR%\logs\rr"
set "RR_SVC_PREFIX=wnmmp-rr-"
set "RR_PORT_START=8080"
set "RR_PORT_END=8099"
set "RR_RPC_GAP=100"
set "RR_MARK=# PHP backend: rr"
goto :eof

REM ===================== helper :parse =====================
REM Args: 1=site. Internal. Fills _RR_KIND _RR_HTTP _RR_RPC _RR_DIR from
REM the mark line of that site's vhost. A conf that exists but carries no
REM mark is reported as fcgi, which is what every wnmmp site is by default.
:parse
set "_RR_KIND=fcgi"
set "_RR_HTTP="
set "_RR_RPC="
set "_RR_DIR="
set "_RR_LINE="
set "_RR_FILE=%RR_CONFD%\%~1.conf"
if not exist "%_RR_FILE%" goto :eof
for /f "usebackq delims=" %%L in (`findstr /r /c:"^# PHP backend: " "%_RR_FILE%" 2^>nul`) do set "_RR_LINE=%%L"
if not defined _RR_LINE goto :eof
REM tokens 4,5,6 and the rest: the dir is the LAST field so a project root
REM containing spaces survives (default delims would otherwise split it).
REM usebackq is deliberately NOT used here: with it, a quoted argument is read
REM as a FILE name, and this one is the text of the mark line.
for /f "tokens=4,5,6,*" %%a in ("!_RR_LINE!") do (
	set "_RR_KIND=%%a"
	set "_RR_H=%%b"
	set "_RR_R=%%c"
	set "_RR_D=%%d"
)
if /i not "!_RR_KIND!"=="rr" set "_RR_KIND=fcgi"
if "!_RR_H:~0,5!"=="http=" set "_RR_HTTP=!_RR_H:~5!"
if "!_RR_R:~0,4!"=="rpc=" set "_RR_RPC=!_RR_R:~4!"
if "!_RR_D:~0,4!"=="dir=" set "_RR_DIR=!_RR_D:~4!"
goto :eof

REM ===================== helper :sites =====================
REM Args: 1=out var. Site names = conf.d files carrying the rr mark.
:sites
call :init
set "%~1="
if not exist "%RR_CONFD%" goto :eof
for /f "usebackq delims=" %%f in (`findstr /m /r /c:"^# PHP backend: rr " "%RR_CONFD%\*.conf" 2^>nul`) do (
	set "_RR_N=%%~nf"
	set "%~1=!%~1! !_RR_N!"
)
goto :eof

REM ===================== helper :backend =====================
REM Args: 1=site  2=out var.
:backend
call :init
call :parse "%~1"
set "%~2=!_RR_KIND!"
goto :eof

REM ===================== helper :field =====================
REM Args: 1=site  2=key (http|rpc|dir)  3=out var.
:field
call :init
call :parse "%~1"
set "%~3="
if /i "%~2"=="http" set "%~3=!_RR_HTTP!"
if /i "%~2"=="rpc" set "%~3=!_RR_RPC!"
if /i "%~2"=="dir" set "%~3=!_RR_DIR!"
goto :eof

REM ===================== helper :mark =====================
REM Args: 1=site  2=out var.
:mark
call :init
set "%~2="
set "_RR_FILE=%RR_CONFD%\%~1.conf"
if not exist "%_RR_FILE%" goto :eof
for /f "usebackq delims=" %%L in (`findstr /r /c:"^# PHP backend: " "%_RR_FILE%" 2^>nul`) do set "%~2=%%L"
goto :eof

REM ===================== helper :free_pair =====================
REM Args: 1=out http port  2=out rpc port.
REM One netstat capture answers the whole scan (cmd.exe pays a new process
REM per netstat), then every candidate pair is checked against the capture
REM AND against the addresses already promised to a site in conf.d - a site
REM whose rr is stopped holds no port but still owns its numbers.
:free_pair
call :init
set "%~1="
set "%~2="
if defined TMP_DIR ( set "_RR_SNAP=%TMP_DIR%\rr-ports.lst" ) else ( set "_RR_SNAP=%TEMP%\wnmmp-rr-ports.lst" )
netstat -ano 2>nul | findstr "LISTENING" > "!_RR_SNAP!" 2>nul
call :sites RR_USED_SITES
set "_RR_P=%RR_PORT_START%"
:free_pair_loop
set /a "_RR_Q=_RR_P+RR_RPC_GAP"
call :pair_free !_RR_P! !_RR_Q! _RR_OKP
if "!_RR_OKP!"=="1" (
	set "%~1=!_RR_P!"
	set "%~2=!_RR_Q!"
	goto :free_pair_done
)
set /a "_RR_P+=1"
if !_RR_P! leq %RR_PORT_END% goto :free_pair_loop
:free_pair_done
del "!_RR_SNAP!" >nul 2>&1
goto :eof

REM ===================== helper :pair_free =====================
REM Args: 1=http port  2=rpc port  3=out var (1 free, 0 taken).
REM The ledger comparison uses the canonical address the script itself
REM writes; a hand-written address is only caught by the live netstat
REM check, which is why add-site.bat never edits another site's conf.
:pair_free
set "%~3=1"
set "_RR_B=0"
set "_RR_PID="
set "_RR_IMG="
set "_RR_SVC=N/A"
call "%RR_UTIL_DIR%port-util.bat" :port_owner_snap "!_RR_SNAP!" %~1 _RR_B _RR_PID _RR_IMG _RR_SVC
if "!_RR_B!"=="1" set "%~3=0"
if not "!%~3!"=="1" goto :eof
set "_RR_B=0"
set "_RR_PID="
set "_RR_IMG="
set "_RR_SVC=N/A"
call "%RR_UTIL_DIR%port-util.bat" :port_owner_snap "!_RR_SNAP!" %~2 _RR_B _RR_PID _RR_IMG _RR_SVC
if "!_RR_B!"=="1" set "%~3=0"
if not "!%~3!"=="1" goto :eof
for %%s in (!RR_USED_SITES!) do (
	call :parse "%%s"
	for /f "delims=: tokens=2" %%p in ("!_RR_HTTP!") do if "%%p"=="%~1" set "%~3=0"
	for /f "delims=: tokens=3" %%p in ("!_RR_RPC!") do if "%%p"=="%~2" set "%~3=0"
)
goto :eof

REM ===================== helper :env =====================
REM Args: 1=site. Exports exactly the keys the project's .rr.yaml reads as
REM ${VAR:-default}; the defaults are the container form, so a host run has
REM to set all five. RR_OK=0 means something this site needs is missing and
REM rr would fail at start, so the caller must not start it.
:env
call :init
call :parse "%~1"
set "RR_OK=1"
set "RR_SITE=%~1"
set "RR_ROOT=!_RR_DIR!"
set "RR_YAML=!_RR_DIR!\.rr.yaml"
set "RR_WORKER=!_RR_DIR!\psr-worker.php"
set "RR_ADDRESS=!_RR_HTTP!"
set "RR_RPC_LISTEN=!_RR_RPC!"
set "RR_UPLOADS_DIR=!_RR_DIR!\runtime\rr-uploads"
set "XQ_TRUSTED_PROXIES=127.0.0.1/32"
REM rr's own console log, for nssm only (nssm quotes what it hands CreateProcess,
REM so this one may live under a spaced path, unlike RR_COMMAND's arguments).
set "RR_SVC_LOG=%RR_LOGD%\%~1.log"
if not "!_RR_KIND!"=="rr" set "RR_OK=0"
if not exist "%RR_EXE%" set "RR_OK=0"
if not exist "%RR_PHP%" set "RR_OK=0"
if not defined RR_ADDRESS set "RR_OK=0"
if not defined RR_RPC_LISTEN set "RR_OK=0"
REM the .rr.yaml test also proves the site dir itself, so neither is checked
REM twice; a project without psr-worker.php is an old skeleton and rr would
REM only say "exit status 1" about it.
if not exist "!RR_YAML!" set "RR_OK=0"
if not exist "!RR_WORKER!" set "RR_OK=0"
if not "!RR_OK!"=="1" goto :eof
REM The site is complete, so this is where its directories appear: rr does not
REM create the multipart temp dir and the per-site PHP error log needs a home.
if not exist "%RR_LOGD%" md "%RR_LOGD%" >nul 2>&1
if not exist "!RR_UPLOADS_DIR!" md "!RR_UPLOADS_DIR!" >nul 2>&1
REM RR_COMMAND IS SPLIT ON PLAIN SPACES BY ROADRUNNER AND THE QUOTES STAY: a
REM value starting with a quoted "F:\p hp\php.exe" makes rr exec the token
REM "F:\p" (measured with rr 3.3.2), so no path may contain a space. :spath swaps in the
REM 8.3 short form; RR_BAD=1 means even that still holds a space, i.e. short
REM name generation is off on this volume, and the site stays on php-cgi.
call :spath "%RR_PHP%" RR_PHP_RUN RR_BAD
call :spath "!_RR_DIR!" RR_ROOT_RUN RR_BAD2
call :spath "%RR_LOGD%" RR_LOG_RUN RR_BAD3
if "!RR_BAD2!"=="1" set "RR_BAD=1"
if "!RR_BAD3!"=="1" set "RR_BAD=1"
if "!RR_BAD!"=="1" goto :env_spaced
set "RR_WORKER=!RR_ROOT_RUN!\psr-worker.php"
set "RR_YAML_RUN=!RR_ROOT_RUN!\.rr.yaml"
set "RR_LOG=!RR_LOG_RUN!\%~1.php.log"
REM the three -d switches are fast-admin's contract for the worker:
REM display_errors=0 must stay (one byte on stdout breaks that request's
REM goridge frame), and errors go to the per-site file because rr itself only
REM reports "exit status 255" when a worker dies.
set "RR_COMMAND=!RR_PHP_RUN! -d display_errors=0 -d log_errors=1 -d error_log=!RR_LOG! !RR_WORKER!"
goto :eof

:env_spaced
set "RR_OK=0"
echo [rr] ERROR: the site path contains spaces and 8.3 short names are unavailable
echo [rr] ERROR: RoadRunner splits server.command on spaces, so %~1 stays on php-cgi
echo [rr] ERROR: install wnmmp (or keep this project) under a path without spaces
goto :eof

REM ===================== helper :service_name =====================
REM Args: 1=site  2=out var.
:service_name
call :init
set "%~2=%RR_SVC_PREFIX%%~1"
goto :eof

REM ===================== helper :install_service =====================
REM Args: 1=site. Registers wnmmp-rr-<site> so the site survives a reboot.
REM Needs admin: the caller decides whether to report a failure itself.
REM An existing registration is removed first, because nssm install never
REM updates a service and a changed port would keep running the old block.
:install_service
call :init
if not exist "%RR_NSSM%" goto :install_service_missing
call :env "%~1"
if not "!RR_OK!"=="1" goto :install_service_incomplete
call :service_name "%~1" RR_SVC
sc query "!RR_SVC!" >nul 2>&1
if not errorlevel 1 (
	"%RR_NSSM%" stop "!RR_SVC!" >nul 2>&1
	"%RR_NSSM%" remove "!RR_SVC!" confirm >nul 2>&1
)
"%RR_NSSM%" install "!RR_SVC!" "%RR_EXE%"
if errorlevel 1 goto :install_service_failed
"%RR_NSSM%" set "!RR_SVC!" Description "WNMMP RoadRunner Server (%RR_SITE%)"
"%RR_NSSM%" set "!RR_SVC!" AppDirectory "!RR_ROOT!"
"%RR_NSSM%" set "!RR_SVC!" AppParameters "serve -c ""!RR_YAML!"""
"%RR_NSSM%" set "!RR_SVC!" AppStdout "!RR_SVC_LOG!"
"%RR_NSSM%" set "!RR_SVC!" AppStderr "!RR_SVC_LOG!"
"%RR_NSSM%" set "!RR_SVC!" AppRotateFiles 1
"%RR_NSSM%" set "!RR_SVC!" AppRotateBytes 10485760
REM AppEnvironmentExtra ADDS to the inherited environment (AppEnvironment
REM would replace it and take SystemRoot away from the service).
"%RR_NSSM%" set "!RR_SVC!" AppEnvironmentExtra "RR_COMMAND=!RR_COMMAND!" "RR_ADDRESS=!RR_ADDRESS!" "RR_RPC_LISTEN=!RR_RPC_LISTEN!" "RR_UPLOADS_DIR=!RR_UPLOADS_DIR!" "XQ_TRUSTED_PROXIES=!XQ_TRUSTED_PROXIES!"
"%RR_NSSM%" set "!RR_SVC!" AppExit Default Restart
"%RR_NSSM%" set "!RR_SVC!" Start SERVICE_AUTO_START
"%RR_NSSM%" start "!RR_SVC!" >nul 2>&1
goto :eof

:install_service_missing
echo [rr] ERROR: nssm.exe not found, service for %~1 not registered
exit /b 1

:install_service_incomplete
echo [rr] ERROR: %~1 is not ready for RoadRunner (rr.exe, php.exe, .rr.yaml or the site dir is missing)
exit /b 1

:install_service_failed
echo [rr] ERROR: nssm could not register the service for %~1
exit /b 1

REM ===================== helper :remove_service =====================
REM Args: 1=site. Silent when the service was never registered: sc query leaves
REM 1060 in errorlevel, and a caller that reports failures would call a normal
REM uninstall an error, so the answer is cleared here.
:remove_service
call :init
call :service_name "%~1" RR_SVC
sc query "!RR_SVC!" >nul 2>&1
if errorlevel 1 exit /b 0
if not exist "%RR_NSSM%" goto :remove_service_sc
"%RR_NSSM%" stop "!RR_SVC!" >nul 2>&1
"%RR_NSSM%" remove "!RR_SVC!" confirm >nul 2>&1
exit /b 0

:remove_service_sc
sc delete "!RR_SVC!" >nul 2>&1
goto :eof

REM ===================== helper :running =====================
REM Args: 1=out var. Counted from tasklist itself so the answer does not
REM depend on what else PATH offers.
:running
set "%~1=0"
for /f "tokens=1" %%p in ('tasklist /fi "IMAGENAME eq rr.exe" /nh 2^>nul') do if /i "%%p"=="rr.exe" set /a "%~1+=1"
goto :eof

REM ===================== helper :spath =====================
REM Args: 1=path  2=out short path  3=out flag (1 when a space survives).
REM Only a path that really contains a space is converted, so an ordinary
REM install keeps the readable long form everywhere. %%~fs gives the 8.3 name
REM of every component that has one; when the volume was formatted with name
REM generation disabled the long path comes back unchanged and that is what
REM the out-flag reports. The target must exist (a not-yet-created file has no
REM short name), which is why callers pass directories and binaries, never a
REM log file.
:spath
set "%~2=%~1"
set "%~3=0"
if not "%~1"=="" if not "!%~2: =!"=="!%~2!" (
	for %%i in ("%~1") do set "%~2=%%~fsi"
)
if not "!%~2: =!"=="!%~2!" set "%~3=1"
goto :eof
