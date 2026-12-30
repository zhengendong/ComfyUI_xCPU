# ComfyUI_xCPU — Intel 核显（XPU）启动包

给 ComfyUI 加上 Intel 核显（Arc / Core Ultra 集显）启动能力。
不带模型、不带工作流、不带图片。

核显启动靠的不是启动脚本本身，而是 **Intel XPU 版 PyTorch**——
只加一个 bat 文件、环境里还是 CUDA/CPU 版 PyTorch，核显照样调不起来。
本包做的就是把 XPU 环境装好，再配上核显启动脚本。

## 两种用法

### A. 已经有 ComfyUI，只想加核显启动

1. 先把 **Intel 显卡驱动更新到最新版**，重启电脑。
2. 下载本仓库 ZIP，把里面的文件解压到你现有 ComfyUI 的**上一级目录**
   （即和 `ComfyUI` 文件夹并排；解压进 ComfyUI 文件夹内部也可以）。
3. 双击 `install.bat`。脚本会自动识别已有 ComfyUI，只在旁边新建一个
   独立的核显环境 `python_intel` 并装 XPU 版 PyTorch，
   **不动你的模型、插件、工作流，也不影响原来的启动方式**。
4. 双击 `run_intel_gpu.bat`，浏览器自动打开 http://127.0.0.1:8188 ，
   这就是核显启动。原来的 `run_nvidia_gpu.bat` 等照常可用。

注意：核显环境是独立的，你已有插件的额外依赖不在里面，
个别插件可能报缺依赖，用 ComfyUI-Manager 在核显环境下补装即可；
ComfyUI 本体启动不受影响。

### B. 还没有 ComfyUI，从零装

1. 更新 Intel 显卡驱动，重启。
2. 下载本仓库 ZIP，解压到任意目录（路径尽量不要有中文和空格）。
3. 双击 `install.bat`，它会连 ComfyUI 本体（固定版本）一起装好。
4. 双击 `run_intel_gpu.bat` 启动。模型自己准备，
   放进 `ComfyUI\models\checkpoints` 等对应子目录。

首次安装需要联网下载数 GB（PyTorch 核显版体积大），耐心等它跑完。
看到 `Install complete` 就是装好了，安装脚本最后会自动检测核显是否可用。

## 固定版本组合（实测跑通）

| 组件 | 版本 |
|---|---|
| ComfyUI | 0.27.0（固定 commit `8e2e54e2`） |
| PyTorch | 2.8.0+xpu（Intel XPU 版，torchvision 0.23.0 / torchaudio 2.8.0） |
| Python | 3.10.11（包内自带便携版，不污染系统 Python） |
| 实测硬件 | Intel Arc B390 核显，驱动 32.0.101.8991，Windows 11 |

安装脚本做的事情：下载便携 Python → 下载固定版本 ComfyUI → 从 PyTorch 官方 XPU 源安装核显版 PyTorch → 安装固定版本依赖 → 检测 `torch.xpu.is_available()`。全部装在本目录内，删掉目录即卸载干净。

启动参数：`--listen 127.0.0.1 --port 8188 --fp32-vae`。
内存紧张（16 GB）时可以改 `run_intel_gpu.bat`，换成省内存参数：
`--cache-none --reserve-vram 3 --fp16-vae`。

## 常见问题

**安装最后报 XPU not available**：驱动太旧或没重启。更新 Intel 显卡驱动、重启，再跑一次 `install.bat`（已下载的部分不会重复下载）。

**下载很慢或失败**：安装包从 python.org、GitHub、`download.pytorch.org` 下载，国内直连通常很慢甚至超时。开代理软件（系统代理模式即可，安装脚本会自动识别）后重跑 `install.bat`，脚本会自动重试、已下载部分不重复下载。

**8188 端口被占用**：已有 ComfyUI 在运行，先关掉它；或改 `run_intel_gpu.bat` 里的 `--port`。

**启动了但出图慢**：核显共享系统内存，速度和独显没法比。优先用 GGUF / FP8 量化模型、降低分辨率，这是核显的正常体验。

## 说明

- ComfyUI 本体是 [comfyanonymous/ComfyUI](https://github.com/comfyanonymous/ComfyUI)（GPL-3.0），安装时从官方仓库下载，本仓库不包含其代码。
- 官方也提供 Intel 便携包；本包的差异是固定实测版本组合、核显启动参数和中文说明，避免版本漂移导致装不上。
- 本仓库脚本以 MIT 协议开源。
