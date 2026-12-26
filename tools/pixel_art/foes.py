"""적의 새 얼굴, 집의 살림 여덟 가지, 탄 두 종류 (docs/REBUILD_DESIGN.md 4·5·9장)."""
import math

import numpy as np

from rebuild_proto import (dust, reflected, shot, spinner, stand_fan, teddy, thief, thief_shut, yarn)
from sprites import S, dots, recolor, rows


# ---------------------------------------------------------------- 살림
def lamp():
    s = S(17, 19, 8.5, 9.5)
    s.part(s.box(-1, -1, 1, 7), 'n', (s.X > 0, 'N'))
    s.part(s.ell(0, 7, 5, 1.7), 'g', (s.Y < 7, 'G'))
    s.part(s.poly((-3, -8), (3, -8), (7, 0), (-7, 0)), 'T', (s.X > 3, 't'), ((s.X < -1) & (s.Y < -2), '2'))
    s.part(s.box(-6.4, -1, 6.4, 0), 'O', ink=False)
    s.win(3, 2.4, 'K.. K.. .1.')
    return s.a


def plant():
    s = S(17, 19, 8.5, 9.5)
    s.part(s.box(-1, -3, 1, 3), 'f')
    for x, y, rx, ry in ((-4.4, -2, 3, 2), (4.4, -2.6, 3, 2), (-2.6, -5.8, 2.4, 2.6), (2.8, -6, 2.4, 2.4)):
        s.part(s.ell(x, y, rx, ry), 'F', (s.Y > y + .4, 'f'))
    s.part(s.poly((-5, 3), (5, 3), (3.6, 8.4), (-3.6, 8.4)), 'D', (s.X > 1.6, 'd'))
    s.part(s.box(-6, 1.4, 6, 3.6), 'O', (s.X > 3, 'D'))
    return s.a


def radio():
    s = S(19, 17, 9.5, 9.5)
    for i in range(6):
        s.a[int(4 - i), int(12 + i * .8)] = 'n'
    s.part(s.ell(0, 1, 8.4, 5.4, 5), 'C', (s.Y > 4.4, 'c'), ((s.Y < -2) & (s.X < 5), 'S'))
    s.part(s.ell(-3.4, 1.4, 3.4), 'W', (s.ell(-3.4, 1.4, 2), 'N'), (s.ell(-3.4, 1.4, .9), 'n'))
    s.part(s.box(1.6, -1, 6.6, 1), 'q', (s.box(3, -1, 4, 1), 'R'), ink=False)
    s.win(4.4, 3.6, 'T.R')
    return s.a


def quilt():
    s = S(21, 17, 10.5, 8.5)
    m = s.ell(0, 0, 9.4, 7, 6)
    c = (np.floor((s.X + 10) / 4) + np.floor((s.Y + 8) / 4)) % 3
    s.part(m, 'P', (c == 1, 'W'), (c == 2, 'L'), ((s.Y > 4.6), 'p'))
    edge = (np.floor((s.X + 10)) % 4 == 0) | (np.floor(s.Y + 8) % 4 == 0)
    s.a[m & edge & (s.a == 'W')] = 'w'
    s.a[m & edge & (s.a == 'P')] = 'p'
    s.a[m & edge & (s.a == 'L')] = 'l'
    return s.a


def pot():
    s = S(21, 17, 10.5, 9.5)
    for k in (-1, 1):
        s.part(s.box(min(k * 7, k * 9.6), -1, max(k * 7, k * 9.6), 1.4), 'N')
    s.part(s.poly((-7.4, -2), (7.4, -2), (6.6, 6), (-6.6, 6)), 'R', (s.X > 3.4, 'r'), ((s.X < -4) & (s.Y < 3), 'H'))
    s.part(s.ell(0, -3, 8, 2.4), 'R', (s.Y < -3.4, 'H'))
    s.part(s.ell(0, -6.4, 1.8, 1.6), 'T')
    return s.a


def lid(t):                                                      # 떨어지는 냄비 뚜껑
    s = S(29, 29, 14.5, 14.5)
    s.part(s.ell(0, 0, 13), 'R', (s.X + s.Y > 8, 'r'), (s.ell(-5, -5, 4, 2.6), 'H'))
    s.part(s.ell(0, 0, 9.4) & ~s.ell(0, 0, 8.2), 'r', ink=False)
    s.part(s.ell(0, 0, 3), 'T', (s.X + s.Y > 1, 't'))
    return s.a


def vine(t):                                                     # 화분이 뻗은 덩굴 자리
    s = S(35, 35, 17.5, 17.5)
    for i in range(7):
        a = i / 7 * math.tau + t * .16
        for r in range(3, 15):
            b = a + r * .11
            x, y = math.cos(b) * r, math.sin(b) * r
            s.part(s.ell(x, y, 1.1), 'f', ink=False)
        x, y = math.cos(b) * 13, math.sin(b) * 13
        s.part(s.ell(x, y, 3, 2.2), 'F', (s.Y > y + .6, 'f'))
    s.part(s.ell(0, 0, 4.4), 'F', (s.X + s.Y > 2, 'f'))
    return s.a


