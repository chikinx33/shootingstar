"""큰 배경: 로비 방, 메뉴 배경, 프롤로그 네 장면. 가로 135칸."""
import math

import random

import numpy as np

import cats
from icons import ART as ICONS, burst, star
from sprites import S

ART = {}


def moon(s, x, y, r):
    s.part(s.ell(x, y, r) & ~s.ell(x + r * .55, y - r * .35, r * .9), 'W', (s.X < x - r * .55, '2'), ink=False)


def sky(seed, high, n):
    r = random.Random(seed)
    return [(r.randrange(135), r.randrange(high)) for _ in range(n)]


def dots(s, pts, c='W'):
    for x, y in pts:
        s.part(s.box(x, y, x + 1, y + 1), c, ink=False)


def cloudlet(s, x, y, w, c, hi):
    m = s.box(x - w, y - 2, x + w, y + 1) | s.ell(x - w * .4, y - 3, w * .45, 3.4) | s.ell(x + w * .3, y - 4, w * .4, 4.2)
    s.part(m & (s.Y < y + 1), c, ((s.Y < y - 4), hi), ink=False)


def hills(s, y, c, amp, k, ph):
    s.part(s.Y > y + np.sin(s.X * k + ph) * amp + np.sin(s.X * k * 2.3 + ph) * amp * .4, c, ink=False)


def floor(s, y0, y1, c='5', lo='4', hi='6'):
    s.part(s.box(0, y0, s.w, y1), c, ink=False)
    for i, y in enumerate(range(y0, y1, 9)):
        s.part(s.box(0, y, s.w, y + 1), lo, ink=False)
        for x in range((i * 23) % 47 - 20, s.w, 47):
            s.part(s.box(x, y, x + 1, y + 9), lo, ink=False)
            s.part(s.box(x + 6, y + 4, x + 17, y + 5), hi, ink=False)


def plant(s, x, y, k=1.0):
    for a, l in ((-2.6, 19), (-2.2, 24), (-1.75, 27), (-1.3, 25), (-.85, 21), (-.4, 15)):
        tx, ty = x + math.cos(a) * l * k, y + math.sin(a) * l * k
        nx, ny = -math.sin(a) * 4 * k, math.cos(a) * 4 * k
        mx, my = (x + tx) / 2, (y + ty) / 2
        s.part(s.poly((x, y), (mx + nx, my + ny), (tx, ty), (mx - nx, my - ny)), 'j', (s.X < (x + tx) / 2, 'k'))
    s.part(s.poly((x - 9 * k, y - 1), (x + 9 * k, y - 1), (x + 7 * k, y + 14 * k), (x - 7 * k, y + 14 * k)), '7', (s.X > x + 3, '6'), (s.Y < y + 2, '8'))


def window(s, x0, y0, x1, y1):
    s.part(s.box(x0, y0, x1, y1), '3')
    cloudlet(s, x0 + 15, y1 - 34, 13, '6', '7')
    cloudlet(s, x1 - 16, y0 + 26, 13, '6', '7')
    hills(s2 := S(s.w, s.h), y1 - 17, 'j', 3, .16, 1)
    m = (s2.a == 'j') & s.box(x0, y0, x1, y1)
    s.part(m, 'j', ink=False)
    for i, x in enumerate(range(x0 + 3, x1 - 9, 11)):
        h = 7 + (i * 5) % 6
        s.part(s.poly((x, y1 - h - 2), (x + 5, y1 - h - 7), (x + 10, y1 - h - 2)) & s.box(x0, y0, x1, y1), '4')
        s.part(s.box(x + 1, y1 - h - 2, x + 9, y1), '5')
        s.part(s.box(x + 3, y1 - h + 1, x + 6, y1 - h + 4), '1' if i % 3 else 'C', ink=False)
    dots(s, [(x0 + a, y0 + b) for a, b in ((6, 8), (14, 20), (24, 6), (35, 17), (52, 8), (61, 21), (45, 32), (9, 33), (66, 6), (30, 30))])
    moon(s, x0 + 17, y0 + 15, 8)
    # 멀리 떠 있는 진공 제국 정찰선
    s.part(s.ell(x1 - 21, y0 + 41, 8, 3), 'v', (s.Y < y0 + 40, 'W'))
    s.part(s.box(x1 - 23, y0 + 40, x1 - 19, y0 + 42), 'M', ink=False)
    mid = (x0 + x1) // 2
    for a, b, c, d in ((x0, y0, x1, y0 + 3), (x0, y1 - 3, x1, y1), (x0, y0, x0 + 3, y1), (x1 - 3, y0, x1, y1), (mid - 1, y0, mid + 2, y1)):
        s.part(s.box(a, b, c, d), '7', ink=False)
    s.part(s.box(x0 - 5, y1, x1 + 5, y1 + 5), '8', (s.Y > y1 + 2, '7'))


