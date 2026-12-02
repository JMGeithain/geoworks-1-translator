#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Translator - Suche in TRANSLAT.DAT auf dem PC, Schritt fuer Schritt wie das
Programm unter GeoWorks (Binaersuche im Seitenverzeichnis, dann Seiten lesen).
Zum Pruefen einer Datendatei:

    python3 translator_suche.py TRANSLAT.DAT de Haus
    python3 translator_suche.py TRANSLAT.DAT en house
"""
import struct, sys
from translator_umwandeln import FOLD, to_geos

MAXRES = 60
RESBUF = 20000


def fold_query(text):
    """Wie das Programm: Zeichen fuer Zeichen falten, Leerzeichen zusammen,
    hoechstens 30 Zeichen."""
    out = ''
    for c in to_geos(text):
        for ch in FOLD[c]:
            if ch == ' ' and (not out or out[-1] == ' '):
                continue
            if len(out) < 30:
                out += ch
    return out.rstrip()


def cmp_prefix(key, q):
    """0 = q ist Anfang von key, -1 = key < q, 1 = key > q"""
    for i, qc in enumerate(q):
        if i >= len(key) or key[i] < qc:
            return -1
        if key[i] > qc:
            return 1
    return 0


def lookup(path, direction, text):
    q = fold_query(text).encode('ascii')
    f = open(path, 'rb')
    hdr = f.read(128)
    assert hdr[:8] == b'GEOTRANS'
    psize, = struct.unpack('<H', hdr[10:12])
    npages, idx, first, nrec = struct.unpack('<HIII', hdr[16 + 14 * direction:30 + 14 * direction])
    if not q:
        return q, [], False
    lo, hi, reads = 0, npages, 0
    while lo < hi:
        mid = (lo + hi) // 2
        f.seek(idx + 32 * mid)
        e = f.read(32).split(b'\0')[0]
        reads += 1
        if cmp_prefix(e, q) < 0:
            lo = mid + 1
        else:
            hi = mid
    p = max(lo - 1, 0)
    res, seen, used, more = [], set(), 0, False
    found = False
    while p < npages:
        f.seek(first + psize * p)
        page = f.read(psize)
        pos = 0
        while pos < psize and page[pos]:
            n = page[pos]
            key = page[pos + 1:pos + 1 + n]
            off, = struct.unpack('<I', page[pos + 1 + n:pos + 5 + n])
            pos += 5 + n
            c = cmp_prefix(key, q)
            if c < 0:
                continue
            if c > 0:
                return q, res, False
            if off in seen:
                continue
            f.seek(off)
            t = f.read(1024).split(b'\0')[0]
            if len(res) >= MAXRES or used + len(t) + 1 > RESBUF:
                return q, res, True
            seen.add(off)
            used += len(t) + 1
            de, en = t.split(b'\t', 1)
            res.append((de, en) if direction == 0 else (en, de))
        p += 1
    return q, res, False


if __name__ == '__main__':
    path, d, word = sys.argv[1], sys.argv[2], ' '.join(sys.argv[3:])
    q, res, more = lookup(path, 0 if d.lower().startswith('de') else 1, word)
    print('Suchwort: %r, %d Treffer%s' % (q, len(res), ' (und weitere)' if more else ''))
    for a, b in res:
        print(' ', a.decode('mac_roman'))
        print('     ', b.decode('mac_roman'))