def clamp(t):                                                    # 살림을 문 집게 고리
    s = S(27, 27, 13.5, 13.5)
    s.part(s.ell(0, 0, 12) & ~s.ell(0, 0, 9.6), 'M', (s.X + s.Y > 6, 'm'), (s.X + s.Y < -10, 'P'))
    for i in range(4):
        a = i / 4 * math.tau + math.pi / 4
        s.part(s.ell(math.cos(a) * 11, math.sin(a) * 11, 2), 'T' if t else 't')
    return s.a


def mat(a, b, c):                                                # 체크 돗자리
    s = S(37, 13, 18.5, 6.5)
    m = s.poly((-15, -5), (15, -5), (18, 5), (-18, 5))
    k = (np.floor((s.X + 18) / 3) % 2) + (np.floor((s.Y + 6) / 3) % 2)
    s.part(m, 'W', (k == 1, a), (k == 2, b), (s.Y > 4, c))
    return s.a


def eaves(night):                                                # 화면 맨 아래 지붕 (좌우로 밀려도 끝이 안 보이게 넓다)
    base, dark, lite, edge = ('7', '6', '8', '5') if night else ('d', 'B', 'D', 'b')
    s = S(175, 12, 0, 0)
    s.part(s.box(-2, 1, 180, 20), base)
    row = np.floor((s.Y - 4) / 4)
    col = (s.X + (row % 2) * 4) % 8
    line = np.floor(s.Y - 4) % 4
    tile = s.Y > 4
    s.a[tile & (line == 0) & (col >= 2) & (col < 6)] = lite
    s.a[tile & ((col < 1) | (line == 3))] = dark
    cap = (s.Y > 1) & (s.Y < 4)
    s.a[cap] = lite
    s.a[cap & (s.X % 8 < 1)] = dark
    s.a[(s.Y > 3) & (s.Y < 4)] = edge
    return s.a


# ---------------------------------------------------------------- 적
def laundry(t):                                                  # 빨래: 줄이 옆 빨래와 이어진다
    s = S(17, 23, 8.5, 11.5)
    s.a[2, :] = 'n'
    s.part(s.poly((-6.4, -8), (6.4, -8), (6.4, 6 + t), (3, 7), (0, 8 + t), (-3, 7), (-6.4, 8 - t)), 'U',
           (s.X > 4, 'E'), ((np.floor(s.Y) % 5 == 0), 'L'))
    for x in (-4.5, 4.5):
        s.part(s.box(x - 1, -10.5, x + 1, -6.5), 'T')
    dots(s, 0, -1, 2.6, 'K')
    return s.a


def iron(t):                                                     # 다리미: 지붕에 엎드려 김을 뿜는다
    s = S(25, 27, 12.5, 14.5)
    sole = s.poly((0, -13), (5, -8), (9, 0), (10, 9), (-10, 9), (-9, 0), (-5, -8))
    s.part(sole, 'E', (s.X > 6, 'e'), (s.X < -6, 'W'))
    s.part(s.poly((0, -9), (4, -5), (7, 1), (7.6, 7), (-7.6, 7), (-7, 1), (-4, -5)), 'C' if t else 'c', (s.X > 3, 'c'),
           ((s.X < -2) & (s.Y < 0), 'S'))
    s.part(s.ell(0, 1.4, 5.4, 2.8, 3), 'q', ink=False)
    dots(s, 0, 1.4, 2.6)
    s.part(s.box(-5, 8, 5, 11), 'N', (s.X > 2, 'q'))
    if t:
        for x in (-8, 0, 8):
            s.part(s.ell(x, -9 if x else -13, 1.2), 'U', ink=False)
    return s.a


def fixer(t):                                                    # 수리공: 안전모 쓴 공구 상자
    s = S(23, 23, 11.5, 12)
    k = 1 if t else 0
    s.part(s.box(7, -3 - k, 9, 5), 'n')                          # 스패너
    s.part(s.ell(8, -5 - k, 2.8) & ~s.box(7.2, -9 - k, 8.8, -5 - k), 'E', (s.X > 8, 'e'))
    s.part(s.box(-9.4, 0, -7, 5), 'n')
    s.part(s.ell(0, 3, 7.4, 6.4, 4), 'l', (s.X > 4, 'a'), (s.Y > 7, 'a'))
    s.part(s.ell(0, 2.4, 5.4, 2.8, 3), 'q', ink=False)
    dots(s, 0, 2.4, 2.6)
    s.part(s.ell(0, -3.6, 6.6, 5) & (s.Y < -2.4), 'T', (s.X > 3, 't'), (s.ell(-2, -6, 1.6, 1), '2'))
    s.part(s.box(-8, -3.4, 8, -1.6), 'T', (s.X > 4, 't'))
    return s.a