def curtain(s, x0, x1, y0, y1, flip):
    w = x1 - x0
    m = s.poly((x0, y0), (x1, y0), (x1 if flip else x0 + w * .55, y0 + (y1 - y0) * .62), (x1, y1), (x0, y1), (x0 + w * .45 if flip else x0, y0 + (y1 - y0) * .62))
    s.part(m, '8', ((s.X.astype(int) % 5) < 2, '7'))
    s.part(m & s.box(x0, y0 + (y1 - y0) * .6, x1, y0 + (y1 - y0) * .6 + 4), '9')


def cleaner(s, x, y):
    """벽장 옆에 세워 둔 청소기. 고양이 그림이 붙어 있다."""
    m = s.ell(x + 8, y - 34, 13, 17) & ~s.ell(x + 8, y - 34, 9.4, 13.4)
    s.part(m, '9', ((s.Y.astype(int) % 4) < 1, '7'))
    s.part(s.box(x - 7, y - 36, x + 7, y - 29) & ~s.box(x - 4, y - 33, x + 4, y - 29), '7')
    s.part(s.box(x - 11, y - 30, x + 11, y - 5), '8', (s.X < x - 8, '9'), (s.X > x + 7, '7'))
    s.part(s.box(x - 7, y - 26, x + 7, y - 13), 'G', ink=False)
    s.win(x, y - 19.5, 'KK____KK KKKKKKKK KWKKKKWK KKKPPKKK _KKKKKK_')
    s.part(s.box(x - 14, y - 6, x + 14, y), '7', (s.Y < y - 4, '8'))
    s.part(s.box(x - 3, y - 4, x + 3, y - 2), 'M', ink=False)


def bed(s, x, y):
    s.part(s.box(x - 40, y - 46, x + 26, y - 8), '7', (s.Y < y - 43, '8'))
    s.part(s.ell(x + 4, y - 29, 15, 7, 2.6), '9', (s.Y > y - 26, '8'))
    m = s.ell(x - 4, y, 34, 26) & (s.Y < y + 4)
    s.part(m, '6', (s.Y < y - 17, '7'), (((s.X - s.Y).astype(int) % 9) == 0, '5'), (((s.X + s.Y).astype(int) % 9) == 0, '5'))
    s.part(s.box(x - 40, y + 2, x + 29, y + 12), '7', (s.Y < y + 4, '8'))
    s.part(s.box(x + 24, y - 6, x + 31, y + 20), '8', (s.X > x + 28, '7'))


def shelf(s, x0, x1, y):
    s.part(s.box(x0, y, x1, y + 4), '7', (s.Y < y + 1, '8'))
    x, i = x0 + 2, 0
    while x < x1 - 7:
        w, h = 3 + i % 3, 11 + (i * 7) % 7
        s.part(s.box(x, y - h, x + w, y), '67859'[i % 5], (s.Y < y - h + 3, '8'))
        x, i = x + w + 1, i + 1


