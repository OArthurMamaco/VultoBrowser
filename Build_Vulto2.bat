@echo off
rem =====================================================================
rem  VultoBrowser 2 - build unico (x86, Unicode, /MT)
rem
rem  Usa o toolset v141_xp quando o componente XP do Visual Studio
rem  esta instalado; caso contrario, usa o toolset atual. A UCRT do
rem  MSVC 14.x importa APIs de Vista+, entao o binario nao carrega no
rem  XP SP3. Sempre gera build\VultoBrowser.exe, roda os testes
rem  internos, verifica os imports do PE e grava a proveniencia do
rem  build em build\build-info.txt.
rem =====================================================================
setlocal EnableExtensions EnableDelayedExpansion
set "ROOT=%~dp0"
set "OUT=%ROOT%build"
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"

if not exist "%OUT%" mkdir "%OUT%"
if not exist "%OUT%\obj" mkdir "%OUT%\obj"

set "VCVARSALL="
set "XP_COMPONENT=0"
if exist "%VSWHERE%" (
    rem  Prioriza a instalacao que tem o componente de suporte a XP.
    for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -prerelease -products * -requires Microsoft.VisualStudio.Component.WinXP -find VC\Auxiliary\Build\vcvarsall.bat 2^>nul`) do (
        if not defined VCVARSALL (
            set "VCVARSALL=%%i"
            set "XP_COMPONENT=1"
        )
    )
    if not defined VCVARSALL (
        for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -prerelease -products * -find VC\Auxiliary\Build\vcvarsall.bat 2^>nul`) do (
            if not defined VCVARSALL set "VCVARSALL=%%i"
        )
    )
)
if not defined VCVARSALL (
    if exist "%ProgramFiles(x86)%\Microsoft Visual Studio\2019\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" set "VCVARSALL=%ProgramFiles(x86)%\Microsoft Visual Studio\2019\BuildTools\VC\Auxiliary\Build\vcvarsall.bat"
)
if not defined VCVARSALL (
    if exist "%ProgramFiles(x86)%\Microsoft Visual Studio\2017\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" set "VCVARSALL=%ProgramFiles(x86)%\Microsoft Visual Studio\2017\BuildTools\VC\Auxiliary\Build\vcvarsall.bat"
)
if not defined VCVARSALL (
    echo [ERRO] vcvarsall.bat nao encontrado.
    echo        Instale "Desktop development with C++" com x86.
    exit /b 2
)

set "XP_OK=0"
if "%XP_COMPONENT%"=="1" (
    echo [1/6] Toolset XP encontrado; ativando VC 14.16
    call "%VCVARSALL%" x86 -vcvars_ver=14.16 >nul 2>&1
    if not errorlevel 1 (
        if defined VCToolsVersion (
            if "!VCToolsVersion:~0,5!"=="14.16" set "XP_OK=1"
        )
    )
)
if "%XP_OK%"=="0" (
    echo [1/6] Toolset XP indisponivel; usando o toolset instalado
    call "%VCVARSALL%" x86 >nul 2>&1
    if errorlevel 1 (
        echo [ERRO] Falha ao inicializar o ambiente do compilador.
        exit /b 2
    )
)

rem  vcvarsall de versoes recentes pode ativar o 14.16 sem o Windows SDK.
if not defined WindowsSdkBinPath (
    if defined WindowsSdkDir if defined WindowsSDKVersion (
        set "WindowsSdkBinPath=!WindowsSdkDir!bin\!WindowsSDKVersion!x86\"
    )
)
if defined WindowsSdkBinPath if exist "!WindowsSdkBinPath!rc.exe" (
    set "PATH=!WindowsSdkBinPath!;!PATH!"
)

where rc >nul 2>nul
if errorlevel 1 (
    echo.
    echo [ERRO] Windows SDK nao encontrado ^(rc.exe ausente^).
    echo        O Visual Studio Installer removeu ou nao instalou o SDK.
    echo        Abra o Visual Studio Installer, entre em "Componentes
    echo        individuais", marque "Windows 11 SDK ^(10.0.26100^)" e
    echo        conclua a instalacao. Reinicie se for pedido e rode este
    echo        script novamente.
    exit /b 2
)
where cl >nul 2>nul
if errorlevel 1 (
    echo [ERRO] cl.exe nao encontrado apos inicializar o ambiente.
    echo        Reinstale "Desktop development with C++" no Visual Studio.
    exit /b 2
)

set "XP_DEFINE="
if "%XP_OK%"=="1" (
    echo        Toolset v141_xp ativo ^(SDK 7.1A para Win32 + UCRT^).
    echo        AVISO: a UCRT oficial nao roda no XP; veja o passo 5.
    set "XP_DEFINE=/D_USING_V110_SDK71_=1"
) else (
    echo.
    echo [AVISO] Toolset v141_xp nao detectado; usando o toolset instalado.
    echo         O binario nao carrega no Windows XP ^(veja o passo 5^).
    echo.
)

