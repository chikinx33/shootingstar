"""집 열아홉 채. 마당 틀은 같고 지붕 모양·색과 마당 물건이 집마다 다르다. 좌표는 ground.py의 단위."""
import math
import random

import ground
from ground import (FISH, HEART, PAW, Ground, R, W, chimney, fence, grass_marks, hip_roof, shingle, stamp, tree, window)

AUTUMN = ['fall', 'fallr', 'fall', 'leaf']


def yard(seed, walk=133):
    """잔디·길·울타리·바깥 나무. 집은 아직 없다."""
    g = Ground(293 + 48, 24)
    rnd = random.Random(seed)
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
    for i, yy in enumerate(range(370, 440, 15)):
        x = walk - 13 + (3 if i % 2 else 0)
        g.solid(g.box(x, yy, x + 25, yy + 9), 'path', 2, 0, 2)
        g.nbox(g.cx(x), g.cy(yy), 12, 1, 'path', 3)
    fence(g, 82, 446, 6, True); fence(g, 82, 446, 258, True)
    fence(g, 6, 264, 76); fence(g, 6, walk - 23, 442); fence(g, walk + 27, 264, 442)
    return g, rnd


def border(g, rnd):
    """울타리 밖 나무와 길가 덤불."""
    for x, y, r in ((8, 58, 27), (262, 52, 29), (180, 46, 19), (64, 40, 21), (4, 214, 18), (268, 300, 19), (2, 392, 17),
                    (268, 452, 15), (130, 34, 16), (232, 22, 18), (22, 14, 21), (98, 8, 17), (160, 4, 16), (60, -12, 20),
                    (128, -22, 19), (196, -18, 21), (258, -10, 22), (0, -24, 20), (-22, 100, 22), (-24, 160, 19),
                    (-18, 262, 22), (-26, 330, 20), (-20, 440, 18), (292, 110, 21), (298, 180, 22), (290, 236, 18),
                    (300, 350, 22), (290, 404, 20), (-28, 40, 22), (300, 20, 22), (-30, 214, 16), (298, 440, 17)):
        tree(g, x + rnd.randint(-3, 3), y + rnd.randint(-3, 3), r, rnd)
    for x in list(range(-34, 104, 13)) + list(range(174, 306, 13)):
        tree(g, x, 456, 8, rnd, x % 2 == 0)


def porch(g, x, mat, y=336):
    """현관: 박공 지붕과 문, 새어 나오는 불빛."""
    g.rect(x - 25, y + 6, x + 25, y + 30, 'wall', 3); g.nbox(g.cx(x - 25), g.cy(y + 30), 25, 1, 'wall', 0)
    lf = g.poly((x, y - 40), (x, y + 2), (x - 33, y + 21), (x - 33, y + 4))
    rf = g.poly((x, y - 40), (x + 33, y + 4), (x + 33, y + 21), (x, y + 2))
    g.shade[g.moved(rf, 3, 3)] = 1
    g.shade[lf | rf] = 0
    shingle(g, lf, mat, 3, True); shingle(g, rf, mat, 1, True)
    g.line(x, y - 40, x, y + 1, mat, 0)
    for s in (-33, 33):
        g.line(x, y + 2, x + s, y + 21, 'fence', 3); g.line(x, y - 40, x + s, y + 4, mat, 0)
    g.solid(g.box(x - 8, y + 15, x + 9, y + 30), 'wood', 2, 0, 0)
    g.nbox(g.cx(x), g.cy(y + 15), 1, 8, 'wood', 0); g.px(g.cx(x + 5), g.cy(y + 24), 'toy', 3)
    g.glow(x, y + 38, 32, 22)