def box(s, x, y):
    """빛이 나는 골판지 상자. (x, y)는 고양이가 앉는 가장자리 가운데."""
    for q in (-1, 1):
        s.part(s.poly((x + q * 9, y), (x + q * 32, y), (x + q * 47, y - 34), (x + q * 25, y - 40)), 'O', (((s.X - x) * q > 28 + (y - s.Y) * .45), 'd'), ink=False)
        s.part(s.poly((x + q * 5, y), (x + q * 20, y), (x + q * 26, y - 34), (x + q * 12, y - 36)), 'T', ink=False)
    s.part(s.poly((x - 34, y - 6), (x + 34, y - 6), (x + 40, y + 3), (x - 40, y + 3)), 'T', (s.Y > y - 1, '1'))
    for q in (-1, 1):
        s.part(s.poly((x + q * 34, y - 6), (x + q * 48, y + 2), (x + q * 43, y + 12), (x + q * 31, y + 3)), 'G', ((s.X - x) * q > 40, 'g'))
    s.part(s.poly((x - 36, y + 3), (x + 36, y + 3), (x + 33, y + 33), (x - 33, y + 33)), 'G', (abs(s.X - x) > 28, 'g'), (s.Y > y + 29, 'g'))
    s.part(s.poly((x - 36, y + 3), (x + 36, y + 3), (x + 30, y + 11), (x - 30, y + 11)), 'Y', (s.Y > y + 9, 'G'), ink=False)
    s.win(x - 17, y + 21, '__dd__dd__ __dd__dd__ dd_dddd_dd dd_dddd_dd __dddddd__ _dddddddd_ __dd__dd__')
    for k in (0, 4):
        s.part(s.box(x + 14, y + 18 + k, x + 23, y + 20 + k), 'd', ink=False)


def rug(s, x, y):
    s.part(s.ell(x, y, 30, 13), '7', (s.ell(x, y, 26, 10.4), '6'), (s.ell(x, y, 24, 9), '7'))
    s.win(x, y, '_99_99_ _99_99_ 9_999_9 _99999_ _99_99_')


def lobby():
    s = S(135, 330)
    s.part(s.box(0, 0, 135, 330), '4', ink=False)
    for x in range(5, 135, 14):
        s.part(s.box(x, 0, x + 1, 170), '5', ink=False)
    s.part(s.box(0, 162, 135, 170), '6', (s.Y < 164, '7'))
    floor(s, 170, 330)
    window(s, 49, 52, 128, 116)
    curtain(s, 42, 58, 48, 122, False)
    curtain(s, 119, 135, 48, 122, True)
    s.part(s.box(38, 45, 135, 49), '9', (s.Y > 47, '8'))
    shelf(s, 0, 36, 74)
    shelf(s, 0, 36, 102)
    for x, y, r in ((30, 78, 4), (33, 84, 4), (28, 88, 4), (32, 94, 4), (29, 100, 3)):
        s.part(s.ell(x, y, r, r - 1), 'j', (s.Y < y, 'k'))
    bed(s, 14, 170)
    s.part(s.box(55, 143, 79, 169), '7', (s.Y < 146, '8'))
    s.part(s.box(59, 150, 75, 157), '6')
    s.part(s.box(65, 134, 68, 143), '9')
    s.part(s.poly((60, 122), (73, 122), (78, 135), (55, 135)), '9', (s.X > 70, '8'))
    cleaner(s, 112, 176)
    rug(s, 116, 214)
    box(s, 67, 212)
    plant(s, 124, 268)
    for i, (x, y, w) in enumerate(((2, 262, 24), (0, 254, 22))):
        s.part(s.box(x, y, x + w, y + 8), '78'[i], (s.X > x + w - 5, '9'))
    s.part(s.box(24, 250, 34, 262), '9', (s.X > 30, '8'))
    return s.a


