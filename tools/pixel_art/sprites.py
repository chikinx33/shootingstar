"""도트 전투 캐릭터. 한 글자가 한 칸, 색은 palette.FIX.
큰 형태는 도형으로, 얼굴과 작은 캐릭터는 한 칸씩 찍는다."""
import math

import numpy as np


def rows(t):
    r = t.split()
    assert len({len(q) for q in r}) == 1, [(len(q), q) for q in r]
    return np.array([list(q.replace('_', '.')) for q in r])


def outline(a):
    p = np.full((a.shape[0] + 2, a.shape[1] + 2), '.', '<U1')
    q = np.pad(a != '.', 2)
    e = q[2:, 1:-1] | q[:-2, 1:-1] | q[1:-1, 2:] | q[1:-1, :-2]
    p[e] = 'K'
    p[1:-1, 1:-1][a != '.'] = a[a != '.']
    return p


def recolor(a, m):
    o = a.copy()
    for k, v in m.items():
        o[a == k] = v
    return o


class S:
    """칸 단위 도형 판. (cx, cy)가 중심이 되도록 좌표를 옮길 수 있다."""

    def __init__(s, w, h, cx=0, cy=0):
        s.w, s.h = w, h
        s.a = np.full((h, w), '.', '<U1')
        yy, xx = np.mgrid[0:h, 0:w]
        s.X, s.Y = xx + .5 - cx, yy + .5 - cy
        s.cx, s.cy = cx, cy

    def ell(s, x, y, rx, ry=None, p=2):
        return (abs(s.X - x) / rx) ** p + (abs(s.Y - y) / (ry or rx)) ** p < .985

    def box(s, a, b, c, d):
        return (s.X >= a) & (s.X < c) & (s.Y >= b) & (s.Y < d)

    def poly(s, *p):
        m = np.zeros((s.h, s.w), bool)
        for (x0, y0), (x1, y1) in zip(p, p[1:] + p[:1]):
            if y0 != y1:
                m ^= ((s.Y >= min(y0, y1)) & (s.Y < max(y0, y1))
                      & (s.X < x0 + (s.Y - y0) * (x1 - x0) / (y1 - y0)))
        return m

    def part(s, m, base, *layers, ink=True):
        if ink:
            q = np.pad(m, 1)
            s.a[q[2:, 1:-1] | q[:-2, 1:-1] | q[1:-1, 2:] | q[1:-1, :-2] | m] = 'K'
        s.a[m] = base
        for mm, c in layers:
            s.a[m & mm] = c

    @staticmethod
    def moved(m, dx, dy):
        o = np.zeros_like(m)
        o[dy:, dx:] = m[:-dy, :-dx]
        return o

    def win(s, x, y, grid):
        g = rows(grid) if isinstance(grid, str) else grid
        x0, y0 = round(x + s.cx - g.shape[1] / 2), round(y + s.cy - g.shape[0] / 2)
        for j, i in zip(*np.nonzero(g != '.')):
            if 0 <= y0 + j < s.h and 0 <= x0 + i < s.w:
                s.a[y0 + j, x0 + i] = g[j, i]


class Fine(S):
    """같은 좌표로 그리되 한 단위를 k칸으로 찍는 판: 큰 그림을 늘리지 않고 새로 찍는다."""

    def __init__(s, w, h, cx, cy, k):
        super().__init__(round(w * k), round(h * k))
        yy, xx = np.mgrid[0:s.h, 0:s.w]
        s.X, s.Y = (xx + .5) / k - cx, (yy + .5) / k - cy
        s.cx, s.cy = cx * k, cy * k


def dots(s, x, y, d, c='U', w=2, h=3):
    """악당 얼굴은 한 색 점눈 둘뿐: 어두운 화면엔 흰 점 U, 밝은 몸엔 까만 점 K.
    눈썹·흰자·눈동자·이빨은 그리지 않는다 (docs/REBUILD_DESIGN.md '악당 얼굴')."""
    for k in (-1, 1):
        s.win(x + k * d, y, ' '.join([c * w] * h))


# ---------------------------------------------------------------- 적 (역할 번호 순)
def robot_vacuum(t):
    body = rows('''
______KKKKKKK______ ____KKWWWWWWWKK____ ___KWWWWWWWWWEEK___ __KWWWWWKMKWWEEEK__ _KWWWWWWWWWWWEEEEK_
_KWWWWvvvvvvvVEEEK_ KWWWvqqqqqqqqqVEEEK KWWWvqUUqqqUUqVEEEK KWWWvqUUqqqUUqVEEeK KWWEvqUUqqqUUqVEeeK
KWEEvqqqqqqqqqVeeeK KEEEEvvvvvvvVeeeeeK KKEEEEEEEEEeeeeeeKK KnKKEEEEEEEeeeeKKNK _KnnKKKKKKKKKKKNNK_
_KnnnnnnnnnnNNNNNK_ __KKnnnnnnnNNNNKK__ ____KKKKKKKKKKK____''')
    br = [rows('_KKK_ KnnnK KvnvK v_v_v v_v_v'), rows('_KKK_ KnnnK KnvnK _v_v_ _v_v_')]
    s = S(23, 20)
    for x, b in ((0, br[t]), (18, br[1 - t])):
        s.a[14:19, x:x + 5][b != '.'] = b[b != '.']
    s.a[:18, 2:21][body != '.'] = body[body != '.']
    return s.a


def duster(t):                                                   # 먼지떨이: 복슬복슬한 머리 + 손잡이
    s = S(21, 22, 10.5, 9)
    m = s.ell(0, 0, 6, 5.5)
    for i in range(9):
        a = i / 9 * math.tau + t * .35
        m |= s.ell(math.cos(a) * 6, math.sin(a) * 5.2, 2.7)
    s.part(s.box(-1, 5, 2, 12.5), 'n', (s.X > .8, 'N'))
    s.part(s.box(-2, 10.5, 3, 12.5), 'M', (s.X > 1, 'm'))
    s.part(m, 'P', ((s.X + s.Y * 1.2 > 3), 'p'), (s.ell(-3, -4, 3, 2), 'W'))
    for i in range(9):
        a = i / 9 * math.tau + t * .35 + .35
        s.part(s.ell(math.cos(a) * 6.4, math.sin(a) * 5.4, .8), 'm', ink=False)
    s.part(s.ell(0, .4, 5.4, 3.4, 3), 'q', ink=False)
    dots(s, 0, .5, 2.5)
    return s.a


