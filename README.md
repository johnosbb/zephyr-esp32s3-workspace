# Development Environment Setup

This course uses **Zephyr**, **west**, and a **Python virtual environment**.  
The setup is designed so that students can get started with minimal effort.

> **This is the Zephyr v4.4 track** (Zephyr v4.4.2, Zephyr SDK 1.0.1). It lives on the `zephyr-v4.4` branch, so clone with `-b zephyr-v4.4` as shown below. A plain `git clone` without `-b` gives you the `main` branch, which is the Zephyr v4.0 track.

---

## Overview of the Environment

The repo you clone (zephyr-esp32s3-course) becomes the west workspace root. Inside it, a second folder also called zephyr-esp32s3-course contains the manifest (west.yml) and all course material. The bootstrap script creates a Python virtual environment, installs west, initializes the workspace using west init -l zephyr-esp32s3-course, downloads Zephyr and its modules into the workspace, and installs the Zephyr SDK. This structure means students can simply clone the repo, run the bootstrap script, and have a full Zephyr environment created automatically.

Because the outer and inner folders share a name, it helps to know which is which:

```text
zephyr-esp32s3-course/            <- the folder git clone creates (workspace root)
├── .venv/                        <- Python virtual environment (activate from here)
├── .west/
├── zephyr/                       <- Zephyr source, downloaded by bootstrap
├── modules/                      <- Zephyr modules, downloaded by bootstrap
├── scripts/                      <- bootstrap.sh / bootstrap.ps1
└── zephyr-esp32s3-course/        <- manifest and course material (build from here)
    ├── west.yml
    ├── apps/
    └── scripts/                  <- build.py
```

Inside the inner zephyr-esp32s3-course, the apps/ directory is the main home for the examples. Each app lives in its own subfolder, for example apps/welcome/, with the conventional Zephyr structure: CMakeLists.txt, prj.conf, and src/main.c (plus any extra source files). Device tree overlays or app-specific board tweaks sit in apps/<app-name>/boards/ (as we have with apps/welcome/boards/esp32s3_devkitc.overlay).

## Prerequisites

Bootstrap installs the Python packages and the Zephyr SDK, but it needs these host tools to be installed first. Zephyr v4.4 needs **Python 3.12 or newer**, **CMake 3.20.5 or newer**, and the **devicetree compiler (dtc) 1.4.6 or newer**.

### Ubuntu / Debian

```bash
sudo apt install --no-install-recommends git cmake ninja-build gperf \
  device-tree-compiler wget python3-dev python3-venv python3-tk xz-utils file
```

Check that `python3 --version` reports 3.12 or newer. Older Ubuntu releases ship an older Python, so you may need to install a newer one.

### macOS

```bash
brew install cmake ninja gperf python3 dtc wget
```

### Windows

```powershell
winget install Kitware.CMake Ninja-build.Ninja oss-winget.gperf Python.Python.3.12 Git.Git oss-winget.dtc 7zip.7zip
```

Close the terminal and open a new PowerShell window afterwards so the new tools are on your `PATH`. Bootstrap needs **7-Zip** to install the SDK. It looks in `C:\Program Files\7-Zip` if `7z` is not on your `PATH`.

## First-Time Setup (Required Once)

Clone the repo and run the bootstrap script.

## Linux / macOS

```bash
git clone -b zephyr-v4.4 https://github.com/johnosbb/zephyr-esp32s3-course.git
cd zephyr-esp32s3-course
./scripts/bootstrap.sh
```

## Windows (PowerShell)

```powershell
git clone -b zephyr-v4.4 https://github.com/johnosbb/zephyr-esp32s3-course.git
cd zephyr-esp32s3-course
.\scripts\bootstrap.ps1
```

### What the bootstrap script does

- Creates a Python virtual environment (`.venv`)
- Installs **west**
- Initializes west using this repo as the manifest
- Downloads Zephyr + required modules (`west update`) and the Espressif binary blobs
- Installs the Python packages Zephyr needs, plus `imgtool` and `smpmgr` for the OTA demos
- Installs the **Zephyr SDK 1.0.1** (ESP32-S3 toolchain only) into your home directory, as `zephyr-sdk-1.0.1`, if it is not already there. No admin rights are needed.

