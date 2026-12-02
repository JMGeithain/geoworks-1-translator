#!/bin/sh
# Baut TRANSLAT.GEO mit dem SDK pcgeos-1-sdk-v2. Aufruf:
#   SDK=/pfad/zu/pcgeos-1-sdk-v2 ./build.sh
set -e
cd "$(dirname "$0")"
HERE=$(pwd)
SDK=${SDK:-$HERE/../pcgeos-1-sdk-v2}
export SDK
python3 tools/gen_foldtab.py >/dev/null
python3 tools/gen_helptext.py 56 5a >/dev/null
(cd icon && python3 build_monikers.py >/dev/null)
(cd "$SDK" && perl sdk.pl build --project "$HERE/app" >/dev/null)
mkdir -p out
perl tools/postbuild.pl "$SDK/build/translat/translat.geo" out/TRANSLAT.GEO icon 560 420
# Test ohne GeoWorks (braucht TRANSLAT.DAT in DATADIR):
#   FLAT="$SDK/build/translat/translat.resource.bin" DATADIR=dist python3 test/t_vergleich.py
