"""골목 간식 트럭(상점)과 다락방 둥지 (docs/UI_DESIGN_SYSTEM.md '골목 상점', '병아리 둥지').

  python tools/pixel_art/alley.py            assets/art/alley_v16/ 굽기
  python tools/pixel_art/alley.py --look P   확인용 합성 그림을 P에 저장

배경은 아래 끝이 기준이고, 화면이 길면 위쪽(하늘·벽)이 더 보인다."""
import json
import pathlib
import random
import sys

import numpy as np
from PIL import Image

import cats
import town
from sprites import S, _HAT, _HEAD, recolor, rows
from town import T, W, bush, over, sky, sprite, window

OUT = pathlib.Path(__file__).resolve().parents[2] / 'assets/art/alley_v16'
H = 236
# lib/ui/snack_truck.dart, lib/ui/chick_room.dart와 맞춘다 (아래 끝에서 잰 칸)
TRUCK_W, TRUCK_H, COUNTER = 131, 112, 78
FLOOR = 74


# ---------------------------------------------------------------- 골목
def bricks(g, m, mat, t):
    g.put(m, mat, t)
    row = g.ny // 5
    g.put(m & (g.ny % 5 == 4), mat, t - 1)
    g.put(m & ((g.nx + row * 5) % 11 == 0) & (g.ny % 5 != 4), mat, t - 1)
    g.put(m & (g.ny % 5 == 0) & ((g.nx * 3 + row * 7) % 13 < 2), mat, t + 1)


def alley(night):
    g = T(W, H)
    ground = H - 34
    # 뒤쪽 낮은 집 하나와 양옆 건물
    g.solid(g.box(34, 96, 101, ground), 'wall', 2, (g.X > 95, 1))
    g.solid(g.poly((28, 97), (44, 74), (91, 74), (107, 97)), 'roofb', 2, (g.ny % 5 == 4, 1), (g.Y < 77, 3))
    window(g, 60, 104, 15, 14)
    for x0, x1, top, mat in ((-2, 32, 30, 'roof'), (103, W + 2, 52, 'rooft')):
        g.solid(g.box(x0, top, x1, ground), mat, 1)
        bricks(g, g.box(x0, top + 1, x1, ground), mat, 1)
        g.solid(g.box(x0 - 2, top - 5, x1 + 2, top + 1), 'fence', 2, (g.Y < top - 3, 3), (g.Y > top - 1, 1))
    window(g, 9, 44, 14, 14, 'pink'); window(g, 9, 84, 14, 14); window(g, 112, 66, 14, 14, 'toy'); window(g, 112, 104, 14, 14)
    # 빨랫줄과 알전구
    for i in range(72):
        y = 58 + round(9 * (1 - ((i - 35.5) / 35.5) ** 2))
        g.px(32 + i, y, 'wood', 0)
        if i % 12 == 6:
            g.stamp(31 + i, y + 1, ('.0.', '333', '232'), 'toy', 3)
            g.glow(32.5 + i, y + 3, 5, 5)
    # 길바닥
    g.rect(0, ground, W, H, 'path', 2)
    for j in range(5):
        y = ground + j * 8
        g.rect(0, y, W, y + 1, 'path', 1)
        for x in range((j % 2) * 9, W, 18):
            g.rect(x, y, x + 1, y + 8, 'path', 1)
    g.rect(0, ground, W, ground + 1, 'path', 0)
    im = sky(night)[:H].copy()
    over(im, g.render(night))
    return im