def canister(t):                                                 # 통 청소기
    s = S(23, 23, 11.5, 12.5)
    for x in (-9, 9):
        s.part(s.ell(x, 5, 2.4, 3.6), 'N', (s.ell(x * 1.02, 5, 1, 1.6), 'M' if t else 'w'))
    s.part(s.box(-5, -11, 5, -5) & ~s.box(-3, -9, 3, -5), 'n', (s.X > 3, 'N'))
    s.part(s.ell(0, 1, 8.7, 8.7, 5), 'E', ((s.Y < -5) | (s.X < -7), 'W'), ((s.X > 6.4) | (s.Y > 8), 'e'))
    s.part(s.box(-6, -4, 7, 2.6), 'q')
    dots(s, 0, -.5, 3)
    m = s.box(-5, 5, 6, 7)
    s.part(m, 'K', ((np.floor(s.X) + t) % 2 == 0, 'M'), ink=False)
    return s.a


def canister_big(t):                                             # 중간 보스
    s = S(35, 35, 17.5, 19.5)
    for x in (-14, 14):
        s.part(s.ell(x, 7, 3.2, 6), 'N', (s.ell(x * 1.05, 7, 1.6, 3.4), 'w'), (s.ell(x * 1.05, 7, .8, 1.7), 'M'))
    s.part(s.box(-7.5, -18, 7.5, -9) & ~s.box(-4.5, -15, 4.5, -9), 'n', (s.X > 4.5, 'N'))
    s.part(s.ell(0, 2, 13.5, 13, 5), 'E', ((s.Y < -8) | (s.X < -11), 'W'), ((s.X > 10) | (s.Y > 12), 'e'))
    s.part(s.box(-10, -7, 10, 5), 'q')
    dots(s, 0, -1, 5, w=4, h=5)
    m = s.box(-9, 8, 9, 11)
    s.part(m, 'K', ((np.floor(s.X) + t) % 2 == 0, 'M'), ink=False)
    return s.a


def sprayer(t):                                                  # 꼬마 분무기
    s = S(19, 23, 9.5, 9)
    s.part(s.ell(0, 0, 7, 7.4, 3), 'S', (s.Y > (-1 if t else 0), 'l'), (s.X + s.Y > 7, 'a'), (s.ell(-4, -4, 1.4), 'W'))
    s.part(s.ell(0, .5, 5, 2.6, 3), 'q', ink=False)
    dots(s, 0, .5, 2.5)
    s.part(s.box(-4, 8, 4, 10), 'T', (s.X > 2, 't'))
    s.part(s.box(-6, 10.6, 6, 13), 'M', (s.X > 3, 'm'))
    if t:
        for x in (-4, 0, 4):
            s.a[-1, int(9.5 + x)] = 'L'
    return s.a


def hand_vacuum(t):
    a = rows('''
_____KKKKK_____ ____KnnnnNK____ ____KnKKKNK____ ____KnK_KNK____ ____KnK_KNK____ ___KKnKKKNKK___
__KWWWEEEEEeK__ __KWqqqqqqqeK__ __KqUUqqqUUqK__ __KqUUqqqUUqK__ __KqUUqqqUUqK__ __KEqqqqqqqeK__
__KEEEEEEEeeK__ ___KEEEEEeeK___ __KEEEEEEeeeK__ _KWEEEEEEEeeeK_ KWWEEEEEEEEeeeK KMMMMMMMMMmmmmK
KKKKKKKKKKKKKKK KWKWKWKWKWKWKWK _K_K_K_K_K_K_K_''')
    return np.vstack([a[:18], a[19:], np.full((1, 15), '.', '<U1')]) if t else a


def fan(t):                                                      # 선풍기: 도는 날개
    s = S(21, 21, 10.5, 10.5)
    s.part(s.ell(0, 0, 9), 'n', (s.X + s.Y > 3, 'N'))
    s.part(s.ell(0, 0, 7.2), 'q', ink=False)
    an = np.arctan2(s.Y, s.X) + t * math.pi / 4
    s.part(s.ell(0, 0, 7.2) & (np.sin(an * 4) > .1), 'L', (s.ell(0, 0, 4.4), 'l'), ink=False)
    s.part(s.ell(0, 0, 4.6, 3.6), 'M', (s.Y > 2, 'm'))
    dots(s, 0, 0, 2, 'U', 1, 3)
    return s.a


def bucket(t):                                                   # 비누 거품 양동이
    s = S(21, 21, 10.5, 11)
    for x, y, r in ((-4, -6 - t, 2.6), (1, -7.5 + t, 3), (5, -5.4 - t, 2.4)):
        s.part(s.ell(x, y, r), 'S', (s.X + s.Y > x + y + 1, 'L'))
    s.part(s.poly((-9, -3), (9, -3), (6.5, 8), (-6.5, 8)), 'T', (s.X > 3, 't'), (s.Y < -1, '2'))
    s.part(s.ell(0, 2.4, 5, 2.6, 3), 'q', ink=False)
    dots(s, 0, 2.4, 2.5)
    return s.a


def clippers(t):                                                 # 두 머리 이발기 (갈라지는 적)
    s = S(25, 19, 12.5, 9.5)
    for k in (-1, 1):
        x = k * 6.4
        s.part(s.ell(x, 0, 5, 6.6, 3), 'A', (s.X > x + 2, 'u'), (s.ell(x - 2, -4, 1.4), 'P'))
        s.part(s.box(x - 4, 5, x + 4, 7), 'E', ((np.floor(s.X) + t) % 2 == 0, 'V'))
        s.part(s.ell(x, 0, 3.4, 2.4, 3), 'q', ink=False)
        dots(s, x, 0, 1.4, w=1)
    s.part(s.box(-2, -2, 2, 2), 'M', (s.X > 0, 'm'))
    return s.a


