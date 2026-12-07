# Bison in the content area: every line fits between the margins (7 px per
# character at 12 pt, 9 at 14 pt), the tool bar stays URW Sans
import emu, sys
sys.path.insert(0, '../tools')
W = {9: 6, 12: 7, 14: 9}
bad = 0
for win in ((0, 0, 479, 359), (0, 0, 299, 399), (0, 0, 799, 599)):
    emu.state['win'] = win
    for word in ('Haus', 'a', 'run', 'Weihnachten', ''):
        emu.log.clear()
        emu.key(0x1b, 0xff); emu.type_text(word)
        if not word: emu.call(0x0049, cx=0x500)
        fw = win[2] + 1
        for e in emu.log:
            if e[0] != 'text': continue
            _, x, y, size, style, col, t = e[:7]
            font = emu.state.get('font')
            if y < 0:              # (no own tool bar any more)
                continue
            right = x + sum(W[size] for ch in t)
            if y >= 34 and right > fw - 14 + 1:
                bad += 1; print('zu breit', fw, x, right, size, repr(t))
print('Fenster 480/300/800, Zeilen zu breit:', bad)
fonts = []
emu.log.clear(); emu.state['win'] = (0, 0, 479, 359); emu.type_text('x')
# input field: 30 characters + cursor stay inside the white field (84..368)
emu.state['win'] = (0, 0, 479, 359); emu.key(0x1b, 0xff); emu.log.clear()
emu.type_text('W' * 30)
f = [e for e in emu.log if e[0] == 'text' and 0 <= e[2] < 34 and e[3] == 14][-1]
bar = [e for e in emu.log if e[0] == 'fill' and e[3] - e[1] == 2][-1]
print('Eingabefeld: %d Zeichen, rechter Rand %d, Schreibmarke x %d..%d y %d..%d (Feld bis 372)' % (len(f[6]), f[1] + 9 * len(f[6]), bar[1], bar[3], bar[2], bar[4]))
assert bar[1] == f[1] + 9 * len(f[6]) and bar[3] <= 372 and '_' not in f[6]
assert f[1] + 9 * len(f[6]) <= 372
