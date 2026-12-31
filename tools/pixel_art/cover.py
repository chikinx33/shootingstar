"""스토어 대표 그림(1024x500). 게임에 쓰는 도트를 그대로 써서 256x125칸으로
찍고 4배로 키운다.

    python tools/pixel_art/cover.py      store/feature_graphic_{ko-KR,en-US}.png"""
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from build import rgba
from scenes import cloudlet, dots, ship, sky
from sprites import ENEMIES, S, everything

ROOT = pathlib.Path(__file__).resolve().parents[2]
W, H = 256, 125


def words(im, text, size, x, y, face, edge=(26, 18, 54, 255)):
    """물마루는 16·32에서 칸이 맞는다. 번지지 않게 1비트로 찍는다."""
    f = ImageFont.truetype(str(ROOT / 'assets/fonts/Mulmaru.ttf'), size)
    box = f.getbbox(text)
    m = Image.new('1', (box[2] + 2, box[3] + 2))
    d = ImageDraw.Draw(m)
    d.fontmode = '1'
    d.text((0, 0), text, font=f, fill=1)
    m = m.crop(m.getbbox())
    x -= m.width // 2
    r = 2 if size > 16 else 1
    for dx in range(-r, r + 1):
        for dy in range(-r, r + 2):
            im.paste(edge, (x + dx, y + dy), m)
    half = m.height // 2
    im.paste(face[0], (x, y), m)
    im.paste(face[1], (x, y + half), m.crop((0, half, m.width, m.height)))


def cover(title, line):
    s = S(W, H)
    for y, c in ((0, '4'), (24, '6'), (46, '7'), (66, '8'), (82, 'p'), (94, 'O'), (104, 'Y')):
        s.part(s.Y >= y, c, ink=False)
    dots(s, [(x * W // 135, y) for x, y in sky(41, 50, 40)])
    s.part(s.ell(196, 108, 15), '1', ink=False)
    for x, y, w in ((22, 24, 24), (150, 48, 20), (92, 90, 26), (238, 78, 22), (30, 92, 24)):
        cloudlet(s, x, y, w, 'P', 'Y')
    for i, x in enumerate(range(-6, W, 19)):
        y = 108 + (i * 7) % 9
        s.part(s.box(x + 2, y, x + 18, H), '45'[i % 2])
        s.part(s.poly((x - 1, y), (x + 10, y - 9), (x + 21, y)), 'rV'[i % 2])
        s.part(s.box(x + 7, y + 5, x + 11, y + 9), '1', ink=False)
    # the enemy comes down, the three go up
    for i, (x, y) in enumerate(((218, 14), (242, 18), (236, 46), (214, 38))):
        s.win(x, y, ENEMIES[i](0))
    for x, y, n in ((214, 58, 2), (236, 68, 1)):
        for k in range(n):
            s.part(s.box(x - 1, y + k * 9 - 3, x + 1, y + k * 9 + 2), '1', ink=False)
    for x, y, hull in ((157, 86, 1), (233, 92, 2), (195, 80, 0)):
        s.part(s.poly((x - 7, y + 16), (x + 7, y + 16), (x, y + 34)), 'Y', (abs(s.X - x) < 2, '1'), ink=False)
        s.win(x, y, ship(hull))
    pets = [v[0] for k, v in everything().items() if k.startswith('pet')][:1]
    s.win(132, 78, pets[0])
    im = Image.fromarray(rgba(s.a)).convert('RGBA')
    words(im, title, 32, 100, 14, ((255, 255, 255, 255), (255, 214, 90, 255)))
    words(im, line, 16, 76, 54, ((255, 255, 255, 255), (216, 251, 255, 255)))
    return im.convert('RGB').resize((W * 4, H * 4), 0)


if __name__ == '__main__':
    for code, title, line in (('ko-KR', '수호묘 특공대', '고양이 비행 슈팅'), ('en-US', 'Purrtectors', 'Cat Sky Squad')):
        f = ROOT / f'store/feature_graphic_{code}.png'
        cover(title, line).save(f)
        print(f)
