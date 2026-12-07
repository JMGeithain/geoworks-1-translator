# Info dialog: opening (button, menu), painting in its own view, closing (OK, ESC)
import os, emu
EN = 'translen' in os.environ.get('FLAT', '')
def texts(): return [(e[1], e[2], e[3], e[6]) for e in emu.log if e[0] == 'text']
emu.call(0x0049, cx=0x500); emu.log.clear()
emu.type_text('Haus'); emu.log.clear()
fw, fh = emu.dg(0xA8), emu.dg(0xAA)
emu.call(0x0c03)                                      # Info button (GenTrigger)
print('Knopf Info:', [e for e in emu.log if e[0] == 'msg'], 'V_INFO', emu.dg(0xBE)); emu.log.clear()
main = emu.state['win']; emu.state['win'] = (0, 0, 259, 257)
emu.call(0x0049, cx=0x600)                            # the info view
for t in texts(): print('  x%4d y%4d %2dpt  %s' % t)
print('  ', [e for e in emu.log if e[0] == 'bitmap'])
assert emu.dg(0xA8) == fw and emu.dg(0xAA) == fh and emu.dg(0xA4) == 0x500, 'Hauptfenster-Werte veraendert'
emu.log.clear(); emu.state['win'] = main
emu.key(0x1b, 0xff)                                   # ESC
print('ESC:', [e for e in emu.log if e[0] == 'msg'], 'V_INFO', emu.dg(0xBE), 'Eingabe noch', emu.dg(0xC8)); emu.log.clear()
emu.call(0x0c03); emu.call(0x0c04); print('Menue + OK: V_INFO', emu.dg(0xBE))
emu.call(0x0057, bp=0x600); print('Info-Ansicht zu: V_WIN %04x' % emu.dg(0xA4))
emu.log.clear(); emu.key(ord('e')); print('weiter tippen:', [t[3] for t in texts()][-6:-4], 'nres', emu.dg(0xB4))
emu.call(0x0057, bp=0x500); print('Hauptansicht zu: V_WIN %04x' % emu.dg(0xA4))
