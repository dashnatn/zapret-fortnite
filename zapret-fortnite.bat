@echo off
chcp 65001 > nul
set "LOCAL_VERSION=2.0.12"
set "UPSTREAM_REPO=Flowseal/zapret-discord-youtube"
set "UPSTREAM_REF=2.0.0"
set "FORK_REPO=dashnatn/zapret-fortnite"
set "ROOT_DIR=%~dp0"
if "%ROOT_DIR:~-1%"=="\" set "ROOT_DIR=%ROOT_DIR:~0,-1%"
set "SELF_PATH=%~f0"
set "UI_PS1=%TEMP%\zapret_fn_ui.ps1"

set "GameFilter=1024-65535"
set "GameFilterTCP=1024-65535"
set "GameFilterUDP=1024-65535"
set "YoutubeWSOptions=--wf-tcp-empty=1 --ipcache-hostname=1 --lua-init=@"..\lua\wssize-compensate.lua" --lua-init=@"..\lua\wssize-retry.lua""
set "YoutubeWSProfile=--name=GooglevideoWS --filter-tcp=443 --hostlist-domains=googlevideo.com --payload=all --in-range=-s1 --lua-desync=wssize_first_retry --lua-desync=wssize_compensate --in-range=x --lua-desync=wssize:wsize=1:scale=1 --payload=tls_client_hello --lua-desync=multidisorder:pos=1,midsld-1:ip_id=zero --new"

if "%~1"=="admin" (
    call :check_command chcp
    call :check_command find
    call :check_command findstr
    call :check_command netsh
    call :check_command powershell

    call :enforce_defaults
    call :extract_ui
    if not exist "%ROOT_DIR%\.lang" (
        powershell -NoProfile -ExecutionPolicy Bypass -File "%UI_PS1%" -Mode lang -RootDir "%ROOT_DIR%" -SelfPath "%SELF_PATH%" -Version "%LOCAL_VERSION%"
    )
    if not "%~2"=="noupdate" (
        powershell -NoProfile -ExecutionPolicy Bypass -File "%UI_PS1%" -Mode update -RootDir "%ROOT_DIR%" -SelfPath "%SELF_PATH%" -Version "%LOCAL_VERSION%" -Repo "%UPSTREAM_REPO%" -Ref "%UPSTREAM_REF%" -ForkRepo "%FORK_REPO%"
        if errorlevel 99 exit /b
    )
) else (
    call :check_extracted
    call :check_command powershell

    echo Requesting admin rights...
    powershell -NoProfile -Command "Start-Process 'cmd.exe' -ArgumentList '/c \"\"%~f0\" admin\"' -Verb RunAs"
    exit /b
)

setlocal EnableDelayedExpansion
mode con: cols=84 lines=32 >nul 2>&1
title zapret-fortnite v!LOCAL_VERSION!
:menu

chcp 65001 > nul
call :enforce_defaults
call :get_strategy_name

set "INSTALLED_FLAG=0"
set "RUNNING_FLAG=0"
sc query "zapret" >nul 2>&1
if not errorlevel 1 set "INSTALLED_FLAG=1"
tasklist | findstr /I /L /C:"winws.exe" /C:"winws2.exe" >nul 2>&1
if not errorlevel 1 (
    set "INSTALLED_FLAG=1"
    set "RUNNING_FLAG=1"
)

if not exist "%UI_PS1%" call :extract_ui

powershell -NoProfile -ExecutionPolicy Bypass -File "%UI_PS1%" -Mode menu -RootDir "%ROOT_DIR%" -SelfPath "%SELF_PATH%" -Version "!LOCAL_VERSION!" -Strategy "!CurrentStrategy!" -Installed !INSTALLED_FLAG! -Running !RUNNING_FLAG!
set "menu_choice=!errorlevel!"

if "!menu_choice!"=="1" goto service_install
if "!menu_choice!"=="2" goto service_remove
if "!menu_choice!"=="3" goto service_status
if "!menu_choice!"=="4" goto service_diagnostics
if "!menu_choice!"=="0" (
    if exist "%UI_PS1%" del /f /q "%UI_PS1%" >nul 2>&1
    exit /b
)
goto menu

:extract_ui
powershell -NoProfile -Command "$s=[IO.File]::ReadAllText('%SELF_PATH%',[Text.Encoding]::UTF8); $m='#___PS_'+'UI_START___'; $i=$s.LastIndexOf($m); if($i -ge 0){ $c=$s.Substring($i+$m.Length); [IO.File]::WriteAllText('%UI_PS1%',$c,[Text.UTF8Encoding]::new($true)) }"
exit /b

:enforce_defaults
set "LISTS_PATH=%~dp0lists\"
if not exist "%LISTS_PATH%" mkdir "%LISTS_PATH%" >nul 2>&1

type nul > "%LISTS_PATH%ipset-all.txt"

if not exist "%LISTS_PATH%ipset-exclude-user.txt" (
    echo 203.0.113.113/32>"%LISTS_PATH%ipset-exclude-user.txt"
)
if not exist "%LISTS_PATH%list-general-user.txt" (
    echo # Never leave this file empty>"%LISTS_PATH%list-general-user.txt"
    echo domain.example.abc>>"%LISTS_PATH%list-general-user.txt"
)
if not exist "%LISTS_PATH%list-exclude-user.txt" (
    echo domain.example.abc>"%LISTS_PATH%list-exclude-user.txt"
)
exit /b

:tcp_enable
chcp 437 > nul
netsh interface tcp show global | findstr /i "timestamps" | findstr /i "enabled" > nul || netsh interface tcp set global timestamps=enabled > nul 2>&1
exit /b

:service_status
cls
chcp 65001 > nul

echo.
echo   ZAPRET-FORTNITE - SERVICE STATUS
echo   ----------------------------------------
sc query "zapret" >nul 2>&1
if !errorlevel!==0 (
    for /f "tokens=2*" %%A in ('reg query "HKLM\System\CurrentControlSet\Services\zapret" /v zapret-discord-youtube 2^>nul') do echo   Installed strategy: "%%B"
)

echo.
call :test_service zapret
call :test_service WinDivert

set "BIN_PATH=%~dp0bin\"
if not exist "%BIN_PATH%\*.sys" (
    call :PrintRed "WinDivert64.sys file NOT found."
)
echo.

tasklist | findstr /I /L /C:"winws2.exe" /C:"winws.exe" > nul
if !errorlevel!==0 (
    call :PrintGreen "Bypass (winws/winws2) is RUNNING."
) else (
    call :PrintRed "Bypass (winws/winws2) is NOT running."
)

echo.

pause
goto menu

:test_service
set "ServiceName=%~1"
set "ServiceStatus="

for /f "tokens=3 delims=: " %%A in ('sc query "%ServiceName%" ^| findstr /i "STATE"') do set "ServiceStatus=%%A"
set "ServiceStatus=%ServiceStatus: =%"

if "%ServiceStatus%"=="RUNNING" (
    echo   "%ServiceName%" service is RUNNING.
) else if "%ServiceStatus%"=="STOP_PENDING" (
    call :PrintYellow "%ServiceName% is STOP_PENDING (possible conflict with another bypass)."
) else (
    echo   "%ServiceName%" service is NOT running.
)
exit /b

:service_diagnostics
cls
chcp 65001 > nul
call :enforce_defaults

set "PICK_FILE=%TEMP%\zapret_fn_pick.txt"
if exist "%PICK_FILE%" del /f /q "%PICK_FILE%" >nul 2>&1
if not exist "%UI_PS1%" call :extract_ui

powershell -NoProfile -ExecutionPolicy Bypass -File "%UI_PS1%" -Mode diag -RootDir "%ROOT_DIR%" -Repo "%UPSTREAM_REPO%" -Ref "%UPSTREAM_REF%" -Version "!LOCAL_VERSION!" -OutFile "%PICK_FILE%"
set "diag_rc=!errorlevel!"

if "!diag_rc!"=="2" (
    set "selectedFile="
    if exist "%PICK_FILE%" (
        for /f "usebackq delims=" %%F in ("%PICK_FILE%") do set "selectedFile=%%F"
        del /f /q "%PICK_FILE%" >nul 2>&1
    )
    if defined selectedFile goto install_selected
)
if exist "%PICK_FILE%" del /f /q "%PICK_FILE%" >nul 2>&1
goto menu

:service_remove
cls
chcp 65001 > nul

set "SRVCNAME=zapret"
sc query "!SRVCNAME!" >nul 2>&1
if !errorlevel!==0 (
    net stop %SRVCNAME%
    sc delete %SRVCNAME%
) else (
    echo Service "%SRVCNAME%" is not installed.
)

tasklist | findstr /I /L /C:"winws.exe" /C:"winws2.exe" > nul
if !errorlevel!==0 (
    taskkill /IM winws.exe /IM winws2.exe /F > nul 2>&1
)

sc query "WinDivert" >nul 2>&1
if !errorlevel!==0 (
    net stop "WinDivert"
    sc query "WinDivert" >nul 2>&1
    if !errorlevel!==0 (
        sc delete "WinDivert"
    )
)
net stop "WinDivert14" >nul 2>&1
sc delete "WinDivert14" >nul 2>&1

echo.
call :PrintGreen "Service uninstalled."
pause
goto menu

:service_install
cls
chcp 65001 > nul

cd /d "%~dp0"
set "BIN_PATH=%~dp0bin\"
set "LISTS_PATH=%~dp0lists\"
set "TEMP_BAT=%TEMP%\zapret_fn_strategy.bat"
set "LIST_FILE=%TEMP%\zapret_fn_list.txt"
set "PICK_FILE=%TEMP%\zapret_fn_pick.txt"

