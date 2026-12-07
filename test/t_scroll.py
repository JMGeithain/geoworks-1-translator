# Scroll bar: the view scrolls itself; Translator tells it the document size
# (0x421F) and draws the results shifted by the view's origin, the input row
# always at the top of the visible area
import emu
def msgs(): return [e for e in emu.log if e[0] == 'msg']
def texts(): return [(e[1], e[2], e[6]) for e in emu.log if e[0] == 'text']
W, H = 480, 360
emu.state['win'] = (0, 0, W - 1, H - 1)
emu.call(0x0049, cx=0x500); emu.log.clear()
emu.type_text('run')
print('nach Tippen  ->', [(hex(m[1])) for m in msgs()], 'V_SCR', emu.dg(0xC2))
emu.log.clear(); emu.call(0x0049, cx=0x500)
seg = emu.dg(0xA0); import struct
docw, doch = struct.unpack('<HH', bytes(emu.mu.mem_read(seg * 16 + 6048 + 20000, 4)))
print('Dokumentgroesse', docw, doch, 'Inhalt', emu.dg(0xC6))
assert docw == W and doch == 34 + emu.dg(0xC6) + 14
# the user drags the scroll bar: origin 300
emu.state['win'] = (0, 300, W - 1, 300 + H - 1); emu.log.clear(); emu.call(0x0049, cx=0x500)
t = texts(); print('Rollbalken auf 300: V_SCR', emu.dg(0xC2), 'Eingabezeile', [x for x in t if x[1] < 34][:2], 'erster Treffer y', [x[1] for x in t if x[1] >= 34][:1])
assert emu.dg(0xC2) == 300 and any(x[2].startswith('run_') for x in t)
# click on a visible result (document coordinates from the view)
ry = struct.unpack('<H', bytes(emu.mu.mem_read(seg * 16 + 4648 + 2 * 10, 2)))[0]
emu.log.clear(); emu.call(0x00c3, cx=100, dx=300 + ry + 3)
print('Klick auf Treffer 11 -> Richtung', emu.dg(0xB2), 'Eingabe', bytes(emu.mu.mem_read(seg * 16 + 4256, emu.dg(0xC8))).decode('mac_roman'))
# new results while scrolled: drawn from the top, the view is sent back
print('  Meldungen', [hex(m[1]) for m in msgs()], 'V_SCR', emu.dg(0xC2))
assert emu.dg(0xC2) == 0
emu.state['win'] = (0, 0, W - 1, H - 1); emu.log.clear(); emu.call(0x0049, cx=0x500)
print('Ansicht wieder oben: Merker', emu.mu.mem_read(seg * 16 + 6048 + 20004, 1)[0])
# buttons Hoch / Runter: page keys passed on to the view
emu.log.clear(); emu.call(0x0c08); emu.call(0x0c07)
print('Knoepfe Runter/Hoch ->', [(hex(e[1]), hex(e[2])) for e in emu.log if e[0] == 'super'])
emu.log.clear(); emu.key(0x97, 0xff); emu.key(0x91, 0xff)
print('Tasten Bild ab / Pfeil runter ->', [(hex(e[1]), hex(e[2])) for e in emu.log if e[0] == 'super'])
