"""갈림길: 두 갈래로 갈라지는 거리와 길마다 놓인 곳 여섯 (docs/REBUILD_DESIGN.md 3장 '갈림길').

갈림길 거리는 보통 거리 한 장과 높이가 같고 위아래 끝줄도 같아서, 거리 사이에 그대로 끼워진다."""
import random

import numpy as np

import ground
from ground import PAW, Ground, _lamp, stamp, tree
from rebuild_proto import thief
from sprites import S, chick, dots

# 단위(1칸 = 2단위): 아래에서 갈라지기 시작하는 곳, 다 벌어진 곳, 다시 모이기 시작하는 곳, 다 모인 곳
SPLIT, APART, CLOSE, JOIN = 470, 330, 200, 84
NEAR, FAR, HALF, WALK = 26, 78, 40, 14


ARROW = ('.#####', '..####', '..####', '.#####', '###..#', '##...#', '#.....')


def spread(y):
    """길 가운데가 화면 가운데에서 벌어진 거리."""
    up = np.clip((SPLIT - y) / (SPLIT - APART), 0, 1)
    down = np.clip((y - JOIN) / (CLOSE - JOIN), 0, 1)
    k = np.minimum(up, down)
    return NEAR + (FAR - NEAR) * k * k * (3 - 2 * k)


def fork(hill=False):
    g = ground.street(hill)
    X, Y = g.X, g.Y
    rnd = random.Random(21 + hill)
    clear = (Y > JOIN - 4) & (Y < SPLIT + 4) & (X > 60) & (X < 210)
    clear |= (X < 66) & (Y > 12) & (Y < SPLIT + 4)
    clear |= (X > 135) & (Y > 112) & (Y < 402)
    g.put(clear, 'grass', 1)
    g.shade[clear] = 0
    g.lit[clear] = 0
    for _ in range(14):
        x, y, r = rnd.randrange(-36, 306), rnd.randrange(40, 440), rnd.randint(12, 24)
        g.put(clear & g.ell(x, y, r, r * .5), 'grass', 2)
    d = spread(Y)
    inside = (Y > JOIN - 4) & (Y < SPLIT + 4)
    off = np.minimum(abs(X - 135 - d), abs(X - 135 + d))           # 가까운 길 가운데까지
    road = inside & (off < HALF)
    g.shade[road] = 0
    g.lit[road] = 0
    g.put(road, 'path', 2)
    g.put(road & (g.ny % 6 == 0), 'path', 1)
    g.put(inside & (off < HALF - WALK), 'path', 0)
    g.put(inside & (off < HALF - WALK - 2), 'road', 1)
    # 갈라지기 전과 모인 뒤에는 두 길 사이가 이어진다
    mid = inside & (abs(X - 135) < d) & (d < HALF - WALK)
    g.put(mid, 'road', 1)
    straight = (Y > CLOSE - 40) & (Y < APART + 40)
    g.put(straight & (off < 2) & (g.ny % 15 < 8), 'road', 3)
    for _ in range(80):
        x, y = rnd.randrange(171), rnd.randrange(g.h)
        if road[y, x] and off[y, x] < HALF - WALK - 4:
            g.px(x, y, 'road', rnd.choice((0, 2)))
    # 갈라지는 자리의 길바닥 화살표: 왼쪽, 오른쪽
    for e in (-1, 1):
        for i in range(2):
            cx, cy = 135 + e * (40 + i * 18), 428 - i * 26
            stamp(g, cx - 7, cy - 7, [r if e > 0 else r[::-1] for r in ARROW], 'road', 3)
    # 가운데 섬: 꽃밭과 벤치, 둘레에 울타리 나무
    g.solid(g.ell(135, 268, 19, 26), 'path', 2, 2, 3)
    g.put(g.ell(135, 268, 15, 21), 'grass', 1)
    for x, y in ((128, 258), (142, 262), (131, 274), (143, 280), (135, 250)):
        tree(g, x, y, 5, rnd, True)
    for y in range(150, 412, 13):
        w = float(spread(np.array(float(y)))) - HALF - 7
        if w < 5:
            continue
        for e in ((-1, 1) if w > 9 else (0,)):
            tree(g, 135 + e * w, y, 7.2, rnd, y % 3 == 0)
    tree(g, 135, 212, 13, rnd); tree(g, 135, 338, 12, rnd, True)
    # 바깥쪽 울타리 나무와 숲
    for y in range(24, 470, 13):
        w = float(spread(np.array(float(y)))) + HALF + 7 if y > JOIN else 73
        for e in (-1, 1):
            if e > 0 and not 100 < y < 470:
                continue
            tree(g, 135 + e * w, y, 7.4, rnd, y % 2 == 0)
    for x, y, r in ((-14, 60, 22), (14, 40, 17), (34, 66, 14), (-22, 118, 20), (6, 104, 15), (-12, 170, 18), (-24, 228, 20),
                    (-10, 282, 17), (-24, 340, 20), (-8, 396, 19), (18, 424, 15), (-26, 446, 18), (282, 130, 20),
                    (262, 150, 14), (296, 186, 19), (280, 236, 17), (294, 292, 20), (282, 346, 17), (298, 390, 16)):
        tree(g, x, y, r, rnd)
    for x, y in ((8, 214), (262, 214), (8, 330), (262, 330)):
        _lamp(g, x + (10 if x < 135 else -10), y)
    for x, y in ((57, 384), (61, 398), (205, 384), (201, 398)):
        stamp(g, x, y, PAW, 'road', 3)
    return g