def menu():
    """메뉴 뒤 벽: 글이 잘 읽히게 어두운 두 색만, 위아래에 소품."""
    s = S(135, 330)
    s.part(s.box(0, 0, 135, 330), '3', ink=False)
    for y in range(0, 330, 22):
        for x in range((y // 22 % 2) * 16 - 4, 135, 32):
            s.win(x + 5, y + 11, '_4_4_4_ _4_4_4_ _______ __444__ _44444_ _44_44_')
    s.part(s.box(0, 312, 135, 330), '4', (s.Y < 314, '5'))
    return s.a


def cat(s, x, y, name='cats_v11/cheese_side', turn=False):
    g = cats.ART[name]
    g = g[:, ::-1] if turn else g
    s.win(x, y - g.shape[0] / 2, g)


def story1():
    """지붕 위의 고양이가 별똥별을 본다."""
    s = S(135, 180)
    s.part(s.box(0, 0, 135, 180), '3', (s.Y > 50, '4'), (s.Y > 88, '5'), (s.Y > 112, '6'), ink=False)
    dots(s, sky(37, 84, 40), '9')
    dots(s, sky(53, 70, 16))
    moon(s, 20, 24, 11)
    for x, y in ((112, 16), (82, 34), (122, 52)):
        s.part(s.poly((x, y - 1.6), (x, y + 1.6), (x + 4, y - 14), (x + 42, y - 21)) | s.poly((x, y), (x + 40, y - 17), (x + 40, y - 14), (x + 2, y + 2)), 'O', (s.X < x + 12, '1'), ink=False)
        star(s, x, y, 5.6)
    hills(s, 118, 'j', 5, .07, 2)
    for i, x in enumerate(range(-6, 135, 19)):
        y = 132 + (i * 7) % 10
        s.part(s.box(x + 2, y, x + 18, 180), '45'[i % 2])
        s.part(s.poly((x - 1, y), (x + 10, y - 10), (x + 21, y)), '67'[i % 2])
        for j in range(2):
            s.part(s.box(x + 5 + j * 6, y + 6, x + 8 + j * 6, y + 10), '1' if (i + j) % 3 else 'O', ink=False)
    s.part(s.poly((0, 152), (92, 168), (92, 180), (0, 180)), 'r', (((s.X * .17 + 152 - s.Y).astype(int) % 5) == 0, 'b'), (s.Y - s.X * .174 < 154, 'R'))
    cat(s, 40, 161)
    return s.a


def king(s, x, y, k=1.0):
    """진공 황제: 소용돌이에 왕관을 쓴 청소기 대왕."""
    for r, c in ((26, 'u'), (21, 'z'), (17, 'A'), (13, '0')):
        s.part(s.ell(x, y, r * k, r * .82 * k), c, ink=r == 26)
    for i in range(3):
        a = i * 2.1
        m = np.zeros_like(s.a, bool)
        for t in range(30):
            q, b = (12 + t * .45) * k, a + t * .09
            m |= s.ell(x + math.cos(b) * q, y + math.sin(b) * q * .82, 1.6 * k)
        s.part(m, 'P', ink=False)
    for q in (-1, 1):
        s.part(s.poly((x + q * 2.6 * k, y), (x + q * 10 * k, y - 5 * k), (x + q * 9 * k, y + 2 * k)), 'M', (s.Y < y - 2, 'P'), ink=False)
    s.win(x, y + 7 * k, 'P_P_P_P_P PPPPPPPPP _P_P_P_P_')
    s.part(s.poly((x - 15 * k, y - 17 * k), (x - 17 * k, y - 33 * k), (x - 8 * k, y - 26 * k), (x, y - 37 * k), (x + 8 * k, y - 26 * k), (x + 17 * k, y - 33 * k), (x + 15 * k, y - 17 * k)), 'T', (s.X < x - 6 * k, '2'), (s.X > x + 7 * k, 't'))
    for q in (-8, 0, 8):
        s.part(s.box(x + q * k - 1.5, y - 22 * k, x + q * k + 1.5, y - 19 * k), 'M', ink=False)


def story2():
    s = S(135, 180)
    s.part(s.box(0, 0, 135, 180), '0', ink=False)
    for i in range(5):
        cloudlet(s, (i * 41 + 12) % 135, 24 + i * 34, 20, '3', '4')
    dots(s, sky(47, 180, 60), '8')
    dots(s, sky(61, 180, 20))
    king(s, 70, 58, 1.5)
    from sprites import ENEMIES
    for i, (x, y) in enumerate(((26, 122), (58, 134), (92, 126), (116, 144), (34, 158), (74, 164))):
        s.win(x, y, ENEMIES[i](0))
    s.part(s.ell(125, 176, 20), 'l', (s.X + s.Y < 290, 'S'), (s.X > 128, 'a'))
    s.win(119, 170, '__FFFF__ _FFFFFF_ FFFFFFF_ _FFFF_FF ___FF_FF')
    return s.a


def story3():
    """상자 속에서 비행 장비와 병아리를 찾는다."""
    s = S(135, 180)
    s.part(s.box(0, 0, 135, 180), '5', ink=False)
    for x in range(4, 135, 14):
        s.part(s.box(x, 0, x + 1, 112), '6', ink=False)
    floor(s, 112, 180, '6', '5', '7')
    s.part(s.box(84, 14, 122, 112), '7', (s.X < 88, '8'))
    s.part(s.box(90, 20, 122, 112), '1', (s.X > 104, 'Y'), ink=False)
    s.part(s.poly((90, 112), (122, 112), (108, 150), (60, 150)), 'Y', ink=False)
    shelf(s, 6, 58, 44)
    shelf(s, 6, 58, 70)
    box(s, 66, 132)
    cat(s, 56, 136)
    s.win(90, 118, ICONS['icons_v14/chick'])
    for x, y in ((24, 96), (112, 92), (80, 84)):
        s.win(x, y, '__1__ __1__ 11U11 __1__ __1__')
    return s.a


def story4():
    """합체한 기체와 병아리들이 새벽하늘로 출격한다."""
    s = S(135, 180)
    for y, c in ((0, '4'), (30, '6'), (58, '7'), (84, '8'), (106, 'p'), (122, 'O'), (136, 'Y')):
        s.part(s.Y >= y, c, ink=False)
    dots(s, sky(41, 60, 26))
    s.part(s.ell(104, 142, 17), '1', ink=False)
    for x, y, w in ((20, 66, 20), (116, 88, 22), (36, 112, 24)):
        cloudlet(s, x, y, w, 'P', 'Y')
    for i, x in enumerate(range(-6, 135, 19)):
        y = 158 + (i * 7) % 9
        s.part(s.box(x + 2, y, x + 18, 180), '45'[i % 2])
        s.part(s.poly((x - 1, y), (x + 10, y - 9), (x + 21, y)), 'rV'[i % 2])
        s.part(s.box(x + 7, y + 5, x + 11, y + 9), '1', ink=False)
    from sprites import everything
    e = everything()
    pets = [v[0] for k, v in e.items() if k.startswith('pet')][:3]
    for (x, y), g in zip(((28, 98), (100, 104), (64, 126)), pets):
        s.part(s.box(x - 1, y + 6, x + 1, y + 22), '2', ink=False)
        s.win(x, y, g)
    s.part(s.poly((56, 78), (76, 78), (66, 112)), '1', (abs(s.X - 66) < 3, 'U'), ink=False)
    s.win(66, 56, ship())
    return s.a


def ship(hull=0):
    """합체를 마친 기체 한 대."""
    from sprites import ship_layers
    out = None
    kit = None
    for name, a in ship_layers(hull).items():
        kit = kit or (name.split('@')[1] if '@' in name else None)
        if ('@' in name and not name.endswith('@' + kit)) or ('#' in name and not name.endswith('#0')):
            continue
        a = a[0] if isinstance(a, tuple) else a
        out = a.copy() if out is None else out
        if a.shape == out.shape:
            out[a != '.'] = a[a != '.']
    return out


def bake():
    ART['lobby_v11/home'] = lobby()
    ART['ui_v13/menu_bg'] = menu()
    for i, f in enumerate((story1, story2, story3, story4), 1):
        ART[f'story_v11/story_{i}'] = f()
    v = S(48, 60, 0, 0)
    king(v, 24, 38, .85)
    ART['story_v11/vacuum_king'] = v.a
    return ART


bake()

