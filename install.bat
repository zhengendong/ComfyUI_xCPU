@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo 正在安装 ComfyUI 核显版基本包（首次需要联网下载数 GB，请耐心等待）...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1"
if errorlevel 1 (
  echo.
  echo 安装失败，请看上面的报错。常见原因：网络问题、Intel 显卡驱动太旧。
)
pause
