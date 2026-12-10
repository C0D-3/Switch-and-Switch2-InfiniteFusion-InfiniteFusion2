#!/usr/bin/env bash
set -euo pipefail

wrapper="$DEVKITPRO/portlibs/switch2/bin/aarch64-none-elf-pkg-config"
for argument in "$@"; do
    case "$argument" in
        --libs|--libs-only-L)
            flags=$("$wrapper" "$@")
            # SDL2's Switch portlib still advertises the Switch 1 libnx path.
            # Meson resolves libraries to absolute paths during configuration.
            flags=${flags//-L$DEVKITPRO\/libnx\/lib/}
            printf '%s %s %s\n' "-L$DEVKITPRO/portlibs/switch2/lib" "-L$DEVKITPRO/libounce/lib" "$flags"
            exit
            ;;
    esac
done
exec "$wrapper" "$@"