def dryer(t):                                                    # 드라이기: 긴 주둥이로 겨눈다
    s = S(21, 25, 10.5, 8)
    s.part(s.poly((-3, 4), (3, 4), (4, 15), (-4, 15)), 'n', (s.X > 1, 'N'))
    s.part(s.box(-4.5, 13, 4.5, 15.5), 'O' if t else 'D', (s.X > 1.5, 'd'))
    s.part(s.poly((6, -2), (10, 1), (8, 9), (5, 6)), 'M', (s.X > 7.5, 'm'))
    s.part(s.ell(0, 0, 7.4, 6.4, 2.4), 'R', (s.X + s.Y > 4, 'r'), (s.ell(-3, -4, 2.4, 1.2), 'H'))
    s.part(s.ell(0, .4, 5, 2.6, 3), 'q', ink=False)
    dots(s, 0, .4, 2.5)
    return s.a


def carrier(t):                                                  # 이동장: 창살 문
    s = S(25, 23, 12.5, 12.5)
    s.part(s.box(-4, -11, 4, -6) & ~s.box(-2, -9, 2, -6), 'n')
    s.part(s.ell(0, 1, 11, 8.6, 5), 'l', (s.Y < -4, 'L'), ((s.X > 8) | (s.Y > 7), 'a'))
    s.part(s.box(-8, -4, 8, 6), 'q')
    dots(s, 0, 1, 4.5, h=4)
    for x in (-6, -3, 0, 3, 6):
        s.part(s.box(x - .5, -4, x + .5, 6), 'v' if t else 'e', ink=False)
    return s.a


def alarm(t):                                                    # 자명종: 울리면서 돌진
    s = S(21, 21, 10.5, 11.5)
    k = -1 if t else 1
    for x in (-5, 5):
        s.part(s.ell(x + k, -6.6, 3.2, 2.6), 'T', (s.Y < -7.4, '2'))
        s.part(s.poly((x, 4), (x * 1.5, 8.4), (x * 1.1, 8.6), (x * .5, 5)), 'N')
    s.part(s.box(-1 + k, -10.4, 1 + k, -6), 'n')
    s.part(s.ell(0, 0, 7.8), 'R', (s.X + s.Y > 5, 'r'), (s.ell(-4, -4, 1.6), 'H'))
    s.part(s.ell(0, 0, 5.8), 'W', (s.X + s.Y > 4.4, 'w'), ink=False)
    dots(s, 0, -.5, 3, 'K')
    s.win(0, 3, 'KKK')
    return s.a


ENEMIES = [robot_vacuum, duster, canister, sprayer, hand_vacuum, fan, bucket, clippers, dryer, carrier, alarm]


# ---------------------------------------------------------------- 분무 대위 스프리츠
def spritz(t):
    s = S(61, 67, 30.5, 34)
    X, Y = s.X, s.Y
    for k in (-1, 1):                                            # 포탑 받침 팔
        s.part(s.poly((k * 12, 2), (k * 27, 5), (k * 27, 11), (k * 12, 12)), 'n', (Y > 8, 'N'))
    s.part(s.box(-11, 15, 11, 21), 'T', ((np.floor(X) % 4 == 0), 't'), (X > 7, 't'))
    s.part(s.poly((-10, 21), (10, 21), (17, 26), (14, 31), (-14, 31), (-17, 26)), 'M', ((X > 9) | (Y > 28.6), 'm'), ((Y < 22.6) & (X < 5), 'P'))
    s.win(0, 26, 'KKKKKKKKKKKKKKK KWWKWWKWWKWWKWK KKKKKKKKKKKKKKK')
    s.part(s.box(-4.5, 30.6, 4.5, 32.4), 'N', (s.box(-2, 30.6, 2, 32.4), 'K'))
    tank = s.poly((-14, -32), (14, -32), (24, -23), (26, -4), (18, 13), (-18, 13), (-26, -4), (-24, -23))
    s.part(tank, 'E', ((X < -21) | (Y < -30), 'W'), ((X > 20) | (Y > 10.6), 'e'))
    glass = s.poly((-12, -28), (12, -28), (20, -21), (21.5, -4), (15, 9.4), (-15, 9.4), (-21.5, -4), (-20, -21))
    lvl = -20 + np.round(np.sin(X * .22 + t * math.pi) * 1.4)
    s.part(glass, 'S', ((Y > lvl), 'l'), ((Y > lvl) & ((X > 15) | (Y > 5)), 'a'), ((Y > lvl) & (Y < lvl + 2), 'L'))
    s.part(s.poly((-18, -20), (-15, -22), (-15, -8), (-18, -5)), 'S', ink=False)
    for i, (x, y) in enumerate(((-10, 4), (9, 5), (15, -1), (0, 7))):
        s.part(s.ell(x, y - t * 2, 1.2), 'S', ink=False)
    dots(s, 0, -1, 9, 'K', 4, 6)
    s.win(0, 4, 'KKKK')
    return s.a


def turret(t):                                                   # 분사 포탑
    s = S(19, 21, 9.5, 8.5)
    s.part(s.box(-2.4, 4, 2.4, 11), 'n', (s.X > .6, 'N'))
    s.part(s.box(-3.4, 9.6, 3.4, 11.5), 'C' if t else 'l')
    s.part(s.ell(0, 0, 7.4), 'E', (s.X + s.Y > 4, 'e'), (s.ell(-3, -3.4, 2, 1.4), 'W'))
    s.part(s.ell(0, 0, 4.2), 'q')
    s.win(0, 0, 'UUU UUU UUU')
    return s.a


def generator(t):                                                # 보호막 발생기
    s = S(19, 19, 9.5, 9.5)
    for i in range(6):
        a = i / 6 * math.tau + (math.pi / 6 if t else 0)
        s.part(s.ell(math.cos(a) * 7, math.sin(a) * 7, 1.6), 'T')
    s.part(s.ell(0, 0, 6.6), 'n', (s.X + s.Y > 3, 'N'))
    s.part(s.ell(0, 0, 4.4), 'C', (s.X + s.Y > 2, 'c'), (s.ell(-1.6, -1.8, 1.3), 'S'))
    return s.a


