#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Translator - Umwandler fuer das Woerterbuch.

Liest die Woerterbuchdatei de-en.txt von Ding / BEOLINGUS (TU Chemnitz,
GPL 2 oder spaeter) und schreibt die Datendatei TRANSLAT.DAT fuer
Translator unter GeoWorks 1 (Deutsch -> Englisch und Englisch -> Deutsch).

Aufruf:
    python3 translator_umwandeln.py [de-en.txt] [Zielordner]

Ohne Angaben: de-en.txt (auch de-en.txt.gz) aus dem eigenen Ordner, Ziel
ist der eigene Ordner.

Aufbau von TRANSLAT.DAT (alle Zahlen little endian):
    0    8  "GEOTRANS"
    8    2  Formatversion (1)
    10   2  Seitengroesse (4096)
    12   4  Position des Textbereichs
    16  14  Richtung 0 (Deutsch -> Englisch): Anzahl Seiten (2),
            Position Seitenverzeichnis (4), Position erste Seite (4),
            Anzahl Suchwoerter (4)
    30  14  Richtung 1 (Englisch -> Deutsch), ebenso
    64  64  Quelle (Text, NUL-terminiert)
    128 ..  Seitenverzeichnisse: je Seite 32 Bytes = erstes Suchwort der Seite,
            mit NUL aufgefuellt
    ..      Seiten zu 4096 Bytes (auf 4096 ausgerichtet), erst Richtung 0,
            dann Richtung 1. Ein Eintrag: Laenge (1 Byte, 1..31), Suchwort,
            Position des Textes (4 Bytes). Laenge 0 = Ende der Seite.
    ..      Textbereich: je Uebersetzung  Deutsch TAB Englisch NUL