def truck(night):
    g = T(TRUCK_W, TRUCK_H)
    # 지붕 위 생선 간판
    g.solid(g.box(60, 11, 64, 20) | g.box(76, 11, 80, 20), 'wood', 1)
    m = g.ell(66, 7, 17, 6.6) | g.poly((80, 7), (94, 0), (94, 14))
    g.solid(m, 'white', 3, (g.Y > 9, 2), (g.X > 88, 2))
    g.rect(55, 5, 57, 8, 'wood', 0); g.rect(62, 3, 63, 11, 'white', 1); g.rect(70, 3, 71, 11, 'white', 1)
    # 차체
    body = g.box(5, 18, 126, 98) & ~(g.box(5, 18, 8, 21) | g.box(123, 18, 126, 21))
    g.solid(body, 'rooft', 2, (g.X < 8, 3), (g.X > 121, 1), (g.Y < 21, 3))
    g.rect(5, 88, 126, 93, 'white', 3); g.rect(5, 92, 126, 93, 'white', 1)
    g.rect(5, 93, 126, 98, 'rooft', 1)
    # 열린 창: 안쪽 벽과 선반
    g.solid(g.box(12, 36, 119, COUNTER), 'wood', 0)
    g.rect(12, 36, 119, COUNTER, 'wood', 1)
    g.put(g.box(12, 36, 119, COUNTER) & (g.nx % 12 == 0), 'wood', 0)
    for x in (52, 80):                                            # 주인 옆 전등
        g.rect(x, 40, x + 1, 47, 'wood', 0); g.stamp(x - 2, 47, ('.222.', '22222', '.333.'), 'toy', 2); g.glow(x + .5, 52, 13, 10)
    # 계산대
    g.solid(g.box(7, COUNTER, 124, COUNTER + 6), 'wood', 3, (g.Y > COUNTER + 3, 2))
    # 차양
    aw = g.poly((9, 24), (122, 24), (127, 38), (4, 38))
    stripe = (g.nx - 4) // 10 % 2 == 0
    flap = np.zeros_like(aw)
    for i in range(13):
        flap |= g.ell(9 + i * 10 - .5, 38, 5, 5)
    flap &= g.Y > 37
    g.solid(aw | flap, 'white', 3, (stripe, 0), (g.Y > 38, 2))
    red = (aw | flap) & stripe
    g.put(red, 'toy', 1); g.put(red & (g.Y > 38), 'toy', 0); g.put(red & (g.Y < 26), 'toy', 1)
    # 바퀴
    for x in (28, 103):
        g.solid(g.ell(x, 99, 12, 12) & (g.Y > 87), 'road', 0)
        g.solid(g.ell(x, 100, 9.4, 9.4), 'road', 0, ink=0)
        g.put(g.ell(x, 100, 5, 5), 'white', 1); g.put(g.ell(x, 100, 2, 2), 'road', 0)
    return g.render(night)


def stall():
    """트럭 앞 좌판: 골판지 상자를 잇댄 긴 상."""
    s = S(131, 14, 0, 0)
    s.part(s.box(1, 1, 130, 13), 'G', (s.Y < 4, 'Y'), (s.Y > 11, 'g'))
    for x in range(22, 128, 21):
        s.part(s.box(x, 4, x + 1, 13), 'g', ink=False)
    for x in range(11, 128, 21):
        s.win(x, 8, '_g_g_ _____ _ggg_ ggggg')
    return s.a


def merchant(t):
    """트럭 주인: 종이 모자를 쓴 삼색이. 계산대 뒤에 선다(아래는 가려진다)."""
    def prop(s):
        x, y = 21, 16
        s.part(s.ell(x + 7, y - 5, 5.6, 5) & s.ell(x, y, 12.4, 10, 2.3), 'B', ink=False)          # 까만 무늬
        s.part(s.poly((x - 9, y - 9), (x + 9, y - 9), (x + 6, y - 16), (x - 6, y - 16)), 'W', (s.X > x + 4, 'w'), (s.Y > y - 11, 'R'))
        s.part(s.box(x - 7, y + 14, x + 7, y + 27), 'R', (s.X > x + 5, 'r'), (s.Y < y + 16, 'H'))
        s.win(x, y + 20, 'W___W WW_WW WWWWW _WWW_')
        if t:
            s.part(s.box(35, 12, 39, 26), 'O', (s.X > 37, 'D')); s.part(s.ell(37, 11, 3.6, 3.6), 'W', (s.X > 38, 'w'))
    cats.make('_m', 'cheese', 'joy' if t else 'smile', w=42, h=42, x=21, prop=prop, gear=False)
    a = cats.ART.pop('_m')
    return a


# ---------------------------------------------------------------- 상품
def boxed():
    """부품 상자: 테이프를 붙인 상자와 삐져나온 부품."""
    s = S(38, 32, 19, 16)
    s.part(s.box(-10, -14, -5, -2), 'E', (s.X > -7, 'n')); s.part(s.ell(-7.5, -13, 4, 2.6), 'R', (s.X > -6, 'r'))
    s.part(s.ell(7, -7, 6.4, 6.4), 'P', (s.ell(5, -9, 2.4), 'W'), (s.Y > -4, 'p'))
    s.part(s.box(-16, -3, 16, 14), 'G', (s.X > 11, 'g'), (s.Y > 11, 'g'), (s.Y < -1, 'Y'))
    s.part(s.poly((-16, -3), (-2, -3), (-7, 3), (-18, 3)), 'Y', (s.Y > 1, 'G')); s.part(s.poly((16, -3), (2, -3), (7, 3), (18, 3)), 'G', (s.Y > 1, 'g'))
    s.win(0, 8, '__R_R__ RR_R_RR RR___RR __RRR__ _RRRRR_ _RR_RR_')
    return s.a