# ---------------------------------------------------------------- 병아리 9종
_CHICK = ['''
_______________ ______K1K______ ____KK111KK____ KK_K1121111K_KK K1KK1111111KK1K K11K1K111K1K11K _K111K1D1K111K_
__K111DDD111K__ ___KIIIIIIIK___ ____KiiiiiK____ _____KDKDK_____ ______K_K______''', '''
_______________ ______K1K______ ____KK111KK____ ___K1121111K___ ___K1111111K___ ___K1K111K1K___ __K11K1D1K11K__
_K1111DDD1111K_ K11KIIIIIIIK11K K1KKKiiiiiKKK1K KK___KDKDK___KK ______K_K______''']
# 하는 일이 모자에서 보인다(마지막 줄이 이마에 닿는다, 13칸 폭)와 조끼 색
_HAT = {
    # 배달 모자
    0: ('____KKKKK____ ___KRRRRRK___ __KRRWWWRRK__ __KrrrrrrrKKK', 'Rr'),
    # 간호 모자
    1: ('____KKKKK____ ___KWWRWWK___ ___KWRRRWK___ ___KWWRWWK___', 'Pp'),
    # 냄비 뚜껑
    2: ('_____KKK_____ _____KRK_____ ___KKEEEKK___ __KWEEEEEeK__ _KeeeeeeeeeK_', 'la'),
    # 뿔
    3: ('__KK_____KK__ __KAK___KAK__ __KAAKKKAAK__ ___KuAAAuK___', 'Au'),
    # 잠잘 때 쓰는 모자
    4: ('_____KKKK____ ___KKlLlLKK__ __KlLlLlLlKKK __KLlLlLlLKWK __KWWWWWWWKKK', 'Ll'),
    # 응원 머리띠
    5: ('____KKKKK____ __KRRRTRRRKK_ __KrrrTrrrKRK', 'Mm'),
    # 고글
    6: ('____KKKKK____ ___KGGGGGK___ __KCSKGKCSK__ __KcCKgKcCK__', 'nN'),
    # 머리 등
    7: ('_____KKK_____ ___KK222KK___ __KVK2U2KVK__ __KVVK2KVVK__', 'Tt'),
    # 고양이 귀
    8: ('__KK_____KK__ __KOKKKKKOK__ __KOPOOOPOK__ __KOODODOOK__', 'OD')}
_HEAD = 4


def chick(kind, t):
    a = np.vstack([np.full((_HEAD, 15), '.', '<U1'), rows(_CHICK[t])])
    hat, vest = _HAT[kind]
    h = rows(hat)
    y = _HEAD + 2 - len(h)
    for j, i in zip(*np.nonzero(h != '.')):
        a[y + j, i + 1] = h[j, i]
    if kind == 3:                                                 # 잔뜩 찌푸린 눈썹
        a[_HEAD + 3, [4, 5, 9, 10]] = 'K'
        a[_HEAD + 4, [6, 8]] = 'K'
    if kind == 4:                                                 # 감은 눈
        a[_HEAD + 4, [5, 9]] = '1'
        a[_HEAD + 5, [5, 6, 8, 9]] = 'K'
    if kind == 5:                                                 # 응원 술
        top = _HEAD + (6 if t else 1)
        for x in (0, 12):
            a[top:top + 3, x:x + 3] = rows('MPM PMP MPM')
    return recolor(a, {'I': vest[0], 'i': vest[1]})


def chute(t):
    s = S(21, 19, 10.5, 7)
    m = s.ell(-5, 0, 4.4, 4) | s.ell(0, -2, 5.4, 4.6) | s.ell(5, 0, 4.4, 4)
    for x in (-8, -3, 3, 8):
        for q in np.linspace(0, 1, 12):
            s.part(s.ell(x * (1 - q), 2 + q * 9, .55), 'K', ink=False)
    s.part(m, 'W', (s.Y > 1, 'L'), (s.X > 6, 'L'))
    return s.a


SOS = ['KK_________ KTKKKKKKK__ KTKRRWRWRK_ KTKRWWWWWrK KTKRRWWWRK_ KTKKKKKKK__ KTK________ KTK________ KKK________',
       'KK_________ KTKKKKKK___ KTKRWRWRKK_ KTKWWWWWRrK KTKRWWWRRrK KTKKKKKKKK_ KTK________ KTK________ KKK________']


def feathers(t):
    s = S(21, 21, 10.5, 10.5)
    for i in range(6):
        a = i / 6 * math.tau + t * .3
        d = 3.5 + t * 2.6
        s.part(s.ell(math.cos(a) * d, math.sin(a) * d, 1.7, 1.1 if i % 2 else 2), '1', (s.Y > math.sin(a) * d, 'Y'))
    return s.a


# ---------------------------------------------------------------- 고양이 기체 (부품별)
FACE = '''KK_______KK KOK_____KOK KOOKKKKKOOK KBCCBBBCCBK KOOOODOOODK KOWKOOOWKDK KOKKWPWKKDK KOWWpWpWWDK _KKWWWWWKK_'''
HULLS = [{}, dict(O='W', Y='W', D='w', d='v'), dict(O='Z', Y='n', D='z', d='K')]
FACES = [{}, dict(O='2', D='v'), dict(O='Z', D='z', W='v', K='T')]
SETS = dict(sunshine=dict(I='R', i='r', j='H'), night=dict(I='l', i='a', j='L'), bloom=dict(I='P', i='p', j='W'))
SHIP_W, SHIP_H, SHIP_X, SHIP_Y = 37, 48, 18.5, 20.5


