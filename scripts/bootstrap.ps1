# Bootstrap for the zephyr-v4.4 course track (Zephyr v4.4.x, Zephyr SDK 1.0.x).
# The main branch is the v4.0.0 track and has its own bootstrap.
param(
  # Leave empty to install the SDK version that zephyr/SDK_VERSION asks for
  # into $HOME\zephyr-sdk-<version>.
  [string]$SdkDir = ""
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Move to workspace root (this script lives in <workspace>\scripts)
Set-Location (Join-Path $PSScriptRoot '..')

# --- Python virtual environment + west ---
python -m venv .venv
. .\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install west

# --- Initialize west workspace using the course subdir as manifest ---
if (-not (Test-Path .west)) { west init -l zephyr-esp32s3-course }
west update --narrow -o=--depth=1
west zephyr-export
west blobs fetch hal_espressif

# --- MCUboot image signing tool (needed for OTA demos) ---
pip install imgtool smpmgr

# --- Zephyr Python requirements ---
pip install -r zephyr\scripts\requirements-base.txt
# Twister test runner (Module 4 slide 7_1) and coverage tools (slide 8_2)
pip install -r zephyr\scripts\requirements-build-test.txt -r zephyr\scripts\requirements-run-test.txt
pip install pyelftools

# --- Optional: Trace viewer dependency check (bt2) ---
$bt2Present = $false
try {
    $bt2Check = python -c "import importlib.util; print(importlib.util.find_spec('bt2') is not None)"
    $bt2Present = ($bt2Check -match "True")
} catch {
    $bt2Present = $false
}
if (-not $bt2Present) {
    Write-Host @"

Note: Optional dependency 'bt2' (Babeltrace 2 Python bindings) is not installed in this venv.
The Zephyr trace viewer script requires bt2:
  python zephyr-esp32s3-course\scripts\zephyr_trace_viewer.py --trace <ctf_dir>

On Windows, the recommended approach is to run the viewer in WSL/Linux where:
  sudo apt install -y babeltrace2 python3-bt2

"@
}

# --- Zephyr SDK (version taken from the Zephyr tree) ---
$SdkVersion = (Get-Content zephyr\SDK_VERSION -Raw).Trim()
if (-not $SdkDir) { $SdkDir = Join-Path $HOME "zephyr-sdk-$SdkVersion" }

$versionFile = Join-Path $SdkDir 'sdk_version'
$haveSdk = (Test-Path $versionFile) -and
           ((Get-Content $versionFile -Raw).Trim() -eq $SdkVersion) -and
           (Test-Path (Join-Path $SdkDir 'gnu\xtensa-espressif_esp32s3_zephyr-elf'))

if ($haveSdk) {
    Write-Host "Zephyr SDK $SdkVersion found at $SdkDir"
} else {
    # The SDK setup script unpacks toolchains with 7-Zip and needs 7z on PATH.
    if (-not (Get-Command 7z -ErrorAction SilentlyContinue)) {
        $sevenZip = 'C:\Program Files\7-Zip'
        if (Test-Path (Join-Path $sevenZip '7z.exe')) {
            $env:PATH = "$sevenZip;$env:PATH"
        } else {
            throw "7-Zip is required to install the Zephyr SDK. Install it (winget install 7zip.7zip) and rerun."
        }
    }
    Write-Host "Installing Zephyr SDK $SdkVersion (ESP32-S3 toolchain only) to $SdkDir ..."
    west sdk install --version $SdkVersion -d $SdkDir -t xtensa-espressif_esp32s3_zephyr-elf
}

# --- Do NOT set ZEPHYR_SDK_INSTALL_DIR permanently ---
# The v4.0 track's bootstrap sets it for the whole user account. Setting it
# here as well would break whichever track was set up first. Instead,
# scripts\build.py picks the SDK that matches this workspace's Zephyr tree.
$current = [Environment]::GetEnvironmentVariable('ZEPHYR_SDK_INSTALL_DIR', 'User')
if ($current -and ($current -ne $SdkDir)) {
    Write-Host @"

Note: ZEPHYR_SDK_INSTALL_DIR is set to $current for your user account
(probably by the v4.0 track). scripts\build.py handles this for you. If you run
'west build' by hand in this workspace, first set it for that terminal:
  `$env:ZEPHYR_SDK_INSTALL_DIR = "$SdkDir"

"@
}

Write-Host "Bootstrap complete (zephyr-v4.4 track). SDK: $SdkDir"
