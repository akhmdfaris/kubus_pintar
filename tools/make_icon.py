import math
import os

from PIL import Image, ImageDraw, ImageFilter

SS = 3
S = 1024 * SS
RED, GREEN, BLUE = (230, 57, 70), (52, 168, 83), (30, 136, 229)
YELLOW, ORANGE, WHITE = (255, 214, 10), (251, 140, 0), (245, 245, 245)
TOP = [WHITE, BLUE, WHITE, YELLOW, WHITE, ORANGE, WHITE, YELLOW, WHITE]
LEFT = [GREEN, GREEN, RED, GREEN, BLUE, GREEN, YELLOW, GREEN, GREEN]
RIGHT = [RED, ORANGE, RED, RED, RED, GREEN, RED, RED, WHITE]
BODY = (14, 13, 18)


def sticker(d, pts, col):
    cx = sum(p[0] for p in pts) / 4
    cy = sum(p[1] for p in pts) / 4
    r = 7 * SS
    inner = [(cx + (x - cx) * 0.86, cy + (y - cy) * 0.86) for x, y in pts]
    d.polygon(inner, fill=col)
    d.line(inner + [inner[0]], fill=col, width=int(r * 2), joint='curve')
    for x, y in inner:
        d.ellipse((x - r, y - r, x + r, y + r), fill=col)


def face(d, o, u, v, cols):
    gap = 0.045
    for j in range(3):
        for i in range(3):
            pts = []
            for a, b in ((i + gap, j + gap), (i + 1 - gap, j + gap), (i + 1 - gap, j + 1 - gap), (i + gap, j + 1 - gap)):
                pts.append((o[0] + u[0] * a / 3 + v[0] * b / 3, o[1] + u[1] * a / 3 + v[1] * b / 3))
            sticker(d, pts, cols[j * 3 + i])


def cube(d, cx, cy, edge):
    c = edge * math.cos(math.radians(30))
    pl, pt, pr, pb = (cx - c, cy - edge / 2), (cx, cy - edge), (cx + c, cy - edge / 2), (cx, cy)
    hexa = [pt, pr, (cx + c, cy + edge / 2), (cx, cy + edge), (cx - c, cy + edge / 2), pl]
    d.polygon(hexa, fill=BODY)
    d.line(hexa + [hexa[0]], fill=BODY, width=int(10 * SS), joint='curve')
    face(d, pl, (pt[0] - pl[0], pt[1] - pl[1]), (pb[0] - pl[0], pb[1] - pl[1]), TOP)
    face(d, pl, (c, edge / 2), (0, edge), LEFT)
    face(d, (cx, cy), (c, -edge / 2), (0, edge), RIGHT)


def background():
    im = Image.new('RGBA', (S, S), (20, 17, 26, 255))
    glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    g.ellipse((S * 0.14, S * 0.14, S * 0.86, S * 0.86), fill=(120, 90, 200, 90))
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.07))
    im.alpha_composite(glow)
    return im


def make(path, bg, ratio):
    im = background() if bg else Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    edge = S * ratio / (2 * math.cos(math.radians(30)))
    cube(d, S / 2, S / 2, edge)
    im.resize((1024, 1024), Image.LANCZOS).save(path)


os.makedirs('assets', exist_ok=True)
make('assets/icon.png', True, 0.66)     # ikon penuh
make('assets/icon_fg.png', False, 0.50) # latar depan ikon adaptif (area aman)
print('ikon selesai')