call :enforce_defaults

if exist "%LIST_FILE%" del /f /q "%LIST_FILE%" >nul 2>&1
if exist "%PICK_FILE%" del /f /q "%PICK_FILE%" >nul 2>&1

echo.
echo   Loading original strategy list from %UPSTREAM_REPO% (%UPSTREAM_REF%)...

powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try { $items = Invoke-RestMethod -Uri 'https://api.github.com/repos/%UPSTREAM_REPO%/contents/?ref=%UPSTREAM_REF%' -Headers @{'User-Agent'='zapret-fortnite'} -TimeoutSec 10; $names = $items | Where-Object { $_.type -eq 'file' -and $_.name -like 'general*.bat' } | ForEach-Object { $_.name } } catch { $names = @('general.bat','general (ALT).bat','general (ALT2).bat','general (ALT3).bat','general (ALT4).bat','general (ALT5).bat','general (ALT6).bat','general (ALT7).bat','general (ALT8).bat','general (ALT9).bat','general (ALT10).bat','general (ALT11).bat','general (ALT12).bat','general (ALT13).bat','general (ALT14).bat','general (EXP).bat','general (FAKE TLS AUTO).bat','general (FAKE TLS AUTO ALT).bat','general (FAKE TLS AUTO ALT2).bat','general (FAKE TLS AUTO ALT3).bat','general (FAKE TLS AUTO ALT4).bat','general (SIMPLE FAKE).bat','general (SIMPLE FAKE ALT).bat','general (SIMPLE FAKE ALT2).bat') }; $names | Sort-Object { [Regex]::Replace($_, '(\d+)', { $args[0].Value.PadLeft(8, '0') }) } | Out-File -FilePath '%LIST_FILE%' -Encoding UTF8"

if not exist "%LIST_FILE%" (
    call :PrintRed "Failed to load strategy list."
    pause
    goto menu
)

if not exist "%UI_PS1%" call :extract_ui
powershell -NoProfile -ExecutionPolicy Bypass -File "%UI_PS1%" -Mode pick -RootDir "%ROOT_DIR%" -SelfPath "%SELF_PATH%" -ListFile "%LIST_FILE%" -OutFile "%PICK_FILE%" -Version "!LOCAL_VERSION!"
set "pick_rc=!errorlevel!"
if exist "%LIST_FILE%" del /f /q "%LIST_FILE%" >nul 2>&1

if not "!pick_rc!"=="0" (
    if exist "%PICK_FILE%" del /f /q "%PICK_FILE%" >nul 2>&1
    goto menu
)

set "selectedFile="
if exist "%PICK_FILE%" (
    for /f "usebackq delims=" %%F in ("%PICK_FILE%") do set "selectedFile=%%F"
    del /f /q "%PICK_FILE%" >nul 2>&1
)

if not defined selectedFile goto menu

:install_selected
cls
cd /d "%~dp0"
set "BIN_PATH=%~dp0bin\"
set "LISTS_PATH=%~dp0lists\"
set "TEMP_BAT=%TEMP%\zapret_fn_strategy.bat"

echo.
echo   Downloading original "!selectedFile!" from GitHub...
if exist "%TEMP_BAT%" del /f /q "%TEMP_BAT%" >nul 2>&1

powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $encoded = [uri]::EscapeDataString('!selectedFile!'); $url = 'https://raw.githubusercontent.com/%UPSTREAM_REPO%/%UPSTREAM_REF%/' + $encoded; Invoke-WebRequest -Uri $url -OutFile '%TEMP_BAT%' -UseBasicParsing -TimeoutSec 20"
if errorlevel 1 (
    call :PrintRed "Failed to download '!selectedFile!'. Check internet connection or GitHub access."
    if exist "%TEMP_BAT%" del /f /q "%TEMP_BAT%" >nul 2>&1
    pause
    goto menu
)

if not exist "%TEMP_BAT%" (
    call :PrintRed "Downloaded file not found."
    pause
    goto menu
)

set "args=--chdir"
set "capture=0"
set QUOTE="

for /f "usebackq tokens=*" %%a in ("%TEMP_BAT%") do (
    set "line=%%a"
    if !capture!==0 if /i "!line:~0,6!"=="start " (
        set "tail=!line:*winws2.exe"=!"
        if not "!tail!"=="!line!" (
            set "line=!tail!"
            set "capture=1"
        )
    )

    if !capture!==1 (
        if "!line:~-1!"=="^" (
            set "line=!line:~0,-1!"
        ) else (
            set "capture=2"
        )
        if "!line:~0,1!"==" " set "line=!line:~1!"
        if "!line:~-1!"==" " set "line=!line:~0,-1!"

        set "line=!line:%%BIN%%=.\!"
        set "line=!line:%%LISTS%%=..\lists\!"
        set "line=!line:%%LUA%%=..\lua\!"
        set "line=!line:%%GameFilter%%=%GameFilter%!"
        set "line=!line:%%GameFilterTCP%%=%GameFilterTCP%!"
        set "line=!line:%%GameFilterUDP%%=%GameFilterUDP%!"
        set "line=!line:%%YoutubeWSOptions%%=%YoutubeWSOptions%!"
        set "line=!line:%%YoutubeWSProfile%%=%YoutubeWSProfile%!"
        set "line=!line:ACTIVE_GAME:repeats=14=ACTIVE_GAME:repeats=4!"
        set "line=!line:ACTIVE_GAME:repeats=12=ACTIVE_GAME:repeats=4!"
        set "line=!line:ACTIVE_GAME:repeats=10=ACTIVE_GAME:repeats=4!"
        set "line=!line:ACTIVE_GAME:repeats=8=ACTIVE_GAME:repeats=4!"
        set "line=!line:ACTIVE_GAME:repeats=6=ACTIVE_GAME:repeats=4!"
        set "line=!line:ACTIVE_GAME:repeats=5=ACTIVE_GAME:repeats=4!"
        set "args=!args! !line!"
    )
)

del /f /q "%TEMP_BAT%" >nul 2>&1

if not !capture!==2 (
    call :PrintRed "Could not parse winws2 command from '!selectedFile!'."
    pause
    goto menu
)

set "ARGS=!args:%QUOTE%=\%QUOTE%!"

call :enforce_defaults
call :tcp_enable

if not exist "%UI_PS1%" call :extract_ui
powershell -NoProfile -ExecutionPolicy Bypass -File "%UI_PS1%" -Mode vpncheck -RootDir "%ROOT_DIR%" -SelfPath "%SELF_PATH%" -Version "!LOCAL_VERSION!"

call :cleanup_wfp

set "SRVCNAME=zapret"
echo.
echo   Creating service "%SRVCNAME%" with "!selectedFile!"...
sc create %SRVCNAME% binPath= "\"!BIN_PATH!winws2.exe\" !ARGS!" DisplayName= "zapret" start= auto
if errorlevel 1 (
    call :PrintRed "Failed to create service."
    pause
    goto menu
)

sc description %SRVCNAME% "Zapret Fortnite DPI bypass software"
sc start %SRVCNAME% >nul 2>&1

for %%F in ("!selectedFile!") do set "filename=%%~nF"
reg add "HKLM\System\CurrentControlSet\Services\zapret" /v zapret-discord-youtube /t REG_SZ /d "!filename!" /f >nul

ping -n 3 127.0.0.1 >nul
sc query %SRVCNAME% | findstr /i "RUNNING" >nul
if errorlevel 1 (
    call :PrintYellow "First start failed (WFP/WinDivert busy). Force cleaning and retrying..."
    call :cleanup_wfp
    sc create %SRVCNAME% binPath= "\"!BIN_PATH!winws2.exe\" !ARGS!" DisplayName= "zapret" start= auto >nul 2>&1
    sc description %SRVCNAME% "Zapret Fortnite DPI bypass software" >nul 2>&1
    reg add "HKLM\System\CurrentControlSet\Services\zapret" /v zapret-discord-youtube /t REG_SZ /d "!filename!" /f >nul
    sc start %SRVCNAME% >nul 2>&1
    ping -n 3 127.0.0.1 >nul
)

echo.
sc query %SRVCNAME% | findstr /i "RUNNING" >nul
if !errorlevel!==0 (
    call :PrintGreen "Installed and running: !filename!"
) else (
    sc query %SRVCNAME% | findstr /i "0x8032000a 2150760458" >nul
    if !errorlevel!==0 (
        call :PrintRed "Error 0x8032000a (FWP_E_IN_USE): kernel WFP filter is stuck."
        call :PrintYellow "Close all VPNs and reboot your PC to clear the stuck WinDivert/WFP filter."
    ) else (
        call :PrintRed "Service installed (!filename!), but winws2.exe is NOT running."
        call :PrintYellow "Close all VPN/proxy apps (NekoBox, Happ, MantaRay, etc.) and check antivirus/WinDivert."
    )
)
echo.
pause
goto menu

:cleanup_wfp
taskkill /IM winws.exe /IM winws2.exe /IM goodbyedpi.exe /IM byedpi.exe /F >nul 2>&1
for %%S in (zapret GoodbyeDPI discordfix_zapret winws1 winws2 WinDivert WinDivert14) do (
    net stop %%S >nul 2>&1
    sc delete %%S >nul 2>&1
)
ping -n 2 127.0.0.1 >nul
exit /b