set "SRC="
for /r "%ROOT%src" %%f in (*.cpp) do set "SRC=!SRC! "%%f""
for /r "%ROOT%tests" %%f in (*.cpp) do set "SRC=!SRC! "%%f""
set "RES="
if exist "%ROOT%res\vulto.rc" (
    echo [2/6] Compilando recursos
    rc /nologo /fo "%OUT%\obj\vulto.res" /I "%ROOT%res" /I "%ROOT%src" "%ROOT%res\vulto.rc"
    if errorlevel 1 (
        echo [ERRO] Falha ao compilar recursos.
        exit /b 1
    )
    set RES="%OUT%\obj\vulto.res"
) else (
    echo [2/6] Sem recursos para compilar
)

echo [3/6] Compilando Duktape (C)
cl /nologo /TC /W0 /MT /O2 /GS /utf-8 /I"%ROOT%third_party\duktape\src" ^
   /c /Fo"%OUT%\obj\duktape.obj" "%ROOT%third_party\duktape\src\duktape.c"
if errorlevel 1 (
    echo [ERRO] Falha ao compilar o Duktape.
    exit /b 1
)

echo [3/6] Compilando %OUT%\VultoBrowser.exe
cl /nologo /utf-8 /std:c++17 /EHsc /MT /O2 /W4 /GS ^
   /I"%ROOT%src" /I"%ROOT%res" /I"%ROOT%third_party\duktape\src" ^
   /DUNICODE /D_UNICODE /DWINVER=0x0501 /D_WIN32_WINNT=0x0501 /D_WINDOWS ^
   !XP_DEFINE! ^
   /Fo"%OUT%\obj\\" /Fd"%OUT%\obj\vulto.pdb" ^
   /Fe"%OUT%\VultoBrowser.exe" %SRC% %RES% "%OUT%\obj\duktape.obj" ^
   /link /SUBSYSTEM:WINDOWS,5.01 /NXCOMPAT /DYNAMICBASE ^
   user32.lib gdi32.lib gdiplus.lib msimg32.lib ole32.lib oleaut32.lib ^
   shlwapi.lib shell32.lib advapi32.lib comctl32.lib wininet.lib ws2_32.lib comdlg32.lib ^
   rasapi32.lib iphlpapi.lib
if errorlevel 1 (
    if exist "%OUT%\VultoBrowser.exe" (
        echo.
        echo [DICA] Se o erro for LNK1104, feche as instancias abertas do
        echo        VultoBrowser e execute o build novamente.
    )
    echo [ERRO] Compilacao falhou.
    exit /b 1
)

echo [4/6] Testes internos
rem  O executavel usa subsistema GUI; "start /wait" garante que os testes
rem  terminem antes da leitura do relatorio.
start "" /wait "%OUT%\VultoBrowser.exe" --self-test --report "%OUT%\test-report.txt"
if errorlevel 1 (
    echo [ERRO] Testes falharam. Veja "%OUT%\test-report.txt".
    exit /b 1
)
type "%OUT%\test-report.txt" | findstr /C:"Resumo:"

echo [5/6] Verificacao de imports XP
where python >nul 2>nul
if errorlevel 1 (
    echo [AVISO] Python nao encontrado; verificacao de imports ignorada.
    endlocal
    exit /b 0
)
python "%ROOT%tools\xpcheck.py" "%OUT%\VultoBrowser.exe" --report "%OUT%\xp-imports.txt"
set "XP_CHECK_RC=%ERRORLEVEL%"
if "%XP_CHECK_RC%"=="2" (
    echo.
    echo [ERRO] Nao foi possivel ler o PE gerado.
    endlocal
    exit /b 1
)
if "%XP_CHECK_RC%"=="1" (
    echo.
    echo [AVISO] O binario importa APIs de Vista+ e nao carrega no XP SP3.
    echo         Origem: UCRT/vcruntime estaticas do MSVC 14.x ^(Fls*,
    echo         InitializeCriticalSectionEx, ...^), nao o codigo do
    echo         navegador. O v141_xp tambem linka essa UCRT.
    echo         Detalhes em "%OUT%\xp-imports.txt" e XP_COMPAT.md.
    echo         O executavel funciona no Windows atual.
) else (
    echo [OK] Nenhum import proibido para XP encontrado.
)

echo [6/6] Proveniencia do build
python "%ROOT%tools\buildinfo.py" --root "%ROOT:~0,-1%" --exe "%OUT%\VultoBrowser.exe" ^
   --report "%OUT%\test-report.txt" --xp "%OUT%\xp-imports.txt" ^
   --out "%OUT%\build-info.txt" --toolset "%VCToolsVersion%" ^
   --build "x86 /MT /O2 /W4 /std:c++17 /SUBSYSTEM:WINDOWS,5.01" --xp-toolset "%XP_OK%"
if errorlevel 1 (
    echo [AVISO] Nao foi possivel gerar "%OUT%\build-info.txt".
)

echo.
echo [OK] %OUT%\VultoBrowser.exe
echo Testes: run_tests.bat
endlocal
