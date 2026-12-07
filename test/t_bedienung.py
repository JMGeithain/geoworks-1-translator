import emu, struct
def short(title, n=8):
    texts = [e for e in emu.log if e[0] == 'text']
    print('=====', title, '| dir %d nres %d more %d mode %d state %d scr %d' % (emu.dg(0xB2), emu.dg(0xB4), emu.dg(0xB6), emu.dg(0xC0), emu.dg(0xC4), emu.dg(0xC2)))
    for e in texts[:n]: print('  %4d %4d %2d %s' % (e[1], e[2], e[3], e[6]))
    for e in texts:
        if e[2] in (32, 34, 35): print('  [Zeile] %4d %s' % (e[1], e[6]))
    emu.log.clear()
emu.call(0x0049, cx=0x500); emu.log.clear()
emu.type_text('Mädchen'); short('Mädchen')
emu.key(0x08, 0xff); emu.key(0x08, 0xff); short('2x Rücktaste')
emu.key(0x1b, 0xff); emu.type_text('Weihnachten'); short('Weihnachten', 12)
# click on the 2nd result
y = struct.unpack('<H', bytes(emu.mu.mem_read(emu.dg(0xA0) * 16 + 4648 + 2, 2)))[0]
emu.log.clear(); emu.call(0x00c3, cx=100, dx=y + 3); short('Klick auf Treffer 2 (y=%d)' % y, 6)
emu.call(0x0c01); short('Knopf EN > DE', 4)
emu.key(0x1b, 0xff); emu.type_text('run'); emu.log.clear()
emu.key(0x97, 0xff); short('Bild ab', 3)
for i in range(20): emu.key(0x97, 0xff)
short('20x Bild ab (Ende)', 3)
emu.call(0x0c07); short('Knopf Hoch', 3)
emu.call(0x0c05); short('Knopf Kopieren', 0)
hdr = emu.vm[emu.clip['item']]
tb = emu.vm[struct.unpack_from('<H', hdr, 0x41)[0]]
ch = struct.unpack_from('<H', tb, 0x10)[0]; p = struct.unpack_from('<H', tb, ch)[0]; n = struct.unpack_from('<H', tb, p - 2)[0] - 2
print('Name', hdr[6:0x27].split(b'\0')[0], 'Laenge', n)
print(tb[p:p + 300].decode('mac_roman').replace('\r', '\n'))
emu.call(0x0049, cx=0x500); short('nach Kopieren (kopiert-Anzeige)', 0)
print([e for e in emu.log])
emu.call(0x0c03); short('Info-Menue', 12)
emu.key(ord('x')); short('Taste zurueck', 2)
emu.call(0x0c01); short('Menue Englisch > Deutsch', 3)
emu.key(0x1b, 0xff); emu.type_text('x' * 40); print('Eingabe 40 Zeichen -> Laenge', emu.dg(0xC8))
emu.state['win'] = (0, 0, 299, 199)
emu.key(0x1b, 0xff); emu.type_text('house'); short('kleines Fenster 300x200', 6)
emu.state['win'] = (0, 0, 559, 419)
emu.key(0x1b, 0xff); emu.type_text('run'); emu.call(0x0c08); print('Knopf Runter: scr', emu.dg(0xC2)); emu.call(0x0c07); print('Knopf Hoch: scr', emu.dg(0xC2))
emu.call(0x0c06); print('Knopf Loeschen: Eingabe', emu.dg(0xC8), 'Treffer', emu.dg(0xB4))
emu.log.clear(); emu.call(0x00c3, cx=100, dx=10); print('Klick in die Eingabezeile: nichts passiert', emu.dg(0xC8), [e for e in emu.log if e[0] == 'text'][:1])