# ---------------------------------------------------------------- 길마다 놓인 곳 (47×45칸)
def _s():
    s = S(47, 45, 23.5, 24.5)
    return s


def tower(t):
    s = _s()
    s.part(s.ell(0, 17, 19, 3.6, 4), 'G', (s.Y > 17.4, 'g'))
    for x, y0 in ((-9, -4), (9, -14)):
        m = s.box(x - 2.6, y0, x + 2.6, 15)
        s.part(m, 'T', (np.floor(s.Y) % 3 == 0, 't'), (s.X > x + 1, 't'))
    s.part(s.ell(-9, 6, 9.4, 2.6, 4), 'P', (s.Y > 6.6, 'p'))
    s.part(s.box(-19, -14, -2, -3) & s.ell(-10.5, -8, 9, 6.8, 6), 'C', (s.X > -5, 'c'), (s.Y < -12, 'S'))
    s.part(s.ell(-10.5, -7.4, 3.8), 'q', (s.Y > -5, 'N'), ink=False)
    s.part(s.ell(9, 1, 8.4, 2.4, 4), 'P', (s.Y > 1.6, 'p'))
    s.part(s.ell(9, -15, 10.4, 3, 4), 'P', (s.Y > -14.4, 'p'), (s.Y < -16.4, 'H'))
    k = 1 if t else -1
    s.part(s.box(15.4, -12, 16.4, -5), 'W')
    s.part(s.ell(16 + k, -3, 3), 'R', (s.ell(15 + k, -4, 1.2), 'H'), (s.Y > -1.6, 'r'))
    # 꼭대기에 엎드린 하트 방석
    s.win(9, -20, '.RR.RR. RHRRRRR RRRRRRr .RRRRr. ..RRr.. ...r...')
    return s.a


def box(t):
    s = _s()
    k = 1 if t else 0
    s.part(s.poly((-17, -4), (17, -4), (16, 17), (-16, 17)), 'G', (s.X > 9, 'g'), (s.Y > 14.4, 'g'))
    s.part(s.box(-16, -7, 16, -3), 'q', (s.box(-13, -6, 13, -4), 'L'), ink=False)
    s.part(s.poly((-17, -4), (-8, -4), (-15, -13 - k), (-23, -12 - k)), 'G', (s.Y < -10 - k, 'T'))
    s.part(s.poly((17, -4), (8, -4), (15, -13 - k), (23, -12 - k)), 'g', (s.Y < -10 - k, 'G'))
    # 틈에서 새어 나오는 빛
    for x, h in ((-6, 9), (0, 14), (6, 8)):
        top = -5 - h - (2 if (x == 0) == bool(t) else 0)
        s.part(s.poly((x - 2.4, -5), (x + 2.4, -5), (x + 1, top), (x - 1, top)), 'Z' if False else 'T',
               (abs(s.X - x) < 1, '2'), ink=False)
    s.part(s.box(-3, -4, 3, 17), 'O', (s.X > 1, 'D'), ink=False)
    s.win(0, 6, 'KKKKKKKKK KWWWWWWWK KWWRRRWWK KWRWWWRWK KWWWWRRWK KWWWRRWWK KWWWWWWWK KWWWRRWWK KWWWWWWWK KKKKKKKKK')
    for x, y in ((-19, -19 + k), (19, -17 - k), (-11, -22 - k)):
        s.win(x, y, '..2.. ..T.. 2TWT2 ..T.. ..2..')
    return s.a


def shop(t):
    s = _s()
    s.part(s.box(-18, -12, 18, 13), 'W', (s.X > 13, 'w'), (s.Y > 9, 'w'))
    s.part(s.box(-14, -5, 14, 5), 'q', (s.Y < -3, 'N'))
    # 진열대의 사료 봉투, 통조림, 하트
    s.part(s.box(-12, -2, -5, 5), 'O', (s.box(-12, 1, -5, 3), 'W'), (s.X > -6.4, 'D'))
    s.part(s.box(-3, 0, 4, 5), 'E', (s.box(-3, 2, 4, 4), 'C'), (s.X > 2.6, 'e'))
    s.win(9.5, 2, '.RR.RR. RHRRRRR RRRRRRr .RRRRr. ..RRr.. ...r...')
    s.part(s.box(-16, 5, 16, 8), 'G', (s.Y > 6.4, 'g'))
    m = s.poly((-20, -14), (20, -14), (22, -6), (-22, -6))
    stripe = np.floor((s.X + 22) / 5.5) % 2 == 0
    s.part(m, 'W', (stripe, 'R'), ((s.Y > -8) & stripe, 'r'), ((s.Y > -8) & ~stripe, 'w'))
    for x in (-12, 12):
        s.part(s.ell(x, 14, 4.6), 'N', (s.ell(x, 14, 2), 'E'))
    k = 1 if t else 0
    s.part(s.box(-7, -23 - k, 7, -14), 'G', (s.X > 4, 'g'))
    s.win(0, -18.5 - k, 'W..WWW. WWWWWWW .WWWWKW WWWWWWW W..WWW.')
    return s.a