def ship_layers(hull, zoom=1):
    """부품 id → 기체 중심 기준 그림. 위치는 assets/data/ship_layouts.json 장착점과 맞춘다.
    zoom > 1이면 그 배수만큼 촘촘한 큰 그림(격납고): 조종석에는 얼굴 대신 빈 유리만 둔다."""
    out = {}

    def new():
        return S(SHIP_W, SHIP_H, SHIP_X, SHIP_Y) if zoom == 1 else Fine(SHIP_W, SHIP_H, SHIP_X, SHIP_Y, zoom)

    def keep(name, s, colors=None):
        out[name] = recolor(s.a, {**HULLS[hull], **(colors or {})})

    s = new()                                                    # 동체
    hw = 6.6 * np.clip((s.Y + 14) / 6, 0, 1) ** .5 - 1.6 * np.clip((s.Y - 5) / 6, 0, 1)
    s.part((abs(s.X) < hw) & (s.Y > -13.5) & (s.Y < 11), 'O', (s.X < -4, 'Y'), (s.X > 3, 'D'), (s.X > 5, 'd'))
    s.part(s.box(-2.5, 9, 2.5, 12), 'n', (s.X > .5, 'N'))
    keep('base', s)

    s = new()                                                    # 조종석과 고양이
    s.part(s.ell(0, -3, 7.9, 7.6, 2.8), 'W', (s.X + s.Y > 2, 'w'))
    s.part(s.ell(0, -2.6, 6.5, 6.2, 3), 'q', (s.Y < -6, 'N'), ink=False)
    keep('canopy', s)
    f = recolor(rows(FACE), FACES[hull])
    if hull == 2:                                                # 까미: 까만 얼굴에 금빛 눈
        f = rows(FACE.replace('KOWKOOOWKDK KOKKWPWKKDK', 'KOTTOOOTTDK KOTKOPOTKDK'))
        f = recolor(f, dict(O='Z', D='z', W='Z'))
    c = S(SHIP_W, SHIP_H, SHIP_X, SHIP_Y)
    c.win(0, -2.5, f)
    if zoom == 1:
        out['canopy'][c.a != '.'] = c.a[c.a != '.']

    for name, colors in SETS.items():
        s = new()                                                # 기수: 귀 달린 앞머리
        for k in (-1, 1):
            s.part(s.poly((k * 7, -19), (k * 6.4, -19), (k * 1.6, -13), (k * 7, -9)), 'O', (s.X > 5, 'D'))
            s.part(s.poly((k * 6, -16), (k * 3.6, -12.6), (k * 6, -11.6)), 'P', ink=False)
        s.part(s.poly((-4.6, -14.6), (4.6, -14.6), (6, -10), (-6, -10)), 'I', (s.X > 2, 'i'), ((s.Y < -13) & (s.X < 2), 'j'))
        keep('nose@' + name, s, colors)
        s = new()                                                # 동체 장갑: 옆구리 판 + 배 띠
        for k in (-1, 1):
            s.part(s.poly((k * 5, 0), (k * 9, 3), (k * 9, 9), (k * 5, 11)), 'I', (s.X > 6, 'i'), (s.box(-9, 2, -7, 8), 'j'))
        s.part(s.box(-6, 5, 6, 8.6), 'I', (s.X > 2, 'i'), ((s.Y < 6) & (s.X < 2), 'j'))
        keep('armor@' + name, s, colors)
        for side, k in (('l', -1), ('r', 1)):                    # 날개
            s = new()
            s.part(s.poly((k * 5, -4), (k * 15, 5), (k * 15, 9), (k * 5, 8)), 'O', (s.Y > s.X * k * .1 + 4, 'D'))
            s.part(s.poly((k * 10, 1), (k * 15, 5), (k * 15, 9), (k * 10, 8.5)), 'I', (s.Y > 6, 'i'), ink=False)
            keep(f'wing_{side}@{name}', s, colors)
            s = new()                                            # 추진기
            s.part(s.box(k * 4.4 - 2.4, 8, k * 4.4 + 2.4, 14), 'I', (s.X > k * 4.4 + .6, 'i'), (s.X < k * 4.4 - 1, 'j'))
            s.part(s.box(k * 4.4 - 1.8, 14, k * 4.4 + 1.8, 15.6), 'N')
            keep(f'engine_{side}@{name}', s, colors)
    for side, k in (('l', -1), ('r', 1)):
        g, m = k * 14.6, k * 9.6
        s = new()                                                # 날개 끝: 발칸
        s.part(s.box(g - 1.6, -3, g + 1.6, 9), 'E', (s.Y < 0, 'n'), ((s.Y > 4) & (s.Y < 6), 'C'), (s.X > g + .6, 'e'))
        keep(f'gun_{side}@vulcan', s)
        s = new()                                                # 레이저: 빨간 렌즈가 달린 긴 통
        s.part(s.box(g - 1.6, 1, g + 1.6, 9), 'n', (s.X > g + .6, 'N'), ((s.Y > 5) & (s.Y < 6.6), 'R'))
        s.part(s.box(g - 1.2, -4, g + 1.2, 2), 'E', (s.X > g + .4, 'e'))
        s.part(s.ell(g, -4.6, 1.9), 'R', (s.X + s.Y > g - 4, 'r'), (s.X + s.Y < g - 5.8, 'H'))
        keep(f'gun_{side}@laser', s)
        s = new()                                                # 번개: 고리 감은 막대와 구슬
        s.part(s.box(g - 1.6, -1, g + 1.6, 9), 'T', (np.floor(s.Y + 20) % 3 == 0, 'n'), (s.X > g + .6, 't'))
        s.part(s.ell(g, -3.4, 2.3), 'C', (s.X + s.Y > g - 2.6, 'c'), (s.X + s.Y < g - 4.8, 'S'))
        keep(f'gun_{side}@zap', s)
        s = new()                                                # 날개 밑: 고등어
        s.part(s.poly((m - 2, 4.4), (m, 1), (m + 2, 4.4)), 'a')
        s.part(s.ell(m, -2.4, 1.9, 4.6), 'l', (s.X > m + .5, 'a'), (s.X < m - .6, 'S'), ((s.Y > -5.4) & (s.Y < -4.4) & (abs(s.X - m) < .6), 'K'))
        keep(f'missile_{side}@fish', s)
        s = new()                                                # 털실
        s.part(s.box(m - .9, -1, m + .9, 4), 'n')
        s.part(s.ell(m, -3, 3), 'P', (np.floor(s.X + s.Y + 60) % 3 == 0, 'M'), (s.X + s.Y > m - .4, 'M'))
        keep(f'missile_{side}@yarn', s)
        s = new()                                                # 통통공
        s.part(s.box(m - .9, -1, m + .9, 4), 'n')
        s.part(s.ell(m, -3, 3), 'T', (s.X > m + .8, 'l'), (abs(s.X - m) < .9, 'R'), (s.X + s.Y < m - 5, 'W'))
        keep(f'missile_{side}@ball', s)
    s = new()                                                    # 꼬리: 자주포 (뒤쪽을 겨눈 포)
    s.part(s.box(-1.4, 11, 1.4, 16.5), 'n', (s.X > .2, 'N'))
    s.part(s.ell(0, 10.4, 3.2, 2.8), 'T', (s.X + s.Y > 11, 't'))
    keep('rear_gun@mortar', s)
    s = new()                                                    # 냥펀치: 용수철 끝의 앞발
    s.part(s.box(-1.4, 8, 1.4, 13), 'E', (np.floor(s.Y) % 2 == 0, 'n'))
    s.part(s.ell(0, 14.4, 3.6, 3), 'O', (s.X + s.Y > 16, 'D'), (s.ell(0, 14, 1.4, 1), 'P'), (s.ell(-2, 16.2, .8) | s.ell(0, 16.8, .8) | s.ell(2, 16.2, .8), 'P'))
    keep('rear_gun@paw', s)
    s = new()                                                    # 반달 발톱
    s.part(s.ell(0, 12, 5, 4.6) & ~s.ell(0, 9.6, 4, 3.6), 'T', (s.Y > 14.6, 't'), (s.X < -3, '2'))
    s.part(s.ell(0, 10, 2, 1.8), 'n', (s.X > .4, 'N'))
    keep('rear_gun@crescent', s)
    for kind, (a, b, w) in dict(shield='CcS', repair='PpW', armor='EeW', sensor='Tt2', capacitor='Rr1').items():
        s = new()                                                # 보조 장치: 색으로 알아본다
        s.part(s.ell(0, 6.4, 2.6), a, (s.X + s.Y > 7, b), ((s.X < 0) & (s.Y < 6), w))
        keep('shield@' + kind, s)
    for name, x, y in (('flame_l', -4.4, 16), ('flame_r', 4.4, 16), ('flame_base', 0, 12.4)):
        for t, n in enumerate((6, 8, 5, 7)):
            s = new()
            w = 2.3 * np.clip(1 - (s.Y - y) / n, 0, 1) ** .7
            m = (s.Y > y) & (abs(s.X - x) < w)
            s.part(m, 'O', ((s.Y < y + n * .65) & (abs(s.X - x) < w - .7), '1'), ((s.Y < y + n * .35) & (abs(s.X - x) < w - 1.2), '2'), ink=False)
            out[f'{name}#{t}'] = s.a
    return out


