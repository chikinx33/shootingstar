"""진공 제국 대장 아홉. 이름은 lib/data/campaign.dart bossNames 순서(0번 분무 대위는 sprites.spritz).

판 크기 61×67칸, 중심 (30.5, 34). 포탑이 (±29.6, 8), 발생기가 (±15, -14)에 붙는다."""
import math

import numpy as np

from sprites import S, rows, spritz

EYE = '''KKK_________ KKKKKK______ _KKKKKKKK___ __KWWWWWKKK_ __KWWMMWWWK_ __KWMMMMWWK_ __KWMKKMWWK_ __KKWMMWWK__ ____KKKKK___'''


def new(arm='n', lo='N'):
    s = S(61, 67, 30.5, 34)
    for k in (-1, 1):
        s.part(s.poly((k * 12, 2), (k * 27, 5), (k * 27, 11), (k * 12, 12)), arm, (s.Y > 8, lo))
    return s


def eyes(s, y, d=8, look=None):
    e = rows(look or EYE)
    s.win(-d, y, e)
    s.win(d, y, e[:, ::-1])


def grin(s, y, w=6, teeth=True):
    m = s.ell(0, y, w, 3.4) & (s.Y > y - 1)
    s.part(m, 'q', *([((s.Y < y + .4) & (s.X.astype(int) % 3 != 0), 'W')] if teeth else []))


def dryan(t):
    s = new('N', 'z')
    s.part(s.poly((-7, 12), (7, 12), (9, 32), (-9, 32)), 'r', (s.X < -4, 'R'), (s.Y > 28, 'z'))
    s.part(s.box(-3, 18, 3, 24), 'T', (s.Y > (21 if t else 20), 't'))
    for k in (-1, 1):
        s.part(s.poly((k * 14, -22), (k * 27, -31), (k * 24, -14)), 'r', (s.Y < -24, 'R'))
    s.part(s.ell(0, -9, 24, 21, 2.3), 'R', (s.X + s.Y < -28, 'H'), (s.X + s.Y > 10, 'r'))
    s.part(s.ell(0, -9, 18.4, 15.6, 2.3), 'N', (s.Y < -18, 'z'))
    glow = s.ell(0, -9, 16, 13.4, 2.3)
    s.part(glow, 'd', ((s.Y.astype(int) + t) % 4 < 2, 'O'), (((s.Y.astype(int) + t) % 4 == 0), '1'), ink=False)
    eyes(s, -10)
    grin(s, .4, 7)
    return s.a


def cucumber(t):
    s = new('f', 'j')
    s.part(s.ell(0, 0, 15.6, 31, 2.6), 'F', (s.X < -11, 'E'), (s.X > 8, 'f'), (s.Y > 25, 'f'))
    for i in range(26):
        x, y = (i * 37) % 27 - 13, (i * 19) % 52 - 22
        if s.ell(0, 0, 13, 28, 2.6)[int(min(66, max(0, y + 34))), int(x + 30)]:
            s.part(s.box(x, y, x + 1, y + 2), 'f', ink=False)
    s.part(s.box(-17, -23, 17, -19), 'N', (s.Y < -21, 'a'))
    s.part(s.poly((-13, -23), (13, -23), (17, -32), (-17, -32)), 'a', (s.X > 6, 'N'), (s.Y < -29, 'l'))
    s.win(0, -26, 'T_TTT_T _TTKTT_ __TTT__'); s.part(s.box(-13, -24.6, 13, -23), 'T', ink=False)
    eyes(s, -8, 7)
    grin(s, 3, 6)
    s.part(s.poly((-15, 12), (15, 12), (0, 22 + t)), 'R', (s.X > 4, 'r'))
    for k in (-1, 1):
        s.part(s.box(k * 14 - 3, 8, k * 14 + 3, 13), 'T', (s.Y > 11, 't'))
    return s.a


