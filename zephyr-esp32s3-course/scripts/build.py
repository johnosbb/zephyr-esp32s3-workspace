#!/usr/bin/env python3
import argparse, os, platform, subprocess, sys
from pathlib import Path

def run(cmd, cwd=None):
    print("+", " ".join(cmd))
    subprocess.check_call(cmd, cwd=cwd)

# Windows Smart App Control blocks the Zephyr SDK's unsigned ranlib.exe while
# still permitting the (equally unsigned) ar.exe, failing every build at the
# archive-index step with "blocked by your organization's Device Guard policy".
# The verdict is a cloud reputation lookup, so it can appear on a machine that
# has been building fine for months, with no local change.
#
# `ranlib archive.a` is defined as equivalent to `ar s archive.a`, so pointing
# CMake's archive-finish step at ar produces an identical index. This is a
# no-op on machines where ranlib is not blocked, and on Linux/macOS.
ARCHIVE_FINISH = "<CMAKE_AR> s <TARGET>"

def archive_finish_args(prefix=""):
    """CMake -D args replacing ranlib with `ar s`. prefix scopes to a sysbuild image."""
    return [f"-D{prefix}CMAKE_{lang}_ARCHIVE_FINISH={ARCHIVE_FINISH}"
            for lang in ("C", "CXX", "ASM")]

def main():
    repo = Path(__file__).resolve().parent.parent
    p = argparse.ArgumentParser()
    p.add_argument("--app", default="welcome")
    p.add_argument("--board", default="esp32s3_devkitc/esp32s3/procpu")
    p.add_argument("--overlay", default="boards/esp32s3_devkitc.overlay")
    p.add_argument("--build-dir", default="")
    p.add_argument("--clean", action="store_true")
    p.add_argument("--flash", action="store_true")
    p.add_argument("--erase", action="store_true")
    p.add_argument("--monitor", action="store_true")
    p.add_argument("--debug", action="store_true")
    p.add_argument("--sysbuild", action="store_true")
    p.add_argument("--port", default="")
    p.add_argument("--board-root", default="")
    p.add_argument("--gdb-path", default="")
    args = p.parse_args()

    build = Path(args.build_dir) if args.build_dir else Path("build") / args.app
    src = repo / "apps" / args.app

    # Auto-enable sysbuild when the app declares a sysbuild.conf. Mirrors
    # `west build`'s native auto-detection so students don't have to remember
    # the --sysbuild flag for apps that already declare the intent in a file.
    if not args.sysbuild and (src / "sysbuild.conf").exists():
        print(f"+ {src / 'sysbuild.conf'} detected — enabling --sysbuild")
        args.sysbuild = True

    if args.clean and build.exists():
        if platform.system() == "Windows":
            run(["cmd","/c","rmdir","/s","/q", str(build.resolve())])
        else:
            run(["rm","-rf", str(build)])

    prj_conf = src / "prj.conf"
    conf_files = [str(prj_conf.resolve().as_posix())]
    secrets = src / "wifi_secrets.conf"
    wants_wifi = False
    try:
        prj_text = prj_conf.read_text()
        wants_wifi = "CONFIG_WIFI_CREDENTIALS=y" in prj_text
    except OSError:
        pass

    if wants_wifi:
        if not secrets.exists():
            secrets.write_text(
                "# Local Wi-Fi credentials (not committed)\n"
                "CONFIG_WIFI_CREDENTIALS_STATIC_SSID=\"your_ssid\"\n"
                "CONFIG_WIFI_CREDENTIALS_STATIC_PASSWORD=\"your_password\"\n"
            )
            print(f"+ created {secrets}")
        conf_files.append(str(secrets.resolve().as_posix()))

    mqtt_secrets = src / "mqtt_secrets.conf"
    wants_mqtt = False
    try:
        wants_mqtt = "CONFIG_MQTT_CREDENTIALS=y" in prj_text
    except NameError:
        pass

    if wants_mqtt:
        if not mqtt_secrets.exists():
            mqtt_secrets.write_text(
                "# Local MQTT broker credentials (not committed)\n"
                "CONFIG_MQTT_BROKER_USERNAME=\"your_username\"\n"
                "CONFIG_MQTT_BROKER_PASSWORD=\"your_password\"\n"
            )
            print(f"+ created {mqtt_secrets}")
        conf_files.append(str(mqtt_secrets.resolve().as_posix()))

    cloud_secrets = src / "cloud_secrets.conf"
    wants_cloud = False
    try:
        wants_cloud = "CONFIG_EI_CLOUD_UPLOAD=y" in prj_text
    except NameError:
        pass

    if wants_cloud:
        if not cloud_secrets.exists():
            cloud_secrets.write_text(
                "# Edge Impulse credentials (not committed)\n"
                "# Get API key from: Edge Impulse Dashboard > Keys\n"
                "CONFIG_EI_API_KEY=\"ei_...\"\n"
                "# Resolve IP: nslookup ingestion.edgeimpulse.com\n"
                "CONFIG_EI_INGEST_IP=\"52.30.163.44\"\n"
            )
            print(f"+ created {cloud_secrets}")
        conf_files.append(str(cloud_secrets.resolve().as_posix()))

    # Skip build when only --monitor is requested (no --clean, --flash, or --debug)
    monitor_only = args.monitor and not args.clean and not args.flash and not args.debug
    if not monitor_only:
        if args.sysbuild:
            overlay_abs = str((src / args.overlay).resolve().as_posix())
            west = ["west","build","--sysbuild","-p","always",
                    "-b",args.board,"-d",str(build),str(src),
                    "--",
                    f"-D{args.app}_DTC_OVERLAY_FILE={overlay_abs}",
                    f"-D{args.app}_CONF_FILE={';'.join(conf_files)}"]
            # Sysbuild scopes CMake variables per image, so apply to both.
            west += archive_finish_args(f"{args.app}_") + archive_finish_args("mcuboot_")
            sysbuild_conf = src / "sysbuild.conf"
            if sysbuild_conf.exists():
                west.append(f"-DSB_CONF_FILE={str(sysbuild_conf.resolve().as_posix())}")
            mcuboot_conf = src / "sysbuild" / "mcuboot.conf"
            if mcuboot_conf.exists():
                west.append(f"-Dmcuboot_CONF_FILE={str(mcuboot_conf.resolve().as_posix())}")
        else:
            west = ["west","build","-p","always","-b",args.board,"-d",str(build),str(src),
                    "--"]
            overlay_path = src / args.overlay
            if args.overlay and overlay_path.exists():
                west.append(f"-DDTC_OVERLAY_FILE={args.overlay}")
            west.append(f"-DCONF_FILE={';'.join(conf_files)}")
            west += archive_finish_args()
            if args.board_root:
                west.append(f"-DBOARD_ROOT={args.board_root}")
        run(west, cwd=repo)

    if args.erase:
        cmd = ["esptool", "--chip", "esp32s3"]
        if args.port: cmd += ["--port", args.port]
        cmd += ["erase_flash"]
        run(cmd, cwd=repo)

    if args.flash:
        cmd = ["west","flash","-d",str(build)]
        if args.port: cmd += ["--esp-device", args.port]
        run(cmd, cwd=repo)

    if args.sysbuild:
        elf = build / "app" / "zephyr" / "zephyr.elf"
    else:
        elf = build / "zephyr" / "zephyr.elf"
    if args.debug:
        if not elf.exists():
            sys.exit(f"ELF not found: {elf}")
        gdb = args.gdb_path
        if not gdb:
            sdk = os.environ.get("ZEPHYR_SDK_INSTALL_DIR","")
            if sdk:
                g = Path(sdk)/"xtensa-espressif_esp32s3_zephyr-elf"/"bin"
                gdb = str((g/("xtensa-espressif_esp32s3_zephyr-elf-gdb.exe"
                               if platform.system()=="Windows" else
                               "xtensa-espressif_esp32s3_zephyr-elf-gdb")).resolve())
        if not gdb or not Path(gdb).exists():
            sys.exit("GDB not found. Use --gdb-path or set ZEPHYR_SDK_INSTALL_DIR.")
        run([gdb, str(elf)], cwd=repo)

    if args.monitor:
        if not build.exists():
            sys.exit(f"Build dir not found: {build}")
        cmd = ["west", "espressif", "monitor"]
        if args.port:
            cmd += ["-p", args.port]
        run(cmd, cwd=build)