The first run downloads several hundred MB and can take a while. Running it again skips the SDK if it is already installed.

On Windows, the venv is still active when bootstrap finishes, so you can skip the activation step and go straight to building in the same terminal. On Linux/macOS, the script runs in its own shell, so activate the venv first, as described in [Everyday Usage](#everyday-usage-after-the-first-setup).

---

## The Zephyr SDK

You don't need to install the SDK by hand: bootstrap does it, and `scripts/build.py` finds it.

**Do not set `ZEPHYR_SDK_INSTALL_DIR` permanently** (in `.bashrc`, or with `setx` on Windows). Older instructions, and the v4.0 track, told you to do this. If the variable points at a different SDK, such as 0.17.x from the v4.0 track, `build.py` notices and switches to SDK 1.0.1 for you, so it does no harm when building with `build.py`.

If you run `west build` by hand instead of `build.py`, point that terminal at SDK 1.0.1 first:

```bash
# Linux / macOS
export ZEPHYR_SDK_INSTALL_DIR="$HOME/zephyr-sdk-1.0.1"
```

```powershell
# Windows (PowerShell)
$env:ZEPHYR_SDK_INSTALL_DIR = "$HOME\zephyr-sdk-1.0.1"
```

If the SDK install failed during bootstrap, fix the cause (on Windows, usually missing 7-Zip) and rerun bootstrap, or install it directly with the venv active and from the workspace root:

```bash
# Linux / macOS
west sdk install --version 1.0.1 -d "$HOME/zephyr-sdk-1.0.1" -t xtensa-espressif_esp32s3_zephyr-elf
```

```powershell
# Windows (PowerShell)
west sdk install --version 1.0.1 -d "$HOME\zephyr-sdk-1.0.1" -t xtensa-espressif_esp32s3_zephyr-elf
```

---

## Everyday Usage (After the First Setup)

Whenever you open a new terminal, activate the environment first. Run these from the folder that contains `zephyr-esp32s3-course` (the folder you cloned into).

### Linux / macOS Activating the Environment

```bash
cd zephyr-esp32s3-course
source .venv/bin/activate
```

### Windows (PowerShell) Activating the Environment

```powershell
cd zephyr-esp32s3-course
.\.venv\Scripts\Activate.ps1
```

You can now build any course application. Builds run from the inner zephyr-esp32s3-course folder, so change into it first:

```bash
cd zephyr-esp32s3-course
```

### Linux / macOS Building

```bash
# This should be run from: zephyr-esp32s3-course/zephyr-esp32s3-course
python scripts/build.py --app welcome --clean --flash
```

We can also build with the '--monitor' option and this will allow us connect to the board after it reboots with the newly flashed software.

```bash
python scripts/build.py --app welcome --clean --flash --monitor --port /dev/ttyACM0
```


### Windows (PowerShell) Building

For Windows this should be run from: zephyr-esp32s3-course\zephyr-esp32s3-course

```powershell
python scripts/build.py --app welcome --clean --flash
```

We can also build with the '--monitor' option and this will allow us connect to the board after it reboots with the newly flashed software.

```powershell
python scripts/build.py --app welcome --clean --flash --monitor --port COM12
```

To exit the serial monitor use the ESP-IDF monitor hotkey: ```press Ctrl+]```. You can also try the menu prefix ```Ctrl+T``` then ```Ctrl+X``` to quit. 


## When Should You Re-Run Bootstrap?

Only run the bootstrap script again if:

- You deleted the `.venv` folder
- You checked out the repo in a fresh location
- You intentionally want to download Zephyr modules again
- The SDK install failed during the first run

For normal use, **do not** rerun bootstrap.



## Quick Environment Checks

After activating your environment, you can verify everything is set up. These commands work on Linux, macOS and Windows:

```bash
west --version
west sdk list
```

`west --version` should print a west version. `west sdk list` should include an entry for **1.0.1** whose toolchains include `xtensa-espressif_esp32s3_zephyr-elf`. It may also list other SDKs, such as 0.17.x if you have set up the v4.0 track too; that is fine.

If both look right, your environment is ready.