def walls(g, x0, y0, x1, y1, lit=(1, 0)):
    """지붕 아래로 보이는 앞벽과 창."""
    g.shade[g.moved(g.box(x0, y0, x1, y1), 5, 5)] = 1
    g.shade[g.box(x0, y0, x1, y1)] = 0
    g.rect(x0 + 6, y1 - 34, x1 - 6, y1 - 2, 'wall', 2)
    g.nbox(g.cx(x0 + 6), g.cy(y1 - 2), R(x1 - 6) - R(x0 + 6), 1, 'wall', 0)
    g.nbox(g.cx(x0 + 6), g.cy(y1 - 24), R(x1 - 6) - R(x0 + 6), 2, 'wall', 1)
    window(g, x0 + 24, y1 - 17, lit[0]); window(g, x1 - 32, y1 - 17, lit[1])


def home(g, mat, x0=44, x1=200, y0=220, wing=1, wingmat=None, door=133):
    """기본 집: 큰 지붕 + 곁채(wing 1 오른쪽, -1 왼쪽, 0 없음)."""
    walls(g, x0, y0, x1, 360)
    if wing:
        a, b = (x1 - 10, x1 + 36) if wing > 0 else (x0 - 34, x0 + 10)
        walls(g, a, y0 + 30, b, 342, (1, 1)) if False else g.rect(a + 4, 312, b - 4, 338, 'wall', 2)
        g.shade[g.moved(g.box(a, y0 + 30, b, 340), 5, 5)] = 1
        g.shade[g.box(a, y0 + 30, b, 340)] = 0
        window(g, (a + b) / 2 - 3, 324)
        hip_roof(g, a, y0 + 30, b, 320, wingmat or mat, shadow=False)
    hip_roof(g, x0, y0, x1, 336, mat, shadow=False)
    porch(g, door, mat)
    chimney(g, x0 + (x1 - x0) * (.72 if wing >= 0 else .2), y0 + 12)
    g.glow(x0 + 30, 364, 19, 13)


def hall(g, x0, y0, x1, y1, mat='flat', awning=('roof', 'white'), door=133):
    """평지붕 가게: 옥상 난간과 줄무늬 차양."""
    body = g.box(x0, y0, x1, y1 + 26)
    g.shade[g.moved(body, 5, 5)] = 1
    g.shade[body] = 0
    g.rect(x0, y0, x1, y1, mat, 3); g.rect(x0 + 5, y0 + 5, x1 - 5, y1 - 5, mat, 1); g.rect(x0 + 8, y0 + 9, x1 - 5, y1 - 5, mat, 2)
    g.rect(x0, y1, x1, y1 + 26, 'wall', 2); g.nbox(g.cx(x0), g.cy(y1 + 26), R(x1) - R(x0), 1, 'wall', 0)
    for i, x in enumerate(range(int(x0) + 14, int(x1) - 18, 24)):
        if abs(x + 5 - door) > 18:
            window(g, x, y1 + 12, i % 3 != 1)
    if awning:
        for i, x in enumerate(range(int(x0), int(x1), 8)):
            g.rect(x, y1 - 2, min(x + 8, x1), y1 + 9, awning[i % 2], 2 - (i % 2 == 0)); g.rect(x, y1 + 7, min(x + 8, x1), y1 + 9, awning[i % 2], 0 if i % 2 == 0 else 1)
    g.solid(g.box(door - 9, y1 + 8, door + 10, y1 + 26), 'glass', 2, 0, 0); g.nbox(g.cx(door), g.cy(y1 + 8), 1, 9, 'wood', 0)
    g.glow(door, y1 + 34, 34, 20); g.glow(x0 + 30, y1 + 30, 20, 12); g.glow(x1 - 30, y1 + 30, 20, 12)


# ---------------------------------------------------------------- 마당 물건
def pond(g, x, y, rx=30, ry=22):
    g.solid(g.ell(x, y, rx, ry), 'path', 1, 0, 3)
    g.put(g.ell(x, y, rx - 4, ry - 4), 'water', 1); g.put(g.ell(x - 3, y - 3, rx - 9, ry - 8), 'water', 2)
    for a, b, m in ((-10, -2, 'toy'), (8, 5, 'white'), (2, -8, 'toy')):
        stamp(g, x + a, y + b, ('##.#', '####', '##.#'), m, 2)
    g.put(g.ell(x + rx * .5, y - ry * .4, 5, 3.4), 'leaf', 3); g.put(g.ell(x - rx * .55, y + ry * .4, 5, 3.4), 'leaf', 2)


