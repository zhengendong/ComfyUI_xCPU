@echo off
chcp 65001 >nul
cd /d "%~dp0"
if not exist "%~dp0python_intel\python.exe" goto not_installed
set "COMFY_MAIN="
if exist "%~dp0ComfyUI\main.py" set "COMFY_MAIN=%~dp0ComfyUI\main.py"
if exist "%~dp0main.py" set "COMFY_MAIN=%~dp0main.py"
if not defined COMFY_MAIN goto not_installed
echo 正在用 Intel 核显启动 ComfyUI，浏览器会自动打开 http://127.0.0.1:8188
"%~dp0python_intel\python.exe" -s "%COMFY_MAIN%" --listen 127.0.0.1 --port 8188 --fp32-vae --auto-launch
pause
exit /b %ERRORLEVEL%
:not_installed
echo 还没安装，请先双击 install.bat 完成安装。
pause
exit /b 1