def feather(on):
    """다 자랄 때까지 다섯 개 모으는 깃털."""
    a = rows('''_______KK__ _____KKTYK_ ____KYTWYK_ ___KYYWYYK_ ___KYWYYK__ __KYYWYKK__
__KYWYYYK__ __KKWYYK___ __KYWKK____ __KWKK_____ _KWK_______ _KK________''')
    return a if on else recolor(np.where(a == 'K', 'b', a), dict(Y='g', T='g', W='b'))


# ---------------------------------------------------------------- 다락방 둥지
def attic(night):
    g = T(W, H)
    f = H - FLOOR
    g.put(g.X > -1, 'wall', 2)
    g.put(g.nx % 14 < 7, 'wall', 3)
    for j in range(9):
        for i in range(6):
            x, y = i * 28 + 7 + (j % 2) * 14, f - 12 - j * 22
            g.stamp(x, y, ('.#.', '###', '.#.'), 'pink', 3 if j % 2 else 2)
    # 들보
    for q in (-1, 1):
        x = 67.5 + q * 67.5
        m = g.poly((x + q, f - 66), (x - q * 66, f - 162), (x - q * 54, f - 162), (x + q, f - 84))
        g.solid(m, 'wood', 2, ((g.nx + g.ny * q) % 9 == 0, 1))
        g.put(g.poly((x + q, f - 85), (x - q * 53, f - 163), (x + q, f - 163)), 'wood', 0)
    g.solid(g.box(-2, f - 168, W + 2, f - 159), 'wood', 2, (g.Y < f - 167, 3))
    # 둥근 창
    x, y = 67.5, f - 88
    g.solid(g.ell(x, y, 25), 'wood', 2, (g.Y < y - 14, 3), (g.Y > y + 15, 1))
    m = g.ell(x, y, 20.5)
    g.put(m, 'water', 2 if not night else 0)
    g.put(m & (g.Y > y + 11), 'far', 2); g.put(m & g.ell(x - 9, y + 16, 9, 8), 'leaf', 2); g.put(m & g.ell(x + 11, y + 18, 11, 8), 'leaf', 1)
    if night:
        g.put(m & g.ell(x + 8, y - 6, 5), 'toy', 3); g.put(m & g.ell(x + 10.6, y - 7.6, 4.4), 'water', 0)
        for a, b in ((-10, -8), (-4, 2), (-13, 4), (2, -14)):
            g.px(x + a, y + b, 'white', 3)
    else:
        g.put(m & (g.ell(x + 7, y - 5, 9, 3) | g.ell(x + 4, y - 8, 5, 4)), 'white', 3)
    g.put(m & (g.box(x - 1, 0, x + 1, H) | g.box(0, y - 1, W, y + 1)), 'wood', 2)
    # 알전구 줄
    for i in range(W):
        yy = f - 44 + round(5 * abs(np.sin(i / W * np.pi * 3)))
        if abs(i - 67) > 27:
            g.px(i, yy - 14, 'wood', 0)
            if i % 13 == 4:
                g.stamp(i - 1, yy - 13, ('.0.', '333', '232'), 'toy', 3); g.glow(i + .5, yy - 11, 6, 6)
    # 마루
    g.solid(g.box(-2, f - 4, W + 2, f + 1), 'wood', 3, (g.Y > f - 1, 2))
    g.rect(0, f, W, H, 'wood', 2)
    for j in range(10):
        y0 = f + round(j * (6 + j * .3))
        g.rect(0, y0, W, y0 + 1, 'wood', 1)
        for i in range(4):
            q = (i * 41 + j * 17) % W
            g.rect(q, y0, q + 1, y0 + 6 + j * .3, 'wood', 1)
    m = g.ell(67.5, H - 14, 62, 13)
    g.solid(m, 'pink', 2, (g.ell(67.5, H - 14, 56, 10), 3), (g.ell(67.5, H - 14, 53, 8.4), 2))
    return g.render(night)


