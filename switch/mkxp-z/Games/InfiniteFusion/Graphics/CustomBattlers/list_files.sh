#!/bin/bash
# Go to the script's own directory (customsprites)
cd "$(dirname "$0")" || exit 1

# Parallel arrays: source folder -> output filename
DIRS=("Other/BaseSprites" "CustomBattlers")
OUTFILES=("BASE_SPRITES" "CUSTOM_SPRITES")

for i in "${!DIRS[@]}"; do
  DIR="${DIRS[$i]}"
  OUTFILE="${OUTFILES[$i]}"
  if [[ -d "$DIR" ]]; then
    ls -1 "$DIR" > "$OUTFILE"
    if [[ -f "$OUTFILE" ]]; then
      echo "File list generated and saved to: $(pwd)/$OUTFILE"
    else
      echo "Error: File was not created for $DIR."
    fi
  else
    echo "Error: Directory not found: $DIR"
  fi
done