def nest(t):
    s = _s()
    s.part(s.ell(0, 7, 21, 10, 2.4), 'G', (s.Y > 12, 'g'))
    s.part(s.ell(0, 1, 18, 5), 'b', (s.Y < 0, 'q'), ink=False)
    for i, (x, kind) in enumerate(((-9, 1), (9, 3), (0, 0))):
        a = chick(kind, (t + i) % 2)
        s.win(x, -5 + (i == 2) * 2 - ((t + i) % 2), a)
    front = s.ell(0, 9, 21, 9, 2.4) & (s.Y > 4 + abs(s.X) * -.12 + 1)
    s.part(front, 'G', (s.Y > 13, 'g'))
    rnd = random.Random(4)
    for _ in range(26):
        x, y = rnd.uniform(-19, 19), rnd.uniform(5, 16)
        c, up = rnd.choice('TTgt'), rnd.choice((-1, 0, 1))
        for i in range(5):
            m = s.box(x + i - .5, y + up * i * .4 - .5, x + i + .5, y + up * i * .4 + .5) & front
            s.a[m & (s.a != 'K')] = c
    s.win(-17, -12 - t, '..R. ..RR ..R. RRR. RR..'.replace('.', '_'))
    s.win(18, -15 + t, '..R. ..RR ..R. RRR. RR..'.replace('.', '_'))
    return s.a


def den(t):
    s = _s()
    s.part(s.ell(0, 6, 22, 24, 3) & (s.Y < 17), 'a', (s.X > 12, 'q'), (s.Y < -12, 'l'))
    s.part(s.ell(0, 8, 15, 17, 2.6) & (s.Y < 17), 'q', (s.Y < 0, 'K'))
    for x, y in ((-15, -10), (13, -12), (-18, 4), (18, 5), (0, -16)):
        s.part(s.ell(x, y, 3.4, 2), 'l', ink=False)
    for x, y in ((-7, -2), (7, -1)):
        dots(s, x, y + t, 1.8, 'U', 1, 2)
    a = thief(t)
    s.win(0, 4 - t, a[:22])
    s.part(s.box(-23, 15, 23, 18), 'N', (s.Y > 16.6, 'q'))
    # 흘리고 간 사료
    for x in (-17, 15):
        s.win(x, 13, '.KK_KK. KYGKGgK KGGGggK KGgKggK .KK_KK.')
    return s.a


def scrap(t):
    s = _s()
    s.part(s.poly((-22, 17), (-17, 4), (-9, 0), (-3, -7), (6, -4), (13, 1), (19, 7), (22, 17)), 'N', (s.X > 8, 'q'), (s.Y > 14, 'q'))
    # 톱니바퀴
    for x, y, r, c, lo in ((-9, 6, 8, 'n', 'N'), (12, 9, 6.4, 'T', 't')):
        a = np.arctan2(s.Y - y, s.X - x) + t * .4
        d = np.hypot(s.X - x, s.Y - y)
        s.part(d < r - 1.6 + 1.6 * (np.sin(a * 8) > 0), c, (s.X + s.Y - x - y > 3, lo), (d < r * .36, 'K'))
    # 날개 조각, 관, 용수철
    s.part(s.poly((-2, -4), (14, -19), (20, -17), (9, 1)), 'E', (s.X + s.Y > -1, 'e'), ((s.X - s.Y > 20) & (s.X - s.Y < 26), 'R'))
    s.part(s.poly((-18, -2), (-13, -4), (-8, -17), (-13, -19)), 'C', (s.X > -12, 'c'))
    s.part(s.ell(-10.4, -18, 4, 2.4), 'S', (s.ell(-10.4, -18, 2.2, 1.2), 'q'))
    s.part(s.box(-3, 8, 5, 15), 'O', (s.X > 2.6, 'D'), (s.box(-3, 10, 5, 12), 'W'))
    k = '..2.. ..W.. 2WWW2 ..W.. ..2..'
    s.win(*((-1, -14) if t else (18, -7)), k)
    return s.a


PLACES = dict(tower=tower, box=box, shop=shop, nest=nest, den=den, scrap=scrap)


def register(add):
    for n, f in PLACES.items():
        for t in (0, 1):
            add(f'road-{n}#{t}', f(t), 23.5, 24.5)
