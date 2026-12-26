"""격납고: 지붕 위에서 골판지 상자에 올려 둔 큰 기체 (docs/UI_DESIGN_SYSTEM.md '격납고').

  python tools/pixel_art/hangar.py            assets/art/hangar_v16/ 굽기
  python tools/pixel_art/hangar.py --look P   확인용 합성 그림을 P에 저장

기체는 전투 그림을 늘린 것이 아니라 같은 모양을 두 배 촘촘하게 새로 찍은 것이고, 부품마다 한 장이다."""
import json
import pathlib
import random
import sys

import numpy as np
from PIL import Image

import cats
from sprites import S, SHIP_H, SHIP_ORDER, SHIP_W, SHIP_X, SHIP_Y, recolor, ship_layers
from town import T, W, bush, cloud, over, p_laundry, sky, sprite

OUT = pathlib.Path(__file__).resolve().parents[2] / 'assets/art/hangar_v16'
RIDGE, H = 150, 340                                              # lib/ui/hangar_scene.dart와 맞춘다
WHO = ('cheese', 'gureum', 'kami')
KITS = ('sunshine', 'night', 'bloom')


# ---------------------------------------------------------------- 지붕
def roof(night):
    g = T(W, H)
    X = g.X
    far = 124 + 6 * np.sin(X * .04 + 1.2) + 2 * np.sin(X * .13)
    g.put(g.Y > far, 'far', 2); g.put(g.Y > far + 3, 'far', 1)
    r = random.Random(8)
    for i in range(26):
        x = i * 5.6 - 3
        y = 124 + 6 * np.sin(x * .04 + 1.2) + 2 * np.sin(x * .13)
        g.put(g.ell(x, y + 2, r.uniform(3.6, 6), r.uniform(3, 5)), 'far', 2); g.put(g.ell(x - 1, y + 1, 2.4, 1.6), 'far', 3)
    for i, (x, y, k) in enumerate(((2, 138, 17), (22, 146, 11), (60, 148, 12), (82, 147, 10), (112, 144, 13), (131, 138, 16))):
        bush(g, x, y, k, k * .9, 30 + i, 'leaf', 'pink' if i in (1, 4) else None)
    # 굴뚝과 빨랫줄은 용마루 뒤에 선다
    g.solid(g.box(92, 124, 104, 156), 'wall', 2, (g.X > 100, 1), (g.ny % 6 == 0, 1)); g.solid(g.box(90, 121, 106, 126), 'wall', 3, (g.X > 101, 2))
    p_laundry(g, 40, RIDGE + 2)
    # 기와: 여덟 줄마다 한 단, 단마다 반 장씩 엇갈린다
    m = g.Y > RIDGE
    row = (g.ny - RIDGE) // 8
    dy, dx = (g.ny - RIDGE) % 8, (g.nx + (row % 2) * 7) % 14
    g.put(m, 'roof', 2)
    g.put(m & (dx == 0) & (dy < 5), 'roof', 1)
    side = np.minimum(dx, 13 - dx)                               # 아래 끝이 둥근 기와: 모서리로 아랫단 그늘이 보인다
    g.put(m & ((dy == 7) | ((dy == 6) & (side < 3)) | ((dy == 5) & (side < 1))), 'roof', 1)
    g.put(m & (dy == 6) & (side >= 3) | m & (dy == 5) & ((side == 1) | (side == 2)), 'roof', 1)
    g.put(m & (dy == 5) & (side >= 3), 'roof', 2)
    seed = (((g.nx + (row % 2) * 7) // 14) * 7 + row * 13) % 11
    g.put(m & (dy == 0) & (dx > 1) & (dx < 7) & (seed < 5), 'roof', 3)
    for a in range(-2, W, 10):                                   # 용마루
        g.solid(g.box(a, RIDGE - 3, a + 9, RIDGE + 3), 'roof', 3, (g.Y > RIDGE, 2), (g.X > a + 7, 2), ink=0)
    top = sky(night)
    im = np.zeros((H, W, 4), np.uint8); im[..., 3] = 255
    if night:                                                    # 달이 재화 숫자를 가리지 않게 옆 아래로
        top = np.concatenate([np.repeat(top[:1, :1], 24, 0).repeat(W, 1), np.roll(top, 26, 1)])[:H - 1]
    over(im, top); im[top.shape[0]:] = im[top.shape[0] - 1]
    tag = night
    over(im, cloud(0, tag), 62, 88); over(im, cloud(1, tag), 8, 104)
    over(im, g.render(night))
    return im


# ---------------------------------------------------------------- 상자와 소품
def box_back():
    """열린 상자 안쪽과 펼친 날개. 기체는 이 위, 앞판(box_front) 뒤에 선다."""
    s = S(104, 40, 52, 0)
    s.part(s.poly((-34, 9), (34, 9), (30, 1), (-30, 1)), 'G', (s.Y < 3, 'Y'))
    for q in (-1, 1):
        s.part(s.poly((q * 34, 9), (q * 42, 25), (q * 51, 17), (q * 44, 3)), 'G', ((s.X * q > 46), 'g'), ((s.Y < 8) & (s.X * q < 45), 'Y'))
    s.part(s.poly((-34, 9), (34, 9), (42, 25), (42, 39), (-42, 39), (-42, 25)), 'g', (s.Y < 12, 'B'))
    s.part(s.ell(0, 25, 34, 11), 'V', (s.Y > 25, '7'))
    s.part(s.ell(0, 25, 28, 8.4) & ~s.ell(0, 25, 26, 7.2), 'T', ink=False)
    return s.a


def box_front():
    s = S(88, 34, 44, 0)
    s.part(s.box(-43, 1, 43, 33), 'G', (s.X > 38, 'g'), (s.Y > 29, 'g'))
    s.part(s.box(-43, 1, 43, 4), 'Y', (((s.X + 60).astype(int) % 4 < 2) & (s.Y > 2) & (s.Y < 3), 'g'), ink=False)
    return s.a


def box_lid():
    """닫힌 상자의 윗면과 테이프. 상점 상자를 열 때 날아간다."""
    s = S(92, 16, 46, 0)
    s.part(s.poly((-37, 1), (37, 1), (44, 14), (-44, 14)), 'Y', (s.Y > 10, 'G'))
    s.part(s.box(-44, 7, 44, 8), 'g', ink=False)
    s.part(s.box(-8, 1, 8, 15), 'W', (s.X > 5, 'e'), ink=False)
    return s.a


def toolbox():
    s = S(30, 26, 15, 13)
    for x, k in ((-6, 0), (3, 2)):                               # 꽂아 둔 스패너
        s.part(s.box(x, -7 + k, x + 3, 3), 'n', (s.X > x + 2, 'V'))
        s.part(s.ell(x + 1.5, -8 + k, 4, 3.6) & ~s.box(x + .4, -13, x + 2.6, -8 + k), 'E', (s.X > x + 3, 'n'))
    s.part(s.box(-13, 0, 13, 12), 'R', (s.Y < 2, 'H'), (s.X > 9, 'r'), (s.Y > 9, 'r'))
    s.win(-1, 6, 'W___W WW_WW WWWWW WWWWW _WWW_')
    return s.a


def paw(who):
    """물건을 받쳐 든 앞발. 위쪽 가운데가 물건 자리."""
    s = S(22, 26, 11, 8)
    s.part(s.box(-6, 2, 6, 18), 'O', (s.X < -3, 'Y'), (s.X > 3, 'D'), ((s.Y > 9) & (s.Y < 11.4), 'd'), ((s.Y > 14) & (s.Y < 16), 'd'))
    s.part(s.ell(0, 0, 9, 7), 'W', (s.X > 5, 'w'))
    s.win(0, 2, '__PP__ _PPPP_ PPPPPP'); s.win(0, -2.6, 'PP__PP__PP PP__PP__PP')
    return recolor(s.a, cats.COATS[who][0])


def spanner(s):
    """오른손에 치켜든 스패너."""
    s.part(s.box(34, 14, 37, 30), 'n', (s.X > 36, 'V'))
    s.part(s.ell(35.5, 11, 5, 4.6) & ~s.box(34, 5, 37, 11), 'E', (s.X > 37, 'n'))
    s.part(s.ell(35, 27, 3.6, 3.6), 'W', (s.X > 36, 'w'))


def mechanic(who):
    key = f'_hangar_{who}'
    cats.make(key, who, 'joy', w=50, x=19, prop=spanner)
    return cats.ART.pop(key)


# ---------------------------------------------------------------- 기체와 부품 그림
def craft(hull):
    """부품 id → 두 배 촘촘한 그림. 조종석에는 수호묘 얼굴이 그대로 들어간다."""
    out = ship_layers(hull, 2)
    c = S(SHIP_W * 2, SHIP_H * 2, SHIP_X * 2, SHIP_Y * 2)
    cats.head(c, 0, -3, WHO[hull])
    face = recolor(c.a, cats.COATS[WHO[hull]][0])
    glass = c.ell(0, -5.2, 13, 12.4, 3)
    out['canopy'][glass & (face != '.')] = face[glass & (face != '.')]
    return out


def crop(a):
    y, x = np.nonzero(a != '.')
    return a[y.min():y.max() + 1, x.min():x.max() + 1]


def fit(w, h, *names, hull=0, gap=1, turn=False):
    """부품을 (w, h)칸에 꼭 차게 새로 찍는다. 이름이 둘이면 나란히 놓는다."""
    best = None
    for z in np.arange(.5, 2.6, .05):
        layers = ship_layers(hull, float(z))
        bits = [crop(layers[n]) for n in names]
        hh = max(b.shape[0] for b in bits)
        a = np.full((hh, sum(b.shape[1] for b in bits) + gap * (len(bits) - 1)), '.', '<U1')
        x = 0
        for b in bits:
            a[:b.shape[0], x:x + b.shape[1]] = b
            x += b.shape[1] + gap
        if a.shape[0] > h or a.shape[1] > w:
            break
        best = a[::-1, ::-1] if turn else a
    return best


def pictures():
    import parts
    import tower
    out = {**tower.pictures(), 'box-back': box_back(), 'box-front': box_front(), 'box-lid': box_lid(), 'toolbox': toolbox()}
    for h, who in enumerate(WHO):
        out[f'cat-{h}'] = mechanic(who); out[f'paw-{h}'] = paw(who)
    for size, w, h, gap in (('big', 27, 20, 3), ('small', 18, 13, 2)):
        for kit in KITS:
            out[f'{size}-nose-{kit}'] = fit(w, h, f'nose@{kit}')
            out[f'{size}-armor-{kit}'] = fit(w, h, f'armor@{kit}')
            out[f'{size}-wings-{kit}'] = fit(w, h, f'wing_l@{kit}', f'wing_r@{kit}', gap=gap)
            out[f'{size}-engines-{kit}'] = fit(w, h, f'engine_l@{kit}', f'engine_r@{kit}', gap=gap)
        for k in ('vulcan', 'laser', 'zap'):
            out[f'{size}-{k}'] = fit(w, h, f'gun_l@{k}', f'gun_r@{k}', gap=gap)
        for k in ('fish', 'yarn', 'ball'):
            out[f'{size}-{k}'] = fit(w, h, f'missile_l@{k}', f'missile_r@{k}', gap=gap)
        for k in ('mortar', 'paw', 'crescent'):
            out[f'{size}-{k}'] = fit(w, h, f'rear_gun@{k}', turn=k != 'crescent')
        for k in ('armor', 'capacitor', 'repair', 'sensor', 'shield'):
            a = parts.ART['ship_parts/orbs/' + k]
            out[f'{size}-{k}'] = a if size == 'big' else a[4:16, 4:16]
    return out


def sheet(cells, width):
    """이름 → (그림, 중심x, 중심y)를 한 장에 모은다."""
    book, x, y, shelf = {}, 0, 0, 0
    im = np.zeros((900, width, 4), np.uint8)
    for name, (a, cx, cy) in sorted(cells.items(), key=lambda c: (-c[1][0].shape[0], c[0])):
        h, w = a.shape
        if x + w > width:
            x, y, shelf = 0, y + shelf + 1, 0
        im[y:y + h, x:x + w] = sprite(a)
        book[name] = [x, y, w, h, cx, cy]
        x, shelf = x + w + 1, max(shelf, h)
    return im[:y + shelf], book


def craft_cells():
    out = {}
    for hull in range(3):
        for name, a in craft(hull).items():
            y, x = np.nonzero(a != '.')
            out[f'{hull}-{name}'] = (crop(a), SHIP_X * 2 - int(x.min()), SHIP_Y * 2 - int(y.min()))
    return out


def assembled(hull, kit=None):
    kit = kit or KITS[hull]
    L, out = craft(hull), np.full((SHIP_H * 2, SHIP_W * 2), '.', '<U1')
    for n in SHIP_ORDER:
        plain = dict(gun_l='vulcan', gun_r='vulcan', missile_l='fish', missile_r='fish', rear_gun='mortar', shield='shield').get(n, kit)
        a = L.get(n, L.get(f'{n}@{plain}', L.get(f'{n}#0')))
        out[a != '.'] = a[a != '.']
    return out


def look(path):
    P, shots = pictures(), []
    for hull, night, rows, shelf in ((0, False, 209, 108), (0, False, 262, 150), (1, True, 209, 108), (2, True, 262, 150)):
        lift = 58 if rows < 230 else 64
        im = roof(night)[RIDGE - (shelf - lift):][:rows].copy()
        cy = shelf - 45
        over(im, sprite(P['box-back']), 16, shelf - 42)
        over(im, sprite(assembled(hull)), 68 - 37, cy - 41)
        over(im, sprite(P['box-front']), 24, shelf - 17)
        over(im, sprite(P[f'cat-{hull}']), 20 if rows < 230 else 6, shelf - (24 if rows < 230 else 38)); over(im, sprite(P['toolbox']), 92, shelf - (15 if rows < 230 else 22))
        im[shelf:shelf + 71, 3:132] = (232, 188, 128, 255)
        for i, k in enumerate([f'{n}-{KITS[hull]}' for n in ('nose', 'armor', 'wings', 'engines')] + ['vulcan', 'fish', 'mortar', 'shield']):
            x, y = 3 + (i > 3) * 109, 21 + (i % 4) * 22
            im[y:y + 20, x:x + 20] = (184, 124, 72, 255); a = P['small-' + k]; over(im, sprite(a), x + 10 - a.shape[1] // 2, y + 7 - a.shape[0] // 2)
            x, y = 6 + (i % 4) * 31, shelf + 19 + (i // 4) * 24
            im[y:y + 23, x:x + 30] = (116, 188, 76, 255); a = P['big-' + k]; over(im, sprite(a), x + 15 - a.shape[1] // 2, y + 11 - a.shape[0] // 2)
        if hull == 1:
            over(im, sprite(P['paw-1']), 60, 120)
        shots.append(np.concatenate([im, np.zeros((262 - rows, W, 4), np.uint8)]))
    im = Image.fromarray(np.concatenate(shots, 1)[..., :3])
    im.resize((im.width * 3, im.height * 3), 0).save(path)


def bake():
    import tower
    OUT.mkdir(parents=True, exist_ok=True)

    def save(name, im):
        Image.fromarray(im).save(OUT / f'{name}.webp', 'WEBP', lossless=True, quality=100, method=6, exact=False)

    for name, cells, width in (('craft', craft_cells(), 256), ('props', {k: (a, 0, 0) for k, a in pictures().items()}, 256)):
        im, book = sheet(cells, width)
        save(name, im)
        (OUT / f'{name}.json').write_text(json.dumps(book, separators=(',', ':')), encoding='utf-8')
    for tag, night in (('day', False), ('night', True)):
        save(f'roof_{tag}', roof(night))
        save(f'room_{tag}', tower.room(night)); save(f'floor_{tag}', tower.floor(night))
    print(f'{sum(f.stat().st_size for f in OUT.iterdir()) / 1024:.0f} KB')


if __name__ == '__main__':
    look(sys.argv[2]) if '--look' in sys.argv else bake()
