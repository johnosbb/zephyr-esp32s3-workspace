#!/usr/bin/env bash
# Bootstrap for the zephyr-v4.4 course track (Zephyr v4.4.x, Zephyr SDK 1.0.x).
# The main branch is the v4.0.0 track and has its own bootstrap.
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
[ -d .west ] || west init -l zephyr-esp32s3-course
west update --narrow -o=--depth=1
west zephyr-export
west blobs fetch hal_espressif

# --- MCUboot image signing tool (needed for OTA demos) ---
pip install imgtool smpmgr

# --- Zephyr Python requirements ---
pip install -r zephyr/scripts/requirements-base.txt
# Twister test runner (Module 4 slide 7_1) and coverage tools (slide 8_2)
pip install -r zephyr/scripts/requirements-build-test.txt -r zephyr/scripts/requirements-run-test.txt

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

# --- Zephyr SDK (version taken from the Zephyr tree) ---
SDK_VERSION="$(tr -d '[:space:]' < zephyr/SDK_VERSION)"
SDK_DIR="${1:-"$HOME/zephyr-sdk-$SDK_VERSION"}"

if [ "$(tr -d '[:space:]' < "$SDK_DIR/sdk_version" 2>/dev/null)" = "$SDK_VERSION" ] &&
   [ -d "$SDK_DIR/gnu/xtensa-espressif_esp32s3_zephyr-elf" ]; then
  echo "Zephyr SDK $SDK_VERSION found at $SDK_DIR"
else
  echo "Installing Zephyr SDK $SDK_VERSION (ESP32-S3 toolchain only) to $SDK_DIR ..."
  west sdk install --version "$SDK_VERSION" -d "$SDK_DIR" -t xtensa-espressif_esp32s3_zephyr-elf
fi

# --- Do NOT export ZEPHYR_SDK_INSTALL_DIR in ~/.bashrc ---
# The v4.0 track uses a different SDK. scripts/build.py picks the SDK that
# matches this workspace's Zephyr tree, so both tracks can live side by side.
if [ -n "${ZEPHYR_SDK_INSTALL_DIR:-}" ] && [ "$ZEPHYR_SDK_INSTALL_DIR" != "$SDK_DIR" ]; then
  cat <<EOF

Note: ZEPHYR_SDK_INSTALL_DIR is set to $ZEPHYR_SDK_INSTALL_DIR
(probably for the v4.0 track). scripts/build.py handles this for you. If you run
'west build' by hand in this workspace, first set it for that shell:
  export ZEPHYR_SDK_INSTALL_DIR="$SDK_DIR"

EOF
fi

echo "Bootstrap finished (zephyr-v4.4 track). SDK: $SDK_DIR"
echo "Next:  source .venv/bin/activate && cd zephyr-esp32s3-course && python scripts/build.py --app welcome --clean"
