#!/usr/bin/env bash
set -euo pipefail

# Move to repo root (where this script lives in scripts/)
cd "$(dirname "$0")/.."

# --- Python virtual environment + west ---
python3 -m venv .venv
# shellcheck disable=SC1091
source .venv/bin/activate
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
# Zephyr tree will be at ./zephyr (inside this workspace) after west update
pip install -r zephyr/scripts/requirements-base.txt
# Twister test runner (Module 4 slide 7_1) and coverage tools (slide 8_2)
pip install -r zephyr/scripts/requirements-build-test.txt -r zephyr/scripts/requirements-run-test.txt
# requirements-build.txt is not present in all versions, so just ensure pyelftools exists
pip install pyelftools

# --- Optional: Trace viewer dependency check (bt2) ---
if python -c "import importlib.util, sys; sys.exit(0 if importlib.util.find_spec('bt2') else 1)"; then
  echo "Optional dependency bt2 found (Zephyr trace viewer ready)."
else
  cat <<'EOF'

Note: Optional dependency 'bt2' (Babeltrace 2 Python bindings) is not installed.
The Zephyr trace viewer script requires bt2:
  python zephyr-esp32s3-course/scripts/zephyr_trace_viewer.py --trace <ctf_dir>

On Ubuntu/WSL:
  sudo apt install -y babeltrace2 python3-bt2

EOF
fi

# --- Toolchain discovery: course assumes $HOME/zephyr-sdk ---
SDK_DIR="${ZEPHYR_SDK_INSTALL_DIR:-"$HOME/zephyr-sdk"}"

XTENSA_GDB_BASE="$SDK_DIR/xtensa-espressif_esp32s3_zephyr-elf/bin"
XTENSA_GDB="$XTENSA_GDB_BASE/xtensa-espressif_esp32s3_zephyr-elf-gdb"
[ -x "$XTENSA_GDB" ] || XTENSA_GDB="${XTENSA_GDB}.exe"

if [ -x "$XTENSA_GDB" ]; then
    export ZEPHYR_TOOLCHAIN_VARIANT=zephyr
    export ZEPHYR_SDK_INSTALL_DIR="$SDK_DIR"
    echo "SDK detected at: $ZEPHYR_SDK_INSTALL_DIR"
else
  cat <<'EOF'

Zephyr SDK not detected in $HOME/zephyr-sdk.

This course assumes a user-local install in your home directory.

To install the SDK for Linux x86_64:

  SDK_VERSION=0.17.4

  wget "https://github.com/zephyrproject-rtos/sdk-ng/releases/download/v${SDK_VERSION}/zephyr-sdk-${SDK_VERSION}_linux-x86_64.tar.xz"

  tar xf "zephyr-sdk-${SDK_VERSION}_linux-x86_64.tar.xz"
  mv "zephyr-sdk-${SDK_VERSION}" "$HOME/zephyr-sdk"

  "$HOME/zephyr-sdk/setup.sh"

Then, set the environment variables (for the current shell):

  export ZEPHYR_TOOLCHAIN_VARIANT=zephyr
  export ZEPHYR_SDK_INSTALL_DIR="$HOME/zephyr-sdk"

Optionally, make these permanent by adding to ~/.bashrc:

  echo 'export ZEPHYR_TOOLCHAIN_VARIANT=zephyr' >> "$HOME/.bashrc"
  echo 'export ZEPHYR_SDK_INSTALL_DIR="$HOME/zephyr-sdk"' >> "$HOME/.bashrc"

After installing, open a new terminal, go to the workspace, activate the venv, and run your build, e.g.:

  cd zephyr-esp32s3-workspace
  source .venv/bin/activate
  cd zephyr-esp32s3-course
  python scripts/build.py --app welcome --clean

EOF
fi

echo "Bootstrap finished."