:get_strategy_name
set "CurrentStrategy="
for /f "tokens=2*" %%A in ('reg query "HKLM\System\CurrentControlSet\Services\zapret" /v zapret-discord-youtube 2^>nul') do set "CurrentStrategy=%%B"
exit /b

:PrintGreen
powershell -NoProfile -Command "Write-Host \"%~1\" -ForegroundColor Green"
exit /b

:PrintRed
powershell -NoProfile -Command "Write-Host \"%~1\" -ForegroundColor Red"
exit /b

:PrintYellow
powershell -NoProfile -Command "Write-Host \"%~1\" -ForegroundColor Yellow"
exit /b

:check_command
where %1 >nul 2>&1
if %errorLevel% neq 0 (
    echo [ERROR] %1 not found in PATH
    pause
    exit /b 1
)
exit /b 0

:check_extracted
if not exist "%~dp0bin\" (
    echo Zapret Fortnite must be extracted from archive first. bin folder not found.
    pause
    exit /b
)
exit /b 0

#___PS_UI_START___
param(
    [string]$Mode = "menu",
    [string]$Version = "2.0.12",
    [string]$Strategy = "",
    [int]$Installed = 0,
    [int]$Running = 0,
    [string]$ListFile = "",
    [string]$OutFile = "",
    [string]$RootDir = "",
    [string]$SelfPath = "",
    [string]$Repo = "Flowseal/zapret-discord-youtube",
    [string]$Ref = "2.0.0",
    [string]$ForkRepo = "dashnatn/zapret-fortnite"
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "zapret-fortnite v$Version"

function Get-LangFile {
    $base = $RootDir
    if ($SelfPath -and (Test-Path -LiteralPath $SelfPath)) {
        $base = Split-Path -Parent $SelfPath
    } elseif ($base) {
        $base = $base.Trim('"', ' ')
    }
    if (-not $base) { $base = (Get-Location).Path }
    return (Join-Path $base ".lang")
}

function Get-AppLang {
    try {
        $lf = Get-LangFile
        if (Test-Path -LiteralPath $lf) {
            $v = (Get-Content -LiteralPath $lf -Raw -Encoding UTF8).Trim().ToLower()
            if ($v -eq "ru" -or $v -eq "en") { return $v }
        }
    } catch {}
    return "en"
}

$script:AppLang = Get-AppLang

function T {
    param([string]$Key)
    if ($script:AppLang -eq "ru") {
        switch ($Key) {
            'install'        { return 'Установить службу' }
            'reinstall'      { return 'Переустановить службу' }
            'uninstall'      { return 'Удалить службу' }
            'check'          { return 'Проверить службу' }
            'diag'           { return 'Диагностика' }
            'exit'           { return 'Выход' }
            'strategy'       { return 'стратегия' }
            'running'        { return 'запущен' }
            'not_running'    { return 'не запущен' }
            'menu_hint'      { return '↑/↓ выбор   ·   Enter подтвердить   ·   Esc выход' }
            'pick_sub'       { return "выберите оригинальную стратегию (github v$Version)" }
            'pick_hint'      { return '↑/↓ выбор   ·   Enter скачать и установить   ·   Esc назад' }
            'upd_checking'   { return 'проверка обновлений...' }
            'upd_updating'   { return 'обновление...' }
            'upd_ready'      { return 'готово' }
            'upd_orig_run'   { return 'Оригинальный zapret обновлён: {0} -> {1} (сервис запущен)' }
            'upd_orig'       { return 'Оригинальный zapret обновлён: {0} -> {1}' }
            'diag_title'     { return 'ZAPRET-FORTNITE - ПОЛНАЯ ДИАГНОСТИКА' }
            'diag_bench_hdr' { return 'ТЕСТ СТРАТЕГИЙ FORTNITE / EPIC GAMES' }
            'diag_bench_q'   { return '  Протестировать все стратегии по ссылкам Fortnite/Epic? (Y/N, по умолч. Y)' }
            'diag_fetch'     { return '  Получение списка стратегий' }
            'diag_found'     { return '  Найдено стратегий:' }
            'diag_summary'   { return 'ИТОГИ (по лучшему результату)  -  время:' }
            'diag_detail'    { return 'ДЕТАЛЬНЫЙ ОТЧЁТ:' }
            'diag_best'      { return '  Лучшая стратегия:' }
            'diag_install_q' { return "  Установить '{0}' сейчас? (Y/N, по умолч. N)" }
            'diag_nores'     { return '  Нет результатов.' }
            'diag_enter'     { return '  Нажмите Enter для возврата в меню' }
        }
    }
    switch ($Key) {
        'install'        { return 'Install Service' }
        'reinstall'      { return 'Reinstall Service' }
        'uninstall'      { return 'Uninstall Service' }
        'check'          { return 'Check Service' }
        'diag'           { return 'Run Diagnostics' }
        'exit'           { return 'Exit' }
        'strategy'       { return 'strategy' }
        'running'        { return 'running' }
        'not_running'    { return 'not running' }
        'menu_hint'      { return '↑/↓ move   ·   Enter select   ·   Esc exit' }
        'pick_sub'       { return "select original strategy (github v$Version)" }
        'pick_hint'      { return '↑/↓ move   ·   Enter download & install   ·   Esc back' }
        'upd_checking'   { return 'checking for updates...' }
        'upd_updating'   { return 'updating...' }
        'upd_ready'      { return 'ready' }
        'upd_orig_run'   { return 'Original zapret updated: {0} -> {1} (service is running)' }
        'upd_orig'       { return 'Original zapret updated: {0} -> {1}' }
        'diag_title'     { return 'ZAPRET-FORTNITE - FULL DIAGNOSTICS' }
        'diag_bench_hdr' { return 'FORTNITE / EPIC GAMES STRATEGY BENCHMARK' }
        'diag_bench_q'   { return '  Test all original strategies on Fortnite/Epic links? (Y/N, default: Y)' }
        'diag_fetch'     { return '  Fetching strategy list from' }
        'diag_found'     { return '  Found original strategies:' }
        'diag_summary'   { return 'SUMMARY (sorted by best score)  -  done in' }
        'diag_detail'    { return 'DETAILED REPORT:' }
        'diag_best'      { return '  Best strategy:' }
        'diag_install_q' { return "  Install '{0}' now? (Y/N, default: N)" }
        'diag_nores'     { return '  No results collected.' }
        'diag_enter'     { return '  Press Enter to return to menu' }
    }
    return $Key
}

function Show-LanguagePicker {
    Lock-ConsoleWindow -Cols 84 -Rows 32 -BufRows 32
    $opts = @(
        @{ Label = "Русский"; Code = "ru" },
        @{ Label = "English"; Code = "en" }
    )
    $sel = 0
    $btnWidth = 34
    $totalHeight = $banner.Count + 3 + ($opts.Count * 2) + 2
    [Console]::CursorVisible = $false
    try {
        while ($true) {
            [Console]::BackgroundColor = [ConsoleColor]::Black
            [Console]::Clear()
            $h = Get-ConsoleHeight
            $top = [Math]::Max(1, [int](($h - $totalHeight) / 2))
            Draw-Header -StartRow $top -Subtitle "select language / выберите язык"
            $btnStart = $top + $banner.Count + 3
            for ($i = 0; $i -lt $opts.Count; $i++) {
                Draw-Button -Label $opts[$i].Label -Row ($btnStart + ($i * 2)) -Width $btnWidth -Selected ($i -eq $sel)
            }
            Write-Centered -Text "↑/↓   ·   Enter" -Row ($btnStart + ($opts.Count * 2) + 1) -Fg ([ConsoleColor]::DarkGray)
            $key = [Console]::ReadKey($true)
            switch ($key.Key) {
                'UpArrow'   { $sel = ($sel - 1 + $opts.Count) % $opts.Count }
                'DownArrow' { $sel = ($sel + 1) % $opts.Count }
                'W'         { $sel = ($sel - 1 + $opts.Count) % $opts.Count }
                'S'         { $sel = ($sel + 1) % $opts.Count }
                'Enter' {
                    $chosen = $opts[$sel].Code
                    $lf = Get-LangFile
                    [IO.File]::WriteAllText($lf, $chosen, [Text.UTF8Encoding]::new($false))
                    return 0
                }
            }
        }
    } finally {
        [Console]::ResetColor()
        [Console]::CursorVisible = $true
        [Console]::Clear()
    }
}


function Lock-ConsoleWindow {
    param([int]$Cols = 84, [int]$Rows = 32, [int]$BufRows = 32)
    try {
        $maxW = $Host.UI.RawUI.MaxWindowSize.Width
        $maxH = $Host.UI.RawUI.MaxWindowSize.Height
        $w = [Math]::Min($Cols, $maxW)
        $h = [Math]::Min($Rows, $maxH)
        $Host.UI.RawUI.BufferSize = New-Object System.Management.Automation.Host.Size([Math]::Max($w, $Host.UI.RawUI.BufferSize.Width), [Math]::Max($BufRows, $h))
        $Host.UI.RawUI.WindowSize = New-Object System.Management.Automation.Host.Size($w, $h)
        $Host.UI.RawUI.BufferSize = New-Object System.Management.Automation.Host.Size($w, [Math]::Max($BufRows, $h))
    } catch {}

    try {
        Add-Type -Name WinConsoleLock -Namespace ZapretFN -MemberDefinition @"
[DllImport("kernel32.dll")]
public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")]
public static extern int GetWindowLong(IntPtr hWnd, int nIndex);
[DllImport("user32.dll")]
public static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);
[DllImport("user32.dll")]
public static extern IntPtr GetSystemMenu(IntPtr hWnd, bool bRevert);
[DllImport("user32.dll")]
public static extern bool DeleteMenu(IntPtr hMenu, uint uPosition, uint uFlags);
"@ -ErrorAction SilentlyContinue | Out-Null

        $hwnd = [ZapretFN.WinConsoleLock]::GetConsoleWindow()
        if ($hwnd -ne [IntPtr]::Zero) {
            $GWL_STYLE = -16
            $WS_MAXIMIZEBOX = 0x00010000
            $WS_THICKFRAME  = 0x00040000
            $style = [ZapretFN.WinConsoleLock]::GetWindowLong($hwnd, $GWL_STYLE)
            $newStyle = $style -band (-bnot $WS_MAXIMIZEBOX) -band (-bnot $WS_THICKFRAME)
            [void][ZapretFN.WinConsoleLock]::SetWindowLong($hwnd, $GWL_STYLE, $newStyle)

            $hMenu = [ZapretFN.WinConsoleLock]::GetSystemMenu($hwnd, $false)
            if ($hMenu -ne [IntPtr]::Zero) {
                [void][ZapretFN.WinConsoleLock]::DeleteMenu($hMenu, 0xF000, 0x0000)
                [void][ZapretFN.WinConsoleLock]::DeleteMenu($hMenu, 0xF030, 0x0000)
            }
        }
    } catch {}
}

