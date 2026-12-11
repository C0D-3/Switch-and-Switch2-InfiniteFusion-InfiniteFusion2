#!/usr/bin/env bash
set -euo pipefail

project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
if (( $# != 0 && $# != 2 )); then
    printf 'Usage: bash build.sh [GAME_DIRECTORY NEW_SD_FOLDER]\n' >&2
    exit 2
fi
bash "$project/setup.sh"

export DEVKITPRO=/opt/devkitpro
export DEVKITA64="$DEVKITPRO/devkitA64"
export PATH="$DEVKITA64/bin:$DEVKITPRO/tools/bin:$PATH"
export YACC
YACC=$(command -v bison)

engine="$project/source/mkxp-z-nx"
build="$project/build-switch2"
if [[ ! -f "$build/build.ninja" ]]; then
    meson setup --cross-file "$engine/switch/switch.ini" \
        --cross-file "$project/patches/ounce.ini" --buildtype release \
        '-Dswitch_title=Infinite Fusion Switch 2' -Dgfx_backend=gles -Dsdl_image_system=enabled -Dsdl_ttf_system=enabled \
        -Dfreetype_system=enabled -Dzlib_system=enabled "$build" "$engine"
fi
meson configure "$build" '-Dswitch_title=Infinite Fusion Switch 2'
meson compile -C "$build"
nro="$build/switch/nro/mkxp-z.nro"
printf 'Build output: %s\n' "$nro"
if (( $# == 2 )); then
    bash "$project/package.sh" "$nro" "$1" "$2"
fi
