# ComfyUI Intel iGPU (XPU) launch installer -- two modes, auto-detected:
#   A) Existing ComfyUI found next to this script (.\ComfyUI\main.py)
#      or this script sits inside a ComfyUI folder (.\main.py):
#      only adds a separate XPU environment (python_intel) and the
#      run_intel_gpu.bat launcher. Existing models / custom nodes /
#      user data and the original (e.g. NVIDIA) environment are untouched.
#   B) No ComfyUI found: also downloads ComfyUI 0.27.0 (pinned commit).
# Either way the XPU environment is Python 3.10.11 (embeddable) +
# PyTorch 2.8.0+xpu + pinned dependencies.
# No models, no workflows, no images are included.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# Respect a proxy if one is configured: HTTPS_PROXY/HTTP_PROXY env vars
# first, otherwise the Windows system proxy (most proxy apps set that).
# pip only reads env vars, so export it for the pip steps below.
$script:Proxy = $env:HTTPS_PROXY
if (-not $script:Proxy) { $script:Proxy = $env:HTTP_PROXY }
if (-not $script:Proxy) {
    $ie = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
    if ($ie.ProxyEnable -eq 1 -and $ie.ProxyServer) {
        $server = ($ie.ProxyServer -split ';')[0]
        if ($server -match '=') { $server = ($server -split '=')[-1] }
        if ($server -notmatch '^https?://') { $server = "http://$server" }
        $script:Proxy = $server
    }
}
if ($script:Proxy) {
    Write-Host "[proxy] using $script:Proxy"
    $env:HTTPS_PROXY = $script:Proxy
    $env:HTTP_PROXY = $script:Proxy
}
$root = $PSScriptRoot
Set-Location $root
$cache = Join-Path $root '.cache'
New-Item -ItemType Directory -Force -Path $cache | Out-Null

function Download($url, $dest) {
    if (Test-Path $dest) { Write-Host "[skip] already downloaded: $dest"; return }
    $part = "$dest.part"
    for ($i = 1; $i -le 3; $i++) {
        try {
            Write-Host "[download] $url"
            if (Test-Path $part) { Remove-Item $part -Force }
            $params = @{ Uri = $url; OutFile = $part; UseBasicParsing = $true; TimeoutSec = 600 }
            if ($script:Proxy) { $params.Proxy = $script:Proxy }
            Invoke-WebRequest @params
            Move-Item $part $dest
            return
        } catch {
            Write-Host "[retry $i/3] $($_.Exception.Message)"
            if (Test-Path $part) { Remove-Item $part -Force }
            Start-Sleep -Seconds 3
        }
    }
    throw "Download failed: $url"
}

# --- 0. Intel GPU check (warn only) ---
$gpus = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match 'Intel' }
if ($gpus) {
    $gpus | ForEach-Object { Write-Host "[gpu] $($_.Name)  driver $($_.DriverVersion)" }
} else {
    Write-Host "[warn] No Intel GPU detected. This package targets Intel Arc / Core Ultra iGPUs."
    Write-Host "[warn] Install the latest Intel graphics driver first, then re-run install.bat."
}

# --- 0b. Detect an existing ComfyUI ---
$comfyDir = $null
if (Test-Path (Join-Path $root 'ComfyUI\main.py')) {
    $comfyDir = Join-Path $root 'ComfyUI'
} elseif (Test-Path (Join-Path $root 'main.py')) {
    $comfyDir = $root
}
if ($comfyDir) {
    Write-Host "[mode] existing ComfyUI found: $comfyDir"
    Write-Host '[mode] only adding the XPU environment + launcher, nothing else is touched'
} else {
    Write-Host '[mode] no existing ComfyUI, will download ComfyUI 0.27.0 as well'
}

