"""집주인 스무 명의 얼굴. 순서는 lib/data/houses.dart (햇살 골목 0~9, 노을 언덕 10~19)."""
from sprites import S

ART = {}


def bust(s, x, top, lo, hair, mood='smile', skin='s', shade='h', style='short', y=0):
    """어깨 + 얼굴 + 머리카락. x는 가운데."""
    X, Y = s.X - x, s.Y - y
    ox, oy = x, y
    p = lambda m, *a, **k: s.part(m, *a, **k)
    if style in ('long', 'pony', 'curly', 'tails'):
        if style == 'long':
            p(s.ell(ox, oy + 1, 9.6, 10.4, 2.6), hair)
        if style == 'curly':
            for a, b in ((-7, -3), (7, -3), (-8, 2), (8, 2), (-4, -7), (4, -7), (0, -8)):
                p(s.ell(ox + a, oy + b, 4), hair)
        if style == 'pony':
            p(s.ell(ox + 8.6, oy - 3, 3.2, 6), hair)
        if style == 'tails':
            for q in (-1, 1):
                p(s.ell(ox + q * 9.6, oy + 1, 2.6, 4.6), hair)
    p(s.poly((ox - 6, oy + 7), (ox + 6, oy + 7), (ox + 10, oy + 14), (ox - 10, oy + 14)), top, (X > 5, lo))
    for q in (-1, 1):
        p(s.ell(ox + q * 7.6, oy + 1, 1.8, 2), skin)
    p(s.ell(ox, oy, 7.6, 7.4, 2.4), skin, (Y > 5.4, shade), (X > 6, shade))
    if style == 'bald':
        p(s.ell(ox, oy + 1, 7.6, 7.4, 2.4) & (Y > 3), hair, ink=False)
        s.win(ox, oy + 5, 'ssssss')
    else:
        m = s.ell(ox, oy, 8, 7.8, 2.4) & ((Y < -2.6) | ((abs(X) > 6) & (Y < 1)))
        if style == 'mop':
            m |= s.ell(ox, oy - 5, 9, 4.6)
        p(m, hair)
    if style == 'bun':
        p(s.ell(ox, oy - 9.6, 3), hair)
    if mood == 'joy':
        s.win(ox, oy + 1, 'KK____KK __________'.split()[0])
    else:
        s.win(ox, oy + 1, 'KK____KK KK____KK')
    s.win(ox, oy + 3, 'P________P')
    s.win(ox, oy + 5, 'KKKK _RR_' if mood == 'joy' else 'K__K _KK_')


def glasses(s, x, y=0):
    for q in (-1, 1):
        s.part((s.ell(x + q * 3.4, y + 1, 3, 2.8) & ~s.ell(x + q * 3.4, y + 1, 2.1, 1.9)), 'K', ink=False)


def mustache(s, x, c, y=0):
    s.win(x, y + 4.4, '_cccc_ cccccc c____c'.replace('c', c))


def cap(s, x, c, lo, y=0, brim=True, mark=None):
    s.part(s.ell(x, y - 4.6, 8.6, 5.4) & (s.Y < y - 3), c, (s.X > x + 3, lo))
    if brim:
        s.part(s.box(x - 9, y - 4, x + 9, y - 2), lo)
    if mark:
        s.win(x, y - 6, mark)


