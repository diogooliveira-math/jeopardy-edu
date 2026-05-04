@echo off
title Jeopardy do Professor
echo.
echo  ========================================
echo   JEOPARDY DO PROFESSOR
echo  ========================================
echo.

:: Caminho para bb.exe
set BB=%LOCALAPPDATA%\Microsoft\WinGet\Packages\Babashka.Babashka_Microsoft.Winget.Source_8wekyb3d8bbwe\bb.exe

:: Matar processo anterior na porta 7777
for /f "tokens=5" %%p in ('netstat -ano ^| findstr ":7777 " 2^>nul') do (
    taskkill /PID %%p /F >nul 2>&1
)

:: Arrancar servidor nativo Windows (sem WSL)
echo A iniciar servidor...
start /min "Jeopardy Server" "%BB%" C:\Users\diogo\knowledge-graph\jeopardy.bb --port 7777

:: Polling com curl nativo do Windows
echo A aguardar servidor...
set /a tries=0
:wait
timeout /t 1 /nobreak >nul
set /a tries+=1
curl -sf http://localhost:7777/api/turmas >nul 2>&1
if %errorlevel%==0 goto ready
if %tries% lss 20 goto wait
echo.
echo [ERRO] Servidor nao arrancou em 20 segundos.
pause
exit /b 1

:ready
echo Servidor pronto!
start "" "http://localhost:7777"
