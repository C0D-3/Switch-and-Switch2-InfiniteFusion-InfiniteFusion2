#!/usr/bin/env bash
set -euo pipefail

missing=0
for command in meson ninja cmake python3 ruby bison git make pkg-config; do
    if ! command -v "$command" >/dev/null; then
        printf 'Missing host command: %s\n' "$command" >&2
        missing=1
    fi
done

export DEVKITPRO=/opt/devkitpro
sdk=$DEVKITPRO
for file in devkitA64/bin/aarch64-none-elf-gcc libounce/switch.specs \
            libounce/lib/libnx.a portlibs/switch2/lib/libEGL.a \
            portlibs/switch2/bin/aarch64-none-elf-pkg-config \
            tools/bin/elf2nro tools/bin/nacptool; do
    if [[ ! -f "$sdk/$file" ]]; then
        printf 'Missing SDK file: %s/%s\n' "$sdk" "$file" >&2
        missing=1
    fi
done

if (( missing )); then
    exit 1
fi

for library in sdl2 SDL2_image SDL2_ttf freetype2 zlib openal gl; do
    if ! "$sdk/portlibs/switch2/bin/aarch64-none-elf-pkg-config" --exists "$library"; then
        printf 'Missing Switch portlib metadata: %s\n' "$library" >&2
        missing=1
    fi
done
exit "$missing"
