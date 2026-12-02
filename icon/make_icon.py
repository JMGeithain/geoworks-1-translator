# Translator icon: a German flag (back, upper left) and a British flag
# (front, lower right), overlapping, each with a black outline (own design).
# Palette indices of the 16 GEOS colours; T = transparent.
T = -1
BLACK, DBLUE, RED, GREY, WHITE, YELLOW = 0, 1, 4, 7, 15, 14

def flags(w, h, color, x0, y0, fw, fh, dx, dy):
    img = [[T] * w for _ in range(h)]
    def frame(xa, ya):
        for x in range(xa, xa + fw):
            img[ya][x] = BLACK
            img[ya + fh - 1][x] = BLACK
        for y in range(ya, ya + fh):
            img[y][xa] = BLACK
            img[y][xa + fw - 1] = BLACK
    # German flag: black, red, gold stripes
    ih = fh - 2
    for y in range(ih):
        s = 3 * y // ih
        for x in range(fw - 2):
            if color:
                c = (BLACK, RED, YELLOW)[s]
            else:      # black, 50 % grey dither, white
                c = (BLACK, BLACK if (x + y) % 2 else WHITE, WHITE)[s]
            img[y0 + 1 + y][x0 + 1 + x] = c
    frame(x0, y0)
    # British flag: blue field, white diagonals and cross, red cross
    xb, yb = x0 + dx, y0 + dy
    iw, ih = fw - 2, fh - 2
    for y in range(ih):
        for x in range(iw):
            c = DBLUE if color else BLACK
            # diagonals (white, about two pixels wide)
            d1 = abs(x * ih - y * iw) * 2 <= max(iw, ih) * 2
            d2 = abs((iw - 1 - x) * ih - y * iw) * 2 <= max(iw, ih) * 2
            if d1 or d2:
                c = WHITE
            cw = max(1, iw // 8)        # half width of the white cross
            ch = max(1, ih // 7)
            if abs(2 * x - (iw - 1)) <= 2 * cw + 1 or abs(2 * y - (ih - 1)) <= 2 * ch + 1:
                c = WHITE
            rw = max(0, cw // 2)
            rh = max(0, ch // 2)
            if abs(2 * x - (iw - 1)) <= 2 * rw + 1 or abs(2 * y - (ih - 1)) <= 2 * rh + 1:
                c = RED if color else BLACK
            img[yb + 1 + y][xb + 1 + x] = c
    frame(xb, yb)
    return img

icons = {
    # name: w, h, colour?, flag position, flag size, offset of the second flag
    'c64x40': (64, 40, True,  dict(x0=12, y0=2, fw=28, fh=19, dx=12, dy=17)),
    'm64x40': (64, 40, False, dict(x0=12, y0=2, fw=28, fh=19, dx=12, dy=17)),
    'c48x30': (48, 30, True,  dict(x0=9, y0=1, fw=21, fh=15, dx=9, dy=13)),
    'm48x30': (48, 30, False, dict(x0=9, y0=1, fw=21, fh=15, dx=9, dy=13)),
    'm64x18': (64, 18, False, dict(x0=19, y0=0, fw=16, fh=11, dx=9, dy=7)),
    'm48x14': (48, 14, False, dict(x0=14, y0=0, fw=13, fh=9, dx=7, dy=5)),
}
out = {}
for name, (w, h, color, p) in icons.items():
    out[name] = (w, h, color, flags(w, h, color, **p))

if __name__ == '__main__':
    from PIL import Image
    PAL = [(0,0,0),(0,0,170),(0,170,0),(0,170,170),(170,0,0),(170,0,170),(170,85,0),(170,170,170),
           (85,85,85),(85,85,255),(85,255,85),(85,255,255),(255,85,85),(255,85,255),(255,255,85),(255,255,255)]
    tiles = []
    for name, (w, h, color, img) in out.items():
        im = Image.new('RGB', (w, h), (200, 200, 200))
        for y in range(h):
            for x in range(w):
                if img[y][x] != T:
                    im.putpixel((x, y), PAL[img[y][x]])
        tiles.append(im.resize((w * 6, h * 6), Image.NEAREST))
    W = sum(t.width for t in tiles) + 20 * len(tiles)
    H = max(t.height for t in tiles)
    sheet = Image.new('RGB', (W, H), (255, 255, 255))
    x = 0
    for t in tiles:
        sheet.paste(t, (x, 0))
        x += t.width + 20
    sheet.save('preview.png')