if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as e:
        sys.exit(e.returncode)


# Usage
# --app <name>       Required. The application folder inside apps/
# --clean            Deletes the build directory before rebuilding
# --flash            Flash the firmware to the ESP32S3 after building
# --erase            Erase entire flash before flashing (useful after flash size change)
# --monitor          Open Espressif’s serial monitor (skips build when used alone)
# --port <port>      Specify USB/serial port (COMx on Windows, /dev/ttyUSBx on Linux)
# --debug            Launch GDB (only if supported by your SDK setup)
# --board <board>    Optional override; defaults to esp32s3_devkitc/esp32s3/procpu
# --overlay <file>   Optional overlay; defaults to app’s boards/*.overlay if present
# --board-root <dir> Board root for custom boards (adds -DBOARD_ROOT=<dir>)
# --sysbuild         Use sysbuild (MCUboot + app). Needed for OTA demos.

# python scripts/build.py --app welcome --clean
# python scripts/build.py --app welcome --clean --flash
# python scripts/build.py --app welcome --flash --monitor --port /dev/ttyUSB0
# python scripts\build.py --app welcome --flash --monitor --port COM12
# python scripts/build.py --app welcome --flash --monitor --port /dev/ttyACM0
# python scripts/build.py --app blinky --board esp32s3_course_board/esp32s3/procpu --board-root . --clean --flash --port COM12 --monitor