$banner = @(
    "███████╗ █████╗ ██████╗ ██████╗ ███████╗████████╗",
    "╚══███╔╝██╔══██╗██╔══██╗██╔══██╗██╔════╝╚══██╔══╝",
    "  ███╔╝ ███████║██████╔╝██████╔╝█████╗     ██║   ",
    " ███╔╝  ██╔══██║██╔═══╝ ██╔══██╗██╔══╝     ██║   ",
    "███████╗██║  ██║██║     ██║  ██║███████╗   ██║   ",
    "╚══════╝╚═╝  ╚═╝╚═╝     ╚═╝  ╚═╝╚══════╝   ╚═╝   ",
    "███████╗ ██████╗ ██████╗ ████████╗███╗   ██╗██╗████████╗███████╗",
    "██╔════╝██╔═══██╗██╔══██╗╚══██╔══╝████╗  ██║██║╚══██╔══╝██╔════╝",
    "█████╗  ██║   ██║██████╔╝   ██║   ██╔██╗ ██║██║   ██║   █████╗  ",
    "██╔══╝  ██║   ██║██╔══██╗   ██║   ██║╚██╗██║██║   ██║   ██╔══╝  ",
    "██║     ╚██████╔╝██║  ██║   ██║   ██║ ╚████║██║   ██║   ███████╗",
    "╚═╝      ╚═════╝ ╚═╝  ╚═╝   ╚═╝   ╚═╝  ╚═══╝╚═╝   ╚═╝   ╚══════╝"
)

function Get-ConsoleWidth {
    try { return [Console]::WindowWidth } catch { return 84 }
}

function Get-ConsoleHeight {
    try { return [Console]::WindowHeight } catch { return 32 }
}

function Write-Centered {
    param(
        [string]$Text,
        [int]$Row,
        [ConsoleColor]$Fg = [ConsoleColor]::Gray,
        [ConsoleColor]$Bg = [ConsoleColor]::Black
    )
    $w = Get-ConsoleWidth
    $x = [Math]::Max(0, [int](($w - $Text.Length) / 2))
    try {
        [Console]::SetCursorPosition($x, $Row)
        [Console]::ForegroundColor = $Fg
        [Console]::BackgroundColor = $Bg
        [Console]::Write($Text)
        [Console]::ResetColor()
    } catch {}
}

function Draw-Button {
    param(
        [string]$Label,
        [int]$Row,
        [int]$Width,
        [bool]$Selected
    )
    $inner = if ($Selected) { "▸  $Label  ◂" } else { "   $Label   " }
    if ($inner.Length -lt $Width) {
        $padTotal = $Width - $inner.Length
        $padLeft = [int]($padTotal / 2)
        $padRight = $padTotal - $padLeft
        $inner = (" " * $padLeft) + $inner + (" " * $padRight)
    }

    $w = Get-ConsoleWidth
    $x = [Math]::Max(0, [int](($w - $inner.Length) / 2))
    $fg = if ($Selected) { [ConsoleColor]::Black } else { [ConsoleColor]::White }
    $bg = if ($Selected) { [ConsoleColor]::Cyan } else { [ConsoleColor]::DarkGray }

    try {
        [Console]::SetCursorPosition($x, $Row)
        [Console]::ForegroundColor = $fg
        [Console]::BackgroundColor = $bg
        [Console]::Write($inner)
        [Console]::ResetColor()
    } catch {}
}

function Draw-Header {
    param([int]$StartRow, [string]$Subtitle)
    $bannerColors = @(
        [ConsoleColor]::Cyan,
        [ConsoleColor]::Cyan,
        [ConsoleColor]::DarkCyan,
        [ConsoleColor]::Blue,
        [ConsoleColor]::Magenta,
        [ConsoleColor]::DarkMagenta,
        [ConsoleColor]::Cyan,
        [ConsoleColor]::Cyan,
        [ConsoleColor]::DarkCyan,
        [ConsoleColor]::Blue,
        [ConsoleColor]::Magenta,
        [ConsoleColor]::DarkMagenta
    )
    for ($i = 0; $i -lt $banner.Count; $i++) {
        Write-Centered -Text $banner[$i] -Row ($StartRow + $i) -Fg $bannerColors[$i]
    }
    Write-Centered -Text $Subtitle -Row ($StartRow + $banner.Count + 1) -Fg ([ConsoleColor]::DarkGray)
}


function Get-VpnProcesses {
    $pattern = '(?i)^(nekobox|nekoray|happ|happservice|mantaray|v2rayn?|xray|sing-box|clash|clash-verge|clashx|flclash|hiddify|amnezia.*|wireguard|openvpn.*|outline.*|protonvpn.*|nordvpn.*|surfshark.*|windscribe.*|mullvad.*|adguardvpn|tun2socks|byedpi|goodbyedpi)$'
    return @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match $pattern })
}

function Invoke-VpnPrompt {
    param([switch]$Standalone)
    if ($Standalone) {
        [Console]::BackgroundColor = [ConsoleColor]::Black
        [Console]::Clear()
        [Console]::CursorVisible = $true
        Write-Host ""
    }
    $procs = Get-VpnProcesses
    if ($procs.Count -eq 0) {
        if (-not $Standalone) {
            Write-Host "  [OK] " -ForegroundColor Green -NoNewline
            if ($script:AppLang -eq "ru") { Write-Host "VPN-процессы не обнаружены" }
            else { Write-Host "No conflicting VPN processes found" }
        }
        return 0
    }
    $names = @($procs | Select-Object -ExpandProperty ProcessName -Unique)
    Write-Host ""
    Write-Host "  [!] " -ForegroundColor Yellow -NoNewline
    if ($script:AppLang -eq "ru") {
        Write-Host "Обнаружены запущенные VPN/прокси процессы:" -ForegroundColor Yellow
    } else {
        Write-Host "Detected running VPN/proxy processes:" -ForegroundColor Yellow
    }
    foreach ($n in $names) {
        Write-Host "      - $n" -ForegroundColor Red
    }
    Write-Host ""
    if ($script:AppLang -eq "ru") {
        $ans = Read-Host "  Закрыть их сейчас? (Y/N, по умолч. Y)"
    } else {
        $ans = Read-Host "  Close them now? (Y/N, default: Y)"
    }
    if ($ans -notmatch '^[Nn]') {
        foreach ($p in $procs) {
            try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch {}
        }
        Start-Sleep -Milliseconds 500
        if ($script:AppLang -eq "ru") {
            Write-Host "  [OK] VPN-процессы закрыты." -ForegroundColor Green
        } else {
            Write-Host "  [OK] VPN processes closed." -ForegroundColor Green
        }
    } else {
        if ($script:AppLang -eq "ru") {
            Write-Host "  [?] Продолжаем с запущенными VPN (winws2.exe может не работать)." -ForegroundColor Yellow
        } else {
            Write-Host "  [?] Continuing with VPN active (winws2.exe may fail)." -ForegroundColor Yellow
        }
    }
    if ($Standalone) { Start-Sleep -Milliseconds 700 }
    return 0
}