def beds(g, x, y, n=4, w=44, crop='toy'):
    for i in range(n):
        g.solid(g.box(x, y + i * 14, x + w, y + 8 + i * 14), 'wood', 1, 0, 2)
        for k in range(int(w // 8)):
            a, b = g.cx(x + 3 + k * 8), g.cy(y + 1 + i * 14)
            g.nbox(a, b, 3, 3, 'leaf', 2); g.px(a, b, 'leaf', 3)
            if (k + i) % 2 == 0:
                g.px(a + 1, b + 1, crop, 1); g.px(a + 2, b + 1, crop, 2)


def flowers(g, x, y, w, h):
    g.solid(g.box(x, y, x + w, y + h), 'leaf', 1, 1, 2)
    for i in range(int(w * h / 26)):
        a, b = g.cx(x + 2 + (i * 7.3) % (w - 5)), g.cy(y + 2 + (i * 11.7) % (h - 5))
        g.px(a, b, ('white', 'pink', 'toy')[i % 3], 3); g.px(a + 1, b, ('white', 'pink', 'toy')[i % 3], 2)


def greenhouse(g, x, y, w=62, h=50):
    g.solid(g.box(x, y, x + w, y + h), 'glass' if False else 'water', 2, 4, 6)
    for i in range(0, int(w), 10):
        g.rect(x + i, y, x + i + 1.6, y + h, 'white', 3)
    for i in range(0, int(h), 12):
        g.rect(x, y + i, x + w, y + i + 1.6, 'white', 3)
    for i in range(12):
        g.px(g.cx(x + 5 + (i * 17) % (w - 9)), g.cy(y + 5 + (i * 13) % (h - 9)), ('leaf', 'pink', 'leaf')[i % 3], 3)
    g.line(x, y + h / 2, x + w, y + h / 2, 'white', 2)


def car(g, x, y, mat, long=0, sign=None):
    g.solid(g.box(x, y, x + 26, y + 46 + long) & (g.ell(x + 13, y + 23, 15, 26) | g.box(x, y + 7, x + 26, y + 46 + long)), mat, 2, 4, 5)
    g.rect(x + 4, y + 10, x + 22, y + 17, 'tramp', 1); g.nbox(g.cx(x + 4), g.cy(y + 10), 9, 1, 'tramp', 3)
    g.rect(x + 4, y + 19, x + 22, y + 40 + long, mat, 3)
    for q in (x + 2, x + 19):
        g.rect(q, y, q + 5, y + 3, 'toy', 3)
    if sign:
        g.rect(x + 3, y + 21, x + 13, y + 26, 'toy', 1); g.rect(x + 13, y + 21, x + 23, y + 26, 'water', 1)


def table(g, x, y, mat='pink'):
    for a, b in ((-13, 0), (13, 0), (0, -13), (0, 13)):
        g.solid(g.box(x + a - 4, y + b - 4, x + a + 4, y + b + 4), 'wood', 2, 2, 3)
    g.solid(g.ell(x, y, 11), 'white', 2, 3, 6)
    for k in range(4):
        a = k * math.pi / 2
        g.put(g.ell(x, y, 11) & (((g.X - x) * math.cos(a) - (g.Y - y) * math.sin(a)) > abs((g.X - x) * math.sin(a) + (g.Y - y) * math.cos(a)) * 1.2) & (k % 2 == 0), mat, 2)


def laundry(g, x, y, n=5):
    for q in (x, x + n * 13 + 4):
        g.solid(g.box(q, y, q + 4, y + 30), 'wood', 2, 3, 4)
    g.rect(x + 4, y + 3, x + n * 13 + 4, y + 4, 'white', 1)
    for i in range(n):
        m, t = (('white', 2), ('pink', 2), ('tramp', 3), ('toy', 2), ('white', 3))[i % 5]
        g.rect(x + 6 + i * 13, y + 4, x + 16 + i * 13, y + 17 + i * 5 % 7, m, t); g.rect(x + 6 + i * 13, y + 15 + i * 5 % 7, x + 16 + i * 13, y + 17 + i * 5 % 7, m, max(0, t - 1))


def drums(g, x, y):
    for a, b, r, m in ((0, 0, 15, 'toy'), (-20, -8, 9, 'tramp'), (19, -9, 9, 'tramp'), (-17, 13, 8, 'pink'), (20, 12, 10, 'pink')):
        g.solid(g.ell(x + a, y + b, r), m, 1, 3, 5); g.put(g.ell(x + a, y + b, r - 3), 'white', 2); g.put(g.ell(x + a - 1, y + b - 1, r - 6), 'white', 3)
    for a in (-30, 32):
        g.solid(g.ell(x + a, y - 20, 9, 8), 'toy', 2, 2, 5); g.put(g.ell(x + a, y - 20, 2), 'toy', 0)


def slide(g, x, y):
    g.solid(g.box(x, y, x + 24, y + 22), 'tramp', 2, 3, 6); hip_roof(g, x - 2, y - 2, x + 26, y + 20, 'roof', shadow=False)
    g.solid(g.box(x + 5, y + 20, x + 19, y + 52), 'toy', 2, 3, 4); g.rect(x + 8, y + 20, x + 16, y + 50, 'toy', 3)
    g.solid(g.ell(x + 46, y + 32, 13), 'sand', 2, 0, 2)


def mats(g, x, y, w=72, h=56):
    g.solid(g.box(x, y, x + w, y + h), 'tramp', 1, 2, 3)
    for i in range(int(w // 12)):
        for j in range(int(h // 12)):
            g.rect(x + 2 + i * 12, y + 2 + j * 12, x + 12 + i * 12, y + 12 + j * 12, ('toy' if (i + j) % 2 else 'tramp'), 1 if (i + j) % 2 else 2)


def tent(g, x, y):
    m = g.poly((x, y), (x + 40, y), (x + 34, y + 30), (x + 6, y + 30))
    g.solid(m, 'toy', 2, 3, 5); g.put(m & (g.X > x + 20), 'toy', 1); g.line(x + 20, y, x + 20, y + 30, 'toy', 0)
    g.put(g.poly((x + 20, y + 10), (x + 27, y + 30), (x + 13, y + 30)), 'wood', 0)


def bbq(g, x, y):
    g.solid(g.ell(x, y, 9), 'road', 0, 2, 4); g.put(g.ell(x, y, 6), 'toy', 1); g.put(g.ell(x, y, 3), 'glass', 2)


def jars(g, x, y, n=5):
    for i in range(n):
        a, b = x + (i % 3) * 15, y + i // 3 * 14
        g.solid(g.ell(a, b, 6.4), 'wood', 1, 2, 3); g.put(g.ell(a - 1, b - 1, 3.6), 'wood', 2)


def bones(g, x, y):
    for a, b in ((0, 0), (22, 14), (4, 28)):
        stamp(g, x + a, y + b, ('#...#', '#####', '#...#'), 'white', 3)


def crates(g, x, y, mat='wood'):
    for a, b in ((0, 0), (15, 3), (4, 15)):
        g.solid(g.box(x + a, y + b, x + a + 13, y + b + 12), mat, 2, 2, 4); g.line(x + a, y + b, x + a + 12, y + b + 11, mat, 1)


def cattower(g, x, y):
    for a, b, r in ((0, 0, 13), (20, 12, 10), (2, 24, 9)):
        g.solid(g.ell(x + a, y + b, r), 'wood', 2, 3, 7); g.put(g.ell(x + a, y + b, r - 3), 'pink', 2)
    stamp(g, x - 4, y - 4, PAW, 'white', 3)


def persimmon(g, x, y, r, rnd):
    tree(g, x, y, r, rnd)
    for i in range(int(r * .7)):
        a, d = rnd.uniform(0, 6.28), rnd.uniform(0, r * .7)
        p, q = g.cx(x + math.cos(a) * d), g.cy(y + math.sin(a) * d)
        g.nbox(p, q, 2, 2, 'toy', 2); g.px(p, q, 'toy', 3)


# ---------------------------------------------------------------- 집마다
def h1(g, r): home(g, 'roofb', wing=-1); jars(g, 210, 250); persimmon(g, 214, 150, 32, r); beds(g, 30, 110, 4)
def h2(g, r):
    home(g, 'roof', wing=0, x0=60, x1=214)
    g.solid(g.box(150, 226, 210, 282), 'flat', 2, 3, 6); hip_roof(g, 168, 226, 208, 262, 'roofb'); g.rect(153, 266, 160, 276, 'leaf', 2)
    laundry(g, 40, 130, 4); table(g, 200, 140)
def h3(g, r):
    home(g, 'roofb', wing=1, wingmat='roof'); slide(g, 40, 120); car(g, 180, 120, 'toy'); car(g, 212, 128, 'roofb')
    stamp(g, 100, 180, FISH, 'toy', 2)
def h4(g, r): hall(g, 44, 226, 222, 330, awning=('toy', 'white')); chimney(g, 180, 238); chimney(g, 60, 238); crates(g, 200, 380); table(g, 60, 150); table(g, 120, 150, 'toy'); table(g, 200, 140)
def h5(g, r): home(g, 'roof', wing=-1); greenhouse(g, 168, 120, 72, 60); flowers(g, 30, 120, 54, 18); flowers(g, 30, 150, 54, 18); flowers(g, 30, 180, 54, 18)
def h6(g, r): home(g, 'roofg', wing=1); drums(g, 80, 150); stamp(g, 190, 130, ('..##', '..##', '..#.', '###.', '###.'), 'white', 3); stamp(g, 214, 150, ('..##', '..##', '..#.', '###.', '###.'), 'pink', 3); g.solid(g.box(180, 176, 206, 196), 'road', 0, 3, 5)
def h7(g, r): home(g, 'roof', wing=0, x0=24, x1=180, door=110); pond(g, 206, 150, 38, 28); jars(g, 206, 230, 6); beds(g, 32, 120, 4, 52)
def h8(g, r): hall(g, 50, 226, 216, 330, awning=('roofb', 'white')); car(g, 190, 374, 'white', sign=1); car(g, 40, 116, 'white', sign=1); g.solid(g.box(200, 110, 204, 160), 'fence', 2, 2, 4); g.rect(204, 112, 230, 128, 'white', 3); g.put(g.ell(217, 120, 5), 'toy', 1); stamp(g, 128, 270, ('..#..', '#####', '.###.', '.#.#.'), 'toy', 3)
def h9(g, r):
    home(g, 'roofy', wing=1); g.solid(g.box(66, 234, 112, 276), 'glass', 2, 0, 0); g.rect(88, 234, 90, 276, 'wood', 1); g.rect(66, 254, 112, 256, 'wood', 1)
    cattower(g, 56, 140); beds(g, 180, 120, 3, 52, 'pink'); stamp(g, 120, 180, PAW, 'pink', 3)
def h10(g, r): hall(g, 30, 232, 236, 330, awning=('leaf', 'white')); crates(g, 40, 372, 'toy'); g.solid(g.box(196, 246, 222, 262), 'flat', 1, 3, 4); car(g, 40, 120, 'white', 18); car(g, 190, 120, 'toy')
def h11(g, r): home(g, 'rooft', wing=1); bones(g, 40, 120); g.solid(g.box(180, 110, 230, 150), 'white', 2, 3, 5); g.rect(200, 118, 210, 142, 'toy', 1); g.rect(193, 125, 217, 135, 'toy', 1); slide(g, 96, 110) if False else tree(g, 130, 140, 16, r)
def h12(g, r): home(g, 'roofb', wing=0, x0=52, x1=216); mats(g, 96, 112); g.solid(g.ell(50, 150, 8, 16), 'toy', 1, 3, 6); g.solid(g.ell(212, 150, 8, 16), 'toy', 1, 3, 6)
def h13(g, r): hall(g, 44, 236, 222, 330, awning=('water', 'white')); laundry(g, 34, 110, 7); laundry(g, 150, 150, 5); laundry(g, 60, 268, 5); crates(g, 200, 380, 'white')
def h14(g, r): home(g, 'roofy', wing=-1, wingmat='roofb'); slide(g, 176, 116); g.solid(g.ell(70, 140, 22), 'sand', 2, 0, 3); g.rect(62, 132, 70, 140, 'toy', 1); stamp(g, 110, 170, HEART, 'pink', 2)
def h15(g, r): home(g, 'roof', wing=0, x0=84, x1=240, door=160); g.solid(g.box(20, 210, 56, 320), 'white', 2, 5, 7); g.rect(20, 262, 56, 270, 'toy', 1); g.rect(25, 218, 51, 228, 'tramp', 1); g.rect(28, 280, 48, 300, 'white', 3); tent(g, 40, 116); bbq(g, 120, 150); table(g, 200, 140, 'toy')
def h16(g, r): home(g, 'roof', wing=1); beds(g, 24, 100, 7, 72); beds(g, 170, 100, 6, 72, 'pink'); g.solid(g.box(112, 100, 148, 190), 'water', 2, 3, 5); [g.rect(112, y, 148, y + 2, 'white', 3) for y in range(104, 190, 14)]
def h17(g, r): home(g, 'rooft', wing=1); table(g, 60, 140, 'roofb'); [g.solid(g.box(150 + i * 17, 112, 162 + i * 17, 160), ('wood'), 1, 3, 5) for i in range(5)]; [g.rect(152 + i * 17 + 0, 116 + j * 9, 160 + i * 17, 122 + j * 9, ('toy', 'tramp', 'pink', 'leaf')[(i + j) % 4], 2) for i in range(5) for j in range(5)]
def h18(g, r):
    hall(g, 44, 226, 222, 326, mat='flat', awning=('roof', 'roof'), door=190); g.solid(g.box(60, 236, 130, 290), 'roof', 2, 0, 0); shingle(g, g.box(62, 238, 128, 288), 'roof', 2, False)
    car(g, 84, 372, 'roof', 22); g.rect(94, 392, 100, 436, 'white', 3); g.put(g.ell(60, 150, 26, 22), 'path', 1); g.put(g.ell(60, 150, 22, 18), 'path', 2); g.solid(g.box(180, 112, 220, 160), 'flat', 2, 3, 6); g.rect(190, 118, 210, 124, 'toy', 1)
def h19(g, r):
    home(g, 'roofy', wing=0, x0=40, x1=222); m = g.ell(131, 274, 24, 20) | g.poly((110, 266), (108, 244), (126, 256)) | g.poly((152, 266), (154, 244), (136, 256))
    g.solid(m, 'glass', 2, 0, 0); g.put(g.ell(122, 272, 3) | g.ell(140, 272, 3), 'wood', 0); cattower(g, 50, 130); table(g, 200, 140); table(g, 140, 150, 'toy'); stamp(g, 92, 180, PAW, 'white', 3)


MAKE = [None, h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12, h13, h14, h15, h16, h17, h18, h19]
WALK = {7: 110, 15: 160, 18: 190}


def build(i):
    ground.LEAF[:] = AUTUMN if i >= 10 else ['leaf']
    if i == 0:
        return ground.minji_house()
    g, rnd = yard(30 + i, WALK.get(i, 133))
    MAKE[i](g, rnd)
    for x, y, r, f in ((26, 200, 10, 1), (246, 200, 10, 0), (24, 372, 10, 0), (248, 330, 11, 1), (30, 412, 19, 0), (238, 416, 18, 0),
                       (26, 98, 10, 1), (248, 98, 10, 0), (176, 374, 9, 1), (92, 376, 9, 1) if i != 18 else (250, 380, 9, 1)):
        tree(g, x, y, r, rnd, f)
    border(g, rnd)
    ground.LEAF[:] = ['leaf']
    return g


def streets(n):
    ground.LEAF[:] = AUTUMN if n else ['leaf']
    g = ground.street(bool(n))
    ground.LEAF[:] = ['leaf']
    return g