def straw(front):
    """짚으로 엮은 큰 둥지: 뒤쪽 안과 앞쪽 테."""
    s = S(90, 24, 45, 12)
    if not front:
        s.part(s.ell(0, 0, 42, 9), 'b', (s.Y < -3, 'q'))
        return s.a
    m = s.ell(0, 1, 44, 10.4, 2.4) & (s.Y > .5)
    s.part(m, 'G', (s.Y > 7, 'g'))
    r = random.Random(4)
    for _ in range(90):
        x, y, up, c = r.uniform(-43, 39), r.uniform(-1, 9), r.choice((-1, 0, 1)), r.choice('TTYgtg')
        for i in range(7):
            q = s.box(x + i - .5, y + up * i * .35 - .5, x + i + .5, y + up * i * .35 + .5)
            s.a[q & (s.a != 'K') & (s.a != '.')] = c
    for x, y, c in ((-34, 3, 'W'), (24, 6, 'S'), (3, 2, 'P')):    # 깃털
        s.win(x, y, f'__{c}{c} {c}{c}{c}_ {c}___')
    return s.a


def cushion(k):
    c = ('Rr', 'la')[k]
    s = S(40, 13, 20, 6)
    s.part(s.ell(0, 0, 18, 5.4, 3), c[0], (s.Y > 2, c[1]), (s.Y < -3, 'H' if k == 0 else 'S'))
    for q in (-1, 1):
        s.part(s.ell(q * 18, 1, 1.6), 'T')
    s.win(0, -1, '__W_W__ W_____W __WWW__ _WWWWW_')
    return s.a


def poster():
    s = S(23, 27, 0, 0)
    s.part(s.box(2, 2, 21, 26), 'W', (s.X > 18, 'w'), (s.Y > 23, 'w'))
    s.part(s.box(9, 0, 14, 4), 'R', (s.X > 11, 'r'))
    a = walker(0, 0)[4:]
    s.win(11.5, 12, np.where(a == '.', '.', 'n'))
    s.win(11.5, 11, 'WWW__ __W__ _WW__ _____ _W___')
    s.win(11.5, 21, 'KKK_KK_KKK')
    return s.a


# 바닥에 선 병아리: 숨 쉬기, 두 걸음, 잠
_TOP = '___K1K111K1K___ __K11K1D1K11K__'
_BODY = '''_______________ ______K1K______ ____KK111KK____ ___K1121111K___ ___K1111111K___ {eyes}
{belly} __K1IIIIIII1K__ __K1iiiiiii1K__ ___KK11111KK___ {feet}'''
_POSE = [
    dict(eyes=_TOP, belly='__K111DDD111K__', feet='____DKKKKKD____ ____DD___DD____'),
    dict(eyes=_TOP, belly='__K111DDD111K__', feet='_____KKKDK_____ ___DD___DD_____'),
    dict(eyes=_TOP, belly='__K111DDD111K__', feet='_____KDKKK_____ _____DD___DD___'),
    dict(eyes='___K1111111K___ __K1KK1D1KK1K__', belly='__K111DDD111K__', feet='_____KKKKK_____ _______________'),
]


def walker(kind, p):
    a = np.vstack([np.full((_HEAD, 15), '.', '<U1'), rows(_BODY.format(**_POSE[p]))])
    hat, vest = _HAT[kind]
    h = rows(hat)
    y = _HEAD + 2 - len(h)
    for j, i in zip(*np.nonzero(h != '.')):
        a[y + j, i + 1] = h[j, i]
    if kind == 3 and p < 3:
        a[_HEAD + 4, [4, 5, 9, 10]] = 'K'
    if kind == 4 and p < 3:
        a[_HEAD + 5, [5, 9]] = '1'; a[_HEAD + 6, [4, 5, 9, 10]] = 'K'
    return recolor(a, {'I': vest[0], 'i': vest[1]})


def double(a):
    """두 배 촘촘하게: 모서리를 다듬고(Scale2x) 외곽선은 한 칸으로 깎는다."""
    h, w = a.shape
    q = np.pad(a, 1, constant_values='.')
    up, lo, le, ri = q[:-2, 1:-1], q[2:, 1:-1], q[1:-1, :-2], q[1:-1, 2:]
    o = np.repeat(np.repeat(a, 2, 0), 2, 1)
    flat = (up != lo) & (le != ri)
    for dy, dx, p, r in ((0, 0, up, le), (0, 1, up, ri), (1, 0, lo, le), (1, 1, lo, ri)):
        o[dy::2, dx::2] = np.where(flat & (p == r), p, a)
    q = np.pad(o, 1, constant_values='.')
    edge = (q[:-2, 1:-1] == '.') | (q[2:, 1:-1] == '.') | (q[1:-1, :-2] == '.') | (q[1:-1, 2:] == '.')
    return np.where((o == 'K') & edge, '.', o)


