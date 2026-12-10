"""Apply the Switch compatibility changes to a clean local Hoenn staging tree."""
import argparse
import json
from pathlib import Path
import re
import shutil

def edit(name, transform):
    paths = [scripts / name] if "/" in name else list(scripts.rglob(name))
    if len(paths) != 1:
        raise ValueError((name, paths))
    path = paths[0]
    original = path.read_text(encoding="utf8")
    edited = transform(original)
    if edited == original:
        raise ValueError(f"Patch had no effect: {path}")
    path.write_text(edited, encoding="utf8")

def replace(text, old, new):
    if old not in text:
        raise ValueError(f"Patch anchor missing: {old}")
    return text.replace(old, new)

def method(text, name, code):
    pattern = rf"^( *)def {re.escape(name)}(?=[(\n ])[^\n]*\n.*?^\1end[ \t]*$"
    patched, count = re.subn(pattern, lambda match: "\n".join(match[1] + line if line else ""
                                                for line in code.strip().splitlines()), text,
                             count=1, flags=re.S | re.M)
    if count != 1:
        raise ValueError(f"Method missing: {name}")
    return patched

def battle(text):
    text = method(text, "load_pif_sprite_directly", """
def load_pif_sprite_directly(pif_sprite)
  path = HoennSprites.resolve(pif_sprite)
  if path
    begin
      return AnimatedBitmap.new(path)
    rescue StandardError => error
      HoennSprites.log(path, pif_sprite, error)
    end
  end
  unless pif_sprite.type == :TRIPLE
    type = pif_sprite.body_id ? pif_sprite.type : :BASE
    extractor = get_sprite_extractor_instance(type)
    bitmap = extractor.load_sprite(pif_sprite, false)
    return bitmap if bitmap
    if pif_sprite.body_id && type != :AUTOGEN
      fallback = PIFSprite.new(:AUTOGEN, pif_sprite.head_id, pif_sprite.body_id, "autogen")
      bitmap = AutogenExtracter.instance.load_sprite(fallback, false)
      return bitmap if bitmap
    end
  end
  HoennSprites.log(path || Settings::DEFAULT_SPRITE_PATH, pif_sprite, IOError.new("No usable installed sprite"))
  $Trainer.seen_qmarks_sprite = true if $Trainer
  AnimatedBitmap.new(Settings::DEFAULT_SPRITE_PATH)
end
""")
    text = method(text, "load_fusion_sprite", """
def load_fusion_sprite(head_id, body_id)
  load_pif_sprite_directly(obtain_fusion_pif_sprite(head_id, body_id))
end
""")
    start = text.index("    if pif_sprite.local_path", text.index("  def load_base_sprite("))
    end = text.index("\n  end", start)
    text = text[:start] + "    return load_pif_sprite_directly(pif_sprite)" + text[end:]
    text = method(text, "check_for_local_sprite", """
def check_for_local_sprite(pif_sprite)
  HoennSprites.resolve(pif_sprite)
end
""")
    text = method(text, "load_triple_fusion_sprite", """
def load_triple_fusion_sprite(dex_number)
  selected = $PokemonSystem&.alt_sprite_substitutions&.[](dex_number)
  load_pif_sprite_directly(selected || select_new_pif_triple_sprite(dex_number))
end
""")
    return text.replace("dex_number > ZAPMOLCUNO_NB", "dex_number >= ZAPMOLCUNO_NB")