# ---------------------------------------------------------------- 아이템·구름·표시
def item(kind, t):
    s = S(17, 17, 8.5, 8.5)
    if kind == 'elite':
        s = S(21, 17, 10.5, 8.5)
        s.part(s.ell(0, 0, 9, 7, 4), 'T', (s.Y > 3, 't'), (s.box(-6, -5, 6, -1), 'g'), (s.box(-6, 1, 6, 5), 'g'), (s.Y < -5.4, '2'))
        s.part(s.ell(0, 0, 3), 'M', (s.X + s.Y > 1.4, 'm'))
        s.win(0, 0, 'W_W ___ WWW')
        return s.a
    ring = dict(bullet='l', missile='O', heal='P', magnet='A', bomb='R', plus='T')[kind]
    dark = dict(bullet='a', missile='D', heal='p', magnet='u', bomb='r', plus='t')[kind]
    s.part(s.ell(0, 0, 7.4), ring, (s.X + s.Y > 4, dark), (s.ell(-3.4, -4.4, 1.6, 1), 'W'))
    s.win(0, 0, dict(
        bullet='_K___K_ KSK_KSK KCK_KCK KCK_KCK KKK_KKK', missile='___K___ __KWK__ _KWWWK_ _KRRRK_ KKWWWKK KRKTKRK _KKKKK_',
        heal='_KK_KK_ KRRKRRK KRWRRRK KRRRRRK _KRRRK_ __KRK__ ___K___', magnet='KKK_KKK KWK_KWK KRK_KRK KRKKKRK KRRRRRK _KRRRK_ __KKK__',
        bomb='____TK_ ___K___ _KKKKK_ KNWNNNK KNNNNNK KNNNNNK _KKKKK_', plus='__KKK__ __KWK__ KKKWKKK KWWWWWK KKKWKKK __KWK__ __KKK__')[kind])
    if t:
        s.part(s.ell(4.4, -4.4, 1), 'W', ink=False)
    return s.a


def cloud(i):
    w, h = ((66, 30), (52, 24), (80, 34))[i]
    s = S(w, h, w / 2, h * .62)
    m = np.zeros((h, w), bool)
    for k in range(7):
        u = k / 6 * 2 - 1
        m |= s.ell(u * w * .36, -abs(math.cos(u * 1.4)) * h * .2 + (k % 2) * 2, w * .15, h * (.42 - abs(u) * .16))
    m |= s.box(-w * .4, h * .02, w * .4, h * .3)
    top = S.moved(m, 3, 3)
    s.part(m, 'U', (top & (s.Y > -h * .05), 'S'), (s.Y > h * .16, 'S'), (s.Y > h * .24, 'L'), ink=False)
    return s.a


def drone(t):
    s = S(13, 13, 6.5, 6.5)
    for x in (-4, 4):
        s.part(s.box(x - (2 if t else 1), -5, x + (2 if t else 1), -4), 'e')
    s.part(s.ell(0, 0, 4.4, 3.8), 'O', (s.X + s.Y > 2, 'D'))
    s.win(0, 0, 'K_K ___ _P_')
    return s.a


