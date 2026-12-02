# Compares the results of the 8086 code (emulator) with umwandler/translator_suche.py
import sys, os, emu
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'umwandler'))
import translator_suche as ref
DAT = os.path.join(emu.DATA, 'TRANSLAT.DAT')
emu.call(0x0049, cx=0x500)
def results():
    seg = emu.dg(0xA0); n = emu.dg(0xB4); end = emu.dg(0xB8)
    raw = bytes(emu.mu.mem_read(seg * 16 + 6048, end - 6048))
    items = raw.split(b'\0')[:n]
    return [tuple(i.split(b'\t', 1)) for i in items], emu.dg(0xB6)
words = ['Haus', 'Häuser', 'hauser', 'Straße', 'strasse', 'go', 'to go', 'a', 'z', 'zzz', 'Übersetzung',
         'computer', 'Computer', 'Ärger', 'aerger', 'élan', 'Mädchen', 'Weihnachten', 'GeoWorks', 'the house',
         'run', 'xylophon', '0', '08', 'Kopf hoch', 'sich freuen', 'freuen', 'Baum', 'tree', 'ZYX', 'zz top',
         'abcdefghijklmnopqrstuvwxyzabcdefgh', 'yo', 'Zylinder', 'zymurgy', 'Zwölf', 'twelve', 'ein', 'apple']
bad = 0
for d in (0, 1):
    for w in words:
        emu.key(0x1b, 0xff)                      # Esc: clear
        if emu.dg(0xB2) != d: emu.key(0x09, 0xff)  # Tab
        emu.type_text(w); emu.log.clear()
        got, more = results()
        q, exp, emore = ref.lookup(DAT, d, w)
        ok = got == exp and bool(more) == emore
        bad += not ok
        print('%s %s %-36r %2d %s' % ('OK ' if ok else 'BAD', 'DE>EN' if d == 0 else 'EN>DE', w, len(got), '+' if more else ''))
        if not ok:
            print('   emu', got[:3], more); print('   ref', exp[:3], emore)
print('Fehler:', bad)
