#!/usr/bin/env bash
set -euo pipefail

if (( $# != 3 )); then
    printf 'Usage: bash package.sh NRO GAME_DIRECTORY NEW_SD_FOLDER\n' >&2
    exit 2
fi

project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
nro=$1
game=$2
output=$(realpath -m -- "$3")

if [[ ! -s "$nro" || "$(od -An -j 16 -N 4 -tx1 -- "$nro" | tr -d '[:space:]')" != 4e524f30 ]]; then
    printf 'Expected an NRO with an NRO0 header: %s\n' "$nro" >&2
    exit 1
fi
if ! LC_ALL=C grep -aq -- 'OUN0' "$nro"; then
    printf 'Missing the libounce Switch 2 startup marker: %s\n' "$nro" >&2
    exit 1
fi

for directory in Audio Data Fonts Graphics; do
    if [[ ! -d "$game/$directory" ]]; then
        printf 'Missing game directory: %s/%s\n' "$game" "$directory" >&2
        exit 1
    fi
    source_directory=$(realpath -- "$game/$directory")
    if [[ "$output" == "$source_directory" || "$output" == "$source_directory/"* ]]; then
        printf 'Choose an output outside the game asset directories.\n' >&2
        exit 1
    fi
done
for file in Game.ini Data/Scripts.rxdata; do
    if [[ ! -f "$game/$file" ]]; then
        printf 'Missing game file: %s/%s\n' "$game" "$file" >&2
        exit 1
    fi
done

# Require a fresh directory so an earlier deployment or save cannot be replaced.
mkdir -- "$output"
runtime="$output/switch/mkxp-z"
destination="$runtime/Games/InfiniteFusion"
mkdir -p -- "$destination"
cp -- "$nro" "$output/switch/Infinite Fusion Switch 2.nro"
cp -- "$project/source/mkxp-z-nx/COPYING" "$runtime/LICENSE.txt"
cp -- "$game/Game.ini" "$destination/"

# Use the native copy tool when both directories are on Windows drives.
if command -v robocopy.exe >/dev/null && command -v wslpath >/dev/null &&
    [[ "$(realpath -- "$game")" =~ ^/mnt/[a-z]/ ]] && [[ "$destination" =~ ^/mnt/[a-z]/ ]]; then
    for directory in Audio Data Fonts Graphics; do
        result=0
        robocopy.exe "$(wslpath -w "$(realpath -- "$game/$directory")")" \
            "$(wslpath -w "$destination/$directory")" /E /MT:32 /R:1 /W:1 /NP /NFL /NDL /NJH || result=$?
        if (( result >= 8 )); then
            exit "$result"
        fi
    done
else
    cp -R -- "$game/Audio" "$game/Data" "$game/Fonts" "$game/Graphics" "$destination/"
fi
if [[ -f "$game/mkxp.json" ]]; then
    cp -- "$game/mkxp.json" "$destination/"
fi
python3 "$project/patches/fix-sprite-directories.py" "$destination"
python3 "$project/patches/fix-title-startup.py" "$destination"
overlay="$project/fat32/install/switch/mkxp-z/Games/InfiniteFusion/Data"
if [[ -f "$overlay/IFPack/CUSTOM_SPRITES" ]]; then
    cp -R -- "$overlay/." "$destination/Data/"
    printf 'Included the local FAT32 sprite resolver and pack indexes.\n'
else
    printf 'FAT32 pack indexes are absent. Run fat32/prepare.ps1 to generate the offline pack overlay.\n' >&2
fi
printf 'Local SD staging folder: %s\n' "$output"