def washer(t):                                                   # 세탁기: 둥근 창 속의 얼굴
    s = S(37, 39, 18.5, 19.5)
    s.part(s.box(-16, -16, 16, 17) & s.ell(0, .5, 16.6, 17.6, 9), 'E', (s.X < -13, 'W'), ((s.X > 12) | (s.Y > 14), 'e'))
    s.part(s.box(-15, -16.4, 15, -9), 'L', (s.X > 11, 'l'))
    s.win(-9, -13, 'KKK KTK KKK'); s.win(-3, -13, 'KKK KRK KKK')
    s.part(s.box(3, -14.6, 12, -11), 'q', (s.box(4, -13.6, 11, -12), 'C' if t else 'c'), ink=False)
    s.part(s.ell(0, 3, 11.4), 'n', (s.X + s.Y > 8, 'N'), (s.X + s.Y < -7, 'E'))
    s.part(s.ell(0, 3, 8.6), 'l', (s.Y > 5 + np.round(np.sin(s.X * .5 + t * math.pi)), 'a'), (s.ell(-4, -1, 2.4, 1.6), 'S'))
    dots(s, 0, 2, 3.8, 'K', 2, 5)
    for x in (-11, 11):
        s.part(s.box(x - 3, 16.6, x + 3, 18.6), 'N')
    return s.a


def shot_big(t):
    s = S(13, 13, 6.5, 6.5)
    d = abs(s.X) + abs(s.Y)
    s.part(d < 6.1, 'R', (d < (3.4 if t else 4), 'U'))
    return s.a


def ball():                                                      # 색 조각 공 (축구공 무늬는 해골처럼 읽힌다)
    s = S(15, 15, 7.5, 7.5)
    a = np.arctan2(s.Y + 3, s.X + 2)
    k = np.floor((a + math.pi) / (math.pi / 3)).astype(int) % 3
    s.part(s.ell(0, 0, 6), 'W', (k == 0, 'R'), (k == 1, 'L'), (s.X + s.Y > 5, 'w'), ((s.X + s.Y > 5) & (k == 0), 'r'),
           ((s.X + s.Y > 5) & (k == 1), 'l'), (s.ell(-2, -3, 1.6), 'T'))
    return s.a


def claw(t):                                                     # 보스가 살림을 채 가는 집게 (1번 그림은 오므렸다)
    s = S(23, 21, 11.5, 8)
    o = 0 if t else 2.6
    for k in (-1, 1):
        s.part(s.poly((k * 3, -1), (k * (7 + o), 1), (k * (8.6 + o), 6), (k * (4 + o * .8), 11.4), (k * (2.6 + o * .8), 10), (k * (5 + o), 5.4),
                      (k * (4 + o * .6), 3)), 'n', (s.X * k > 6 + o, 'N'))
    s.part(s.ell(0, -1, 6, 5), 'R', (s.Y < -3.4, 'H'), (s.X > 3, 'r'))
    s.part(s.ell(0, -1, 2.2), 'T', (s.Y > -.6, 't'))
    s.part(s.box(-2, -8, 2, -5), 'n', (s.X > 0, 'N'))
    return s.a


STAR = '''
......K...... .....KTK..... .....KTK..... ....KT2TK.... KKKKKT2TKKKKK KTTTT22TTTTtK .KTT222TTTtK.
..KTT2TTTtK.. ..KTTTTTTtK.. .KTTTTTTTTtK. .KTTtKKKttTK. .KtKK...KKtK. ..K.......K..'''


def star(on):                                                    # 지켜 낸 살림 하나 = 별 하나
    a = rows(STAR)
    return a if on else recolor(a, {'T': 'N', '2': 'N', 't': 'q'})


def star_small(on):
    a = rows('...K... ..KTK.. KKK2KKK KT22TtK .KTTtK. KTtKTtK KKK.KKK')
    return a if on else recolor(a, {'T': 'N', '2': 'N', 't': 'q'})


def register(add):
    for t in (0, 1):
        add(f'claw-{t}', claw(t)); add(f'star-{t}', star_small(t))
    for t in (0, 1):
        add(f'dust#{t}', dust(t)); add(f'thief#{t}', thief(t)); add(f'thief-shut#{t}', thief_shut())
        add(f'spinner#{t}', spinner(t)); add(f'laundry#{t}', laundry(t)); add(f'iron#{t}', iron(t))
        add(f'fixer#{t}', fixer(t)); add(f'washer#{t}', washer(t))
        add(f'shot#{t}', shot(t)); add(f'shot-big#{t}', shot_big(t))
        add(f'keep-fan#{t}', stand_fan(t)); add(f'vine#{t}', vine(t)); add(f'clamp#{t}', clamp(t))
    for t in (0, 1, 2):
        add(f'yarn#{t}', yarn(t)); add(f'yarn-back#{t}', reflected(t))
        add(f'yarn-toy#{t}', recolor(yarn(t), {'T': 'P', 't': 'p', '2': 'W'}))
    for n, a in dict(teddy=teddy, ball=ball, lamp=lamp, plant=plant, radio=radio, quilt=quilt, pot=pot).items():
        add(f'keep-{n}', a())
    add('lid', lid(0))
    for i, c in enumerate((('P', 'p', 'p'), ('T', 't', 't'), ('L', 'l', 'l'))):
        add(f'mat-{i}', mat(*c))
    add('eaves-day', eaves(False)); add('eaves-night', eaves(True))
