"""거리와 민지네 집 지도. 좌표는 '단위'(1칸 = 2단위), 화면 가운데가 x=135.
전장은 화면 좌우로 18칸씩 더 넓어 그림 폭이 171칸이다."""
import math
import random

import numpy as np

from palette import MATS, ground_table

K, W, OX = .5, 171, 18


def R(v):
    return int(round(v * K))


class Ground:
    def __init__(s, height, oy=0):
        s.h, s.oy = height, oy                       # oy: 단위 0이 놓이는 칸
        s.a = np.full((height, W), MATS.index('grass') * 4 + 1, np.int16)
        s.shade = np.zeros((height, W), np.int8)
        s.lit = np.zeros((height, W), np.int8)
        s.ny, s.nx = np.mgrid[0:height, 0:W]

    X = property(lambda s: (s.nx - OX + .5) / K)
    Y = property(lambda s: (s.ny - s.oy + .5) / K)

    def cx(s, x): return R(x) + OX
    def cy(s, y): return R(y) + s.oy
    def put(s, m, mat, t): s.a[m] = MATS.index(mat) * 4 + t

    def px(s, x, y, mat, t):
        if 0 <= x < W and 0 <= y < s.h:
            s.a[y, x] = MATS.index(mat) * 4 + t

    def box(s, x0, y0, x1, y1):
        a, b = s.cx(x0), s.cy(y0)
        return ((s.nx >= a) & (s.nx < max(a + 1, s.cx(x1)))
                & (s.ny >= b) & (s.ny < max(b + 1, s.cy(y1))))

    def rect(s, x0, y0, x1, y1, mat, t): s.put(s.box(x0, y0, x1, y1), mat, t)

    def nbox(s, x, y, w, h, mat, t):
        s.put((s.nx >= x) & (s.nx < x + w) & (s.ny >= y) & (s.ny < y + h), mat, t)

    def ell(s, cx, cy, rx, ry=None):
        return ((s.X - cx) / rx) ** 2 + ((s.Y - cy) / (ry or rx)) ** 2 <= 1

    def poly(s, *p):
        m = np.zeros((s.h, W), bool)
        X, Y = s.X, s.Y
        for (x0, y0), (x1, y1) in zip(p, p[1:] + p[:1]):
            if y0 != y1:
                m ^= ((Y >= min(y0, y1)) & (Y < max(y0, y1))
                      & (X < x0 + (Y - y0) * (x1 - x0) / (y1 - y0)))
        return m

    def line(s, x0, y0, x1, y1, mat, t):
        x0, y0, x1, y1 = s.cx(x0), s.cy(y0), s.cx(x1), s.cy(y1)
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            s.px(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), mat, t)

    def solid(s, m, mat, t, dx=4, dy=6):
        """바닥에 놓인 물건: 그림자 + 한 칸 외곽선 + 바탕."""
        q = np.pad(m, 1)
        e = q[2:, 1:-1] | q[:-2, 1:-1] | q[1:-1, 2:] | q[1:-1, :-2] | m
        sh = s.moved(e, max(1, R(dx)), max(1, R(dy)))
        s.shade[sh & ~e] = 1
        s.shade[e] = 0
        s.put(e, mat, 0)
        s.put(m, mat, t)

    @staticmethod
    def moved(m, dx, dy):
        o = np.zeros_like(m)
        o[dy:, dx:] = m[:m.shape[0] - dy, :m.shape[1] - dx]
        return o

    def glow(s, cx, cy, rx, ry, top=.45):
        far, near = s.ell(cx, cy, rx, ry), s.ell(cx, cy, rx * .55, ry * .58)
        cut = s.Y >= cy - ry * top
        s.lit[far & cut & (((s.nx + s.ny) % 2 == 0) | s.ell(cx, cy, rx * .78, ry * .8)) & (s.lit == 0)] = 1
        s.lit[near & cut] = 2

    def render(s, night):
        idx = np.where(s.shade > 0, np.maximum(s.a % 4 - 1, 0) + s.a // 4 * 4, s.a)
        return ground_table(night)[s.lit, idx]


# ---------------------------------------------------------------- 소품
LEAF = ['leaf']                                                  # 동네마다 나뭇잎 재질을 바꾼다


def tree(g, cx, cy, r, rnd, flower=False):
    leaf = LEAF[int(abs(cx) * 7 + abs(cy) * 3) % len(LEAF)]
    m = g.ell(cx, cy, r * .74)
    n = max(5, int(r * K * .55))
    for i in range(n):
        a = i / n * math.tau + rnd.uniform(-.2, .2)
        m |= g.ell(cx + math.cos(a) * r * .6, cy + math.sin(a) * r * .6, r * rnd.uniform(.36, .46))
    g.solid(m, leaf, 1, r * .22, r * .34)
    # 잎 뭉치는 화면 밖에 걸쳐도 같은 난수를 쓰도록 나무 안 좌표로 뽑는다
    tufts = []
    for _ in range(max(7, int(r * r * .09))):
        a, d = rnd.uniform(0, math.tau), math.sqrt(rnd.random()) * r
        x, y = cx + math.cos(a) * d, cy + math.sin(a) * d
        l = -.55 * (x - cx) / r - .8 * (y - cy) / r + rnd.uniform(-.2, .2)
        tufts.append((3 if l > .62 else 2 if l > .05 else 1, g.cx(x), g.cy(y)))
    rows = ('.##.', '####', '.##.') if r * K > 9 else ('##', '##')
    for t, x, y in sorted(tufts):
        for j, row in enumerate(rows):
            for i, c in enumerate(row):
                px, py = x + i - 1, y + j - 1
                if c == '#' and 0 <= px < W and 0 <= py < g.h and m[py, px]:
                    g.px(px, py, leaf, max(1, t - 1) if t > 1 and j == len(rows) - 1 else t)
    if flower:
        for _ in range(max(2, int(r * K * .5))):
            a, d = rnd.uniform(0, math.tau), rnd.uniform(.1, .75) * r
            x, y = g.cx(cx + math.cos(a) * d), g.cy(cy + math.sin(a) * d)
            g.px(x, y, 'white', 3); g.px(x + 1, y, 'pink', 3); g.px(x, y + 1, 'pink', 2)


def shingle(g, m, mat, t, side):
    u, v = (g.nx, g.ny - g.oy) if side else (g.ny - g.oy, g.nx)
    g.put(m, mat, t)
    g.put(m & (u % 4 == 0), mat, max(t - 1, 0))
    g.put(m & ((v + (u // 4) % 2 * 3) % 7 == 0), mat, max(t - 1, 0))


def hip_roof(g, x0, y0, x1, y1, mat, shadow=True):
    """네 면이 모이는 지붕 (위에서 본 모습)."""
    if shadow:
        body = g.box(x0, y0, x1, y1)
        g.shade[g.moved(body, 5, 5)] = 1
        g.shade[body] = 0
    w, h = x1 - x0, y1 - y0
    k = min(w, h) / 2
    if w >= h:
        a, b = (x0 + k, (y0 + y1) / 2), (x1 - k, (y0 + y1) / 2)
        faces = [([(x0, y0), (x1, y0), b, a], 3, False), ([(x0, y1), a, b, (x1, y1)], 2, False),
                 ([(x0, y0), a, (x0, y1)], 2, True), ([(x1, y0), (x1, y1), b], 1, True)]
    else:
        a, b = ((x0 + x1) / 2, y0 + k), ((x0 + x1) / 2, y1 - k)
        faces = [([(x0, y0), (x1, y0), a], 3, False), ([(x0, y1), b, (x1, y1)], 2, False),
                 ([(x0, y0), a, b, (x0, y1)], 2, True), ([(x1, y0), (x1, y1), b, a], 1, True)]
    for p, t, side in faces:
        shingle(g, g.poly(*p), mat, t, side)
    g.line(x0, y0, *a, mat, 3); g.line(*a, *b, mat, 3); g.line(x1, y0, *(b if w >= h else a), mat, 0)
    g.line(*(a if w >= h else b), x0, y1, mat, 3); g.line(*b, x1, y1, mat, 0)
    for p in ((x0, y0, x1, y0), (x0, y1, x1, y1), (x0, y0, x0, y1), (x1, y0, x1, y1)):
        g.line(*p, mat, 0)


def chimney(g, x, y):
    g.solid(g.box(x, y, x + 14, y + 18), 'wall', 1, 6, 8)
    g.rect(x, y, x + 14, y + 10, 'wall', 3)
    g.rect(x + 4, y + 3, x + 11, y + 8, 'glass', 0)


def fence(g, a0, a1, b, vert=False):
    a, z = (g.cy(a0), g.cy(a1)) if vert else (g.cx(a0), g.cx(a1))
    b = g.cx(b) if vert else g.cy(b)
    if vert:
        g.shade[(g.nx >= b + 4) & (g.nx < b + 6) & (g.ny >= a) & (g.ny < z)] = 1
        for y in range(a, z, 5):
            g.nbox(b, y, 4, 5, 'fence', 0); g.nbox(b, y, 4, 4, 'fence', 2); g.nbox(b, y, 2, 3, 'fence', 3)
        return
    g.shade[(g.ny >= b + 5) & (g.ny < b + 7) & (g.nx >= a) & (g.nx < z)] = 1
    for x in range(a, z - 2, 4):
        g.nbox(x, b, 4, 5, 'fence', 0); g.nbox(x, b, 3, 4, 'fence', 2); g.nbox(x, b, 1, 3, 'fence', 3)


def window(g, x, y, on=True):
    x, y = g.cx(x), g.cy(y)
    g.nbox(x - 1, y - 1, 7, 7, 'wood', 0)
    g.nbox(x, y, 5, 5, 'glass' if on else 'tramp', 2 if on else 1)
    if on:
        g.nbox(x, y, 5, 1, 'glass', 3)
    g.nbox(x + 2, y, 1, 5, 'wood', 1); g.nbox(x, y + 2, 5, 1, 'wood', 1)


def stamp(g, x, y, rows, mat, t):
    for j, r in enumerate(rows):
        for i, c in enumerate(r):
            if c == '#':
                g.px(g.cx(x) + i, g.cy(y) + j, mat, t)


def grass_marks(g, rnd, n):
    for _ in range(n):
        x, y, t = rnd.randrange(W), rnd.randrange(g.h - 1), rnd.choice((0, 3))
        if g.a[y, x] // 4 == MATS.index('grass'):
            g.px(x, y, 'grass', t); g.px(x + 2, y, 'grass', t); g.px(x + 1, y + 1, 'grass', t)


PAW = ('.#.#.', '#...#', '.###.', '.###.')
HEART = ('.#.#.', '#.#.#', '#...#', '.#.#.', '..#..')
FISH = ('#..###.', '.#####.', '#..###.')


# ---------------------------------------------------------------- 민지네 집
def minji_house():
    top, bottom = 24, 24
    g = Ground(293 + top + bottom, top)
    rnd = random.Random(11)
    for _ in range(34):
        x, y, r = rnd.randrange(-36, 306), rnd.randrange(-40, 460), rnd.randint(14, 28)
        g.put(g.ell(x, y, r, r * .5), 'grass', 2)
    grass_marks(g, rnd, 190)
    g.rect(-40, 462, 310, 640, 'path', 2)
    y = g.cy(462)
    for x in range(1, W, 11):
        g.nbox(x, y, 1, 11, 'path', 1)
    g.nbox(0, y, W, 1, 'path', 3); g.nbox(0, y + 11, W, 2, 'path', 0)
    g.nbox(0, y + 13, W, 200, 'road', 1)
    for x in range(-3, W, 12):
        g.nbox(x, g.cy(533), 7, 2, 'road', 3)
    for _ in range(70):
        g.px(rnd.randrange(W), rnd.randrange(y + 16, g.h), 'road', rnd.choice((0, 2)))
    stamp(g, 34, 508, PAW, 'road', 3); stamp(g, 48, 500, PAW, 'road', 3)
    for i, yy in enumerate(range(370, 440, 15)):
        x = 120 + (3 if i % 2 else 0)
        g.solid(g.box(x, yy, x + 25, yy + 9), 'path', 2, 0, 2)
        g.nbox(g.cx(x), g.cy(yy), 12, 1, 'path', 3)
    fence(g, 82, 446, 6, True); fence(g, 82, 446, 258, True)
    fence(g, 6, 264, 76); fence(g, 6, 110, 442); fence(g, 160, 264, 442)
    # 트램펄린, 모래판, 그네, 빨랫줄, 분필 그림
    g.solid(g.ell(60, 137, 26, 23), 'tramp', 2, 4, 8)
    g.put(g.ell(60, 135, 25, 21) & (g.Y < 128), 'tramp', 3)
    g.put(g.ell(60, 137, 20, 17), 'tramp', 0); g.put(g.ell(60, 139, 19, 15.5), 'tramp', 1)
    g.solid(g.box(124, 112, 166, 150), 'wood', 2, 3, 5)
    g.solid(g.box(130, 118, 160, 144), 'sand', 2, 0, 0)
    g.rect(136, 123, 144, 131, 'toy', 1); g.nbox(g.cx(136), g.cy(123), 4, 1, 'toy', 3)
    g.nbox(g.cx(150), g.cy(132), 3, 1, 'toy', 2); g.nbox(g.cx(150) + 1, g.cy(132) - 1, 1, 3, 'toy', 2)
    for x in (195, 238):
        g.solid(g.box(x, 110, x + 5, 153), 'wood', 2, 3, 6)
    g.solid(g.box(193, 107, 246, 112), 'wood', 3, 2, 8)
    for x in (209, 230):
        g.rect(x, 114, x + 1, 138, 'white', 1)
    g.solid(g.box(206, 137, 234, 142), 'toy', 1, 2, 5)
    for x in (74, 118):
        g.solid(g.box(x, 170, x + 4, 199), 'wood', 2, 3, 4)
    g.rect(78, 173, 118, 174, 'white', 1)
    for x, mat, t, w, h in ((80, 'white', 2, 10, 13), (93, 'pink', 2, 10, 11), (106, 'tramp', 3, 9, 14)):
        g.rect(x, 174, x + w, 174 + h, mat, t)
        g.nbox(g.cx(x), g.cy(174 + h) - 1, g.cx(x + w) - g.cx(x), 1, mat, max(t - 1, 0))
    stamp(g, 196, 188, HEART, 'pink', 2)
    for r, mat, t in ((15, 'toy', 1), (11.5, 'toy', 2), (8, 'tramp', 3), (4.5, 'grass', 1)):
        g.put(g.ell(230, 212, r) & (g.Y < 212), mat, t)
    # 집: 벽 → 지붕 → 현관 → 굴뚝
    body = g.box(46, 222, 198, 360) | g.box(192, 252, 234, 342)
    g.shade[g.moved(body, 5, 5)] = 1
    g.shade[body] = 0
    g.rect(52, 326, 194, 358, 'wall', 2); g.rect(192, 312, 230, 338, 'wall', 2)
    g.nbox(g.cx(52), g.cy(358), R(194) - R(52), 1, 'wall', 0)
    g.nbox(g.cx(194), g.cy(338), R(230) - R(194), 1, 'wall', 0)
    g.nbox(g.cx(52), g.cy(336), R(194) - R(52), 2, 'wall', 1)
    window(g, 70, 343); window(g, 170, 343, False); window(g, 209, 324)
    hip_roof(g, 190, 250, 236, 320, 'roof', shadow=False)
    hip_roof(g, 44, 220, 200, 336, 'roof', shadow=False)
    g.rect(108, 342, 158, 366, 'wall', 3); g.nbox(g.cx(108), g.cy(366), 25, 1, 'wall', 0)
    lf = g.poly((133, 296), (133, 338), (100, 357), (100, 340))
    rf = g.poly((133, 296), (166, 340), (166, 357), (133, 338))
    g.shade[g.moved(rf, 3, 3)] = 1
    g.shade[lf | rf] = 0
    shingle(g, lf, 'roof', 3, True); shingle(g, rf, 'roof', 1, True)
    g.line(133, 296, 133, 337, 'roof', 0)
    for s in (-33, 33):
        g.line(133, 338, 133 + s, 357, 'fence', 3); g.line(133, 296, 133 + s, 340, 'roof', 0)
        g.line(133 + s, 340, 133 + s, 357, 'roof', 0)
    g.solid(g.box(125, 351, 142, 366), 'wood', 2, 0, 0)
    g.nbox(g.cx(133), g.cy(351), 1, 8, 'wood', 0); g.px(g.cx(138), g.cy(360), 'toy', 3)
    g.nbox(g.cx(129), g.cy(344), 5, 2, 'glass', 3)
    g.shade[g.box(178, 246, 196, 272)] = 1
    g.solid(g.box(155, 233, 177, 261), 'wall', 1, 0, 0); g.rect(155, 233, 177, 247, 'wall', 3)
    g.solid(g.box(160, 236, 172, 244), 'glass', 1, 0, 0)
    g.shade[g.box(154, 230, 178, 262)] = 0
    g.rect(163, 239, 170, 243, 'glass', 3)
    for x, y, r, f in ((62, 366, 10, 1), (80, 369, 9, 0), (97, 372, 9, 1), (169, 372, 10, 1), (187, 367, 9, 0),
                       (205, 352, 11, 1), (224, 350, 10, 0), (30, 240, 11, 1), (30, 268, 10, 0), (32, 294, 12, 1),
                       (30, 322, 10, 0), (33, 347, 11, 1), (246, 240, 10, 0), (247, 264, 11, 1), (246, 198, 10, 1),
                       (24, 192, 11, 1), (25, 166, 10, 0), (244, 386, 12, 1), (25, 112, 12, 1), (249, 108, 10, 0)):
        tree(g, x, y, r, rnd, f)
    for x, y, r in ((50, 405, 26), (214, 412, 27), (108, 80, 21), (8, 58, 27), (262, 52, 29), (180, 46, 19),
                    (64, 40, 21), (4, 214, 18), (268, 300, 19), (2, 392, 17), (268, 452, 15), (130, 34, 16),
                    (232, 22, 18), (22, 14, 21), (98, 8, 17), (160, 4, 16), (60, -12, 20), (128, -22, 19),
                    (196, -18, 21), (258, -10, 22), (0, -24, 20), (-22, 100, 22), (-24, 160, 19), (-18, 262, 22),
                    (-26, 330, 20), (-20, 440, 18), (292, 110, 21), (298, 180, 22), (290, 236, 18), (300, 350, 22),
                    (290, 404, 20), (-28, 40, 22), (300, 20, 22), (-30, 214, 16), (298, 440, 17)):
        tree(g, x, y, r, rnd)
    for x in list(range(-34, 104, 13)) + list(range(174, 306, 13)):
        tree(g, x, 456, 8, rnd, x % 2 == 0)
    g.solid(g.box(98, 424, 106, 438), 'toy', 1, 2, 3); g.nbox(g.cx(98), g.cy(424), 4, 1, 'toy', 3)
    for q in ((133, 374, 32, 22), (78, 364, 19, 13), (213, 344, 17, 11)):
        g.glow(*q)
    g.lit[g.ell(166, 240, 14, 11) & (g.lit == 0)] = 1
    return g


# ---------------------------------------------------------------- 거리 (위아래로 이어짐)
STREET = 360                                                     # 칸, 7·11·12 무늬가 끊기지 않게 고른 높이


def _lamp(g, x, y):
    g.solid(g.ell(x, y, 5), 'fence', 1, 3, 4)
    g.put(g.ell(x, y, 2.6), 'glass', 3)
    g.glow(x, y + 8, 26, 22, 1)


def _car(g, x, y, mat):
    g.solid(g.box(x, y, x + 24, y + 44) & (g.ell(x + 12, y + 22, 13, 23) | g.box(x, y + 6, x + 24, y + 38)), mat, 2, 4, 5)
    g.rect(x + 4, y + 10, x + 20, y + 16, 'tramp', 1); g.rect(x + 4, y + 30, x + 20, y + 34, 'tramp', 1)
    g.rect(x + 4, y + 17, x + 20, y + 29, mat, 3)
    for q in (x + 2, x + 17):
        g.rect(q, y, q + 5, y + 3, 'toy', 3)


def _lot(g, rnd, y, left, mat, kind):
    """길가의 집 한 채와 마당. y는 마당 위쪽, 높이 240단위."""
    e = -1 if left else 1                                        # 바깥쪽 방향
    gate = 135 + e * 70
    fx = lambda v: 135 + e * v                                   # 길에서 떨어진 거리 → x
    span = lambda a, b: (min(fx(a), fx(b)), max(fx(a), fx(b)))
    x0, x1 = span(88, 154)
    # 집 앞 돌길
    a, b = span(70, 92)
    g.solid(g.box(a, y + 118, b, y + 132), 'path', 2, 0, 2)
    if kind == 0:
        hip_roof(g, x0, y + 56, x1, y + 156, mat)
        a, b = span(80, 110)
        hip_roof(g, a, y + 104, b, y + 146, mat)
        chimney(g, x0 + 34, y + 70)
    elif kind == 1:
        hip_roof(g, x0, y + 48, x1, y + 120, mat)
        a, b = span(96, 140)
        hip_roof(g, a, y + 100, b, y + 160, mat)
        chimney(g, x0 + 16, y + 58)
    else:
        a, b = span(100, 168)
        hip_roof(g, a, y + 40, b, y + 160, mat)
        a, b = span(84, 124)
        hip_roof(g, a, y + 66, b, y + 112, mat)
        chimney(g, x0 + 40, y + 128)
    a, b = span(77, 85)
    g.glow((a + b) / 2, y + 126, 15, 13, 1)
    # 마당 소품
    if kind == 0:
        g.solid(g.ell(fx(108), y + 190, 14, 12), 'tramp', 2, 3, 5); g.put(g.ell(fx(108), y + 190, 10, 8), 'tramp', 3)
        stamp(g, fx(110), y + 187, FISH, 'toy', 2)
    elif kind == 1:
        a, b = span(92, 118)
        g.solid(g.box(a, y + 180, b, y + 200), 'wood', 2, 2, 4)
        for i in range(3):
            tree(g, a + 5 + i * 8, y + 190, 4, rnd, True)
    else:
        stamp(g, fx(100) - 5, y + 186, HEART, 'pink', 2); stamp(g, fx(116) - 5, y + 196, PAW, 'white', 2)
    for d, yy, r, f in ((82, 28, 9, 1), (100, 26, 10, 0), (122, 30, 11, 1), (82, 176, 9, 1), (80, 92, 8, 0), (80, 158, 8, 1),
                        (134, 178, 11, 0), (150, 34, 12, 0)):
        tree(g, fx(d), y + yy, r, rnd, f)
    for d, yy, r in ((154, 206, 23), (116, 216, 17), (166, 20, 20), (168, 120, 14)):
        tree(g, fx(d), y + yy, r, rnd)


def street(hill=False):
    g = Ground(STREET)
    rnd = random.Random(5 + hill)
    for _ in range(26):
        x, y, r = rnd.randrange(-36, 306), rnd.randrange(30, 690), rnd.randint(12, 24)
        g.put(g.ell(x, y, r, r * .5), 'grass', 2)
    grass_marks(g, rnd, 200)
    top, end = -10, 2 * STREET + 10
    g.rect(69, top, 201, end, 'path', 2)
    for x in (69, 187):
        for y in range(0, STREET, 12):
            g.nbox(g.cx(x), y, 7, 1, 'path', 1)
    g.rect(83, top, 187, end, 'path', 0)
    g.rect(86, top, 184, end, 'road', 1)
    for y in range(0, STREET, 15):
        g.nbox(OX + 67, y + 3, 2, 8, 'road', 3)
    for _ in range(110):
        g.px(rnd.randrange(OX + 44, OX + 91), rnd.randrange(STREET), 'road', rnd.choice((0, 2)))
    for y0 in (252, 636):                                         # 횡단보도
        g.rect(86, y0 - 4, 184, y0 + 26, 'road', 1)
        for x in range(92, 180, 14):
            g.rect(x, y0, x + 8, y0 + 22, 'white', 2)
    for x, y in ((108, 160), (160, 430), (112, 580)):             # 맨홀, 발자국
        g.put(g.ell(x, y, 8), 'road', 0); g.put(g.ell(x, y, 5.5), 'road', 2)
    for i in range(5):
        stamp(g, 152 + (6 if i % 2 else 0), 330 + i * 15, PAW, 'road', 3)
    lots = [(0, True, 'roof', 0), (240, True, 'roofb', 1), (480, True, 'roofg', 2),
            (-120, False, 'roofb', 2), (120, False, 'roof', 1), (360, False, 'roofg', 0)]
    if hill:
        lots = [(0, True, 'roofy', 1), (240, True, 'rooft', 2), (480, True, 'roof', 0),
                (-120, False, 'roof', 2), (120, False, 'rooft', 0), (360, False, 'roofy', 1)]
    for turn in (0, 1, -1):                                       # 위아래 이음매에 걸친 것은 양쪽에 그린다
        g.oy = turn * STREET
        for i, (y, left, mat, kind) in enumerate(lots):
            r = random.Random(40 + i)
            _lot(g, r, y, left, mat, kind)
            for k in range(18):                                   # 길가 울타리 나무, 문 앞은 비운다
                if 8 <= k <= 9:
                    continue
                tree(g, 135 + (-1 if left else 1) * 72, y + 8 + k * 13.4, 7.4, r, k % 3 == 0)
        for x, y in ((76, 60), (194, 180), (76, 300), (194, 420), (76, 540), (194, 660)):
            _lamp(g, x, y)
        _car(g, 88, 96, 'toy'); _car(g, 158, 484, 'roofb')
        g.solid(g.box(190, 304, 200, 314), 'wood', 2, 2, 3); g.nbox(g.cx(190) + 2, g.cy(304), 1, 5, 'sand', 3)
    g.oy = 0
    return g
