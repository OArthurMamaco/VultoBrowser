@echo off
setlocal
set "ROOT=%~dp0"
set "EXE=%ROOT%build\VultoBrowser.exe"
if not exist "%EXE%" (
    echo [ERRO] Compile primeiro com Build_Vulto2.bat
    exit /b 2
)
rem  Subsistema GUI: "start /wait" evita ler o relatorio antes do fim.
start "" /wait "%EXE%" --self-test --report "%ROOT%build\test-report.txt"
set "RC=%ERRORLEVEL%"
echo.
type "%ROOT%build\test-report.txt"
echo.
if not "%RC%"=="0" echo [FALHA] codigo %RC%
if "%RC%"=="0" echo [OK] todos os testes passaram
exit /b %RC%
