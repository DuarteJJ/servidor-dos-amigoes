@echo off
title Instalador - Servidor dos Amigoes
cd /d "%~dp0"
if not exist "%~dp0modpack.json" (
    echo.
    echo  ERRO: extraia o .zip inteiro antes de rodar o instalador.
    echo  Botao direito no arquivo .zip ^> "Extrair tudo", depois abra a pasta extraida.
    echo.
    pause
    exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0instalar.ps1"
echo.
pause