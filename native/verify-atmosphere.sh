#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$1"
bin=/opt/devkitpro/devkitA64/bin/aarch64-none-elf
elf=build/mkxp-z.cortex-a57
"$bin-readelf" -h "$elf" | grep -E 'Class:|Machine:'
if "$bin-readelf" -d "$elf" | grep NEEDED; then exit 1; fi
"$bin-objdump" -d "$elf" > atmosphere.dis
python3 engine/switch/find_bad_tls.py atmosphere.dis
python3 - <<'PY'
from pathlib import Path
import hashlib,struct
ninja=Path('build/build.ninja').read_text()
assert '/libnx/switch.specs' in ninja and 'cortex-a57' in ninja
assert all(x not in ninja for x in ['libounce','__SWITCH2__','cortex-a78c','portlibs/switch2/'])
nro=Path('build/switch/nro/mkxp-z.nro').read_bytes()
assert nro[16:20]==b'NRO0' and b'OUN0' not in nro[:1024]
offset=struct.unpack_from('<I',nro,24)[0]
assert nro[offset:offset+4]==b'ASET'
icon,nacp,romfs=[struct.unpack_from('<QQ',nro,offset+8+16*i) for i in range(3)]
for start,size in (icon,nacp,romfs):
    assert size and offset+start+size<=len(nro)
title=nro[offset+nacp[0]:offset+nacp[0]+512].split(b'\0')[0].decode()
assert title=='Infinite Fusion Atmosphere',title
assert b'switch_controls.rb' in nro[offset+romfs[0]:] and b'3.1.0' in nro[offset+romfs[0]:]
assert b'Graphics/IFPack/' in nro and b'sdmc:/switch/mkxp-z/Games' in nro
print(title, len(nro), 'bytes',hashlib.sha256(nro).hexdigest())
PY
cp build/switch/nro/mkxp-z.nro "$here/../switch/Infinite Fusion Atmosphere.nro"
cmp build/switch/nro/mkxp-z.nro "$here/../switch/Infinite Fusion Atmosphere.nro"
