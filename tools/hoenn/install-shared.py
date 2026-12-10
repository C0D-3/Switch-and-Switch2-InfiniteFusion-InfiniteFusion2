"""Apply the tested FAT32 patches to matching Hoenn sources in a local Games directory."""
from pathlib import Path
import json, sys, shutil
here=Path(__file__).resolve().parent
games=here.parents[1]/"switch/mkxp-z/Games"
root=Path(sys.argv[1]).resolve()
src=root/"Hoenn/InfiniteFusion2"
dst=games/"InfiniteFusion2"
scripts=dst/"Data/Scripts"
overlay=root/"InfiniteFusion-Switch2/fat32/install/switch/mkxp-z/Games/InfiniteFusion/Data/Scripts"
assert (games/"InfiniteFusion/Graphics/IFPack/Fusion/68/68.42a.png").is_file()
assert (dst/"Data/Scripts.rxdata").read_bytes()==(src/"Data/Scripts.rxdata").read_bytes()
def replace(s,a,b):
    if a not in s: raise ValueError(a)
    return s.replace(a,b)
changes={}
for patch in overlay.rglob("*.rb"):
    rel=patch.relative_to(overlay)
    raw=(src/"Data/Scripts"/rel).read_text(encoding="utf-8")
    baseline=(root/"Data/Scripts"/rel).read_text(encoding="utf-8")
    text=patch.read_text(encoding="utf-8")
    if rel.name=="001_Settings.rb":
        text=raw
        for name in ("CUSTOM_SPRITES","BASE_SPRITES","Sprite_Credits.csv"):
            text=replace(text,'"Data/sprites/'+name+'"','"#{SharedHoennPack::INDEX}/'+name+'"')
        text=text.replace('Battlers/Special/000','Battlers/special/000')
    elif rel.name=="randomizer gym leader edit.rb":
        a="def getCustomSpeciesList("
        b="def getNonReferenceSprites("
        text=raw[:raw.index(a)]+text[text.index(a):text.index(b)]+raw[raw.index(b):]
    elif raw!=baseline:
        raise ValueError("Hoenn-specific script requires review: "+str(rel))
    if rel.name=="BattleSpriteLoader.rb":
        text=replace(text,'INDEX = "Data/IFPack"','INDEX = SharedHoennPack::INDEX')
        text=replace(text,'File.file?(path)','SharedHoennPack.file?(path)')
        text=replace(text,'File.file?(target)','SharedHoennPack.file?(target)')
        text=replace(text,'@imports[dir] = File.directory?(dir) ? Dir.children(dir) : []',
                     'physical = SharedHoennPack.physical(dir)\n    @imports[dir] = File.directory?(physical) ? Dir.children(physical) : []')
    if rel.name=="999_Main.rb":
        text=text.replace("Graphics/titles/","Graphics/Titles/")
    changes[rel]=text
files=Path("001_Technical/002_Files/001_FileTests.rb")
changes[files]=replace((src/"Data/Scripts"/files).read_text(),'def pbResolveBitmap(x)\n', '''def pbResolveBitmap(x)
  if SharedHoennPack.shared?(x)
    file = x.end_with?(".png") ? x : x + ".png"
    return SharedHoennPack.file?(file) ? file : nil
  end
''')
for rel,text in changes.items(): (scripts/rel).write_text(text,encoding="utf-8")
shutil.copyfile(here/"shared-pack.rb",scripts/"000_SharedHoennPack.rb")
(dst/"Game.ini").write_text(replace((src/"Game.ini").read_text(),"Title=infinitefusion-hoenn","Title=Infinite Fusion 2 - Hoenn"))
(dst/"mkxp.json").write_text(json.dumps(dict(dataPathApp="infinitefusion-hoenn",rgssVersion=1,vsync=True,frameSkip=False),indent=2)+"\n")
print("Installed",len(changes)+1,"Ruby compatibility files. Shared art and indexes use InfiniteFusion.")

