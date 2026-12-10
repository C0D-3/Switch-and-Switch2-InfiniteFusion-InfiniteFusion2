# Switch 2 Infinite Fusion local build

## Install on your Switch

Copy the entire **switch** folder from this repository to the root of your FAT32 microSD card. On an existing installation, merge the folders and replace matching runtime files. Launch **switch/InfiniteFusion.nro** from the Kaihen homebrew menu. If the game picker appears, choose **InfiniteFusion**. The game reads its sprites from the card and can run offline.

The game, audio, fonts, original game scripts and data, FAT32 runtime updates, offline sprite indexes and artwork live under **switch/mkxp-z/Games/InfiniteFusion**. The main sprite pack is in **Graphics/IFPack**. Optional cosmetic variants keep their original categories. This is a game installation for an existing Kaihen environment. Personal console saves belong to the console.

## Local records and source

**verification/summary.txt** reports the build file count, size and FAT32 directory check. **verification/build-files.tsv** records the length and SHA-256 of every deployed file. **verification/** also contains test results for the runtime used in this build. Physical Switch 2 testing of this release remains pending.

**native/** contains the native engine source, its dependencies, cross-build configuration and build scripts. The existing Kali/devkitPro/ounce toolchain can compile the launcher from this folder with **bash build.sh**. The shipped game scripts under **switch/** are the modified runtime sources. **tools/FullBuild.cs** assembled this copy from the staged game, prior verified manifests and offline pack.

The local game payload and verification inventory are excluded from Git tracking by default.
