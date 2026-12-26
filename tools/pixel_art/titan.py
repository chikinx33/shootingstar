"""대합체: 기체와 부품이 접혀 만드는 거대 고양이 로봇 (docs/REBUILD_DESIGN.md 6.5).

  python tools/pixel_art/titan.py          합체 장면용 큰 그림 굽기 (assets/art/pixel_v1/titan.*)
  python tools/pixel_art/titan.py --look P  확인용 합성 그림을 P에 저장

전투에서는 한 배(sprites 시트), 합체 장면에서는 같은 모양을 두 배 촘촘하게 새로 찍은 그림을 쓴다.
좌표는 가슴 조종석이 (0, 0). 무기는 기체에 달린 것을 그대로 옮겨 단다."""
import json
import math
import pathlib
import sys

import numpy as np

from sprites import FACE, FACES, HULLS, SETS, S, Fine, recolor, rows, ship_layers

W, H, CX, CY = 76, 92, 38, 46
KITS = tuple(SETS)
WHO = ('cheese', 'gureum', 'kami')
# 로봇의 털빛은 안에 탄 고양이의 털빛을 따른다
COAT = [HULLS[0], dict(O='n', Y='v', D='N', d='N'), HULLS[2]]
# 뒤에서 앞으로. '@'가 붙는 자리는 달고 있는 부품에 따라 그림이 다르다
ORDER = ('wings', 'missile_l', 'missile_r', 'tail', 'rear_gun', 'legs', 'body', 'shield', 'gun_l', 'gun_r', 'arm_l', 'arm_r', 'head')
# 기체에서 그대로 옮겨 다는 무기: 자리 → 로봇 위의 가운데
MOVED = {'gun_l': (-28, -3), 'gun_r': (28, -3), 'missile_l': (-20, -18), 'missile_r': (20, -18), 'rear_gun': (27, 13), 'shield': (0, 12.8)}


def layers(hull, zoom=1):
    out = {}

    def new():
        return S(W, H, CX, CY) if zoom == 1 else Fine(W, H, CX, CY, zoom)

    def keep(name, s, colors=None):
        out[name] = recolor(s.a, {**COAT[hull], **(colors or {})})

    for kit, colors in SETS.items():
        s = new()                                                # 등 날개: 위로 치켜든 세 깃
        for k in (-1, 1):
            for a, b, c, d in ((14, -4, 28, 7), (14, -9, 32, -6), (12, -13, 30, -20)):
                s.part(s.poly((k * a, b - 2), (k * c, d - 3), (k * (c + 2), d + 2), (k * a, b + 5)), 'I',
                       (s.Y > (d - b) / (c - a) * (abs(s.X) - a) + b + 1.4, 'i'), (abs(s.X) > c - 4, 'T'))
        keep(f'wings@{kit}', s, colors)

        for t in range(3):                                       # 꼬리: 마디마다 고리, 살랑살랑
            s = new()
            sway = (-1, 0, 1)[t]
            for i in range(9):
                u = i / 8
                x = 7 + 19 * math.sin(u * 1.75) + sway * u * u * 2.4
                y = 18 + 7 * math.sin(u * 3.0) - 15 * u * u
                s.part(s.ell(x, y, 3.7 - u * .5), 'O' if i % 2 == 0 else 'I', (s.X + s.Y > x + y + 1.6, 'D' if i % 2 == 0 else 'i'))
            keep(f'tail@{kit}#{t}', s, colors)

        s = new()                                                # 다리: 추진기 정강이와 큰 발
        for k in (-1, 1):
            x = k * 8.4
            s.part(s.box(x - 3, 12, x + 3, 19), 'n', (s.X > x + 1, 'N'))
            s.part(s.poly((x - 4.6, 17), (x + 4.6, 17), (x + 6, 27), (x - 6, 27)), 'I', (s.X > x + 2.4, 'i'), ((s.X < x - 2.6) & (s.Y < 24), 'j'))
            s.part(s.box(x - 3.4, 18.6, x + 3.4, 20.4), 'T', (s.X > x + 1, 't'), ink=False)
            s.part(s.ell(x + k * .6, 29.4, 7.4, 4.6, 2.6), 'W', (s.Y > 31.6, 'w'), (s.X > x + 5, 'w'))
            for q in (-2.4, 2.4):
                s.part(s.box(x + k * .6 + q - .5, 30, x + k * .6 + q + .5, 33.4), 'K', ink=False)
        keep(f'legs@{kit}', s, colors)

        s = new()                                                # 몸통: 조종석을 품은 가슴판
        s.part(s.poly((-10, 8), (10, 8), (8.6, 15), (-8.6, 15)), 'N', (s.X > 3, 'z'))
        s.part(s.box(-3, 10, 3, 14.6), 'T', (s.X > 1, 't'), ((s.Y < 11.4), '2'))
        for k in (-1, 1):
            s.part(s.ell(k * 15, -9, 6.4, 6), 'O', (s.X + s.Y > k * 15 - 6, 'D'), (s.X + s.Y < k * 15 - 14.6, 'Y'))
            s.part(s.ell(k * 15, -8, 2.2, 2.2), 'T', (s.X > k * 15 + .4, 't'))
        chest = s.poly((-14, -13), (14, -13), (12.6, 4), (8, 10), (-8, 10), (-12.6, 4))
        s.part(chest, 'I', ((s.X > 7) | (s.Y > 6), 'i'), ((s.Y < -10) & (s.X < 7), 'j'))
        for k in (-1, 1):                                        # 가슴 줄: 번쩍이는 V
            s.part(s.poly((k * 13.4, -11.6), (k * 13.4, -8.4), (k * 8, 3), (k * 7, -1)), 'T', (s.X > 0, 't'), ink=False)
        s.part(s.ell(0, -1, 8.6, 8.2, 2.6), 'W', (s.X + s.Y > 2, 'w'))
        s.part(s.ell(0, -.8, 6.9, 6.5, 2.8), 'q', (s.Y < -4.6, 'N'), ink=False)
        cockpit(s, hull, zoom)
        keep(f'body@{kit}', s, colors)
        # 조종석 고양이는 기체와 같은 색: 색 바꾸기를 두 번 타지 않게 마지막에 얹는다
        lay(out[f'body@{kit}'], s.cat, 0, -.6, zoom)

        for side, k in (('l', -1), ('r', 1)):                    # 팔: 부품색 팔뚝과 큼직한 앞발
            s = new()
            arm(s, k, True)
            keep(f'arm_{side}@{kit}', s, colors)
            s = new()                                            # 앞발을 쏘아 보낸 팔
            arm(s, k, False)
            keep(f'stub_{side}@{kit}', s, colors)

        s = new()
        head(s, hull)
        keep(f'head@{kit}', s, colors)
    for name, a in ship_layers(hull, zoom).items():              # 무기는 기체에 달린 그대로
        spot = MOVED.get(name.split('@')[0])
        if spot is None:
            continue
        y, x = np.nonzero(a != '.')
        c = new()
        lay(c.a, a[y.min():y.max() + 1, x.min():x.max() + 1], *spot, zoom)
        out[name] = c.a
    return out


