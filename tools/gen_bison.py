#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Schreibt app/bisonwidth.inc: Pixelbreiten der Zeichen 20h..FFh von BISON.FNT
(GeoWorks 1, Bitmap-Groessen 9, 12 und 14 Punkt). Aufruf:
    python3 tools/gen_bison.py /pfad/zu/GEOWORKS/FONT/BISON.FNT"""
import os, struct, sys
d = open(sys.argv[1], 'rb').read()
assert d[:4] == b'BSWF', 'keine GeoWorks-1-Schriftdatei'
pst, pse = struct.unpack_from('<2H', d, 0x21)
sizes = {}
for p in range(pst + 6, pse + 6, 10):
    st, fr, pt, ds, off = struct.unpack_from('<BBHHI', d, p)
    sizes[pt] = off
out = ['; erzeugt von tools/gen_bison.py aus BISON.FNT: Pixelbreiten 20h..FFh',
       '; (nur die Masse, die Zeichen selbst bleiben in der Schriftdatei)']
for pt in (9, 12, 14):
    b = d[sizes[pt]:]
    first, last = b[0x28], b[0x29]
    ws = []
    for c in range(0x20, 0x100):
        w = 0
        if first <= c <= last:
            o, fr, w, fl, us = struct.unpack_from('<HBBBH', b, 0x47 + 8 * (c - first))
            if o == 0 or fl & 0x08:
                w = 0
        ws.append(w)
    out.append('bisw%d:' % pt)
    for r in range(0, 224, 16):
        out.append(' db ' + ','.join(str(x) for x in ws[r:r + 16]))
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'app', 'bisonwidth.inc'), 'w').write('\n'.join(out) + '\n')
print('bisonwidth.inc geschrieben')
