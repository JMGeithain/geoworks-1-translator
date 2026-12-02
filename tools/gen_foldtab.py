#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Schreibt app/foldtab.inc: fuer jedes Zeichen des GEOS-Zeichensatzes die
Suchzeichen (0 bis 2), genau wie der Umwandler (umwandler/translator_umwandeln.py)."""
import os, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(here, '..', 'umwandler'))
from translator_umwandeln import FOLD
lines = ['; erzeugt von tools/gen_foldtab.py - nicht von Hand aendern',
         '; fold1/fold2: erstes/zweites Suchzeichen je GEOS-Zeichen (0 = keins)']
for name, i in (('fold1', 0), ('fold2', 1)):
    lines.append(name + ':')
    vals = [ord(f[i]) if len(f) > i else 0 for f in FOLD]
    for r in range(0, 256, 16):
        lines.append(' db ' + ','.join('0x%02x' % v for v in vals[r:r + 16]))
open(os.path.join(here, '..', 'app', 'foldtab.inc'), 'w').write('\n'.join(lines) + '\n')
print('foldtab.inc geschrieben')
