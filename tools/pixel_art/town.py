"""로비 동네: 앞에서 본 거리. 집 스무 채가 옆으로 이어진다 (docs/UI_DESIGN_SYSTEM.md '동네 로비').

  python tools/pixel_art/town.py            assets/art/town_v16/ 굽기
  python tools/pixel_art/town.py --look P   확인용 합성 그림을 P에 저장

한 화면은 가로 135칸. 하늘(back)은 멈춰 있고, 마당(yard)과 집(house_N), 앞길(front)이 함께 옆으로 흐른다.
화면이 길수록 앞길을 집에서 더 떼어 마당을 넓힌다.
색은 (재질, 명암 0~3) 번호로 찍고 낮·밤 색표를 갈아 끼운다."""
import json
import math
import pathlib
import random
import sys

import numpy as np
from PIL import Image

from palette import COL, DAY, NIGHT, rgb
from sprites import S, chick, rows

OUT = pathlib.Path(__file__).resolve().parents[2] / 'assets/art/town_v16'
W, H = 135, 320
# 아래에서부터: 길 246~, 인도 232~246, 울타리 222, 마당 200~, 벽 172~202, 지붕 142~172. 고양이 발은 153.
YARD, WALL, EAVE, RIDGE, ROAD = 200, 203, 173, 143, 246
# 구운 그림의 맨 윗줄 (lib/ui/town_scene.dart와 맞춘다)
YARD_TOP, FRONT_TOP, HOUSE_TOP = 134, 214, 124

TOWN_DAY = {**DAY, **dict(
    grass=['4f9444', '74bc4c', '92d25c', 'bce67e'],
    leaf=['24604c', '358a50', '54ac54', '92d468'],
    far=['3f8f7c', '58a886', '74c092', '96d4a0'],
    roof=['8c3038', 'c44a40', 'e06a4a', 'f6966c'],
    roofb=['2f4a86', '4a70b4', '6a94d0', '9cc0ea'],
    roofg=['573a80', '7c5cac', '9c80cc', 'c4aee6'],
    roofy=['9c5a28', 'd8902c', 'f0b03c', 'fcd878'],
    rooft=['1f6a6c', '349490', '58b8a8', '94dcc8'],
    wall=['a87c68', 'e2c4a4', 'f8e6c8', 'fff6e2'],
    wood=['5a3430', '8c5438', 'b8784a', 'dca468'],
    path=['94808c', 'c8b4a4', 'e2d2b8', 'f4e8cc'],
    road=['62608c', '7c7aa6', '8c8ab4', 'c8c4dc'],
    fence=['8c7088', 'd4c0b4', 'f4e8d4', 'fffaec'],
    glass=['3c5a8c', '5c9cd4', '8cc8f0', 'd4f2fc'],
    water=['2c6cac', '4a9cd8', '78c4ec', 'd0f2fc'],
    pink=['a04a78', 'e07c9c', 'f8a8b4', 'ffd4d4'],
    toy=['9c3048', 'e0484c', 'f4b83c', 'fce088'],
    white=['8c8aa8', 'd4d0dc', 'f4f0ec', 'fffefa'],
    flat=['6a6a90', '9c9cb8', 'c0c0d4', 'e0e0ea'],
    fall=['8c4030', 'cc6c30', 'f09c3c', 'fccc68'],
    fallr=['7c2c3c', 'bc4440', 'e06850', 'f49878'],
)}
TOWN_NIGHT = {**NIGHT, **dict(
    grass=['12264c', '1a3a60', '224a70', '2f6484'],
    leaf=['0f2048', '1a3c64', '26527c', '3f7c9c'],
    far=['141c50', '1a2860', '22346c', '2c447c'],
    wall=['2c2658', '4a4280', '625a9c', '8078b8'],
    roof=['34184c', '5a2c64', '7a4078', 'a05c90'],
    white=['3a3c74', '6c6ca8', '9494c8', 'bcbce4'],
    roofy=['3c2450', '704a70', '906488', 'b488a4'],
)}
MATS = list(TOWN_DAY)


def table(night):
    pal = TOWN_NIGHT if night else TOWN_DAY
    base = [rgb(pal[m][t]) for m in MATS for t in range(4)]
    warm = rgb('ffa040')
    return np.array([base] + [[tuple(round(a + (b - a) * k) for a, b in zip(c, warm)) if night else c
                               for c in base] for k in (.22, .46)], np.uint8)


class T:
    """칸 하나가 단위 하나. 찍지 않은 칸은 비어 있다(-1)."""

    def __init__(s, w=W, h=H):
        s.w, s.h = w, h
        s.a = np.full((h, w), -1, np.int16)
        s.lit = np.zeros((h, w), np.int8)
        yy, xx = np.mgrid[0:h, 0:w]
        s.nx, s.ny, s.X, s.Y = xx, yy, xx + .5, yy + .5

    def box(s, x0, y0, x1, y1): return (s.X > x0) & (s.X < x1) & (s.Y > y0) & (s.Y < y1)
    def ell(s, x, y, rx, ry=None): return ((s.X - x) / rx) ** 2 + ((s.Y - y) / (ry or rx)) ** 2 <= 1

    def poly(s, *p):
        m = np.zeros((s.h, s.w), bool)
        for (x0, y0), (x1, y1) in zip(p, p[1:] + p[:1]):
            if y0 != y1:
                m ^= (s.Y >= min(y0, y1)) & (s.Y < max(y0, y1)) & (s.X < x0 + (s.Y - y0) * (x1 - x0) / (y1 - y0))
        return m

    def put(s, m, mat, t): s.a[m] = MATS.index(mat) * 4 + t
    def rect(s, x0, y0, x1, y1, mat, t): s.put(s.box(x0, y0, x1, y1), mat, t)

    def px(s, x, y, mat, t):
        if 0 <= x < s.w and 0 <= y < s.h:
            s.a[int(y), int(x)] = MATS.index(mat) * 4 + t

    def solid(s, m, mat, t, *layers, ink=0):
        """한 칸 외곽선을 두른 물건. layers: (조건, 명암)."""
        q = np.pad(m, 1)
        s.put(q[2:, 1:-1] | q[:-2, 1:-1] | q[1:-1, 2:] | q[1:-1, :-2] | m, mat, ink)
        s.put(m, mat, t)
        for c, v in layers:
            s.put(m & c, mat, v)

    def glow(s, x, y, rx, ry):
        s.lit[s.ell(x, y, rx, ry) & (((s.nx + s.ny) % 2 == 0) | s.ell(x, y, rx * .8, ry * .8))] = 1
        s.lit[s.ell(x, y, rx * .5, ry * .5)] = 2

    def stamp(s, x, y, art, mat, t):
        for j, r in enumerate(art):
            for i, c in enumerate(r):
                if c != '.':
                    s.px(x + i, y + j, mat, t if c == '#' else int(c))

    def render(s, night):
        im = np.zeros((s.h, s.w, 4), np.uint8)
        on = s.a >= 0
        im[on, :3] = table(night)[s.lit[on], s.a[on]]
        im[on, 3] = 255
        return im


