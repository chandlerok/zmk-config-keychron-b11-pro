#!/usr/bin/env bash
# Build the B11 Pro firmware from this config repo.
#
# Needs: git, cmake, ninja, dtc, python3, and the GNU Arm Embedded toolchain
# (arm-none-eabi-gcc with newlib). On Debian/Ubuntu:
#   sudo apt install cmake ninja-build device-tree-compiler python3-venv \
#                    gcc-arm-none-eabi libnewlib-arm-none-eabi
#
# The first run clones roughly 2 GB into .west/, zmk/, zephyr/ and modules/.
# Output: build/zephyr/zmk.bin -- the file you flash.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$here"

if [ ! -d .venv ]; then
    echo "==> creating .venv"
    python3 -m venv .venv
    ./.venv/bin/pip install --quiet --upgrade pip
    ./.venv/bin/pip install --quiet west
fi
# shellcheck disable=SC1091
. ./.venv/bin/activate

if [ ! -d .west ]; then
    echo "==> west init (this repo is the manifest)"
    west init -l config
fi
echo "==> west update"
west update
pip install --quiet -r zephyr/scripts/requirements-base.txt
west zephyr-export

# The board uses the distro toolchain rather than the Zephyr SDK.
export ZEPHYR_TOOLCHAIN_VARIANT=gnuarmemb
export GNUARMEMB_TOOLCHAIN_PATH="${GNUARMEMB_TOOLCHAIN_PATH:-/usr}"
unset ZEPHYR_SDK_INSTALL_DIR

echo "==> west build"
# Build from inside zmk/app with no -d. The board's post-build step runs Realtek's
# prepend_header with the hardcoded relative path build/zephyr/zmk.bin, so the
# build directory has to be zmk/app/build.
(
    cd zmk/app
    west build -b keychron -- \
        -DSHIELD=keychron_b11_pro_ansi \
        -DZMK_CONFIG="$here/config"
)

BIN="$here/zmk/app/build/zephyr/zmk.bin"
if [ -f "$BIN" ]; then
    ls -l "$BIN"
    cat <<EOF

Built: $BIN

This file already has the 0x500-byte OTA header prepended by the post-build
step. Flash it with the tool from the ZMK tree, not by copying it to a drive:

  python3 zmk/b11-pro/b11_dfu.py query
  python3 zmk/b11-pro/b11_dfu.py send "$BIN"
  python3 zmk/b11-pro/b11_dfu.py send "$BIN" --switch
EOF
else
    echo "build did not produce $BIN" >&2
    exit 1
fi