# ---------------------------------------------------------------- 무기가 부르는 물건 (위쪽이 앞)
def gear():
    out = {}
    s = S(9, 13, 4.5, 6)                                         # 고등어 미사일
    s.part(s.ell(0, -.5, 2.6, 4.6), 'l', (s.X > .6, 'a'), (s.X < -1, 'S'))
    s.part(s.poly((-2.6, 6), (0, 3.4), (2.6, 6)), 'a'); s.win(-1, -2, 'K')
    out['fish'] = s.a
    s = S(9, 13, 4.5, 6)                                         # 참치 미사일
    s.part(s.ell(0, -.5, 3, 5), 'n', (s.X > .6, 'N'), (s.Y > 1.4, 'E'), (s.X < -1.4, 'S'))
    s.part(s.poly((-3, 6.4), (0, 3.6), (3, 6.4)), 'T'); s.win(-1, -2.4, 'K')
    out['tuna'] = s.a
    s = S(8, 12, 4, 6)                                           # 제국 분무 로켓
    s.part(s.box(-2, -3, 2, 4), 'M', (s.X > .6, 'm'), (s.X < -1, 'P'))
    s.part(s.poly((-2, -3), (0, -5.4), (2, -3)), 'E'); s.part(s.box(-3, 3.4, 3, 5), 'N')
    out['spray'] = s.a
    s = S(27, 19, 13.5, 9.5)                                     # 모선
    s.part(s.ell(0, 1, 12, 5.4), 'O', (s.Y > 3, 'D'), (s.Y < -2, 'Y'))
    for x in (-8, -3, 3, 8):
        s.part(s.ell(x, 3, 1.2), '1')
    s.part(s.ell(0, -3.4, 5.4, 4.6), 'S', (s.X + s.Y > -1, 'L'))
    out['mothership'] = s.a
    s = S(9, 11, 4.5, 4)                                         # 낙하산 폭탄
    s.part(s.ell(0, -.6, 3.6, 2.8), 'P', (s.X > 1, 'p'), (s.Y > 1.2, 'W')); s.part(s.ell(0, 4.4, 1.7), 'N')
    out['para'] = s.a
    s = S(11, 13, 5.5, 7)                                        # 날개 포탑
    s.part(s.box(-1.2, -6, 1.2, 1), 'n', (s.Y < -4, 'C')); s.part(s.ell(0, 1.4, 3.8), 'T', (s.X + s.Y > 3, 't'))
    out['turret'] = s.a
    s = S(23, 21, 11.5, 10.5)                                    # 발바닥
    m = s.ell(0, 3.6, 6, 5)
    for x, y in ((-7.6, -1), (-3, -5.6), (3, -5.6), (7.6, -1)):
        s.part(s.ell(x, y, 2.5, 3), 'P', (s.X > x + .8, 'p'))
    s.part(m, 'P', (s.X + s.Y > 6, 'p'))
    out['paw'] = s.a
    s = S(23, 15, 11.5, 7.5)                                     # 위성
    for k in (-1, 1):
        s.part(s.box(k * 7 - 3, -4, k * 7 + 3, 4), 'l', (np.floor(s.X) % 3 == 0, 'a'))
    s.part(s.ell(0, 0, 4, 5, 3), 'E', (s.X > 1, 'e')); s.part(s.ell(0, 1, 1.8), 'C')
    out['satellite'] = s.a
    s = S(27, 19, 13.5, 11)                                      # 비구름
    m = s.ell(-6, 0, 5.4, 4.6) | s.ell(0, -3, 6.6, 6.4) | s.ell(6, 0, 5.4, 4.6) | s.box(-9, 0, 9, 4.4)
    s.part(m, 'v', (s.Y > 1.6, 'V'), (s.Y < -4.4, 'E'))
    out['cloud'] = s.a
    return out


ICONS = dict(                                                    # 상단 표시 (절반 크기 칸으로 그린다)
    sun='____K____ _K__T__K_ __KTTTK__ __T111T__ KTT1W1TTK __T111T__ __KTTTK__ _K__T__K_ ____K____',
    moon='__KKKK___ _K22K____ K22K_____ K2TK_____ K22K___K_ K222KKK2K _K22222K_ __KTTTK__ ___KKK___')