def lay(a, g, x, y, zoom):
    """작은 그림 g를 (x, y)에 가운데를 맞춰 얹는다."""
    x0, y0 = round((x + CX) * zoom - g.shape[1] / 2), round((y + CY) * zoom - g.shape[0] / 2)
    for j, i in zip(*np.nonzero(g != '.')):
        if 0 <= y0 + j < a.shape[0] and 0 <= x0 + i < a.shape[1]:
            a[y0 + j, x0 + i] = g[j, i]


def cockpit(s, hull, zoom):
    if zoom == 1:
        f = recolor(rows(FACE), FACES[hull])
        if hull == 2:
            f = recolor(rows(FACE.replace('KOWKOOOWKDK KOKKWPWKKDK', 'KOTTOOOTTDK KOTKOPOTKDK')), dict(O='Z', D='z', W='Z'))
        s.cat = f
        return
    import cats
    b = S(28, 27, 14, 15.4)
    cats.head(b, 0, 0, WHO[hull], 'smile', False)
    s.cat = recolor(b.a, cats.COATS[WHO[hull]][0])


def arm(s, k, paw):
    x = k * 21
    s.part(s.box(min(k * 16, x), -8, max(k * 16, x), -2), 'n', (s.Y > -4.4, 'N'))
    s.part(s.poly((x - 4, -7), (x + 4, -7), (x + 5, 5), (x - 5, 5)), 'I', (s.X > x + 1.6, 'i'), ((s.X < x - 1.8) & (s.Y < 3), 'j'))
    s.part(s.box(x - 5, 2.4, x + 5, 5), 'T', (s.X > x + 1.6, 't'))
    if not paw:
        s.part(s.ell(x, 5.6, 3.4, 1.8), 'K', (s.ell(x, 5.4, 2, 1), 'O'), ink=False)
        return
    s.part(s.ell(x, 10, 7, 6.4, 2.4), 'W', (s.X > x + 4, 'w'), (s.Y > 13.6, 'w'))
    for q in (-2.4, 2.4):
        s.part(s.box(x + q - .5, 12, x + q + .5, 15.6), 'K', ink=False)


