# Draws the emulator's drawing log as a PNG (approximate fonts): a look at
# the layout without GeoWorks.
import sys, emu
from PIL import Image, ImageDraw, ImageFont
F = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
def render(path, fills):
    im = Image.new('RGB', (560, 420), (10, 42, 92)); d = ImageDraw.Draw(im)
    for e in fills: d.rectangle(e[0], fill=e[1])
    for e in emu.log:
        if e[0] != 'text': continue
        _, x, y, size, style, col, t = e
        col = col if isinstance(col, tuple) else (0, 0, 0)
        d.text((x, y), t, font=ImageFont.truetype(F, int(size * 0.9)), fill=col)
    im.save(path)
emu.call(0x0049, cx=0x500); emu.type_text(sys.argv[1] if len(sys.argv) > 1 else 'Haus')
fills = [((0, 0, 559, 23), (192, 192, 192)), ((0, 24, 559, 57), (24, 64, 124)), ((84, 29, 304, 53), (255, 255, 255))]
fills += [((x, 3, x + w, 21), (210, 210, 210)) for x, w in zip((6, 132, 198, 252, 314, 384), (122, 62, 50, 58, 66, 40))]
render(sys.argv[2] if len(sys.argv) > 2 else 'vorschau.png', fills)