def install():
    shutil.copyfile(Path(__file__).with_name("resolver.rb"), scripts / "002_HoennSprites.rb")
    edit("001_Settings.rb", lambda t: t.replace('"Data/sprites/CUSTOM_SPRITES"', '"Data/IFPack/CUSTOM_SPRITES"')
         .replace('"Data/sprites/BASE_SPRITES"', '"Data/IFPack/BASE_SPRITES"')
         .replace('"Data/sprites/Sprite_Credits.csv"', '"Data/IFPack/Sprite_Credits.csv"')
         .replace("Graphics/Battlers/Special/000.png", "Graphics/Battlers/special/000.png"))
    edit("001_StartGame.rb", lambda t: t.replace("File.exists?", "File.exist?"))
    edit("BattleSpriteLoader.rb", battle)
    edit("AutogenExtracter.rb", lambda t: re.sub(
        r'^  SPRITESHEET_FOLDER_PATH = .*$', '  SPRITESHEET_FOLDER_PATH = "Graphics/Battlers/spritesheets_autogen/"',
        t, count=1, flags=re.M))
    edit("002_PIFSpriteExtracter.rb", lambda t: replace(t,
        "    rescue Exception\n      e = $!\n      echoln \"Error loading sprite: #{e}\" if bitmap",
        "    rescue StandardError => error\n      HoennSprites.log(getSpritesheetPath(pif_sprite), pif_sprite, error)\n      nil"))
    edit("FusionSprites.rb", lambda t: method(t, "map_alt_sprite_letters_for_pokemon", """
def map_alt_sprite_letters_for_pokemon(spriteName)
  HoennSprites.roles(spriteName)
end
"""))
    edit("003_HTTP_Utilities.rb", lambda t: method(t, "downloadAllowed?", """
def downloadAllowed?()
  false
end
"""))
    edit("HttpCalls.rb", lambda t: method(t, "createCustomSpriteFolders", """
def createCustomSpriteFolders()
  [Settings::CUSTOM_BASE_SPRITES_FOLDER, Settings::CUSTOM_BATTLERS_FOLDER_INDEXED,
   Settings::CUSTOM_SPRITES_TO_IMPORT_FOLDER, Settings::DOWNLOADED_SPRITES_FOLDER].each do |path|
    begin
      HoennSprites.mkdirs(path)
    rescue SystemCallError => error
      echoln("Cannot create #{path}: #{error.class}: #{error.message}")
    end
  end
end
"""))
    edit("999_Main.rb", lambda t: replace(t, 'loading_screen_folder = "Graphics/titles/loading_screens"',
                                          'loading_screen_folder = "Graphics/Titles/loading_screens"')
         .replace('"Graphics/titles/', '"Graphics/Titles/')
         .replace("    newPath = newDir + \"/\" + filename",
                  "    newDir = HoennSprites.prepare_import(filename)\n    next unless newDir\n    newPath = File.join(newDir, filename)"))
    edit("PokedexUtils.rb", lambda t: method(method(t, "getLocalBaseSpriteAlts", """
def getLocalBaseSpriteAlts(dex_number)
  HoennSprites.imported(dex_number)
end
"""), "getLocalFusionSpriteAlts", """
def getLocalFusionSpriteAlts(head_id, body_id)
  HoennSprites.imported(head_id, body_id)
end
"""))
    for name in ("Shinies_PokemonIcons.rb", "Shinies_PokemonStorage.rb"):
        edit(name, lambda t: replace(t, 'sprintf("Graphics/Pokemon/FusionIcons/icon%03d", dexNum)',
                                     'HoennSprites.icon_prefix(dexNum)'))
    edit("052_InfiniteFusion/Fusion/FusionUtils.rb", lambda t: method(t, "ensureFusionIconExists", """
def ensureFusionIconExists
  HoennSprites.mkdirs("Graphics/IFPack/Cache/Icons")
end
""").replace('return "#{Settings::CUSTOM_BATTLERS_FOLDER_INDEXED}#{head}/#{head}.#{body}.png"',
             'return HoennSprites.find(head, body) || HoennSprites.path(head, body)'))
    edit("SpriteUtils.rb", lambda t: replace(t, "def getEggBitmapPath(pokemon)\n",
        'def getEggBitmapPath(pokemon)\n  packed = HoennSprites.egg(getDexNumberForSpecies(pokemon.species)) unless $PokemonSystem.hide_custom_eggs\n  return packed if packed\n'))
    ini = game / "Game.ini"
    ini.write_text(replace(ini.read_text(), "Title=infinitefusion-hoenn", "Title=Pokémon Infinite Fusion: Hoenn"),
                   encoding="utf8")
    (game / "mkxp.json").write_text(json.dumps({"dataPathApp": "infinitefusion-hoenn", "rgssVersion": 1,
                                               "vsync": True, "frameSkip": False}, indent=2) + "\n")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("game", type=Path)
    game = parser.parse_args().game
    scripts = game / "Data/Scripts"
    install()