def head(s, hull):
    y = -24
    for k in (-1, 1):                                            # 귀: 안테나처럼 뾰족하게
        s.part(s.poly((k * 15.6, y - 2), (k * 15, y - 19), (k * 3.4, y - 9)), 'O', (s.X * k > 12.6, 'D'))
        s.part(s.poly((k * 13.2, y - 6), (k * 13, y - 14.6), (k * 7, y - 9.4)), 'P', (s.X > 10, 'p'), ink=False)
    for k in (-1, 1):                                            # 귀마개 나사
        s.part(s.ell(k * 16.6, y + 2, 3, 4.6), 'I', (s.X > k * 16.6 + .6, 'i'))
        s.part(s.box(k * 17 - .5, y, k * 17 + .5, y + 4), 'T', ink=False)
    m = s.ell(0, y, 16.6, 12.6, 2.5)
    s.part(m, 'O', (s.X < -12.4, 'Y'), (s.X > 12, 'D'), (s.Y > y + 9.6, 'D'))
    s.part(m & (s.Y < y - 4.4), 'I', (s.X > 8, 'i'), ((s.Y < y - 9) & (s.X < 6), 'j'))   # 투구
    s.part(m & (s.Y >= y - 5.4) & (s.Y < y - 4.4), 'K', ink=False)
    for k in (-1, 1):                                            # 이마의 금빛 뿔
        s.part(s.poly((0, y - 4), (k * 2, y - 7), (k * 11, y - 14), (k * 4.4, y - 5)), 'T', (s.X > 1, 't'), (s.Y < y - 10.4, '2'))
    s.part(s.ell(0, y - 6, 2.6, 2.6), 'R', (s.X + s.Y > y - 5, 'r'), (s.X + s.Y < y - 7.6, 'H'))
    muzzle = 'E' if hull == 1 else 'W'
    s.part(m & s.ell(0, y + 8, 10, 6), muzzle, (s.Y > y + 10, 'e' if hull == 1 else 'w'), ink=False)
    for k in (-1, 1):                                            # 눈: 빛나는 유리
        c = k * 7.6
        s.part(s.poly((k * 3.6, y + .4), (k * 11.6, y - 2.4), (k * 11.4, y + 2.6), (k * 9, y + 4.4), (k * 5, y + 4)), 'C' if hull != 2 else 'T',
               ((s.X - c) + (s.Y - y) < 0, 'S' if hull != 2 else '2'))
        s.part(s.ell(c, y + 1.4, 1.1, 2.6), 'K', ink=False)
        s.part(s.box(k * 12.6 - 1.4, y + 5, k * 12.6 + 1.4, y + 6.4), 'P', ink=False)
    s.part(s.poly((-1.8, y + 4), (1.8, y + 4), (0, y + 6.2)), 'p', ink=False)
    s.part(s.box(-.5, y + 6, .5, y + 7.4), 'K', ink=False)
    for k in (-1, 1):
        s.part(s.box(min(k * .5, k * 3), y + 7.4, max(k * .5, k * 3), y + 8.4), 'K', ink=False)
        s.part(s.box(min(k * 3, k * 4), y + 6.4, max(k * 3, k * 4), y + 7.4), 'K', ink=False)


def fist(hull, way):
    """로켓처럼 날아가는 앞발. way 0은 위, 16방향을 따로 찍는다."""
    s = S(29, 29, 14.5, 14.5)
    a = way * math.pi / 8
    at = lambda x, y: (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a))
    u = s.X * math.cos(a) + s.Y * math.sin(a)                    # 앞발 기준 좌표
    v = -s.X * math.sin(a) + s.Y * math.cos(a)
    s.part((abs(u) < 5) & (v > 3) & (v < 10), 'T', (v > 7, 'n'), (s.X + s.Y > 4, 't'))
    x, y = at(0, 1)
    s.part(s.ell(x, y, 7.6, 7.6, 2.2), 'W', (s.X + s.Y > x + y + 6, 'w'))
    for q in ((-7.4, -4), (-2.7, -8), (2.7, -8), (7.4, -4)):
        x, y = at(*q)
        s.part(s.ell(x, y, 2.9, 2.9), 'W', (s.X + s.Y > x + y + 2, 'w'))
        s.part(s.ell(x, y, 1.5, 1.5), 'P', ink=False)
    x, y = at(0, 1.4)
    s.part(s.ell(x, y, 3.9, 3.7), 'P', (s.Y > y + 1.6, 'p'), ink=False)
    return recolor(s.a, HULLS[hull]) if hull != 1 else s.a


