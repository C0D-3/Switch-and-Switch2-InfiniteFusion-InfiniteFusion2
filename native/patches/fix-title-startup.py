from pathlib import Path
import sys


script = Path(sys.argv[1]) / "Data/Scripts/052_InfiniteFusion/Menus/IntroScreen.rb"
source = script.read_bytes()
newline = b"\r\n" if b"\r\n" in source else b"\n"
marker = b'    warn "[switch-title] using startup sprite index"'
scan = b"    @customPokeList = getCustomSpeciesList(false)"

if marker not in source:
    if source.count(b"@customPokeList") != 1 or source.count(scan) != 1:
        raise SystemExit("Review the title screen sprite index before patching.")
    source = source.replace(scan, marker)
    for call, stage in (
        (b"    playIntroCinematic", b"cinematic finished"),
        (b"      @screen = GenOneStyle.new", b"title sprites loaded"),
        (b"    @screen.intro", b"title animation finished"),
        (b"    disposeTitle", b"title disposed"),
    ):
        # Only instrument the normal title path, leaving the delete menu alone.
        line = newline + call + newline
        if line not in source:
            raise SystemExit(f"Missing title startup step {call!r}")
        message = b'    warn "[switch-title] ' + stage + b'"'
        source = source.replace(line, line + message + newline, 1)
    script.write_bytes(source)