function Show-MainMenu {
    Lock-ConsoleWindow -Cols 84 -Rows 32 -BufRows 32
    $installLabel = if ($Installed -eq 1) { (T 'reinstall') } else { (T 'install') }
    $items = @(
        @{ Label = $installLabel;    Code = 1 },
        @{ Label = (T 'uninstall');  Code = 2 },
        @{ Label = (T 'check');      Code = 3 },
        @{ Label = (T 'diag');       Code = 4 },
        @{ Label = (T 'exit');       Code = 0 }
    )
    $btnWidth = 34
    $sel = 0
    if (-not [string]::IsNullOrWhiteSpace($Strategy)) {
        $stratText = "$(T 'strategy'): $Strategy"
    } elseif ($Running -eq 1) {
        $stratText = (T 'running')
    } else {
        $stratText = (T 'not_running')
    }

    $totalHeight = $banner.Count + 3 + ($items.Count * 2) + 2
    [Console]::CursorVisible = $false
    try {
        while ($true) {
            [Console]::BackgroundColor = [ConsoleColor]::Black
            [Console]::Clear()

            $h = Get-ConsoleHeight
            $top = [Math]::Max(1, [int](($h - $totalHeight) / 2))

            Draw-Header -StartRow $top -Subtitle "zapret fortnite v$Version  ·  $stratText"

            $btnStart = $top + $banner.Count + 3
            for ($i = 0; $i -lt $items.Count; $i++) {
                Draw-Button -Label $items[$i].Label -Row ($btnStart + ($i * 2)) -Width $btnWidth -Selected ($i -eq $sel)
            }

            $hintRow = $btnStart + ($items.Count * 2) + 1
            Write-Centered -Text (T 'menu_hint') -Row $hintRow -Fg ([ConsoleColor]::DarkGray)

            $key = [Console]::ReadKey($true)
            switch ($key.Key) {
                'UpArrow'   { $sel = ($sel - 1 + $items.Count) % $items.Count }
                'DownArrow' { $sel = ($sel + 1) % $items.Count }
                'W'         { $sel = ($sel - 1 + $items.Count) % $items.Count }
                'S'         { $sel = ($sel + 1) % $items.Count }
                'Enter'     { return $items[$sel].Code }
                'Escape'    { return 0 }
                'D1'        { return 1 }
                'D2'        { return 2 }
                'D3'        { return 3 }
                'D4'        { return 4 }
                'D0'        { return 0 }
            }
        }
    } finally {
        [Console]::ResetColor()
        [Console]::CursorVisible = $true
        [Console]::Clear()
    }
}

