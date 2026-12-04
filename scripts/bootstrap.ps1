param(
  [string]$SdkDir = "C:\Users\johno\zephyr-sdk-0.17.4"  # change if you installed elsewhere
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Move to workspace root (this script lives in zephyr-esp32s3-workspace\scripts)
Set-Location (Join-Path $PSScriptRoot '..')

# --- Python virtual environment + west ---
python -m venv .venv
. .\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install west

# --- Initialize west workspace using the course subdir as manifest ---
west init -l zephyr-esp32s3-course
west update
west zephyr-export
west blobs fetch hal_espressif

# --- MCUboot image signing tool (needed for OTA demos) ---
pip install imgtool smpmgr

# --- Zephyr Python requirements ---
# Zephyr tree will be at .\zephyr after west update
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

# --- Verify SDK ---
$gdb = Join-Path $SdkDir 'xtensa-espressif_esp32s3_zephyr-elf\bin\xtensa-espressif_esp32s3_zephyr-elf-gdb.exe'
if (-not (Test-Path $gdb)) {
    Write-Host @"
Zephyr SDK not detected.

1) Download and install the Windows SDK:
   https://github.com/zephyrproject-rtos/sdk-ng/releases

2) Set environment variables (replace path if needed):
   setx ZEPHYR_TOOLCHAIN_VARIANT zephyr
   setx ZEPHYR_SDK_INSTALL_DIR "$SdkDir"

Then open a NEW PowerShell and rerun builds.
"@
    exit 0
}

# Persist env for future shells; current shell also needs them
setx ZEPHYR_TOOLCHAIN_VARIANT zephyr | Out-Null
setx ZEPHYR_SDK_INSTALL_DIR "$SdkDir" | Out-Null
$env:ZEPHYR_TOOLCHAIN_VARIANT = 'zephyr'
$env:ZEPHYR_SDK_INSTALL_DIR = $SdkDir

Write-Host "Bootstrap complete. SDK: $env:ZEPHYR_SDK_INSTALL_DIR"