def flame(t):
    """발밑에서 뿜는 불꽃."""
    n = (15, 19, 13, 17)[t]
    s = S(15, 22, 7.5, 1)
    w = 5 * np.clip(1 - s.Y / n, 0, 1) ** .7
    m = (s.Y > 0) & (abs(s.X) < w)
    s.part(m, 'O', ((s.Y < n * .7) & (abs(s.X) < w - 1.2), '1'), ((s.Y < n * .45) & (abs(s.X) < w - 2.4), '2'), ink=False)
    return s.a


def small(hull):
    """통계·카드 크기의 얼굴 (21칸)."""
    s = S(21, 21, 10.5, 12)
    for k in (-1, 1):
        s.part(s.poly((k * 9, -1), (k * 8.6, -10.6), (k * 2, -5)), 'O', (s.X > 6, 'D'))
        s.part(s.ell(k * 8.6, 2, 1.6, 2.6), 'I', (s.X > 8.6, 'i'))
    m = s.ell(0, 0, 8.6, 7, 2.5)
    s.part(m, 'O', (s.X < -6, 'Y'), (s.X > 6, 'D'))
    s.part(m & (s.Y < -2), 'I', (s.X > 4, 'i'), ((s.Y < -5) & (s.X < 3), 'j'))
    for k in (-1, 1):
        s.part(s.poly((0, -2), (k * 1.4, -4), (k * 5.6, -7.4), (k * 2.6, -2)), 'T', (s.X > 1, 't'), ink=False)
        s.part(s.box(k * 4 - 1.5, -1, k * 4 + 1.5, 2), 'C' if hull != 2 else 'T', ((s.X < k * 4 - .5) | (s.Y < 0), 'S' if hull != 2 else '2'), ink=False)
        s.part(s.box(k * 4 - .5, -1, k * 4 + .5, 2), 'K', ink=False)
    s.part(s.box(-1, -4, 1, -2), 'R', ink=False)
    s.part(m & s.ell(0, 5, 5, 3), 'E' if hull == 1 else 'W', ink=False)
    s.win(0, 3.6, '__P__ K_K_K _K_K_')
    return recolor(s.a, {**COAT[hull], **SETS[KITS[hull]]})


ART = {f'icons_v14/titan_{h}': small(h) for h in range(3)}


def register(add):
    for t in range(4):
        add(f'titan-flame#{t}', flame(t), 7.5, 1)
    for h in range(3):
        for name, a in layers(h).items():
            add(f'titan{h}-{name}', a, CX, CY)
    for w in range(16):
        add(f'titan-fist-{w}', fist(1, w))


def bake():
    """합체 장면 그림: 두 배로 새로 찍어 따로 한 장에 모은다."""
    import build
    cells = {f'titan{h}-{n}': (a, CX * 2, CY * 2) for h in range(3) for n, a in layers(h, 2).items() if not n.startswith('stub')}
    sheet, book = build.pack(cells)
    build.save('titan', sheet)
    (build.OUT / 'titan.json').write_text(json.dumps(book, separators=(',', ':')), encoding='utf-8')
    return sheet.shape


def look(path):
    from PIL import Image
    import build
    im = Image.new('RGBA', (1500, 1130), (120, 150, 110, 255))
    wear = dict(shield='shield repair capacitor', gun='vulcan laser zap', missile='fish yarn ball', rear='mortar paw crescent')
    for h, kit in enumerate(KITS):
        for z, px, y0 in ((1, 5, 0), (2, 3, 470)):
            L = layers(h, z)
            c = np.full((H * z, W * z), '.', '<U1')
            for id in ORDER:
                part = wear.get(id.split('_')[0])
                a = L.get(f'{id}@{part.split()[h] if part else kit}', L.get(f'{id}@{kit}#1'))
                c[a != '.'] = a[a != '.']
            g = Image.fromarray(build.rgba(c))
            im.alpha_composite(g.resize((g.width * px, g.height * px), 0), (h * 500, y0))
    for i, w in enumerate((0, 2, 5, 8)):
        g = Image.fromarray(build.rgba(fist(1, w)))
        im.alpha_composite(g.resize((87, 87), 0), (i * 95, 1035))
    for h in range(3):
        g = Image.fromarray(build.rgba(small(h)))
        im.alpha_composite(g.resize((105, 105), 0), (500 + h * 130, 1020))
    im.save(path)


if __name__ == '__main__':
    if '--look' in sys.argv:
        look(sys.argv[sys.argv.index('--look') + 1])
    else:
        print(bake())
