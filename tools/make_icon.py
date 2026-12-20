import math
import os

from PIL import Image, ImageDraw

SS = 3                      # gambar dibuat 3x lebih besar lalu diperkecil agar tepi halus
S = 1024 * SS
RED, GREEN, BLUE = (214, 48, 49), (46, 160, 67), (33, 110, 214)
YELLOW, ORANGE, WHITE = (250, 204, 21), (245, 124, 0), (244, 244, 244)
TOP = [WHITE, YELLOW, WHITE, BLUE, WHITE, YELLOW, ORANGE, WHITE, YELLOW]
LEFT = [GREEN, GREEN, RED, GREEN, BLUE, GREEN, YELLOW, GREEN, GREEN]
RIGHT = [RED, ORANGE, RED, RED, RED, GREEN, RED, RED, WHITE]
BODY = (20, 16, 34)


def face(d, o, u, v, cols):
    gap = 0.07
    for j in range(3):
        for i in range(3):
            pts = []
            for a, b in ((i + gap, j + gap), (i + 1 - gap, j + gap), (i + 1 - gap, j + 1 - gap), (i + gap, j + 1 - gap)):
                pts.append((o[0] + u[0] * a / 3 + v[0] * b / 3, o[1] + u[1] * a / 3 + v[1] * b / 3))
            d.polygon(pts, fill=cols[j * 3 + i])


def cube(d, cx, cy, edge):
    c = edge * math.cos(math.radians(30))
    pl, pt, pr, pb = (cx - c, cy - edge / 2), (cx, cy - edge), (cx + c, cy - edge / 2), (cx, cy)
    d.polygon([pt, pr, (cx + c, cy + edge / 2), (cx, cy + edge), (cx - c, cy + edge / 2), pl], fill=BODY)
    face(d, pl, (pt[0] - pl[0], pt[1] - pl[1]), (pb[0] - pl[0], pb[1] - pl[1]), TOP)
    face(d, pl, (c, edge / 2), (0, edge), LEFT)
    face(d, (cx, cy), (c, -edge / 2), (0, edge), RIGHT)


def make(path, bg, ratio):
    """ratio = lebar kubus dibanding lebar gambar."""
    im = Image.new('RGBA', (S, S), bg)
    d = ImageDraw.Draw(im)
    edge = S * ratio / (2 * math.cos(math.radians(30)))
    cube(d, S / 2, S / 2, edge)
    im.resize((1024, 1024), Image.LANCZOS).save(path)


os.makedirs('assets', exist_ok=True)
make('assets/icon.png', (27, 21, 48, 255), 0.70)      # ikon penuh
make('assets/icon_fg.png', (0, 0, 0, 0), 0.50)        # latar depan ikon adaptif (area aman)
print('ikon selesai')