Die Suchwoerter sind nach Bytefolge sortiert, bei gleichem Suchwort die
kuerzeren Uebersetzungen zuerst.
Suchwort: kleingeschrieben, ohne Umlaute (ae->a, oe->o, ue->u, ss->ss),
ohne Angaben in {} [] () <> und //, hoechstens 31 Zeichen; zusaetzlich ohne
Artikel bzw. "to" am Anfang und (deutsch) mit ae, oe, ue fuer die Umlaute.
Text im GEOS-Zeichensatz (wie Mac Roman).
"""
import gzip, os, re, struct, sys, unicodedata

PAGE = 4096
KEYLEN = 31          # Schluessel im Verzeichnis: 31 Zeichen + NUL = 32 Bytes
MAXTEXT = 900        # Stichwort + Uebersetzung hoechstens so viele Bytes

# ---------------------------------------------------------------------------
# Zeichen
# ---------------------------------------------------------------------------
REPL = {'²': '2', '³': '3', '×': 'x', '½': '1/2', 'α': 'alpha', 'β': 'beta',
        'γ': 'gamma', 'δ': 'delta', 'λ': 'lambda', 'μ': 'my', 'π': 'pi',
        'Ω': 'Omega', ' ': ' ', ' ': ' ', '‑': '-',
        '\x96': '–', '\x92': '’', '\x93': '“', '\x94': '”', '−': '-'}


def to_geos(s):
    """Text -> Bytes im GEOS-Zeichensatz (Mac Roman)."""
    out = bytearray()
    for ch in s:
        ch = REPL.get(ch, ch)
        try:
            out += ch.encode('mac_roman')
        except UnicodeEncodeError:
            base = ''.join(c for c in unicodedata.normalize('NFKD', ch)
                           if not unicodedata.combining(c))
            try:
                out += base.encode('mac_roman') if base else b'?'
            except UnicodeEncodeError:
                out += b'?'
    return bytes(out)


def fold_char(code):
    """Ein Zeichen im GEOS-Zeichensatz -> Suchzeichen (0 bis 2 Zeichen).
    Dieselbe Tabelle steckt (erzeugt von gen_foldtab.py) im Programm."""
    ch = bytes([code]).decode('mac_roman')
    if ch in 'ßẞ':
        return 'ss'
    if ch in 'æÆ':
        return 'ae'
    if ch in 'œŒ':
        return 'oe'
    base = ''.join(c for c in unicodedata.normalize('NFKD', ch)
                   if not unicodedata.combining(c)).lower()
    if len(base) == 1 and ('a' <= base <= 'z' or '0' <= base <= '9'):
        return base
    if ch in ' -/.\'’':     # Worttrenner werden zu einem Leerzeichen
        return ' '
    return ''


FOLD = [fold_char(i) for i in range(256)]


def fold_key(b):
    """GEOS-Bytes -> Suchschluessel (ASCII, Leerzeichen zusammengefasst)."""
    out = []
    for c in b:
        out.append(FOLD[c])
    k = re.sub(' +', ' ', ''.join(out)).strip()
    return k[:KEYLEN].rstrip()


# ---------------------------------------------------------------------------
# Ding-Zeilen
# ---------------------------------------------------------------------------
def split_top(s, sep):
    """s an sep trennen, aber nicht innerhalb von Klammern."""
    parts, depth, cur, i = [], 0, '', 0
    while i < len(s):
        ch = s[i]
        if ch in '([{<':
            depth += 1
        elif ch in ')]}>' and depth:
            depth -= 1
        if depth == 0 and s.startswith(sep, i):
            parts.append(cur)
            cur = ''
            i += len(sep)
            continue
        cur += ch
        i += 1
    parts.append(cur)
    return [p.strip() for p in parts]


ANNOT = re.compile(r'\{[^}]*\}|\[[^\]]*\]|\([^)]*\)|<[^>]*>|/[^/ ][^/]*/')
UML = str.maketrans({'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'Ä': 'Ae', 'Ö': 'Oe', 'Ü': 'Ue'})
ART_DE = ('der ', 'die ', 'das ', 'den ', 'dem ', 'des ', 'ein ', 'eine ',
          'einen ', 'sich ', 'etw ', 'jdn ', 'jdm ', 'jds ')
ART_EN = ('to ', 'a ', 'an ', 'the ', 'sb ', 'sth ')


def keys_of(side, german):
    """Suchschluessel einer Seite (Alternativen mit ; getrennt)."""
    keys = []
    for alt in split_top(side, ';'):
        plain = ANNOT.sub(' ', alt)
        k = fold_key(to_geos(plain))
        if not k:
            continue
        keys.append(k)
        if german:                      # auch mit ae/oe/ue fuer Umlaute
            ka = fold_key(to_geos(plain.translate(UML)))
            if ka != k:
                keys.append(ka)
        # zusaetzlich ohne Artikel / "to" / "sich" am Anfang
        arts = ART_DE if german else ART_EN
        k2 = k
        for _ in range(2):
            for a in arts:
                if k2.startswith(a) and len(k2) > len(a):
                    k2 = k2[len(a):]
                    break
        if k2 != k:
            keys.append(k2)
    seen, out = set(), []
    for k in keys:
        if k not in seen:
            seen.add(k)
            out.append(k)
    return out


def clip(b, n):
    if len(b) <= n:
        return b
    return b[:n - 1] + b'\xc9'          # ... (Auslassung)


def read_ding(path):
    op = gzip.open if path.endswith('.gz') else open
    with op(path, 'rt', encoding='utf-8', errors='replace') as f:
        for line in f:
            line = line.rstrip('\r\n')
            if not line or line.startswith('#') or ' :: ' not in line:
                continue
            de, en = line.split(' :: ', 1)
            ds, es = split_top(de, '|'), split_top(en, '|')
            if len(ds) != len(es):          # selten: dann als Ganzes
                ds, es = [de.strip()], [en.strip()]
            for d, e in zip(ds, es):
                if d and e:
                    yield d, e


def build(entries, source, path):
    """Eine Datei TRANSLAT.DAT mit Textbereich und zwei Schluesselbereichen."""
    texts = []                     # (Deutsch, Englisch) als GEOS-Bytes
    keyrecs = ([], [])             # je Richtung: (Schluessel, Laenge, Textnummer)
    for d, e in entries:
        db, eb = to_geos(d), to_geos(e)
        db = clip(db, 400)
        eb = clip(eb, MAXTEXT - len(db))
        n = len(texts)
        texts.append(db + b'\t' + eb + b'\0')
        tl = len(db) + len(eb)
        for k in keys_of(d, True):
            keyrecs[0].append((k.encode('ascii'), tl, n))
        for k in keys_of(e, False):
            keyrecs[1].append((k.encode('ascii'), tl, n))

    sections = []
    for recs in keyrecs:
        recs = sorted(set(recs), key=lambda r: (r[0], r[1], r[2]))
        pages, firsts, cur = [], [], []
        size = 0
        for k, tl, n in recs:
            rl = 1 + len(k) + 4
            if size + rl > PAGE - 1:
                pages.append(cur)
                cur, size = [], 0
            if not cur:
                firsts.append(k)
            cur.append((k, n))
            size += rl
        if cur:
            pages.append(cur)
        sections.append((pages, firsts, len(recs)))

    hdr_len = 128
    idx_off = [hdr_len, hdr_len + 32 * len(sections[0][1])]
    pos = (idx_off[1] + 32 * len(sections[1][1]) + PAGE - 1) // PAGE * PAGE
    page_off = []
    for pages, firsts, nrec in sections:
        page_off.append(pos)
        pos += PAGE * len(pages)
    text_off = pos
    offs, p = [], text_off
    for t in texts:
        offs.append(p)
        p += len(t)

    hdr = b'GEOTRANS' + struct.pack('<HHI', 1, PAGE, text_off)
    for i, (pages, firsts, nrec) in enumerate(sections):
        hdr += struct.pack('<HIII', len(pages), idx_off[i], page_off[i], nrec)
    hdr = hdr.ljust(64, b'\0') + to_geos(source)[:63].ljust(64, b'\0')
    assert len(hdr) == hdr_len
    with open(path, 'wb') as f:
        f.write(hdr)
        for pages, firsts, nrec in sections:
            f.write(b''.join(k[:KEYLEN].ljust(32, b'\0') for k in firsts))
        f.write(b'\0' * (page_off[0] - f.tell()))
        for pages, firsts, nrec in sections:
            for pg in pages:
                b = b''.join(bytes([len(k)]) + k + struct.pack('<I', offs[n]) for k, n in pg)
                f.write(b.ljust(PAGE, b'\0'))
        assert f.tell() == text_off
        for t in texts:
            f.write(t)
    return [(len(s[0]), s[2]) for s in sections], len(texts)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    src = sys.argv[1] if len(sys.argv) > 1 else None
    if not src:
        for n in ('de-en.txt', 'de-en.txt.gz', 'de-en'):
            if os.path.exists(os.path.join(here, n)):
                src = os.path.join(here, n)
                break
    if not src or not os.path.exists(src):
        sys.exit('de-en.txt nicht gefunden (Download: https://ftp.tu-chemnitz.de/pub/Local/urz/ding/de-en/)')
    dest = sys.argv[2] if len(sys.argv) > 2 else here
    os.makedirs(dest, exist_ok=True)
    ver = 'Ding de-en'
    op = gzip.open if src.endswith('.gz') else open
    with op(src, 'rt', encoding='utf-8', errors='replace') as f:
        for line in f:
            m = re.match(r'# Version :: (.*)', line)
            if m:
                ver = 'Ding ' + m.group(1).strip()
                break
    entries = list(read_ding(src))
    out = os.path.join(dest, 'TRANSLAT.DAT')
    secs, nt = build(entries, ver, out)
    print('TRANSLAT.DAT: %.1f MB, %d Uebersetzungen' % (os.path.getsize(out) / 1e6, nt))
    for (pages, nrec), name in zip(secs, ('Deutsch -> Englisch', 'Englisch -> Deutsch')):
        print('  %s: %d Suchwoerter, %d Seiten' % (name, nrec, pages))


if __name__ == '__main__':
    main()