def bubbles(t):
    s = new('G', 'g')
    for i, (x, y, r) in enumerate(((-17, -12, 7), (-6, -18, 9), (8, -18, 9), (18, -11, 7), (-12, -24, 5), (14, -26, 5), (0, -28, 5))):
        q = 1 if (i + t) % 2 else 0
        s.part(s.ell(x, y - q, r), 'S', (s.X + s.Y > x + y + 2, 'L'), (s.ell(x - r * .4, y - q - r * .4, r * .26), 'U'))
    s.part(s.box(-26, -9, 26, -3), 'U', (s.Y > -5, 'e'))
    tub = s.poly((-24, -3), (24, -3), (18, 22), (-18, 22))
    s.part(tub, 'E', (s.X < -14, 'U'), (s.X > 12, 'e'), (s.Y > 18, 'e'))
    for k in (-1, 1):
        s.part(s.ell(k * 13, 26, 4.4, 5), 'T', (s.X > k * 13 + 1, 't'))
    eyes(s, 5)
    grin(s, 14, 7, False)
    s.part(s.box(-4, -14, 4, -9), 'T', (s.X > 1, 't')); s.part(s.box(-2, -9, 2, -5 + t), 'L', ink=False)
    s.part(s.box(-9, -17, 9, -14), 'T', (s.Y > -16, 't'))
    return s.a


def cage(t):
    s = new()
    s.part(s.box(-10, -33, 10, -22) & ~s.box(-6, -29, 6, -22), 'n', (s.Y < -31, 'E'))
    s.part(s.ell(0, 2, 27, 26, 5), 'l', (s.Y < -18, 'L'), (s.X > 21, 'a'), (s.Y > 20, 'a'))
    s.part(s.box(-20, -15, 20, 17), 'q')
    eyes(s, -3, 9)
    grin(s, 9, 8)
    for x in range(-17, 18, 6):
        s.part(s.box(x - 1, -15, x + 1, 17), 'n', (s.X < x, 'E'), ink=False)
    for y in (-15, 15):
        s.part(s.box(-20, y, 20, y + 2), 'n', ink=False)
    s.part(s.box(-5, 18, 5, 26), 'T', (s.X > 1, 't')); s.win(0, 22, 'KK KK' if t else 'KKKK')
    for k in (-1, 1):
        s.part(s.box(k * 23 - 3, -10, k * 23 + 3, -4), 'M', (s.Y > -6, 'm'))
    return s.a


def clipper(t):
    s = new()
    g = 2 if t else 0
    for k in (-1, 1):
        s.part(s.poly((k * 3, -30 + g), (k * 13, -33 + g), (k * 23, -22), (k * 24, 4), (k * 15, 20), (k * 6, 20), (k * 9, -6)), 'E', ((s.X * k) > 18, 'n' if k > 0 else 'U'), (s.Y < -28, 'U'), (s.Y > 12, 'n'))
        s.part(s.poly((k * 1, -32 + g), (k * 13, -34 + g), (k * 12, -28 + g), (k * 3, -24 + g)), 'n', (s.Y < -30, 'E'))
    s.part(s.ell(0, 0, 15, 14, 2.6), 'A', (s.X + s.Y < -12, 'P'), (s.X + s.Y > 10, 'u'))
    eyes(s, -2, 7)
    grin(s, 7, 6)
    s.part(s.box(-5, 14, 5, 32), 'T', (s.X > 1, 't'), (s.Y > 28, 't'))
    s.part(s.ell(0, 25, 2.4), 'z')
    return s.a


def lemon(t):
    s = new('t', 'g')
    s.part(s.poly((-4, -28), (4, -28), (2, -34), (-1, -34)), 'f')
    s.part(s.poly((1, -31), (13, -35), (16, -29), (6, -27)), 'F', (s.Y > -30, 'f'))
    s.part(s.ell(0, -5, 23, 21) | s.poly((-6, -27), (6, -27), (3, -22), (-3, -22)), '1', (s.X + s.Y < -24, '2'), (s.X + s.Y > 10, 'T'), (s.X + s.Y > 19, 't'))
    for i in range(14):
        s.part(s.box((i * 29) % 33 - 16, (i * 17) % 30 - 20, (i * 29) % 33 - 15, (i * 17) % 30 - 19), 'T', ink=False)
    eyes(s, -7, 8)
    for k in (-1, 1):
        s.part(s.ell(k * 8, -5, 8, 7.4) & ~s.ell(k * 8, -5, 6.6, 6), 'W', ink=False)
    s.part(s.box(-2, -6, 2, -5), 'W', ink=False)
    grin(s, 4, 6)
    s.part(s.poly((-16, 13), (16, 13), (19, 30), (-19, 30)), 'U', (s.X > 8, 'e'))
    s.part(s.poly((-5, 13), (5, 13), (0, 22)), 'F'); s.part(s.box(-.5, 20, .5, 30), 'e', ink=False)
    s.part(s.box(9, 19, 14, 27), 'S', (s.Y > (22 if t else 21), 'F'))
    return s.a


