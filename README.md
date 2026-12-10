# Infinite Fusion on Switch 2

Play the Pokémon Infinite Fusion fan game on a Switch 2 running Kaihen homebrew. You’ll need a microSD card formatted as FAT32 or exFAT
## Installation

1. Copy the prepared `switch` folder to the root of your microSD card. If you already have a `switch` folder on the card, merge the folders.
2. Open the Kaihen homebrew menu and launch `InfiniteFusion.nro`.
3. If the game picker opens, select **InfiniteFusion**.

The launcher looks for the game files at `switch/mkxp-z/Games/InfiniteFusion`. With the full sprite pack installed, you can play offline.

## Credits

### Game and artwork

- **[Pokémon Infinite Fusion](https://github.com/infinitefusion/infinitefusion-e18)** — Chardub and the Infinite Fusion team created the game. Thanks to the community members who contributed maps, dialogue, art, music, and testing.
- **Pokémon Essentials** — Maruno and the Essentials contributors developed the Pokémon game framework used by Infinite Fusion in RPG Maker XP.
- **Fusion sprites** — [Japeal’s Pokémon Fusion Generator](https://japeal.com/pkm/) provided the generated artwork. Aegide and Reizod helped bring those sprites into the game. Kiwikelly, Payapon, Thornsoflight, and the sprite managers coordinated the community’s custom artwork. The offline pack lists individual artists in `switch/mkxp-z/Games/InfiniteFusion/Data/IFPack/Sprite_Credits.csv`.
- **Original Pokémon games and characters** — Game Freak, Nintendo, Creatures, and The Pokémon Company.

### Engine and console ports

- **[mkxp](https://github.com/Ancurio/mkxp)** — Ancurio created the original open-source implementation of RPG Maker’s Ruby Game Scripting System (RGSS).
- **[mkxp-z](https://github.com/mkxp-z/mkxp-z)** — The mkxp-z maintainers and contributors extended that engine and provided the Ruby runtime used by Infinite Fusion.
- **[mkxp-z for Nintendo Switch](https://github.com/GQster/mkxp-zSwitchPort)** — GQster developed the original Switch port, including the game picker, controller support, and SD card integration.
- **[mkxp-z-nx](https://github.com/eonlynx/mkxp-z-nx)** — eonlynx’s fork of GQster’s port supplied the source for this Switch 2 build. This project adapted it for Switch 2, added FAT32 sprite lookup, and integrated offline sprite indexes with the game scripts.

### Homebrew tools and libraries

- **[devkitPro](https://devkitpro.org/)** — devkitA64 supplies the ARM64 cross-compiler. [libnx](https://github.com/switchbrew/libnx) provides the homebrew foundation used by the original Switch port.
- **[Ouncebrew](https://github.com/ouncebrew)** — [ounce-devkit](https://github.com/ouncebrew/ounce-devkit) supplies the Switch 2 development environment, including [libounce](https://github.com/ouncebrew/libounce) and OunceVK. [kaiHEN](https://github.com/ouncebrew/kaihen) provides the homebrew environment that launches the port.
- **Runtime and build dependencies** — Thanks to the teams behind Ruby, SDL2, SDL2_image, SDL2_ttf, FreeType, PhysicsFS, OpenAL Soft, zlib, Meson, and Ninja.

See the [Switch engine credits](native/source/mkxp-z-nx/README.md#licence-and-credits) and [engine license](native/source/mkxp-z-nx/COPYING) for upstream notices.

## Disclaimer

This is an unofficial Switch 2 port of Pokémon Infinite Fusion. Use it at your own risk.

To install the original Pokémon Infinite Fusion safely, use only downloads published or linked by the game’s developers through these official channels.

- [PokéCommunity project thread](https://www.pokecommunity.com/threads/v6-7-pok%C3%A9mon-infinite-fusion-new-pok%C3%A9mon-character-customization-and-more-download.347883/)
- [Official Pokémon Infinite Fusion Discord](https://discord.gg/infinitefusion)
- [Official Infinite Fusion GitHub repository](https://github.com/infinitefusion/infinitefusion-e18) and [game releases](https://github.com/infinitefusion/infinitefusion-e18/releases)

## Game files and piracy

Infinite Fusion is a standalone fan game. This project runs it through the mkxp-z homebrew runtime without using a commercial Pokémon ROM. Do not share or request pirated files, commercial ROMs, BIOS files, console keys, proprietary SDKs, leaked or cracked software, or links to sites that host them.