# ---------------------------------------------------------------- 풀과 나무
def bush(g, x, y, rx, ry, seed, mat='leaf', flower=None):
    """잎 뭉치. 같은 seed면 어디에 찍어도 같은 모양(이웃 그림과 이어진다)."""
    r = random.Random(seed)
    m = g.ell(x, y, rx * .8, ry * .8)
    n = max(6, int((rx + ry) * .5))
    for i in range(n):
        a = i / n * math.tau + r.uniform(-.2, .2)
        m |= g.ell(x + math.cos(a) * rx * .66, y + math.sin(a) * ry * .6, rx * r.uniform(.3, .4), ry * r.uniform(.36, .46))
    g.solid(m, mat, 1)
    tufts = []
    for _ in range(int(rx * ry * .42)):
        a, d = r.uniform(0, math.tau), math.sqrt(r.random())
        u, v = math.cos(a) * d, math.sin(a) * d
        light = -.45 * u - .85 * v + r.uniform(-.2, .2)
        tufts.append((3 if light > .66 else 2 if light > .05 else 1, round(x + u * rx), round(y + v * ry)))
    for t, px, py in sorted(tufts):
        for j, row in enumerate(('.##.', '####', '.11.' if t > 1 else '.##.')):
            for i, c in enumerate(row):
                qx, qy = px + i - 2, py + j - 1
                if c != '.' and 0 <= qx < g.w and 0 <= qy < g.h and m[qy, qx]:
                    g.px(qx, qy, mat, t if c == '#' else 1)
    if flower:
        for _ in range(max(3, int(rx * .7))):
            a, d = r.uniform(0, math.tau), r.uniform(0, .75)
            px, py = round(x + math.cos(a) * d * rx), round(y + math.sin(a) * d * ry)
            for q in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                g.px(px + q[0], py + q[1], flower, 3 if q != (0, 1) else 2)
            g.px(px, py, 'toy', 2)


def grass(g, x0, y0, x1, y1, seed):
    g.rect(x0, y0, x1, y1, 'grass', 1)
    r = random.Random(seed)
    for _ in range(7):
        g.put(g.ell(r.uniform(x0, x1), r.uniform(y0 + 4, y1), r.uniform(12, 26), r.uniform(3, 6)) & g.box(x0, y0, x1, y1), 'grass', 2)
    for _ in range(int((x1 - x0) * (y1 - y0) / 95)):
        x, y = r.randrange(int(x0) + 2, int(x1) - 3), r.randrange(int(y0) + 1, int(y1) - 2)
        k = r.random()
        if k < .3:
            g.stamp(x, y, ('.#.', '#.#', '.#.'), 'white', 3); g.px(x + 1, y + 1, 'toy', 2)
        else:
            g.stamp(x, y, ('#.#', '.#.'), 'grass', 3 if k < .7 else 0)


# ---------------------------------------------------------------- 하늘과 언덕 (멈춰 있음)
def back(autumn):
    """하늘 아래의 언덕. 하늘은 불투명한 색 띠로 따로 칠한다."""
    g = T()
    leaf = 'fall' if autumn else 'leaf'
    X = g.X
    far = 118 + 7 * np.sin(X * .035 + .6) + 3 * np.sin(X * .11)
    g.put(g.Y > far, 'far', 2); g.put(g.Y > far + 3, 'far', 1)
    r = random.Random(5)
    for i in range(26):
        x = i * 5.6 - 3
        y = 118 + 7 * math.sin(x * .035 + .6) + 3 * math.sin(x * .11)
        g.put(g.ell(x, y + 2, r.uniform(3.6, 6), r.uniform(3, 5)), 'far', 2)
        g.put(g.ell(x - 1, y + 1, 2.4, 1.6), 'far', 3)
    # 언덕 위 다음 집으로 올라가는 길
    hill = g.ell(118, 172, 58, 50)
    g.put(hill, 'grass', 1); g.put(hill & ~g.ell(119, 175, 58, 50), 'grass', 3)
    for i in range(40):
        t = i / 39
        x, y = 119 - 9 * math.sin(t * 5.2) - t * 6, 127 + t * 50
        g.put(g.ell(x, y, 1.6 + t * 4, 1.6 + t), 'path', 1)
        g.put(g.ell(x - .4, y, 1 + t * 3.4, 1.2 + t), 'path', 2)
    for i, (x, y, k) in enumerate(((98, 133, 5), (104, 142, 6), (132, 137, 7), (89, 142, 6))):
        bush(g, x, y, k + 1, k, 40 + i, leaf)
    for i, x in enumerate(range(0, 100, 13)):
        bush(g, x, 152 + (i * 5) % 7, 11, 12, 60 + i, leaf)
    for i, x in enumerate(range(6, 140, 15)):
        bush(g, x, 170, 11, 10, 80 + i, leaf)
    return g


def sky(night):
    s = S(W, H)
    if night:
        bands = ((0, '0'), (52, '3'), (92, '4'), (112, '5'), (126, '6'))
    else:
        bands = ()
    im = np.zeros((H, W, 4), np.uint8); im[..., 3] = 255
    day = [(0, '4aa4f0'), (56, '5cb4f6'), (88, '78c8fa'), (108, '9cdcfc'), (122, 'c4effc')]
    src = [(y, COL[c]) for y, c in bands] if night else [(y, rgb(c)) for y, c in day]
    for i, (y, c) in enumerate(src):
        im[y:, :, :3] = c
        if i:                                                    # 띠가 만나는 줄은 바둑무늬로 한 번 섞는다
            im[y - 1, ::2, :3] = c; im[y - 3, ::4, :3] = c
    if night:
        r = random.Random(3)
        for _ in range(70):
            x, y = r.randrange(W), r.randrange(0, 118)
            im[y, x, :3] = COL['W' if r.random() < .3 else '9']
        m = (s.ell(22, 62, 9) & ~s.ell(27, 59, 8))
        im[m, :3] = COL['2']
        for x, y in ((60, 34), (112, 60), (84, 78)):
            for q in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                im[y + q[1], x + q[0], :3] = COL['2']
    return im


def cloud(k, night):
    w, h = ((44, 15), (30, 11))[k]
    g = T(w, h)
    if k == 0:
        m = g.ell(12, 10, 10, 5) | g.ell(21, 7, 9, 7) | g.ell(32, 9, 10, 6)
    else:
        m = g.ell(8, 7, 7, 4) | g.ell(15, 5, 7, 5) | g.ell(22, 7, 7, 4)
    m &= g.Y < h - 1
    g.put(m, 'white', 3); g.put(m & (g.Y > h - 5), 'white', 2); g.put(m & (g.Y > h - 3), 'white', 1)
    im = g.render(night)
    if night:
        im[m, :3] = COL['6']; im[m & (g.Y > h - 4), :3] = COL['5']
    return im


def far_house(lit, night):
    """언덕 위 다음 집: 아직 못 가면 불이 꺼져 있다."""
    g = T(27, 23)
    if lit:
        r, w, d = 'roof', 'wall', 'glass'
    else:
        r = w = 'flat'; d = 'tramp'
    g.solid(g.box(4, 11, 23, 21), w, 2 if lit else 0, (g.X > 18, 1 if lit else 0))
    g.solid(g.box(18, 1, 21, 7), w, 1)
    g.solid(g.poly((7, 3), (20, 3), (26, 12), (1, 12)), r, 2 if lit else 1, (g.ny % 3 == 0, 1 if lit else 0))
    for x in (6, 17):
        g.rect(x, 13, x + 4, 17, d, 2 if lit else 0); g.rect(x + 1, 13, x + 2, 17, 'wood', 0)
    g.rect(11, 14, 15, 21, 'wood', 1 if lit else 0)
    return g.render(night)


