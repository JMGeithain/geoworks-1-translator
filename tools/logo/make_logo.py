#!/usr/bin/env python3
# JME-Spirallogo (72x72, 4 Bit mit Maske, wie in FreeGEOS Test) aus der
# FreeGEOS-Datei gtsaboutlogo.goh -> app/logo.inc (GEOS-Bitmap fuer GrDrawBitmap).
# Aufruf: python3 tools/make_logo.py pfad/zu/gtsaboutlogo.goh
import re, sys, os
src = open(sys.argv[1], encoding='latin-1').read()
body = src.split('Bitmap (72, 72', 1)[1].split(')', 2)[2]
data = [int(x, 16) for x in re.findall(r'0x([0-9A-Fa-f]{2})', body)]
assert len(data) == 72 * (9 + 36), len(data)
out = ['; erzeugt von tools/make_logo.py: JME-Spirallogo 72x72',
       '; Kopf: Breite, Hoehe, unkomprimiert, BMF_4BIT|BMT_MASK; je Zeile 9 Byte Maske + 36 Byte Farbe',
       'logo_bmp:', ' dw 72,72', ' db 0,0x11']
for i in range(0, len(data), 15):
    out.append(' db ' + ','.join('0x%02x' % b for b in data[i:i + 15]))
here = os.path.dirname(os.path.abspath(__file__))
open(os.path.join(here, '..', 'app', 'logo.inc'), 'w').write('\n'.join(out) + '\n')
print('logo.inc:', 6 + len(data), 'Bytes')
