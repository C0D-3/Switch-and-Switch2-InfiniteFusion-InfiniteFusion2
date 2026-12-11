#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
export DEVKITPRO=/opt/devkitpro
export DEVKITA64="$DEVKITPRO/devkitA64"
export PATH="$DEVKITA64/bin:$DEVKITPRO/tools/bin:$DEVKITPRO/portlibs/switch/bin:$PATH"
export YACC=$(command -v bison)
work=$(mktemp -d /var/tmp/if-atmosphere.XXXXXXXX)
echo "Build root $work"
cp -a "$here/source/mkxp-z-nx" "$work/engine"
cd "$work"
meson setup --cross-file engine/switch/switch.ini --buildtype release build engine   '-Dswitch_title=Infinite Fusion Atmosphere'   -Dgfx_backend=gles -Dgl_system=enabled -Dsdl_image_system=enabled -Dsdl_ttf_system=enabled   -Dfreetype_system=enabled -Dzlib_system=enabled
meson compile -C build -j 8
bash "$here/verify-atmosphere.sh" "$work"