HUD = {                                                          # 전투 화면 표시: 한 칸이 화면의 한 칸이다
    'hud-heart': '__KKK_KKK__ _KRRRKRRRK_ KRHHRRRRRrK KRHRRRRRRrK KRRRRRRRRrK _KRRRRRRrK_ __KRRRRrK__ ___KRRrK___ ____KrK____ _____K_____',
    'hud-hollow': '__KKK_KKK__ _KVVVKVVVK_ KVVVVVVVVVK KVVVVVVVVVK KVVVVVVVVVK _KVVVVVVVK_ __KVVVVVK__ ___KVVVK___ ____KVK____ _____K_____',
    'hud-white': '__KKK_KKK__ _KWWWKWWWK_ KWWWWWWWWWK KWWWWWWWWWK KWWWWWWWWWK _KWWWWWWWK_ __KWWWWWK__ ___KWWWK___ ____KWK____ _____K_____',
    'hud-paw': '____KKK_KKK____ ___KTTTKTTTK___ _KKKTTTKTTTKKK_ KTTKTTTKTTTKTTK KTTTKKKKKKKTTTK KTTTKTTTTTKTTTK _KKKTTTTTTTKKK_ __KTTTTTTTTTK__ __KTTTTTTTTTK__ __KTTTTTTTTtK__ ___KTTtttTtK___ ____KKKKKKK____',
    'hud-paw-lit': '____KKK_KKK____ ___KWW1KWW1K___ _KKKW11KW11KKK_ KWWK111K111KWWK KW11KKKKKKKW11K KTTTKWW11TKTTTK _KKKWW1111TKKK_ __KWW111111TK__ __KW1111111TK__ __K111111TTTK__ ___K1TTTTTTK___ ____KKKKKKK____',
    'hud-paw-hollow': '____KKK_KKK____ ___KnnnKnnnK___ _KKKnnnKnnnKKK_ KnnKnnnKnnnKnnK KnnnKKKKKKKnnnK KnnnKnnnnnKnnnK _KKKnnnnnnnKKK_ __KnnnnnnnnnK__ __KnnnnnnnnnK__ __KnnnnnnnnnK__ ___KnnnnnnnK___ ____KKKKKKK____',
    'pounce': '__K_K_K__ _KOKOKOK_ _KOKOKOK_ __KKKKK__ _KOOOOOK_ _KOOOOOK_ __KOOOK__ ___KKK___',
    'pounce-1': '__K_K_K__ _KWKWKWK_ _KWKWKWK_ __KKKKK__ _KWPPPWK_ _KWPPPWK_ __KWWWK__ ___KKK___',
    'pounce-2': '__K_K_K__ _KAKAKAK_ _KAKAKAK_ __KKKKK__ _KAAAAAK_ _KAAAAAK_ __KAAAK__ ___KKK___',
    'pounce-lit': '__K_K_K__ _KWKWKWK_ _KWKWKWK_ __KKKKK__ _KWWWWWK_ _KWWWWWK_ __KWWWK__ ___KKK___',
    'pounce-empty': '__K_K_K__ _KnKnKnK_ _KnKnKnK_ __KKKKK__ _KnnnnnK_ _KnnnnnK_ __KnnnK__ ___KKK___',
    'kibble-0': '_KK_KK_ KYGKGgK KGGGggK KGgKggK _KK_KK_',
    'kibble-1': '__KK_KK__ _KYGKGgK_ _KGGGggKK KKKGgKGgK KYGKKYGgK KGGGKGggK KGgKgKKK_ _KK_KK___',
    'kibble-2': '__K_K_K__ _KEKEKEK_ __KEEEK__ _KROOORK_ KROYYOORK KRYGGYORK KROGgOORK KROOOOORK _KRRRRRK_ __KKKKK__',
    'seat-vulcan': '_KKKKKKK_ KEEKKEEKK KnnKKnnK_ KnnKKnnK_ KTTKKTTK_ _KKKKKK__',
    'seat-fish': '__KKKK__K_ _KaaaaKKaK KlNlNllaaK KKllllllaK KWWWWWKKaK _KKKKK__K_',
    'seat-mortar': '__KKKK__ _KYOODK_ _KOOODK_ _KOODDK_ KKKKKKKK KnnnnnnK KKKKKKKK',
    'seat-paw': '__K_K_K__ _KYKYKYK_ _KOKOKOK_ __KKKKK__ _KOPPPOK_ _KOPPPOK_ __KOOOK__ ___KKK___',
    'seat-yarn': '__KKKKK__ _KPPMMMK_ KPMMPMMmK KMMPMMPmK KMPMMPMmK KMMMPMmmK _KMMMmmK_ __KKKKK__',
    'seat-laser': '__KKK__ _KHRrK_ _KHRrK_ _KHRrK_ _KnnnK_ __KSK__ ___S___',
    'seat-crescent': '___KKKK_ __KYYK__ _KYOK___ _KOOK___ _KOOK___ _KDOOKKK __KDDDDK ___KKKK_',
    'seat-ball': '__KKKKK__ _K22TRlK_ K22TTRllK K2TTRlllK KTTTRlltK KTTRllltK _KTRlltK_ __KKKKK__',
    'seat-zap': '___KKKK __KSSK_ _KSCK__ KSCCCK_ KKKCCK_ __KCK__ _KCK___ _KK____',
    'hud-pause': 'KKKKK_KKKKK KWWWK_KWWWK KWWWK_KWWWK KWWWK_KWWWK KWWWK_KWWWK KWWWK_KWWWK KWWWK_KWWWK KWWWK_KWWWK KwwwK_KwwwK KKKKK_KKKKK',
}


def long_paw(way):
    """구름의 긴 앞발 끝: 발바닥이 보이는 손. way 0은 위, 16방향을 따로 찍는다"""
    s = S(23, 23, 11.5, 11.5)
    a = way * math.pi / 8
    at = lambda x, y: (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a))
    x, y = at(0, 2.6)
    s.part(s.ell(x, y, 6.4, 6.4), 'W', (s.X + s.Y > x + y + 5, 'w'))
    for q in ((-6.4, -2.6), (-2.5, -6.4), (2.5, -6.4), (6.4, -2.6)):
        x, y = at(*q)
        s.part(s.ell(x, y, 2.6, 2.6), 'W', (s.X + s.Y > x + y + 2, 'w'))
        s.part(s.ell(x, y, 1.3, 1.3), 'P', ink=False)
    x, y = at(0, 2.8)
    s.part(s.ell(x, y, 3.2, 3.2), 'P', (s.Y > y + 1.4, 'p'), ink=False)
    return s.a


def everything():
    """이름 → (글자 배열, 중심 x, 중심 y)"""
    from bosses import BOSSES
    out = {}

    def add(name, a, cx=None, cy=None):
        out[name] = (a, a.shape[1] / 2 if cx is None else cx, a.shape[0] / 2 if cy is None else cy)

    for t in (0, 1):
        for i, f in enumerate(ENEMIES):
            add(f'enemy-{i}#{t}', f(t))
        add(f'enemy-mid#{t}', canister_big(t)); 
        for i, f in enumerate(BOSSES):
            add(f'boss-{i}#{t}', f(t), 30.5, 34)
        add(f'part-1#{t}', turret(t), 9.5, 8.5); add(f'part-2#{t}', generator(t))
        for k in range(9):
            add(f'pet-{k}#{t}', chick(k, t))
        add(f'chick-chute#{t}', chute(t)); add(f'chick-sos#{t}', rows(SOS[t]))
        add(f'drone#{t}', drone(t))
        for k in ('bullet', 'missile', 'elite', 'heal', 'magnet', 'bomb', 'plus'):
            add(f'item-{k}#{t}', item(k, t))
    from foes import register
    register(add)
    import giant
    giant.register(add)
    import roads
    roads.register(add)
    for w in range(16):
        add(f'long-paw-{w}', long_paw(w))
    for t in range(3):
        add(f'chick-feathers#{t}', feathers(t)); add(f'cloud#{t}', cloud(t))
    for h in range(3):
        for name, a in ship_layers(h).items():
            add(f'ship{h}-{name}', a, SHIP_X, SHIP_Y)
    import titan
    titan.register(add)
    for k, a in gear().items():
        add(f'gear-{k}', a)
    for k, g in ICONS.items():
        add(f'icon-{k}', rows(g))
    for k, g in HUD.items():
        add(k, rows(g))
    return out


SHIP_ORDER = ['missile_l', 'missile_r', 'wing_l', 'wing_r', 'flame_base', 'base', 'flame_l', 'flame_r', 'engine_l',
              'engine_r', 'gun_l', 'gun_r', 'nose', 'armor', 'canopy', 'shield', 'rear_gun']