# --- 1. Embeddable Python 3.10.11 ---
# Named python_intel (not python_embeded) so it never collides with
# the NVIDIA portable build's environment in an existing install.
$pyDir = Join-Path $root 'python_intel'
$py = Join-Path $pyDir 'python.exe'
if (-not (Test-Path $py)) {
    $pyZip = Join-Path $cache 'python-3.10.11-embed-amd64.zip'
    Download 'https://www.python.org/ftp/python/3.10.11/python-3.10.11-embed-amd64.zip' $pyZip
    Expand-Archive -Path $pyZip -DestinationPath $pyDir -Force
    # Enable site-packages in the embeddable distribution, and put the
    # ComfyUI folder on sys.path (the embeddable ._pth replaces the
    # default path, so the script folder is NOT added automatically).
    # '../ComfyUI' covers python_intel sitting next to the ComfyUI
    # folder; '..' covers python_intel sitting inside it.
    $pth = Join-Path $pyDir 'python310._pth'
    @('../ComfyUI', '..', 'python310.zip', '.', 'Lib\site-packages', 'import site') |
        Set-Content -Path $pth -Encoding ASCII
    $getPip = Join-Path $cache 'get-pip.py'
    Download 'https://bootstrap.pypa.io/get-pip.py' $getPip
    & $py $getPip --no-warn-script-location
    if ($LASTEXITCODE -ne 0) { throw 'pip bootstrap failed' }
} else {
    Write-Host '[skip] python_intel already exists'
}
& $py -V

# --- 2. ComfyUI 0.27.0, pinned commit (fresh mode only) ---
$commit = '8e2e54e2b8fd2623e5bc255b7c90ccf09bcb04bb'
if (-not $comfyDir) {
    $comfyDir = Join-Path $root 'ComfyUI'
    $comfyZip = Join-Path $cache "ComfyUI-$commit.zip"
    Download "https://codeload.github.com/comfyanonymous/ComfyUI/zip/$commit" $comfyZip
    $extract = Join-Path $cache 'comfy-extract'
    if (Test-Path $extract) { Remove-Item $extract -Recurse -Force }
    Expand-Archive -Path $comfyZip -DestinationPath $extract -Force
    Move-Item (Join-Path $extract "ComfyUI-$commit") $comfyDir
} else {
    Write-Host '[skip] ComfyUI already exists'
}

# --- 3. PyTorch XPU build (Intel GPU) ---
Write-Host '[pip] installing PyTorch 2.8.0+xpu (large download, please wait)...'
& $py -m pip install --no-warn-script-location --timeout 120 --retries 5 `
    'torch==2.8.0' 'torchvision==0.23.0' 'torchaudio==2.8.0' `
    --index-url 'https://download.pytorch.org/whl/xpu'
if ($LASTEXITCODE -ne 0) { throw 'PyTorch XPU install failed' }

# --- 4. ComfyUI dependencies (pinned to the tested combination) ---
Write-Host '[pip] installing ComfyUI dependencies...'
& $py -m pip install --no-warn-script-location --timeout 120 --retries 5 `
    -r (Join-Path $root 'requirements-intel.txt')
if ($LASTEXITCODE -ne 0) { throw 'Dependency install failed' }

# --- 5. Verify the Intel GPU is actually usable ---
Write-Host '[check] verifying Intel XPU...'
& $py -c "import sys, torch; ok = hasattr(torch, 'xpu') and torch.xpu.is_available(); print('torch', torch.__version__); print('xpu_available', ok); print('device', torch.xpu.get_device_name(0) if ok else '-'); sys.exit(0 if ok else 2)"
if ($LASTEXITCODE -ne 0) {
    throw 'Intel XPU not available. Update the Intel graphics driver to the latest version, reboot, then re-run install.bat.'
}

Write-Host ''
Write-Host '=================================================='
Write-Host ' Install complete. Double-click run_intel_gpu.bat'
Write-Host ' then open http://127.0.0.1:8188 in your browser.'
Write-Host ' Models go into the ComfyUI models\checkpoints folder.'
Write-Host '=================================================='