def cone(t):
    s = new()
    c = s.poly((-29, -31), (29, -31), (12, 12), (-12, 12))
    s.part(c, 'U', (s.X < -14, 'S'), (s.X > 12, 'e'), (s.Y < -28, 'W'))
    for k in (-1, 1):
        s.part(s.poly((k * 14, -28), (k * 16, -28), (k * 7, 10), (k * 6, 10)), 'L', ink=False)
    s.part(s.ell(0, -9, 14, 15, 2.6), 'n', (s.X < -7, 'E'), (s.X > 8, 'N'))
    s.part(s.box(-11, -14, 11, -3), 'q')
    e = 'KKKK____ KKMMKK__ _KMWMMK_ __KKKK__'
    eyes(s, -9, 5, e)
    for x in range(-7, 8, 3):
        s.part(s.box(x - .5, 0, x + .5, 5), 'q', ink=False)
    s.part(s.poly((-3, -24), (3, -24), (6 + t, -34), (-6 - t, -34)), 'R', (s.X > 1, 'r'))
    s.part(s.box(-13, 11, 13, 16), 'R', (s.X > 6, 'r')); s.part(s.ell(0, 17, 4), 'T', (s.X > 1, 't'))
    s.part(s.poly((-12, 20), (12, 20), (9, 32), (-9, 32)), 'N', (s.X < -4, 'n'))
    return s.a


def speaker(t):
    s = new()
    s.part(s.box(-22, -32, 22, 31), 'N', (s.X < -18, 'n'), (s.Y < -29, 'n'), (s.X > 17, 'z'))
    r = 1.2 if t else 0
    for y, q in ((-15, 12), (12, 16)):
        s.part(s.ell(0, y, q), 'n', (s.X + s.Y > y + 6, 'V'))
        s.part(s.ell(0, y, q - 2.4), 'z', ink=False)
        s.part(s.ell(0, y, (q - 5) + r) & ~s.ell(0, y, (q - 7) + r), 'M', ink=False)
    eyes(s, -15, 7)
    s.part(s.ell(0, 12, 7 + r), 'q', (s.Y < 8, 'W'), (s.Y > 17, 'P'))
    for x in (-17, 17):
        for y in (-28, 27):
            s.part(s.box(x - 1, y - 1, x + 1, y + 1), 'E', ink=False)
    for k in (-1, 1):
        s.part(s.poly((k * 23, -26), (k * 29, -31), (k * 28, -18)), '1')
    return s.a


def rumbar(t):
    s = new('t', 'g')
    s.part(s.ell(0, 0, 29, 28), 'N', (s.X + s.Y < -20, 'n'), (s.X + s.Y > 20, 'z'))
    s.part(s.ell(0, 0, 25, 24), 'q', (s.X + s.Y < -18, 'N'))
    s.part(s.ell(0, 0, 21, 20) & ~s.ell(0, 0, 18.6, 17.6), 'A' if t else 'M', ink=False)
    s.part(s.poly((-14, -17), (-17, -32), (-8, -25), (0, -34), (8, -25), (17, -32), (14, -17)), 'T', (s.X < -7, '2'), (s.X > 8, 't'))
    for x, c in ((-8, 'C'), (0, 'M'), (8, 'C')):
        s.part(s.box(x - 1.5, -22, x + 1.5, -19), c, ink=False)
    eyes(s, -5, 8)
    grin(s, 6, 9)
    for x, c in ((-9, 'R'), (0, 'l'), (9, 'F')):
        s.part(s.poly((x - 2, 14), (x + 2, 14), (x, 18)), c); s.part(s.ell(x, 20, 2.4), 'T', (s.X > x, 't'))
    for k in (-1, 1):
        for i in range(3):
            a = 1.9 + i * .22 + t * .1
            s.part(s.box(k * 30 * math.sin(a) * .92 - 1, 30 * -math.cos(a) * .9, k * 30 * math.sin(a) * .92 + 1, 30 * -math.cos(a) * .9 + 4), 'W', ink=False)
    return s.a


BOSSES = [spritz, dryan, cucumber, bubbles, cage, clipper, lemon, cone, speaker, rumbar]
ART = {f'b/{f.__name__}': f(0) for f in BOSSES}