def draw(i):
    s = S(26, 27, 13, 13.5)
    b = lambda *a, **k: bust(s, 0, *a, **k)
    X, Y = s.X, s.Y
    if i == 0:                                                    # 일곱 살 민지
        b('1', 'T', 'i', 'joy', style='tails')
        s.win(-7, -4, 'RR RR'); s.win(7, -4, 'RR RR')
    elif i == 1:                                                  # 김 할아버지
        b('G', 'g', 'E'); mustache(s, 0, 'U'); cap(s, 0, 'g', 'B')
    elif i == 2:                                                  # 대학생 수아 누나
        b('U', 'e', 'i', style='bun'); glasses(s, 0); s.part(s.box(-9, 11, -5, 14), 'a', ink=False)
    elif i == 3:                                                  # 쌍둥이
        s = S(34, 27, 17, 13.5)
        bust(s, -7.4, 'U', 'l', 'i'); bust(s, 7.6, 'U', 'l', 'D')
        for y in (10, 12):
            s.part((s.a == 'U') & s.box(-20, y, 20, y + 1), 'a', ink=False)
    elif i == 4:                                                  # 빵집 아저씨
        b('U', 'e', 'i'); mustache(s, 0, 'i')
        s.part(s.ell(-4, -9, 4) | s.ell(4, -9, 4) | s.ell(0, -10, 4.4) | s.box(-6, -8, 6, -4), 'U', (X > 4, 'e'))
        s.part(s.poly((-4, 8), (4, 8), (0, 12)), 'R')
    elif i == 5:                                                  # 꽃집 하나 언니
        b('F', 'f', 'd', 'joy', style='bun'); s.win(-7, -6, '_U_ UTU _U_'); s.part(s.box(-4, 9, 4, 14), 'U', ink=False)
    elif i == 6:                                                  # 드러머 도윤 형
        b('N', 'z', 'z'); cap(s, 0, 'R', 'r', mark='WWWW')
        for q in (-1, 1):
            s.part(s.ell(q * 9, 2, 2.4, 3.4), 'n')
    elif i == 7:                                                  # 박 할머니
        b('p', 'r', 'E', 'joy', style='curly'); s.part(s.ell(0, 10, 1.6), 'T')
    elif i == 8:                                                  # 경찰관 아저씨
        b('a', 'N', 'z'); cap(s, 0, 'a', 'N', mark='_TT_ TTTT _TT_'); s.part(s.box(-1, 8, 1, 14), 'N', ink=False)
    elif i == 9:                                                  # 우리 집사
        b('G', 'g', 'z', style='mop'); s.part(s.poly((-3, 7), (3, 7), (0, 12)), 'U'); s.part(s.box(-1, 8, 1, 14), 'a', ink=False)
    elif i == 10:                                                 # 편의점 지호 형
        b('F', 'f', 'z', style='mop'); cap(s, 0, 'f', 'j', mark='WWWWWW')
    elif i == 11:                                                 # 수의사
        b('U', 'e', 'i', style='long'); s.part(s.poly((-3, 7), (3, 7), (0, 12)), 'C'); s.win(5, 11, '_U_ UTU _U_')
        s.part(s.ell(0, 8, 5, 4) & ~s.ell(0, 8, 4, 3) & (Y > 8), 'N', ink=False)
    elif i == 12:                                                 # 태권도 관장님
        b('U', 'e', 'i', style='bald'); s.part(s.box(-9, 11, 9, 13), 'K', ink=False); s.part(s.poly((-3, 7), (3, 7), (0, 11)), 's')
    elif i == 13:                                                 # 세탁소 할아버지
        b('l', 'a', 'E'); glasses(s, 0); mustache(s, 0, 'U'); cap(s, 0, 'G', 'g')
    elif i == 14:                                                 # 원장 선생님
        b('P', 'p', 'i', 'joy', style='pony'); s.win(0, 10.5, '_T_T_ TT1TT _T_T_')
    elif i == 15:                                                 # 여행가 소라 언니
        b('f', 'j', 'i', style='long'); s.part(s.box(-12, -5, 12, -3), 'W', (X > 5, 'w'))
        s.part(s.ell(0, -6, 7.4, 5) & (Y < -5), 'W', (Y > -7, 'O')); s.part(s.box(-3, 9, 3, 13), 'N', (s.ell(0, 11, 1.6), 'C'))
    elif i == 16:                                                 # 농부 아저씨
        b('U', 'e', 'n'); mustache(s, 0, 'V'); s.part(s.box(-12, -5, 12, -3), 'T', (X > 5, 't'))
        s.part(s.ell(0, -6, 6.6, 5) & (Y < -5), 'T', (Y > -7, 'd')); s.part(s.box(-5, 9, 5, 14), 'f', ink=False)
    elif i == 17:                                                 # 사서 선생님
        b('G', 'g', 'i', style='bun'); glasses(s, 0); s.part(s.box(3, 8, 9, 14), 'r', (X < 5, 'R'))
    elif i == 18:                                                 # 소방관 누나
        b('O', 'D', 'i', 'joy', style='long'); cap(s, 0, 'R', 'r', mark='_TT_ T11T _TT_'); s.part(s.box(-8, 11, 8, 12), '1', ink=False)
    else:                                                         # 고양이 카페 사장님
        b('B', 'b', 'i', 'joy', style='bun')
        for q in (-1, 1):
            s.part(s.poly((q * 7.4, -4), (q * 7, -11), (q * 2, -7)), 'z', (abs(X) > 5, 'P'))
        s.win(0, 11, '_W_W_ W_W_W _WWW_ _WWW_')
    return s.a


for _i in range(20):
    ART[f'houses_v12/owner_{_i}'] = draw(_i)