# ---------------------------------------------------------------- 거리 (좌우로 이어짐)
def yard(autumn):
    """집 뒤 산울타리와 잔디 마당."""
    g = T()
    leaf, second = ('fall', 'fallr') if autumn else ('leaf', 'leaf')
    for x in range(-4, W + 12, 14):
        bush(g, x, 186, 11, 15, 7 + (x + 4) % 126, leaf)
    grass(g, 0, YARD - 3, W, 262, 9)
    for i in range(8):                                           # 현관 앞 디딤돌
        x, w, y = 58 + (i % 2) - i % 3, 17 + i % 3, 206 + i * 7
        g.solid(g.box(x, y, x + w, y + 4), 'path', 2, (g.Y < y + 1, 3), ink=1)
    for q in (0, W):                                             # 집 사이의 큰 나무
        g.solid(g.box(q - 3, 178, q + 3, 210), 'wood', 1, (g.X < q - 1, 2))
        bush(g, q, 160, 15, 24, 21, second)
        bush(g, q, 207, 12, 8, 22, leaf, 'pink')
    return g


def front(autumn):
    """하얀 울타리(가운데는 열려 있다), 인도, 차도."""
    g = T()
    leaf = 'fall' if autumn else 'leaf'
    for a, b in ((0, 52), (82, W)):
        g.rect(a, 224, b, 226, 'fence', 1); g.rect(a, 230, b, 232, 'fence', 1)
        for x in range(a + 1, b - 3, 6):
            g.solid(g.box(x, 220, x + 4, 234) | g.box(x + 1, 219, x + 3, 220), 'fence', 2, (g.X < x + 1, 3), (g.Y > 232, 1))
    for x in (49, 80):
        g.solid(g.box(x, 215, x + 6, 235), 'fence', 2, (g.X < x + 2, 3), (g.Y < 217, 3))
    g.rect(0, 235, W, ROAD, 'path', 2)
    for j, y in enumerate((235, 240)):
        g.rect(0, y, W, y + 1, 'path', 3)
        for x in range(j * 5, W, 9):
            g.rect(x, y, x + 1, y + 5, 'path', 1)
    g.rect(0, ROAD - 1, W, ROAD + 1, 'path', 1); g.rect(0, ROAD + 1, W, ROAD + 2, 'path', 0)
    g.rect(0, ROAD + 2, W, H, 'road', 1)
    r = random.Random(4)
    for _ in range(60):
        x, y = r.randrange(2, W - 4), r.randrange(ROAD + 4, H - 1)
        g.stamp(x, y, ('##',), 'road', r.choice((0, 2)))
    for q in (0, W):                                             # 길가 꽃덤불
        bush(g, q, 241, 15, 9, 33, leaf, 'white')
    return g


# ---------------------------------------------------------------- 집
def tiles(g, m, mat, t):
    """앞에서 본 기와: 네 줄마다 골, 벽돌처럼 엇갈린 이음."""
    g.solid(m, mat, t)
    row = (g.ny - RIDGE) // 5
    g.put(m & ((g.ny - RIDGE) % 5 == 4), mat, t - 1)
    g.put(m & ((g.nx + row * 4) % 9 == 0) & ((g.ny - RIDGE) % 5 != 4), mat, t - 1)
    g.put(m & ((g.ny - RIDGE) % 5 == 0) & ((g.nx + row * 4) % 9 != 0) & ((g.nx * 7 + row * 5) % 4 == 0), mat, min(t + 1, 3))


