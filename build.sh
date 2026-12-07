#!/bin/sh
# Baut beide Ausgaben mit dem SDK pcgeos-1-sdk-v2:
#   out/TRANSLAT.GEO  deutsche Ausgabe  (Token TRNS)
#   out/TRANSLEN.GEO  englische Ausgabe (Token TRNE, Quelltext mit ENGLISH)
# Aufruf:  SDK=/pfad/zu/pcgeos-1-sdk-v2 ./build.sh
set -e
cd "$(dirname "$0")"
HERE=$(pwd)
SDK=${SDK:-$HERE/../pcgeos-1-sdk-v2}
export SDK
python3 tools/gen_foldtab.py >/dev/null
(cd icon && python3 build_monikers.py >/dev/null)
mkdir -p out

# deutsch
python3 tools/gen_helptext.py 56 5a de >/dev/null
(cd "$SDK" && perl sdk.pl build --project "$HERE/app" >/dev/null)
perl tools/postbuild.pl "$SDK/build/translat/translat.geo" out/TRANSLAT.GEO icon 560 420 de 260 258

# english: app-en is generated from app (same source, ENGLISH defined)
rm -rf app-en
mkdir app-en
cp app/foldtab.inc app/g1clip.inc app/berkwidth.inc app/bisonwidth.inc app/logo.inc app-en/
{ echo '%define ENGLISH 1'; cat app/translat.nasm; } > app-en/translen.nasm
sed -e 's/"name": "translat"/"name": "translen"/' -e 's/"token": "TRNS"/"token": "TRNE"/' \
    -e 's/"path": "translat.nasm"/"path": "translen.nasm"/' app/project.json > app-en/project.json
python3 tools/gen_helptext.py 56 5a en >/dev/null
(cd "$SDK" && perl sdk.pl build --project "$HERE/app-en" >/dev/null)
perl tools/postbuild.pl "$SDK/build/translen/translen.geo" out/TRANSLEN.GEO icon 560 420 en 260 258

# Test ohne GeoWorks (braucht TRANSLAT.DAT in DATADIR):
#   FLAT="$SDK/build/translat/translat.resource.bin" DATADIR=dist python3 test/t_vergleich.py