function Show-StrategyPicker {
    Lock-ConsoleWindow -Cols 84 -Rows 32 -BufRows 32
    if (-not (Test-Path -LiteralPath $ListFile)) { return 1 }
    $items = @(Get-Content -LiteralPath $ListFile -Encoding UTF8 | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($items.Count -eq 0) { return 1 }

    $btnWidth = 42
    $sel = 0
    $offset = 0

    [Console]::CursorVisible = $false
    try {
        while ($true) {
            [Console]::BackgroundColor = [ConsoleColor]::Black
            [Console]::Clear()

            $h = Get-ConsoleHeight
            $top = 1
            Draw-Header -StartRow $top -Subtitle (T 'pick_sub')

            $listStart = $top + $banner.Count + 3
            $visible = [Math]::Max(5, $h - $listStart - 4)

            if ($sel -lt $offset) { $offset = $sel }
            if ($sel -ge ($offset + $visible)) { $offset = $sel - $visible + 1 }

            $end = [Math]::Min($items.Count, $offset + $visible)
            for ($i = $offset; $i -lt $end; $i++) {
                $row = $listStart + ($i - $offset)
                $name = $items[$i].Trim()
                Draw-Button -Label $name -Row $row -Width $btnWidth -Selected ($i -eq $sel)
            }

            $counter = "$($sel + 1) / $($items.Count)   ·   $(T 'pick_hint')"
            Write-Centered -Text $counter -Row ($listStart + $visible + 1) -Fg ([ConsoleColor]::DarkGray)

            $key = [Console]::ReadKey($true)
            switch ($key.Key) {
                'UpArrow'   { $sel = ($sel - 1 + $items.Count) % $items.Count }
                'DownArrow' { $sel = ($sel + 1) % $items.Count }
                'W'         { $sel = ($sel - 1 + $items.Count) % $items.Count }
                'S'         { $sel = ($sel + 1) % $items.Count }
                'PageUp'    { $sel = [Math]::Max(0, $sel - $visible) }
                'PageDown'  { $sel = [Math]::Min($items.Count - 1, $sel + $visible) }
                'Home'      { $sel = 0 }
                'End'       { $sel = $items.Count - 1 }
                'Enter' {
                    $chosen = $items[$sel].Trim()
                    [IO.File]::WriteAllText($OutFile, $chosen, [Text.UTF8Encoding]::new($false))
                    return 0
                }
                'Escape'    { return 1 }
            }
        }
    } finally {
        [Console]::ResetColor()
        [Console]::CursorVisible = $true
        [Console]::Clear()
    }
}

function Get-UpstreamStrategies {
    param([string]$RepoName, [string]$GitRef)
    $fallback = @(
        'general.bat','general (ALT).bat','general (ALT2).bat','general (ALT3).bat',
        'general (ALT4).bat','general (ALT5).bat','general (ALT6).bat','general (ALT7).bat',
        'general (ALT8).bat','general (ALT9).bat','general (ALT10).bat','general (ALT11).bat',
        'general (ALT12).bat','general (ALT13).bat','general (ALT14).bat','general (EXP).bat',
        'general (FAKE TLS AUTO).bat','general (FAKE TLS AUTO ALT).bat','general (FAKE TLS AUTO ALT2).bat',
        'general (FAKE TLS AUTO ALT3).bat','general (FAKE TLS AUTO ALT4).bat',
        'general (SIMPLE FAKE).bat','general (SIMPLE FAKE ALT).bat','general (SIMPLE FAKE ALT2).bat'
    )
    try {
        $items = Invoke-RestMethod -Uri "https://api.github.com/repos/$RepoName/contents/?ref=$GitRef" -Headers @{ 'User-Agent' = 'zapret-fortnite' } -TimeoutSec 10
        $names = @($items | Where-Object { $_.type -eq 'file' -and $_.name -like 'general*.bat' } | ForEach-Object { $_.name })
        if ($names.Count -eq 0) { $names = $fallback }
    } catch {
        $names = $fallback
    }
    return @($names | Sort-Object { [Regex]::Replace($_, '(\d+)', { $args[0].Value.PadLeft(8, '0') }) })
}

function Parse-Winws2Args {
    param([string]$BatPath)
    $gf = "1024-65535"
    $ytOpts = '--wf-tcp-empty=1 --ipcache-hostname=1 --lua-init=@"..\lua\wssize-compensate.lua" --lua-init=@"..\lua\wssize-retry.lua"'
    $ytProf = '--name=GooglevideoWS --filter-tcp=443 --hostlist-domains=googlevideo.com --payload=all --in-range=-s1 --lua-desync=wssize_first_retry --lua-desync=wssize_compensate --in-range=x --lua-desync=wssize:wsize=1:scale=1 --payload=tls_client_hello --lua-desync=multidisorder:pos=1,midsld-1:ip_id=zero --new'

    $lines = Get-Content -LiteralPath $BatPath -Encoding UTF8
    $parts = New-Object System.Collections.Generic.List[string]
    $capture = 0

    foreach ($raw in $lines) {
        $line = $raw.Trim()
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if ($capture -eq 0 -and $line -match '(?i)^start\s+.*winws2\.exe"(.*)$') {
            $line = $Matches[1].Trim()
            $capture = 1
        }
        if ($capture -eq 1) {
            if ($line.EndsWith('^')) {
                $line = $line.Substring(0, $line.Length - 1).Trim()
            } else {
                $capture = 2
            }
            $line = $line.Replace('%BIN%', '.\')
            $line = $line.Replace('%LISTS%', '..\lists\')
            $line = $line.Replace('%LUA%', '..\lua\')
            $line = $line.Replace('%GameFilter%', $gf)
            $line = $line.Replace('%GameFilterTCP%', $gf)
            $line = $line.Replace('%GameFilterUDP%', $gf)
            $line = $line.Replace('%YoutubeWSOptions%', $ytOpts)
            $line = $line.Replace('%YoutubeWSProfile%', $ytProf)
            $line = [regex]::Replace($line, 'ACTIVE_GAME:repeats=\d+', 'ACTIVE_GAME:repeats=4')
            if (-not [string]::IsNullOrWhiteSpace($line)) {
                $parts.Add($line)
            }
            if ($capture -eq 2) { break }
        }
    }
    if ($capture -ne 2) { return $null }
    return ($parts -join ' ')
}

function Resolve-EndpointIP {
    param([string]$Target)
    try {
        $hostName = $Target -replace '^PING:\s*', '' -replace '^https?://', '' -replace '/.*$', ''
        $ips = [System.Net.Dns]::GetHostAddresses($hostName) | Where-Object { $_.AddressFamily -eq 'InterNetwork' } | Select-Object -First 1
        if ($ips) { return $ips.IPAddressToString }
    } catch {}
    return "-"
}

function Test-Endpoint {
    param(
        [string]$Name,
        [string]$Target,
        [int]$TimeoutSec = 4
    )
    $ip = Resolve-EndpointIP -Target $Target
    if ($Target -like 'PING:*') {
        $hostAddr = $Target -replace '^PING:\s*', ''
        try {
            $ping = New-Object System.Net.NetworkInformation.Ping
            $reply = $ping.Send($hostAddr, $TimeoutSec * 1000)
            if ($reply.Status -eq 'Success') {
                $repIp = if ($reply.Address) { $reply.Address.IPAddressToString } else { $ip }
                return @{ Name = $Name; IP = $repIp; Ok = $true; Ms = [int]$reply.RoundtripTime; Detail = "$($reply.RoundtripTime)ms" }
            }
            return @{ Name = $Name; IP = $ip; Ok = $false; Ms = 0; Detail = $reply.Status.ToString() }
        } catch {
            return @{ Name = $Name; IP = $ip; Ok = $false; Ms = 0; Detail = "ERR" }
        }
    } else {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $curl = "$env:SystemRoot\System32\curl.exe"
        if (Test-Path $curl) {
            $out = & $curl -s -o NUL -w "%{http_code}" --max-time $TimeoutSec -L -k $Target 2>$null
            $sw.Stop()
            $code = 0
            [void][int]::TryParse(($out | Out-String).Trim(), [ref]$code)
            $ok = ($code -ge 200 -and $code -lt 500)
            return @{ Name = $Name; IP = $ip; Ok = $ok; Ms = [int]$sw.ElapsedMilliseconds; Detail = if ($ok) { "HTTP $code ($($sw.ElapsedMilliseconds)ms)" } else { "FAIL ($code)" } }
        } else {
            try {
                $req = [System.Net.HttpWebRequest]::Create($Target)
                $req.Timeout = $TimeoutSec * 1000
                $req.Method = "HEAD"
                $resp = $req.GetResponse()
                $code = [int]$resp.StatusCode
                $resp.Close()
                $sw.Stop()
                return @{ Name = $Name; IP = $ip; Ok = $true; Ms = [int]$sw.ElapsedMilliseconds; Detail = "HTTP $code ($($sw.ElapsedMilliseconds)ms)" }
            } catch [System.Net.WebException] {
                $sw.Stop()
                if ($_.Exception.Response) {
                    $code = [int]$_.Exception.Response.StatusCode
                    $ok = ($code -ge 200 -and $code -lt 500)
                    return @{ Name = $Name; IP = $ip; Ok = $ok; Ms = [int]$sw.ElapsedMilliseconds; Detail = "HTTP $code ($($sw.ElapsedMilliseconds)ms)" }
                }
                return @{ Name = $Name; IP = $ip; Ok = $false; Ms = 0; Detail = "FAIL" }
            } catch {
                $sw.Stop()
                return @{ Name = $Name; IP = $ip; Ok = $false; Ms = 0; Detail = "ERR" }
            }
        }
    }
}

function Run-Diagnostics {
    Lock-ConsoleWindow -Cols 84 -Rows 32 -BufRows 1200
    [Console]::BackgroundColor = [ConsoleColor]::Black
    [Console]::Clear()
    [Console]::CursorVisible = $true

    if ([string]::IsNullOrWhiteSpace($RootDir)) { $RootDir = (Get-Location).Path }
    $RootDir = $RootDir.TrimEnd('\')
    $binDir = Join-Path $RootDir "bin"
    $listsDir = Join-Path $RootDir "lists"

    Write-Host ""
    Write-Host ("  " + (T 'diag_title')) -ForegroundColor Cyan
    Write-Host "  ================================================================" -ForegroundColor DarkGray
    Write-Host ""

    function Diag-Ok($msg)   { Write-Host "  [OK] " -ForegroundColor Green -NoNewline; Write-Host $msg }
    function Diag-Warn($msg) { Write-Host "  [?]  " -ForegroundColor Yellow -NoNewline; Write-Host $msg }
    function Diag-Bad($msg)  { Write-Host "  [X]  " -ForegroundColor Red -NoNewline; Write-Host $msg }

    Diag-Ok "Installed in: $RootDir"

    $bfe = Get-Service -Name "BFE" -ErrorAction SilentlyContinue
    if ($bfe -and $bfe.Status -eq 'Running') { Diag-Ok "Base Filtering Engine is running" }
    else { Diag-Bad "Base Filtering Engine is NOT running (required for zapret)" }

    try {
        $inet = Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -ErrorAction Stop
        if ($inet.ProxyEnable -eq 1) { Diag-Warn "System proxy is enabled: $($inet.ProxyServer)" }
        else { Diag-Ok "Proxy check passed" }
    } catch { Diag-Ok "Proxy check passed" }

    $tsOut = netsh interface tcp show global 2>$null | Out-String
    if ($tsOut -match '(?i)timestamps.*enabled') {
        Diag-Ok "TCP timestamps enabled"
    } else {
        Diag-Warn "TCP timestamps disabled. Enabling..."
        netsh interface tcp set global timestamps=enabled *> $null
        if ($LASTEXITCODE -eq 0) { Diag-Ok "TCP timestamps enabled successfully" }
        else { Diag-Bad "Failed to enable TCP timestamps" }
    }

    if (Get-Process -Name "AdguardSvc" -ErrorAction SilentlyContinue) {
        Diag-Bad "AdguardSvc.exe found (may conflict with bypass)"
    } else { Diag-Ok "Adguard check passed" }

    $svcs = Get-Service -ErrorAction SilentlyContinue
    if ($svcs | Where-Object { $_.Name -match 'Killer' -or $_.DisplayName -match 'Killer' }) {
        Diag-Bad "Killer services found (conflicts with zapret)"
    } else { Diag-Ok "Killer check passed" }

    if ($svcs | Where-Object { $_.DisplayName -match 'Intel.*Connectivity.*Network' }) {
        Diag-Bad "Intel Connectivity Network Service found (conflicts with zapret)"
    } else { Diag-Ok "Intel Connectivity check passed" }

    if ($svcs | Where-Object { $_.Name -match 'TracSrvWrapper|EPWD' }) {
        Diag-Bad "Check Point services found (conflicts with zapret)"
    } else { Diag-Ok "Check Point check passed" }

    if ($svcs | Where-Object { $_.Name -match 'SmartByte' -or $_.DisplayName -match 'SmartByte' }) {
        Diag-Bad "SmartByte services found (conflicts with zapret)"
    } else { Diag-Ok "SmartByte check passed" }

    if ($RootDir -match '[\u0400-\u04FF]') {
        Diag-Warn "Path contains Cyrillic characters (move to e.g. C:\zapret if issues occur)"
    } else { Diag-Ok "Cyrillic path check passed" }

    if ($env:OneDrive -and $RootDir.StartsWith($env:OneDrive, [System.StringComparison]::OrdinalIgnoreCase)) {
        Diag-Bad "Installed inside OneDrive folder (move outside OneDrive)"
    } else { Diag-Ok "OneDrive check passed" }

    if (Test-Path (Join-Path $binDir "*.sys")) {
        Diag-Ok "WinDivert64.sys found"
    } else { Diag-Bad "WinDivert64.sys NOT found in bin\" }

    [void](Invoke-VpnPrompt)
    $vpns = @($svcs | Where-Object { $_.Name -match 'VPN|HappService' -or $_.DisplayName -match 'VPN' } | Select-Object -ExpandProperty Name)
    if ($vpns.Count -gt 0) {
        Diag-Warn "VPN services found: $($vpns -join ', ') (disable VPNs if bypass fails)"
    } else { Diag-Ok "VPN check passed" }

    $dohCount = 0
    try {
        $dohCount = (Get-ChildItem -Recurse -Path "HKLM:\System\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters" -ErrorAction SilentlyContinue |
            Get-ItemProperty -ErrorAction SilentlyContinue |
            Where-Object { $_.DohFlags -gt 0 } | Measure-Object).Count
    } catch {}
    if ($dohCount -gt 0) { Diag-Ok "Secure DNS (DoH) configured" }
    else { Diag-Warn "Secure DNS (DoH) not detected in Windows settings" }

    $hostsFile = "$env:SystemRoot\System32\drivers\etc\hosts"
    if (Test-Path $hostsFile) {
        $hc = Get-Content $hostsFile -Raw -ErrorAction SilentlyContinue
        if ($hc -match '(?i)(epicgames\.com|fortnite\.com|youtube\.com|youtu\.be)') {
            Diag-Warn "hosts file contains Epic/Fortnite/YouTube entries (may interfere)"
        } else { Diag-Ok "hosts file check passed" }
    }

    $conflicts = @('GoodbyeDPI','discordfix_zapret','winws1','winws2') | Where-Object { Get-Service -Name $_ -ErrorAction SilentlyContinue }
    if ($conflicts.Count -gt 0) {
        Diag-Bad "Conflicting bypass services found: $($conflicts -join ', ')"
        $ans = Read-Host "  Remove conflicting services? (Y/N, default: N)"
        if ($ans -match '^[Yy]') {
            foreach ($cs in $conflicts) {
                sc.exe stop $cs *> $null
                sc.exe delete $cs *> $null
                Diag-Ok "Removed $cs"
            }
            sc.exe stop WinDivert *> $null
            sc.exe delete WinDivert *> $null
            sc.exe stop WinDivert14 *> $null
            sc.exe delete WinDivert14 *> $null
        }
    } else {
        Diag-Ok "No conflicting bypass services found"
    }

    $winwsProc = Get-Process -Name "winws","winws2" -ErrorAction SilentlyContinue
    $wdSvc = Get-Service -Name "WinDivert" -ErrorAction SilentlyContinue
    if (-not $winwsProc -and $wdSvc -and ($wdSvc.Status -eq 'Running' -or $wdSvc.Status -eq 'StopPending')) {
        Diag-Warn "WinDivert active without winws/winws2. Cleaning up..."
        sc.exe stop WinDivert *> $null
        sc.exe delete WinDivert *> $null
    }

    Write-Host ""
    Write-Host "  ================================================================" -ForegroundColor DarkGray
    Write-Host ("  " + (T 'diag_bench_hdr')) -ForegroundColor Cyan
    Write-Host "  ================================================================" -ForegroundColor DarkGray
    Write-Host ""
    $runBench = Read-Host (T 'diag_bench_q')
    if ($runBench -match '^[Nn]') {
        Write-Host ""
        [void](Read-Host (T 'diag_enter'))
        return 0
    }

    $targets = @(
        @{ Name = "EpicMain";       Target = "https://www.epicgames.com" },
        @{ Name = "EpicStore";      Target = "https://store.epicgames.com" },
        @{ Name = "EpicLauncher";   Target = "https://launcher-public-service-prod06.ol.epicgames.com" },
        @{ Name = "FortniteSvc";    Target = "https://fortnite-public-service-prod11.ol.epicgames.com" },
        @{ Name = "FortniteWeb";    Target = "https://www.fortnite.com" },
        @{ Name = "FortniteVoice";  Target = "https://api.epicgames.dev" },
        @{ Name = "EasyAntiCheat";  Target = "https://easyanticheat.net" },
        @{ Name = "DiscordMain";    Target = "https://discord.com" },
        @{ Name = "PingEUWest";     Target = "PING:qosping-aws-eu-west-1.ol.epicgames.com" },
        @{ Name = "PingEUCentral";  Target = "PING:qosping-aws-eu-central-1.ol.epicgames.com" }
    )

    Write-Host ""
    Write-Host "$(T 'diag_fetch') $Repo ($Ref)..." -ForegroundColor Gray
    $strategies = Get-UpstreamStrategies -RepoName $Repo -GitRef $Ref
    Write-Host "$(T 'diag_found') $($strategies.Count)" -ForegroundColor Gray
    Write-Host ""

    $hadZapret = $false
    $zSvc = Get-Service -Name "zapret" -ErrorAction SilentlyContinue
    if ($zSvc -and $zSvc.Status -eq 'Running') {
        $hadZapret = $true
        sc.exe stop zapret *> $null
        Start-Sleep -Milliseconds 500
    }
    Get-Process -Name "winws","winws2" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 400

    [IO.File]::WriteAllText((Join-Path $listsDir "ipset-all.txt"), "", [Text.Encoding]::ASCII)

    $tmpDir = Join-Path $env:TEMP "zapret_fn_diag"
    if (Test-Path $tmpDir) { Remove-Item $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

    $winwsExe = Join-Path $binDir "winws2.exe"
    $results = @()
    $benchSw = [Diagnostics.Stopwatch]::StartNew()
    $bBarLen = 20

    try {
        for ($idx = 0; $idx -lt $strategies.Count; $idx++) {
            $name = $strategies[$idx]
            $filled = [int]([Math]::Round(($idx / [Math]::Max(1, $strategies.Count)) * $bBarLen))
            $bBar = ("█" * $filled) + ("░" * ($bBarLen - $filled))
            $bSec = "{0:0.0}s" -f $benchSw.Elapsed.TotalSeconds
            $Host.UI.RawUI.WindowTitle = "zapret-fortnite v$Version  [$bBar] $($idx + 1)/$($strategies.Count)  $bSec"
            Write-Host ("  [{0}] {1,2}/{2} ({3}) {4} " -f $bBar, ($idx + 1), $strategies.Count, $bSec, $name) -ForegroundColor Cyan -NoNewline

            $tmpBat = Join-Path $tmpDir $name
            try {
                $enc = [uri]::EscapeDataString($name)
                $url = "https://raw.githubusercontent.com/$Repo/$Ref/$enc"
                Invoke-WebRequest -Uri $url -OutFile $tmpBat -UseBasicParsing -TimeoutSec 15 | Out-Null
            } catch {
                Write-Host "-> download failed" -ForegroundColor Red
                continue
            }

            $argLine = Parse-Winws2Args -BatPath $tmpBat
            if (-not $argLine) {
                Write-Host "-> parse failed" -ForegroundColor Red
                continue
            }

            $proc = $null
            try {
                $proc = Start-Process -FilePath $winwsExe -ArgumentList $argLine -WorkingDirectory $binDir -WindowStyle Minimized -PassThru
                Start-Sleep -Milliseconds 1200

                $okCount = 0
                $sumMs = 0
                $msCount = 0
                $details = @()
                foreach ($t in $targets) {
                    $r = Test-Endpoint -Name $t.Name -Target $t.Target -TimeoutSec 4
                    $details += $r
                    if ($r.Ok) {
                        $okCount++
                        if ($r.Ms -gt 0) { $sumMs += $r.Ms; $msCount++ }
                    }
                }
                $avgMs = if ($msCount -gt 0) { [int]($sumMs / $msCount) } else { 9999 }
                $color = if ($okCount -eq $targets.Count) { 'Green' } elseif ($okCount -ge ($targets.Count - 2)) { 'Yellow' } else { 'Red' }
                Write-Host ("-> {0}/{1} OK  (avg {2}ms)" -f $okCount, $targets.Count, $avgMs) -ForegroundColor $color
                foreach ($dr in $details) {
                    $tag = if ($dr.Ok) { "[OK]  " } else { "[FAIL]" }
                    $dCol = if ($dr.Ok) { "DarkGreen" } else { "DarkRed" }
                    Write-Host ("     {0} {1,-14} {2,-16} {3}" -f $tag, $dr.Name, $dr.IP, $dr.Detail) -ForegroundColor $dCol
                }
                $results += [PSCustomObject]@{
                    Name = $name
                    Ok = $okCount
                    Total = $targets.Count
                    AvgMs = $avgMs
                    Details = $details
                }
            } finally {
                if ($proc -and -not $proc.HasExited) {
                    try { $proc.Kill() } catch {}
                }
                Get-Process -Name "winws2" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
                Start-Sleep -Milliseconds 300
            }
        }
    } finally {
        if (Test-Path $tmpDir) { Remove-Item $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        if ($hadZapret) {
            sc.exe start zapret *> $null
        }
    }

    $benchSw.Stop()
    $totalSec = "{0:0.0}s" -f $benchSw.Elapsed.TotalSeconds
    $Host.UI.RawUI.WindowTitle = "zapret-fortnite v$Version"
    Write-Host ""
    Write-Host "  ================================================================" -ForegroundColor DarkGray
    Write-Host "  $(T 'diag_summary') $totalSec" -ForegroundColor Cyan
    Write-Host "  ================================================================" -ForegroundColor DarkGray

    $ranked = @($results | Sort-Object -Property @{ Expression = 'Ok'; Descending = $true }, @{ Expression = 'AvgMs'; Ascending = $true })
    if ($ranked.Count -eq 0) {
        Write-Host (T 'diag_nores') -ForegroundColor Red
        Write-Host ""
        [void](Read-Host (T 'diag_enter'))
        return 0
    }

    $topN = [Math]::Min(10, $ranked.Count)
    for ($i = 0; $i -lt $topN; $i++) {
        $r = $ranked[$i]
        $col = if ($i -eq 0) { 'Green' } elseif ($r.Ok -eq $r.Total) { 'Cyan' } else { 'Gray' }
        Write-Host ("  #{0,-2} {1,-34} {2}/{3} OK   avg {4}ms" -f ($i + 1), $r.Name, $r.Ok, $r.Total, $r.AvgMs) -ForegroundColor $col
    }

    $best = $ranked[0]
    Write-Host ""
    Write-Host "  ================================================================" -ForegroundColor DarkGray
    Write-Host "  $(T 'diag_detail') $($best.Name)" -ForegroundColor Cyan
    Write-Host "  ================================================================" -ForegroundColor DarkGray
    foreach ($dr in $best.Details) {
        $tag = if ($dr.Ok) { "[OK]  " } else { "[FAIL]" }
        $dCol = if ($dr.Ok) { "Green" } else { "Red" }
        Write-Host ("  {0} {1,-14} {2,-16} {3}" -f $tag, $dr.Name, $dr.IP, $dr.Detail) -ForegroundColor $dCol
    }
    Write-Host ""
    Write-Host "$(T 'diag_best') $($best.Name) ($($best.Ok)/$($best.Total) OK, avg $($best.AvgMs)ms)" -ForegroundColor Green
    Write-Host ""
    $inst = Read-Host ((T 'diag_install_q') -f $best.Name)
    if ($inst -match '^[Yy]') {
        [IO.File]::WriteAllText($OutFile, $best.Name, [Text.UTF8Encoding]::new($false))
        return 2
    }
    return 0
}

function Run-AutoUpdate {
    Lock-ConsoleWindow -Cols 84 -Rows 32 -BufRows 32
    [Console]::BackgroundColor = [ConsoleColor]::Black
    [Console]::Clear()
    [Console]::CursorVisible = $false

    $svcRunning = $false
    $zSvc = Get-Service -Name "zapret" -ErrorAction SilentlyContinue
    if ($zSvc -and $zSvc.Status -eq 'Running') { $svcRunning = $true }
    if (Get-Process -Name "winws","winws2" -ErrorAction SilentlyContinue) { $svcRunning = $true }

    $localRoot = $RootDir
    if ($SelfPath -and (Test-Path -LiteralPath $SelfPath)) {
        $localRoot = Split-Path -Parent $SelfPath
    } elseif ($localRoot) {
        $localRoot = $localRoot.Trim('"', ' ')
    }

    $newBatPath = Join-Path $env:TEMP "zapret_fn_new.bat"
    $newListPath = Join-Path $env:TEMP "zapret_fn_list_new.txt"
    $helperPath = Join-Path $env:TEMP "zapret_fn_selfupdate.cmd"
    $uiCache = Join-Path $env:TEMP "zapret_fn_ui.ps1"

    $job = Start-Job -ScriptBlock {
        param($Repo, $Ref, $ForkRepo, $Version, $SelfPath, $LocalRoot, $NewBatPath, $NewListPath, $SvcRunning)

        try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
        $res = [PSCustomObject]@{
            UpstreamNotice = $null
            NeedsSelfUpdate = $false
            ListUpdated = $false
            Error = $null
        }

        try {
            $ts = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); $vUrl = "https://raw.githubusercontent.com/$Repo/main/.service/version.txt?t=$ts"
            $resp = Invoke-WebRequest -Uri $vUrl -Headers @{ 'Cache-Control' = 'no-cache'; 'User-Agent' = 'zapret-fortnite' } -UseBasicParsing -TimeoutSec 6
            $upstreamVer = $resp.Content.Trim()
            if ($upstreamVer -and $upstreamVer -ne $Ref) {
                if ($SvcRunning) {
                    $res.UpstreamNotice = "Original zapret updated: $Ref -> $upstreamVer (service is running)"
                } else {
                    $res.UpstreamNotice = "Original zapret updated: $Ref -> $upstreamVer"
                }
            }
        } catch {}

        $latestVer = $null
        try {
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$ForkRepo/releases/latest" -Headers @{ 'User-Agent' = 'zapret-fortnite' } -TimeoutSec 6
            $latestTag = ($rel.tag_name -replace '^v', '').Trim()
            $curV = [version]$Version
            $latV = [version]$latestTag
            if ($latV -gt $curV) {
                $latestVer = $latestTag
            }
        } catch {}

        if ($latestVer) {
            try {
                $rawBatUrl = "https://raw.githubusercontent.com/$ForkRepo/v$latestVer/zapret-fortnite.bat"
                Invoke-WebRequest -Uri $rawBatUrl -Headers @{ 'Cache-Control' = 'no-cache'; 'User-Agent' = 'zapret-fortnite' } -OutFile $NewBatPath -UseBasicParsing -TimeoutSec 10 | Out-Null
                if ((Test-Path -LiteralPath $NewBatPath)) {
                    $dlText = [IO.File]::ReadAllText($NewBatPath, [Text.Encoding]::UTF8)
                    if ($dlText -match "LOCAL_VERSION=$([regex]::Escape($latestVer))") {
                        $res.NeedsSelfUpdate = $true
                    } else {
                        Remove-Item -LiteralPath $NewBatPath -Force -ErrorAction SilentlyContinue
                    }
                }
            } catch {
                $res.Error = $_.Exception.Message
                if (Test-Path -LiteralPath $NewBatPath) { Remove-Item -LiteralPath $NewBatPath -Force -ErrorAction SilentlyContinue }
            }
        }

        try {
            if ($LocalRoot -and (Test-Path -LiteralPath $LocalRoot)) {
                $refBranch = if ($latestVer) { "v$latestVer" } else { "v$Version" }
                $localList = Join-Path $LocalRoot "lists\list-general.txt"
                $rawListUrl = "https://raw.githubusercontent.com/$ForkRepo/$refBranch/lists/list-general.txt"
                Invoke-WebRequest -Uri $rawListUrl -Headers @{ 'Cache-Control' = 'no-cache'; 'User-Agent' = 'zapret-fortnite' } -OutFile $NewListPath -UseBasicParsing -TimeoutSec 8 | Out-Null
                if ((Test-Path -LiteralPath $NewListPath) -and (Test-Path -LiteralPath $localList)) {
                    $lh = (Get-FileHash -LiteralPath $localList -Algorithm SHA256).Hash
                    $rh = (Get-FileHash -LiteralPath $NewListPath -Algorithm SHA256).Hash
                    if ($lh -ne $rh) {
                        Copy-Item -LiteralPath $NewListPath -Destination $localList -Force
                        $res.ListUpdated = $true
                    }
                }
                if (Test-Path -LiteralPath $NewListPath) { Remove-Item -LiteralPath $NewListPath -Force -ErrorAction SilentlyContinue }

                $localExc = Join-Path $LocalRoot "lists\list-exclude.txt"
                if (Test-Path -LiteralPath $localExc) {
                    $excLines = @(Get-Content -LiteralPath $localExc -Encoding UTF8)
                    $cleanExc = @($excLines | Where-Object { $_ -and ($_.Trim().ToLower() -notin @('epicgames.dev','epicgames.com','unrealengine.com')) })
                    if ($cleanExc.Count -ne $excLines.Count) {
                        [IO.File]::WriteAllLines($localExc, $cleanExc, [Text.UTF8Encoding]::new($false))
                        $res.ListUpdated = $true
                    }
                }
            }
        } catch {}

        return $res
    } -ArgumentList $Repo, $Ref, $ForkRepo, $Version, $SelfPath, $localRoot, $newBatPath, $newListPath, $svcRunning

    $h = Get-ConsoleHeight
    $top = [Math]::Max(1, [int](($h - ($banner.Count + 6)) / 2))
    Draw-Header -StartRow $top -Subtitle "v$Version"
    $barRow = $top + $banner.Count + 3
    $statusRow = $barRow + 2

    $spin = @('⠋','⠙','⠹','⠸','⠼','⠴','⠦','⠧','⠇','⠏')
    $barLen = 28
    $tick = 0
    $result = $null

    try {
        $swUpdate = [Diagnostics.Stopwatch]::StartNew()
        while ($job.State -eq 'Running') {
            $pos = $tick % ($barLen - 6)
            $bar = ("░" * $pos) + ("█" * 6) + ("░" * ($barLen - 6 - $pos))
            $sChar = $spin[$tick % $spin.Count]
            $sec = "{0:0.0}s" -f $swUpdate.Elapsed.TotalSeconds
            Write-Centered -Text "[$bar]  $sec" -Row $barRow -Fg ([ConsoleColor]::Cyan)
            Write-Centered -Text "$sChar  $(T 'upd_checking')  " -Row $statusRow -Fg ([ConsoleColor]::Gray)
            Start-Sleep -Milliseconds 90
            $tick++
        }
        $swUpdate.Stop()
        $finalSec = "{0:0.0}s" -f $swUpdate.Elapsed.TotalSeconds
        $result = Receive-Job -Job $job -ErrorAction SilentlyContinue
    } finally {
        Remove-Job -Job $job -Force -ErrorAction SilentlyContinue
    }

    $fullBar = "[" + ("█" * $barLen) + "]"
    Write-Centered -Text "$fullBar  $finalSec" -Row $barRow -Fg ([ConsoleColor]::Green)

    if ($result -and $result.NeedsSelfUpdate -and (Test-Path -LiteralPath $newBatPath) -and $SelfPath) {
        Write-Centered -Text "    $(T 'upd_updating')    " -Row $statusRow -Fg ([ConsoleColor]::Cyan)
        if ($result.UpstreamNotice) {
            Write-Centered -Text $result.UpstreamNotice -Row ($statusRow + 2) -Fg ([ConsoleColor]::Yellow)
        }
        Start-Sleep -Milliseconds 500
        $cmdContent = @(
            "@echo off",
            "ping -n 3 127.0.0.1 >nul",
            "set /a tries=0",
            ":retry",
            "set /a tries+=1",
            "copy /y `"$newBatPath`" `"$SelfPath`" >nul 2>&1",
            "if errorlevel 1 (",
            "    if %tries% lss 10 (ping -n 2 127.0.0.1 >nul & goto retry)",
            ")",
            "del /f /q `"$newBatPath`" >nul 2>&1",
            "del /f /q `"$uiCache`" >nul 2>&1",
            "start `"`" cmd.exe /c `"`"$SelfPath`" admin noupdate`"",
            "del /f /q `"%~f0`" >nul 2>&1"
        ) -join "`r`n"
        [IO.File]::WriteAllText($helperPath, $cmdContent, [Text.Encoding]::ASCII)
        Start-Process -FilePath "cmd.exe" -ArgumentList "/c `"$helperPath`"" -WindowStyle Hidden
        [Console]::CursorVisible = $true
        exit 99
    }

    if (Test-Path -LiteralPath $newBatPath) { Remove-Item -LiteralPath $newBatPath -Force -ErrorAction SilentlyContinue }

    if ($result -and $result.Error) {
        Write-Centered -Text "  update error  " -Row $statusRow -Fg ([ConsoleColor]::Yellow)
        $shortErr = ($result.Error -replace '[\r\n]+', ' ')
        if ($shortErr.Length -gt 76) { $shortErr = $shortErr.Substring(0, 76) }
        Write-Centered -Text $shortErr -Row ($statusRow + 2) -Fg ([ConsoleColor]::DarkGray)
        Start-Sleep -Milliseconds 2200
    } elseif ($result -and $result.UpstreamNotice) {
        Write-Centered -Text "      $(T 'upd_ready')      " -Row $statusRow -Fg ([ConsoleColor]::Green)
        Write-Centered -Text $result.UpstreamNotice -Row ($statusRow + 2) -Fg ([ConsoleColor]::Yellow)
        Start-Sleep -Milliseconds 2200
    } else {
        Write-Centered -Text "      $(T 'upd_ready')      " -Row $statusRow -Fg ([ConsoleColor]::Green)
        Start-Sleep -Milliseconds 350
    }

    [Console]::CursorVisible = $true
    return 0
}

if ($Mode -eq "lang") {
    $code = Show-LanguagePicker
    exit $code
} elseif ($Mode -eq "menu") {
    $code = Show-MainMenu
    exit $code
} elseif ($Mode -eq "pick") {
    $code = Show-StrategyPicker
    exit $code
} elseif ($Mode -eq "diag") {
    $code = Run-Diagnostics
    exit $code
} elseif ($Mode -eq "vpncheck") {
    $code = Invoke-VpnPrompt -Standalone
    exit $code
} elseif ($Mode -eq "update") {
    $code = Run-AutoUpdate
    exit $code
}
exit 0