def window(g, x, y, w=13, h=12, box=None):
    g.solid(g.box(x, y, x + w, y + h), 'wood', 1)
    g.rect(x + 1, y + 1, x + w - 1, y + h - 1, 'glass', 2)
    g.rect(x + 1, y + 1, x + w - 1, y + 3, 'glass', 3)
    g.rect(x + w // 2, y, x + w // 2 + 1, y + h, 'wood', 1); g.rect(x, y + 5, x + w, y + 6, 'wood', 1)
    g.rect(x - 1, y - 1, x + w + 1, y + 1, 'wood', 2)
    g.glow(x + w / 2, y + h / 2, w * .8, h * .8)
    if box:
        g.solid(g.box(x - 1, y + h, x + w + 1, y + h + 4), 'wood', 2)
        bush(g, x + w / 2, y + h - 1, w * .55, 3.6, x, 'leaf', box)


def door(g, x, y, mat='wood', glass=False):
    """(x, y)는 문 아래 가운데."""
    g.solid(g.box(x - 7, y - 21, x + 7, y), 'wood', 0)
    g.rect(x - 6, y - 20, x + 6, y, mat, 2)
    if glass:
        g.rect(x - 5, y - 19, x + 5, y - 2, 'glass', 2); g.rect(x - 5, y - 19, x + 5, y - 15, 'glass', 3); g.rect(x, y - 20, x + 1, y, mat, 1)
    else:
        for i in (-3, 1, 4):
            g.rect(x + i, y - 20, x + i + 1, y, mat, 1)
    g.rect(x + 3, y - 10, x + 5, y - 8, 'toy', 3)
    g.solid(g.box(x - 10, y, x + 10, y + 3), 'path', 2, (g.Y < y + 1, 3), ink=1)
    g.glow(x, y + 6, 19, 9)


def cottage(g, mat, x0=16, x1=119, second=None, dormer=True, flowers='pink', dmat='wood', side=1):
    """박공 현관이 있는 살림집."""
    second = second or mat
    g.solid(g.box(x0 + 5, EAVE - 2, x1 - 5, WALL), 'wall', 2, (g.X > x1 - 13, 1), (g.Y < EAVE + 3, 1), (g.Y > WALL - 3, 1))
    for x, y in ((x0 + 9, 196), (x1 - 21, 178), (x0 + 24, 178), (x1 - 16, 197)):
        g.rect(x, y, x + 4, y + 1, 'wall', 1)
    if side:                                                     # 굴뚝
        cx = x1 - 18 if side > 0 else x0 + 12
        g.solid(g.box(cx, 128, cx + 9, 152), 'wall', 2, (g.X > cx + 6, 1)); g.solid(g.box(cx - 1, 126, cx + 10, 130), 'wall', 3)
    tiles(g, g.poly((x0 + 9, RIDGE), (x1 - 9, RIDGE), (x1 + 3, EAVE), (x0 - 3, EAVE)), mat, 2)
    g.rect(x0 + 9, RIDGE, x1 - 9, RIDGE + 2, mat, 3)
    g.rect(x0 - 3, EAVE - 2, x1 + 3, EAVE, mat, 1)
    window(g, x0 + 12, 180, 14, 12, flowers); window(g, x1 - 26, 180, 14, 12, flowers)
    if dormer:
        a = x1 - 31
        g.solid(g.box(a, 156, a + 17, 169), 'wall', 2, (g.X > a + 14, 1)); window(g, a + 4, 158, 9, 9)
        roofline(g, a + 8.5, 147, 13, 10, second)
    # 현관
    g.solid(g.poly((67, 151), (88, 172), (88, WALL), (46, WALL), (46, 172)), 'wall', 3, (g.X > 84, 1), (g.Y > WALL - 2, 1))
    g.solid(g.box(64, 160, 70, 168), 'wood', 0); g.rect(65, 161, 69, 167, 'glass', 2)
    roofline(g, 67, 147, 27, 26, second)
    door(g, 67, WALL, dmat)
    for x in (52, 80):
        g.solid(g.box(x, 184, x + 3, 189), 'toy', 3); g.glow(x + 1.5, 187, 7, 8)


def roofline(g, x, top, rx, ry, mat):
    """박공 지붕의 두 처마."""
    for q in (-1, 1):
        m = g.poly((x, top), (x + q * rx, top + ry), (x + q * rx, top + ry + 5), (x, top + 5))
        tone = 3 if q < 0 else 2
        g.solid(m, mat, tone, (((g.X - x) * q).astype(int) % 5 == 0, tone - 1))
        g.put(m & (abs(g.Y - top - 5 - abs(g.X - x) * ry / rx) < 1.2), mat, 1)


def shop(g, sign, awning, wall='wall', x0=14, x1=121, icon=None, two=None, garage=False):
    """평지붕 가게: 간판, 줄무늬 차양, 넓은 유리창."""
    g.solid(g.box(x0, 147, x1, WALL), wall, 2, (g.X > x1 - 7, 1), (g.Y > WALL - 3, 1))
    g.solid(g.box(x0 - 2, 144, x1 + 2, 150), 'flat', 2, (g.Y < 146, 3), (g.Y > 148, 1))
    g.solid(g.box(x0 + 8, 153, x1 - 8, 166), sign, 1, (g.Y < 154.5, 2))
    if icon:
        art, mat, t = icon
        for x in (x0 + 16, 67.5, x1 - 16):
            g.stamp(round(x - len(art[0]) / 2), 160 - len(art) // 2, art, mat, t)
    if garage:
        for x in (20, 84):
            g.solid(g.box(x, 176, x + 31, WALL), 'flat', 2, (g.ny % 4 == 0, 1)); g.rect(x + 3, 180, x + 28, 184, 'glass', 2); g.glow(x + 15, 182, 15, 7)
    else:
        for x in (x0 + 7, 84):
            g.solid(g.box(x, 176, x + 30, WALL - 4), 'wood', 1); g.rect(x + 1, 177, x + 29, WALL - 5, 'glass', 2)
            g.put(g.box(x + 1, 177, x + 29, WALL - 5) & (((g.X - x) + (g.Y - 176)) % 19 < 4), 'glass', 3)
            g.rect(x + 14, 177, x + 15, WALL - 5, 'wood', 1); g.glow(x + 15, 188, 19, 15)
    for i, x in enumerate(range(x0 - 1, x1 - 2, 6)):
        c = awning[i % 2]
        m = g.poly((x, 168), (x + 6, 168), (x + 6, 176), (x, 176)) | g.ell(x + 3, 176, 3, 2.6)
        g.put(m, c, 2 if c == 'white' else 1); g.put(m & (g.Y < 170), c, 3 if c == 'white' else 2)
    g.rect(x0 - 1, 167, x1 + 1, 168, awning[0], 0)
    door(g, 67, WALL, 'wood', True)


# ---------------------------------------------------------------- 마당 물건 (y는 바닥)
def p_pots(g, x, y, mat='wood'):
    for a, h, w in ((-11, 11, 5), (0, 14, 6), (11, 9, 5)):
        g.solid(g.ell(x + a, y - h / 2, w, h / 2), mat, 1, (g.X < x + a - 1, 2)); g.solid(g.box(x + a - w + 1, y - h - 2, x + a + w - 1, y - h + 1), mat, 2)


def p_laundry(g, x, y):
    for q in (-15, 14):
        g.solid(g.box(x + q, y - 23, x + q + 2, y), 'wood', 2)
    g.rect(x - 13, y - 21, x + 14, y - 20, 'white', 1)
    for a, w, h, m, t in ((-12, 7, 13, 'white', 3), (-3, 7, 10, 'pink', 2), (6, 7, 14, 'water', 2)):
        g.solid(g.box(x + a, y - 20, x + a + w, y - 20 + h), m, t, (g.Y > y - 23 + h, t - 1), ink=1)


def p_table(g, x, y, mat='pink'):
    g.solid(g.poly((x, y - 25), (x + 15, y - 17), (x - 15, y - 17)), mat, 2, (((g.X - x + 30).astype(int) // 5) % 2 == 0, 3), ink=0)
    g.rect(x, y - 17, x + 1, y - 8, 'wood', 1)
    g.solid(g.box(x - 9, y - 9, x + 9, y - 7), 'wood', 3); g.solid(g.box(x - 1, y - 7, x + 2, y), 'wood', 1)
    for q in (-13, 10):
        g.solid(g.box(x + q, y - 5, x + q + 4, y - 3), 'wood', 2); g.rect(x + q, y - 3, x + q + 1, y, 'wood', 0); g.rect(x + q + 3, y - 3, x + q + 4, y, 'wood', 0)


def p_drums(g, x, y):
    for a, b, r, m in ((-9, -13, 4, 'water'), (9, -13, 4, 'water')):
        g.solid(g.box(x + a - r, y + b, x + a + r, y + b + 6), m, 2, (g.Y < y + b + 1.5, 3))
    g.solid(g.ell(x, y - 7, 8), 'toy', 1); g.put(g.ell(x, y - 7, 6), 'white', 3); g.put(g.ell(x, y - 7, 2), 'toy', 2)
    for q in (-1, 1):
        g.rect(x + q * 14, y - 19, x + q * 14 + 1, y, 'tramp', 1); g.solid(g.box(x + q * 14 - 5, y - 21, x + q * 14 + 6, y - 19), 'toy', 3)


def p_tower(g, x, y):
    g.solid(g.box(x - 2, y - 24, x + 2, y - 3), 'path', 3, (g.ny % 2 == 0, 1))
    g.solid(g.box(x - 11, y - 3, x + 11, y), 'pink', 2)
    g.solid(g.box(x - 11, y - 15, x + 3, y - 12), 'pink', 2); g.solid(g.box(x - 3, y - 27, x + 10, y - 23), 'pink', 2, (g.Y < y - 26, 3))
    g.rect(x + 8, y - 22, x + 9, y - 15, 'white', 1); g.solid(g.ell(x + 8.5, y - 13, 2), 'toy', 2)


def p_flowers(g, x, y):
    for j in (1, 0):
        yy = y - j * 9
        g.solid(g.box(x - 15, yy - 5, x + 15, yy), 'wood', 2, (g.Y > yy - 2, 1))
        for i, m in enumerate(('pink', 'toy', 'white', 'pink', 'toy')):
            bush(g, x - 12 + i * 6, yy - 7, 3.4, 3.4, i + j * 9, 'leaf'); g.put(g.ell(x - 12 + i * 6, yy - 9, 2.2, 1.8), m, 3); g.px(x - 12 + i * 6, yy - 9, 'toy', 1)


def p_pond(g, x, y):
    g.solid(g.ell(x, y - 6, 17, 7), 'path', 1, (g.Y < y - 8, 3)); g.put(g.ell(x, y - 6, 14, 5), 'water', 1); g.put(g.ell(x - 2, y - 7, 10, 3), 'water', 2)
    g.stamp(x - 7, y - 7, ('##.#', '####'), 'toy', 1); g.stamp(x + 2, y - 5, ('#.##', '####'), 'white', 3); g.put(g.ell(x + 7, y - 8, 3, 1.4), 'leaf', 3)


def p_beds(g, x, y, crop='toy'):
    for j in (2, 1, 0):
        yy = y - j * 7
        g.solid(g.box(x - 16, yy - 4, x + 16, yy), 'wood', 1, (g.Y < yy - 3, 2))
        for i in range(5):
            a = x - 13 + i * 6
            g.solid(g.ell(a + 1, yy - 6, 2.6, 2.6), 'leaf', 2); g.put(g.box(a, yy - 6, a + 2, yy - 4), crop, 1 if (i + j) % 2 else 2)


def p_car(g, x, y, mat='water', camper=False, light=False):
    if camper:
        g.solid(g.box(x - 18, y - 24, x + 15, y - 3), 'white', 3, (g.Y > y - 12, 2), (g.box(x - 18, y - 12, x + 15, y - 9), 1)); g.rect(x - 18, y - 12, x + 15, y - 9, mat, 2)
        g.solid(g.box(x - 13, y - 20, x - 3, y - 14), 'glass', 2, (g.Y < y - 18, 3)); g.solid(g.box(x + 2, y - 20, x + 9, y - 4), 'wood', 2)
    else:
        g.solid(g.poly((x - 9, y - 16), (x + 7, y - 16), (x + 11, y - 9), (x - 12, y - 9)), mat, 2)
        g.rect(x - 8, y - 15, x - 2, y - 10, 'glass', 3); g.rect(x, y - 15, x + 6, y - 10, 'glass', 2)
        g.solid(g.box(x - 17, y - 10, x + 17, y - 3), mat, 2, (g.Y < y - 8, 3), (g.Y > y - 5, 1))
        g.rect(x + 14, y - 8, x + 17, y - 6, 'toy', 3)
        if light:
            g.solid(g.box(x - 5, y - 19, x + 3, y - 17), 'toy', 1, (g.X > x - 1, 2))
    for q in (-10, 9):
        g.solid(g.ell(x + q, y - 3, 3.6), 'tramp', 0); g.put(g.ell(x + q, y - 3, 1.4), 'white', 2)


def p_slide(g, x, y):
    g.solid(g.box(x - 13, y - 22, x - 5, y), 'toy', 2, (g.ny % 4 == 0, 1)); g.solid(g.poly((x - 15, y - 23), (x - 9, y - 29), (x - 3, y - 23)), 'water', 2)
    g.solid(g.poly((x - 5, y - 19), (x + 1, y - 19), (x + 15, y - 3), (x + 15, y), (x + 9, y), (x - 5, y - 14)), 'toy', 1, (g.Y < y - 14 + (g.X - x), 2))


def p_crates(g, x, y, fill='toy'):
    for a, b in ((-9, 0), (7, 0), (-1, -11)):
        g.solid(g.box(x + a - 7, y + b - 9, x + a + 7, y + b), 'wood', 2, (g.ny % 4 == 0, 1)); g.solid(g.ell(x + a, y + b - 10, 6, 2.4), fill, 2, (g.nx % 4 == 0, 3))


def p_bag(g, x, y):
    g.rect(x + 1, y - 29, x + 2, y - 20, 'white', 1); g.solid(g.box(x + 1, y - 31, x + 14, y - 29), 'wood', 1); g.solid(g.box(x + 12, y - 31, x + 14, y), 'wood', 1)
    g.solid(g.ell(x + 1.5, y - 12, 5.6, 9), 'toy', 1, (g.X < x, 2)); g.rect(x - 4, y - 13, x + 7, y - 11, 'white', 3)
    g.solid(g.box(x - 16, y - 3, x - 5, y), 'water', 2)


def p_books(g, x, y):
    g.solid(g.box(x - 15, y - 21, x + 15, y), 'wood', 1)
    for j in (0, 1):
        g.rect(x - 13, y - 19 + j * 10, x + 13, y - 11 + j * 10, 'wood', 0)
        for i in range(8):
            h = 6 + (i * 5 + j) % 3
            g.rect(x - 13 + i * 3.2, y - 11 + j * 10 - h, x - 10.6 + i * 3.2, y - 11 + j * 10, ('toy', 'water', 'pink', 'roofy', 'leaf')[(i + j) % 5], 2)


def p_bone(g, x, y):
    g.solid(g.box(x - 1, y - 12, x + 1, y), 'wood', 1); g.solid(g.box(x - 13, y - 25, x + 13, y - 11), 'white', 3, (g.Y > y - 13, 2))
    g.stamp(x - 5, y - 21, ('##...##', '#######', '#######', '##...##'), 'rooft', 1)


CROSS = ('..###..', '..###..', '#######', '#######', '#######', '..###..', '..###..')
BREAD = ('.#####.', '#3#3#3#', '#######', '.#####.')
FISH = ('#..###.', '.###1##', '.######', '#..###.')
STAR = ('...#...', '..###..', '#######', '.#####.', '.##.##.')
FLAME = ('..#..', '.##..', '.####', '##3##', '.###.')
BUBBLE = ('.###..', '#3..#.', '#...#.', '.###.#', '.....#')
PAW = ('.#.#.', '#...#', '.###.', '#####', '##.##')


def house(i):
    g = T()
    L, R_, y = 33, 105, 216
    if i == 0: cottage(g, 'roof')
    elif i == 1: cottage(g, 'roofb', dormer=False, side=-1, flowers=None); p_pots(g, L, y); p_crates(g, R_, y, 'fall')
    elif i == 2:
        shop(g, 'roofy', ('roofb', 'white'), icon=(FISH, 'white', 3)); p_laundry(g, L, y); p_table(g, R_, y, 'water')
    elif i == 3: cottage(g, 'roofb', second='roof', flowers='white'); p_car(g, L, y, 'toy'); p_slide(g, R_, y)
    elif i == 4: shop(g, 'wood', ('toy', 'white'), icon=(BREAD, 'toy', 2)); p_table(g, L, y, 'toy'); p_crates(g, R_, y, 'roofy')
    elif i == 5: cottage(g, 'roof', second='rooft', flowers='pink', dmat='leaf'); p_flowers(g, L, y); p_flowers(g, R_, y)
    elif i == 6: cottage(g, 'roofg', flowers=None); p_drums(g, L + 1, y); p_crates(g, R_, y, 'tramp')
    elif i == 7: cottage(g, 'rooft', dormer=False, flowers='white'); p_pond(g, L, y); p_pots(g, R_, y)
    elif i == 8: shop(g, 'roofb', ('roofb', 'white'), icon=(STAR, 'toy', 3)); p_car(g, L, y, 'water', light=True); p_flowers(g, R_, y)
    elif i == 9: cottage(g, 'roofy', flowers='pink', side=-1); p_tower(g, L, y); p_beds(g, R_, y, 'pink')
    elif i == 10: shop(g, 'leaf', ('leaf', 'white'), icon=(('#.#..#', '####.#', '..####'), 'white', 3)); p_table(g, L, y, 'leaf'); p_crates(g, R_, y, 'water')
    elif i == 11: shop(g, 'rooft', ('rooft', 'white'), icon=(CROSS, 'white', 3)); p_bone(g, L, y); p_flowers(g, R_, y)
    elif i == 12: cottage(g, 'roofb', dormer=False, second='toy', flowers=None); p_bag(g, L, y); p_pots(g, R_, y, 'tramp')
    elif i == 13: shop(g, 'water', ('water', 'white'), icon=(BUBBLE, 'white', 3)); p_laundry(g, L, y); p_laundry(g, R_, y)
    elif i == 14: cottage(g, 'roofy', second='roofb', flowers='white', dmat='toy'); p_slide(g, L, y); p_crates(g, R_, y, 'pink')
    elif i == 15: cottage(g, 'roof', flowers=None, dormer=False); p_car(g, L, y, 'toy', camper=True); p_table(g, R_, y, 'toy')
    elif i == 16: cottage(g, 'roof', flowers='white', side=-1); p_beds(g, L, y); p_beds(g, R_, y, 'pink')
    elif i == 17: shop(g, 'roofy', ('rooft', 'rooft'), icon=(('##.##', '##.##', '##.##', '#####'), 'white', 3)); p_books(g, L, y); p_table(g, R_, y, 'rooft')
    elif i == 18: shop(g, 'roof', ('roof', 'roof'), icon=(FLAME, 'toy', 2), garage=True); p_car(g, L, y, 'toy', light=True); p_crates(g, R_, y, 'toy')
    else: shop(g, 'pink', ('pink', 'white'), icon=(PAW, 'white', 3)); p_tower(g, L, y); p_table(g, R_, y, 'pink')
    if i:                                                        # 물건 밑 그림자
        base = T()
        for x in (L, R_):
            base.put(base.ell(x, y, 17, 2.6), 'grass', 0)
        m = (g.a < 0) & (base.a >= 0)
        g.a[m] = base.a[m]
    return g


# ---------------------------------------------------------------- 작은 그림들
def perch(hull):
    """지붕 위 상자에서 머리를 내민 기체."""
    import scenes
    s = S(48, 46, 24, 46)
    for q in (-1, 1):
        s.part(s.poly((q * 17, -17), (q * 21, -17), (q * 24, -10), (q * 18, -11)), 'G', (s.X * q > 21, 'g'))
    s.part(s.box(-18, -18, 18, -12), 'g')
    ship = scenes.ship(hull)[:32]
    s.win(0, -46 + ship.shape[0] / 2, ship)
    s.part(s.box(-19, -15, 19, -1), 'G', (s.Y < -13, 'Y'), (s.X > 14, 'g'), (s.Y > -3, 'g'))
    s.win(-2, -7, 'd___d dd_dd ddddd ddddd _ddd_')
    s.part(s.box(9, -10, 14, -9), 'd', ink=False); s.part(s.box(9, -7, 14, -6), 'd', ink=False)
    return s.a


def bigstar(on):
    """결과 화면의 큰 별. 못 지킨 자리는 어두운 별."""
    s = S(27, 26, 13.5, 14)
    tip = [(math.sin(i * math.pi / 5) * r, -math.cos(i * math.pi / 5) * r) for i in range(10) for r in [(12.4, 6.2)[i % 2]]]
    m = s.poly(*tip)
    if on:
        s.part(m, 'T', (s.X + s.Y * .5 > 4.5, 't'), (s.ell(-2.6, -2.4, 3.4, 4.2), '2'), (s.ell(-3, -3.4, 1.4, 2), 'W'))
    else:
        s.part(m, 'q', (s.X + s.Y * .5 > 4.5, 'K'))
    return s.a


def hide(hull, nap=False):
    """졌을 때: 고양이는 상자 속에 숨어 귀와 눈만 내민다. nap이면 눈을 감고 잔다."""
    fur, dark, inner = (('D', 'd', 'P'), ('n', 'N', 'P'), ('q', 'K', 'p'))[hull]
    s = S(48, 46, 24, 46)
    for q in (-1, 1):
        s.part(s.poly((q * 17, -17), (q * 21, -17), (q * 24, -10), (q * 18, -11)), 'G', (s.X * q > 21, 'g'))
    s.part(s.box(-18, -18, 18, -12), 'g')
    for q in (-1, 1):
        s.part(s.poly((q * 3, -25), (q * 9, -33), (q * 11, -22)), fur, (s.poly((q * 6, -25), (q * 8.6, -29.6), (q * 9.4, -24)), inner))
    s.part(s.ell(0, -17, 12, 9.4, 2.4) & (s.Y < -14), fur, (s.X > 7, dark))
    for q in (-1, 0, 1):
        s.part(s.box(q * 4 - 1, -26, q * 4 + 1, -23), dark, ink=False)
    for q in (-1, 1):
        if nap:
            s.win(q * 5, -18, 'c___c _ccc_'.replace('c', 'P' if hull == 2 else 'K'))
        else:
            s.part(s.ell(q * 5, -18.4, 2.8, 2.8), 'W', (s.box(q * 5 - 1, -20, q * 5 + 1, -16), 'K'), ink=False)
    if nap:
        s.win(15, -36, 'WWWW __W_ _W__ WWWW'); s.win(20, -43, 'WWW _W_ WWW')
    s.part(s.box(-19, -15, 19, -1), 'G', (s.Y < -13, 'Y'), (s.X > 14, 'g'), (s.Y > -3, 'g'))
    s.win(-2, -7, 'd___d dd_dd ddddd ddddd _ddd_')
    return s.a


def life(on):
    """고양이 목숨 하나. 잃은 자리는 빈 자국만 남는다."""
    a = rows('__KKK_KKK__ _KRRRKRRRK_ KRHHRRRRRrK KRHRRRRRRrK KRRRRRRRRrK _KRRRRRRrK_ __KRRRRrK__ ___KRRrK___ ____KrK____ _____K_____')
    if not on:
        for c, d in zip('RHr', 'qqN'):
            a[a == c] = d
    return a


def stamp(k):
    """발도장: 0 빈 자리, 1 찍힌 것, 2 이제 찍을 수 있는 자리."""
    s = S(23, 22, 11.5, 11)
    c, d = (('g', 'g'), ('R', 'r'), ('T', 't'))[k]
    pads = [(-7.5, -1.5, 2.5, 3), (-2.8, -6, 2.4, 3), (2.8, -6, 2.4, 3), (7.5, -1.5, 2.5, 3)]
    whole = s.ell(0, 4.4, 5.8, 4.4)
    for x, y, a, b in pads:
        whole |= s.ell(x, y, a, b)
    if k == 0:
        inner = s.ell(0, 4.4, 4.6, 3.2)
        for x, y, a, b in pads:
            inner |= s.ell(x, y, a - 1.1, b - 1.1)
        whole &= ~inner
        s.part(whole, c, ink=False)
    else:
        s.part(whole, c, (s.X * .4 + s.Y > 6, d), ink=k == 2)
        if k == 1:
            for x, y in ((-3, 3), (2, 6), (5, 3), (-7, -2), (3, -7)):
                s.part(s.box(x, y, x + 1, y + 1), 'H', ink=False)
    return s.a


def note(k):
    """부탁 쪽지에 붙는 작은 그림: 0 졸개, 1 대장, 2 실뭉치, 3 밤, 4 상자, 5 합체."""
    s = S(19, 18, 9, 9)
    if k < 2:
        s.part(s.ell(0, 1, 7.4, 6.4), 'r' if k else 'W', (s.Y > 4, 'B' if k else 'e'), (s.Y < -3, 'R' if k else 'W'))
        s.part(s.box(-6, 3, 6, 4), 'K' if k else 'g', ink=False)
        for x in (-3, 2):
            s.part(s.box(x, -1, x + 1, 1), 'W' if k else 'K', ink=False)
        if k:
            s.win(0, -6, 'Y___Y___Y YY_YYY_YY YYYYYYYYY')
    elif k == 2:
        s.part(s.ell(0, 0, 7, 7), 'R', (s.X + s.Y > 5, 'r'), (s.X + s.Y < -6, 'H'))
        for d in (-4, 0, 4):
            s.part((abs(s.X - s.Y * .6 - d) < .6) & s.ell(0, 0, 6, 6), 'r', ink=False)
        s.part(s.box(5, 6, 8, 7), 'R', ink=False)
    elif k == 3:
        s.part(s.ell(0, 0, 7, 7) & ~s.ell(4, -2.4, 5.6, 5.6), 'Y', (s.X < -5, 'T'))
        s.win(5, -3, '_W_ WWW _W_')
    elif k == 4:
        s.part(s.box(-7, -2, 7, 7), 'G', (s.Y > 5, 'g'), (s.X > 4, 'g'))
        s.part(s.box(-8, -6, 8, -2), 'G', (s.Y < -4, 'Y'))
        s.part(s.box(-1, -6, 1, 7), 'W', ink=False)
    else:
        for x, y in ((-5, 4), (5, 4), (0, -4)):
            s.part(s.box(x - 3, y - 3, x + 3, y + 2), 'T', (s.Y > y, 't'))
            s.part(s.box(x - 1, y - 1, x, y), 'W', ink=False)
    return s.a


def cheep(t):                                                    # 울타리에서 조는 병아리
    s = S(17, 13, 8.5, 8)
    s.part(s.ell(0, 0, 7, 4.4) | s.ell(-2, -2.4 + t, 4.6, 4), '1', (s.Y < -3 + t, '2'), (s.Y > 2, 'Y'))
    s.win(-4, -2 + t, 'K_K_K _K___'); s.part(s.box(-7, -1 + t, -4, 1 + t), 'D', ink=False)
    s.win(3, 1, 'YYY_ _YYY')
    s.win(0, 4.4, 'D__D')
    return s.a


def courier(t):                                                  # 상자를 나르는 병아리
    s = S(23, 18, 9, 10)
    s.part(s.ell(-1, 0, 6, 5.6) | s.ell(1, -4, 4.6, 4.4), '1', (s.X + s.Y < -6, '2'), (s.Y > 3, 'Y'))
    s.win(3, -5, 'K'); s.part(s.box(5, -4, 8, -2), 'D', ink=False)
    s.part(s.box(-7, -1, -2, 4), 'R', (s.Y > 2, 'r'))
    s.part(s.box(3, -2, 13, 6), 'G', (s.X > 10, 'g')); s.part(s.box(7, -2, 9, 6), 'W', ink=False)
    for a, b in (((-3, 5), (1, 4)), ((-1, 4), (-4, 5)))[t]:
        s.part(s.box(a, b, a + 1, 7 if b == 5 else 6), 'D', ink=False); s.part(s.box(a, 6 if b == 5 else 5, a + 3, 7 if b == 5 else 6), 'D', ink=False)
    return s.a


def mailbox(t):
    """우체통: 1번 그림은 깃발이 섰고 편지가 비어져 나온다."""
    s = S(25, 32, 11, 12)
    s.part(s.box(-2, 6, 2, 19), 'g', (s.X > 0, 'B'))
    s.part((s.ell(0, -1, 9, 7) & (s.Y < 0)) | s.box(-9, -1, 9, 7), 'R', (s.Y < -5, 'H'), (s.X > 5, 'r'))
    if t:
        s.part(s.box(-6, -1, 5, 5), 'W', ink=False)
        s.win(-.5, 2.5, 'e_________e _ee_____ee_ ___ee_ee___ _____e_____')
    else:  # 빈 통: 투입구 하나와 발바닥 (편지 끝이 걸치면 눈처럼 보인다)
        s.part(s.box(-5, -2, 4, 0), 'K', ink=False)
        s.win(-.5, 3.5, 'W_W_W _____ _WWW_ _WWW_')
    if t:
        s.part(s.box(9, -10, 10, 1), 'T', ink=True); s.part(s.box(9, -10, 13, -6), 'T')
    else:
        s.part(s.box(9, -1, 13, 1), 'T')
    return s.a


def board(t):
    """게시판: 1번 그림은 새 부탁이 여러 장 붙었다."""
    s = S(35, 36, 17.5, 18)
    for x in (-11, 8):
        s.part(s.box(x, 8, x + 3, 17), 'g', (s.X > x + 2, 'B'))
    s.part(s.box(-13, -9, 13, 10), 'G', (s.Y > 7, 'g'), (s.X > 11, 'g'))
    s.part(s.box(-10, -6, 10, 7), 'g', ink=False)
    s.part(s.poly((0, -17), (16, -9), (16, -5), (0, -13), (-16, -5), (-16, -9)), 'D', (s.Y < -10 + abs(s.X) * .5 - 5, 'O'))
    notes = ((-9, -5, 9, 'W'), (1, -4, 8, '2')) if t else ((-5, -5, 10, 'W'),)
    for x, y, w, c in notes:
        s.part(s.box(x, y, x + w, y + 10), c, (s.Y > y + 9, 'w'), ink=False)
        for k in (4, 6):
            s.part(s.box(x + 2, y + k, x + w - 2, y + k + 1), 'V', ink=False)
        s.part(s.box(x + w // 2 - 1, y - 1, x + w // 2 + 1, y + 1), 'R', ink=False)
    return s.a


def clock(t):
    """마당에 선 세 시 시계: 꼬리가 좌우로 흔들린다."""
    s = S(21, 36, 10.5, 12)
    s.part(s.box(-1.5, 8, 1.5, 23), 'g', (s.X > .5, 'B'))
    q = 1 if t else -1
    s.part(s.poly((0, 7), (3 * q, 9), (6 * q, 14), (4 * q, 15), (0, 11)), 'O', (s.Y > 12, 'W'))
    for k in (-1, 1):
        s.part(s.poly((k * 8, -2), (k * 7.4, -11), (k * 1.4, -7)), 'O', (s.X * k > 6, 'D'))
    s.part(s.ell(0, 0, 9, 8.6), 'O', (s.X < -6, 'Y'), (s.X + s.Y > 7, 'D'))
    s.part(s.ell(0, 0, 6, 5.8), 'W', (s.X + s.Y > 5, 'w'))
    s.part(s.box(-.5, -5, .5, 1), 'K', ink=False); s.part(s.box(-.5, -.5, 4, .5), 'R', ink=False)
    s.part(s.box(-4, 21, 4, 24), 'g', (s.Y > 22.5, 'B'))
    return s.a


def wanted(t):
    """나무에 붙은 수배 쪽지: 대왕 세탁기."""
    s = S(21, 37, 10.5, 13.5)
    s.part(s.box(-1.5, 8, 1.5, 22), 'g', (s.X > .5, 'B'))
    s.part(s.box(-8, -10, 8, 11), 'W', (s.Y > 9, 'w'), (s.X > 6, 'w'))
    s.part(s.box(-6, -5, 6, 7), 'L', (s.Y > -2, 'E'), (s.X > 4, 'e'))
    s.part(s.ell(0, 2.5, 4), 'l', (s.X + s.Y > 6, 'a'))
    for k in (-1, 1):
        s.part(s.box(k * 1.6 - .6, 1, k * 1.6 + .6, 4), 'K', ink=False)
    s.part(s.box(-6, 8.4, 6, 9.4), 'R', ink=False)
    s.part(s.box(-5, -8.4, 5, -7.4), 'R', ink=False)
    s.part(s.ell(0, -10 - t, 2), 'R', (s.X < -.6, 'H'))
    return s.a


def nav_icons():
    out = {}

    def icon(name):
        def wrap(f):
            s = S(24, 20, 12, 10)
            f(s)
            out[name] = s.a
        return wrap

    @icon('nav-shop')
    def _(s):
        s.part(s.box(-9, -3, 9, 9), 'W', (s.X > 6, 'w')); s.part(s.box(-6, 0, 1, 6), 'C', (s.X + s.Y < 0, 'S')); s.part(s.box(4, 0, 7, 9), 'G')
        for i in range(5):
            x = -11 + i * 4.4
            s.part((s.box(x, -9, x + 4.4, -2) | s.ell(x + 2.2, -2, 2.2, 2.4)), 'RW'[i % 2], (s.Y > -3, 'rw'[i % 2]), ink=False)
        s.part(s.box(-11, -10, 11, -9), 'K', ink=False)

    @icon('nav-hangar')
    def _(s):
        s.part(s.ell(0, 9, 11, 17) & (s.Y < 9), 'l', (s.X < -5, 'L'), (s.X > 6, 'a'))
        s.part(s.box(-7, 0, 7, 9), 'q'); s.win(0, 5, 'RRRR RRRR WWWW RCCR RRRR')
        s.win(0, -5, 'K__K KKKK KKKK _KK_')

    @icon('nav-town')
    def _(s):
        s.part(s.box(5, -9, 8, -3), 'W', (s.X > 7, 'w'))
        s.part(s.box(-7, -1, 7, 8), 'W', (s.X > 4, 'w')); s.part(s.poly((0, -9), (10, 1), (-10, 1)), 'R', (s.Y < -4 - s.X * .3, 'H'), (s.X > 5, 'r'))
        s.part(s.box(-2, 2, 2, 8), 'g'); s.part(s.box(4, 2, 6, 5), 'C', ink=False)
        for x in (-9, 9):
            s.part(s.ell(x, 7, 2.8, 2.6), 'F', (s.Y > 7, 'f'))

    @icon('nav-nest')
    def _(s):
        for x in (-4.4, 4.4):
            s.part(s.ell(x, -2, 4.4, 5.6), 'W', (s.X > x + 2, 'w'), (s.ell(x - 1.4, -4, 1, 1.6), 'U'))
        s.part(s.ell(0, 3, 11, 6) & (s.Y > 0), 'G', (((s.X * 1.0 + s.Y * 2).astype(int) % 4) == 0, 'g'), (s.Y > 6, 'g'))

    @icon('nav-tower')
    def _(s):
        s.part(s.box(-2, -7, 2, 7), 'W', ((s.Y.astype(int) % 2) == 0, 'w'))
        s.part(s.box(-9, 6, 9, 9), 'R', (s.Y > 7, 'r')); s.part(s.box(-10, -1, -1, 2), 'R', (s.Y > 0, 'r')); s.part(s.box(-4, -10, 8, -7), 'R', (s.Y < -9, 'H'))
        s.part(s.box(7, -6, 8, 0), 'n', ink=False); s.part(s.ell(7.5, 1.4, 1.8), 'T')
    return out


def sprite(a):
    im = np.zeros((*a.shape, 4), np.uint8)
    for c in np.unique(a):
        if c != '.':
            im[a == c] = (*COL[c], 255)
    return im


def pictures():
    """한 장짜리 그림: 이름 → 색 칸 배열. 이름 뒤 0/1은 움직임 두 장."""
    from foes import ball, lamp, mat, plant, pot, quilt, radio, star
    from rebuild_proto import stand_fan, teddy
    out = {f'perch-{h}': sprite(perch(h)) for h in range(3)}
    for t in (0, 1):
        for n, f in dict(cheep=cheep, courier=courier, mailbox=mailbox, board=board, clock=clock, wanted=wanted, fan=stand_fan).items():
            out[f'{n}-{t}'] = sprite(f(t))
        for tag, night in (('day', False), ('night', True)):
            out[f'far-{t}-{tag}'] = far_house(t, night); out[f'cloud-{t}-{tag}'] = cloud(t, night)
    for n, f in dict(teddy=teddy, ball=ball, lamp=lamp, plant=plant, pot=pot, quilt=quilt, radio=radio).items():
        out[n] = sprite(f())
    for t in (0, 1):
        out[f'life-{t}'] = sprite(life(t))
        out[f'star-{t}'] = sprite(star(t)); out[f'bigstar-{t}'] = sprite(bigstar(t))
    for i, c in enumerate((('P', 'p', 'p'), ('T', 't', 't'), ('L', 'l', 'l'))):
        out[f'mat-{i}'] = sprite(mat(*c))
    for h in range(3):
        out[f'hide-{h}'] = sprite(hide(h)); out[f'nap-{h}'] = sprite(hide(h, True)); out[f'stamp-{h}'] = sprite(stamp(h))
    for k in range(6):
        out[f'note-{k}'] = sprite(note(k))
    out.update({k: sprite(a) for k, a in nav_icons().items()})
    return out


def over(im, top, x=0, y=0):
    h, w = top.shape[:2]
    a0, b0, a1, b1 = max(0, y), max(0, x), min(im.shape[0], y + h), min(im.shape[1], x + w)
    if a1 > a0 and b1 > b0:
        t = top[a0 - y:a1 - y, b0 - x:b1 - x]
        m = t[..., 3] > 0
        im[a0:a1, b0:b1][m] = t[m]


def look(path):
    """작은 화면(209줄)과 긴 화면(262줄)을 나란히."""
    import cats
    P, shots = pictures(), []
    for i, night in ((0, False), (0, True), (2, False), (5, False), (10, True), (14, False), (15, False), (17, True)):
        tall = i in (5, 14, 15, 17)
        n, gap = (262, 24) if tall else (209, 0)
        im, tag, up = sky(night), 'night' if night else 'day', -gap
        over(im, P[f'cloud-0-{tag}'], 40, 56); over(im, P[f'cloud-1-{tag}'], 96, 34)
        over(im, back(i > 9).render(night), 0, up); over(im, P[f'far-{int(i % 2)}-{tag}'], 106, 106 + up)
        over(im, yard(i > 9).render(night), 0, up); over(im, house(i).render(night), 0, up)
        over(im, sprite(cats.ART[f'cats_v11/{("cheese", "gureum", "kami")[i % 3]}_side']), 15, 113 + up); over(im, P[f'perch-{i % 3}'], 58, 106 + up)
        if i == 0:
            over(im, P['teddy'], 18, 200 + up); over(im, P['ball'], 37, 202 + up); over(im, P['fan-0'], 105, 195 + up)
        over(im, front(i > 9).render(night))
        over(im, P['clock-0'], 0, 174 + up // 2); over(im, P['wanted-0'], 113, 173 + up // 2);
        over(im, P['cheep-0'], 1, 211); over(im, P['mailbox-1'], 80, 219); over(im, P['board-1'], 101, 215); over(im, P['courier-0'], 40, 229)
        shot = im[300 - n:300]
        shots.append(np.concatenate([np.zeros((262 - n, W, 4), np.uint8), shot]))
    out = np.concatenate([np.concatenate(shots[:4], 1), np.concatenate(shots[4:], 1)], 0)
    im = Image.fromarray(out[..., :3])
    im.resize((im.width * 3, im.height * 3), 0).save(path)


def bake():
    OUT.mkdir(parents=True, exist_ok=True)

    def save(name, im):
        Image.fromarray(im).save(OUT / f'{name}.webp', 'WEBP', lossless=True, quality=100, method=6, exact=False)

    book, cells = {}, pictures()
    x = y = shelf = 0
    sheet = np.zeros((400, 256, 4), np.uint8)
    for name, im in sorted(cells.items(), key=lambda c: (-c[1].shape[0], c[0])):
        h, w = im.shape[:2]
        if x + w > 256:
            x, y, shelf = 0, y + shelf + 1, 0
        sheet[y:y + h, x:x + w] = im
        book[name] = [x, y, w, h]
        x, shelf = x + w + 1, max(shelf, h)
    save('props', sheet[:y + shelf])
    (OUT / 'props.json').write_text(json.dumps(book, separators=(',', ':')), encoding='utf-8')
    for tag, night in (('day', False), ('night', True)):
        for n in (0, 1):
            im = sky(night); over(im, back(n).render(night)); save(f'back_{n}_{tag}', im)
            save(f'yard_{n}_{tag}', yard(n).render(night)[YARD_TOP:262]); save(f'front_{n}_{tag}', front(n).render(night)[FRONT_TOP:])
        for i in range(20):
            save(f'house_{i}_{tag}', house(i).render(night)[HOUSE_TOP:220])
    print(f'{sum(f.stat().st_size for f in OUT.iterdir()) / 1024:.0f} KB')


if __name__ == '__main__':
    look(sys.argv[2]) if '--look' in sys.argv else bake()