def pictures():
    out = dict(stall=stall(), box=boxed(), poster=poster(), **{'straw-back': straw(0), 'straw-front': straw(1),
               'feather-0': feather(False), 'feather-1': feather(True)})
    for t in (0, 1):
        out[f'merchant-{t}'] = merchant(t); out[f'cushion-{t}'] = cushion(t)
    for k in range(9):
        for p in range(4):
            out[f'chick-{k}-{p}'] = walker(k, p)
        for p in range(3):
            out[f'big-{k}-{p}'] = double(walker(k, p))
    return out


def look(path):
    P = pictures(); shots = []
    shop = pathlib.Path(__file__).resolve().parents[2] / 'assets/art'
    icon = lambda n: np.array(Image.open(shop / n).convert('RGBA'))
    for night, h in ((False, 137), (True, 190)):
        im = alley(night)[H - h:].copy()
        top = h - 14 - 98 - 0
        over(im, truck(night), 2, h - 14 - 106)
        c = h - 14 - 106 + COUNTER
        m = sprite(P['merchant-0' if not night else 'merchant-1'])[:c - (c - 36) + 0]
        over(im, m, 46, c - 34); over(im, truck(night)[COUNTER:], 2, c)
        over(im, sprite(P['box']), 14, c - 31)
        for i, n in enumerate(('icons_v14/stardust.webp', 'icons_v14/gear_ticket.webp')):
            if (shop / n).exists():
                over(im, icon(n), 90 + i * 18, c - icon(n).shape[0])
        over(im, sprite(P['stall']), 2, h - 15)
        for i, n in enumerate(('starter', 'fund', 'monthly', 'adpass', 'supporter', 'ad')):
            a = icon(f'shop_v1/{n}.webp'); over(im, a, 5 + i * 21, h - 14 - a.shape[0])
        shots.append(im)
        im = attic(night)[H - h:].copy()
        over(im, sprite(P['poster']), 102, h - 120)
        over(im, sprite(P['straw-back']), 42, h - 82)
        for i in range(4):
            a = sprite(P[f'chick-{i}-{3 if i == 2 else 0}']); over(im, a, 49 + i * 20, h - 62 - a.shape[0])
        over(im, sprite(P['straw-front']), 42, h - 76)
        for i in range(5):
            a = sprite(P[f'chick-{i + 4}-{i % 3}']); over(im, a, 4 + i * 27, h - 40 - a.shape[0])
        for i in (0, 1):
            over(im, sprite(P[f'cushion-{i}']), 4 + i * 87, h - 13)
            a = sprite(P[f'big-{i * 5}-0']); over(im, a, 9 + i * 87, h - 8 - a.shape[0])
        a = sprite(P['big-8-1']); over(im, a, 52, h - 4 - a.shape[0])
        shots.append(im)
    m = max(s.shape[0] for s in shots)
    im = np.concatenate([np.concatenate([np.zeros((m - s.shape[0], W, 4), np.uint8), s]) for s in shots], 1)
    im = Image.fromarray(im[..., :3]); im.resize((im.width * 4, im.height * 4), 0).save(path)


def bake():
    OUT.mkdir(parents=True, exist_ok=True)

    def save(name, im):
        Image.fromarray(im).save(OUT / f'{name}.webp', 'WEBP', lossless=True, quality=100, method=6, exact=False)

    from hangar import sheet
    im, book = sheet({k: (a, 0, 0) for k, a in pictures().items()}, 256)
    save('props', im)
    (OUT / 'props.json').write_text(json.dumps(book, separators=(',', ':')), encoding='utf-8')
    for tag_, night in (('day', False), ('night', True)):
        save(f'alley_{tag_}', alley(night)); save(f'truck_{tag_}', truck(night)); save(f'attic_{tag_}', attic(night))
    print(f'{sum(f.stat().st_size for f in OUT.iterdir()) / 1024:.0f} KB')


if __name__ == '__main__':
    look(sys.argv[2]) if '--look' in sys.argv else bake()
