"""메뉴·재화·행동 아이콘. 한 장이 20칸 안쪽, 색은 palette.FIX.

이름은 assets/art 아래 경로 그대로다(확장자 제외). build.py가 그 자리에 굽는다."""
import math

import numpy as np

from sprites import S, outline, recolor, rows

ART = {}


def icon(*names, w=20, h=20):
    def wrap(f):
        s = S(w, h, w / 2, h / 2)
        f(s)
        for n in names:
            ART[n] = s.a
        return f
    return wrap


def grid(name, t, **swap):
    a = outline(rows(t))
    ART[name] = recolor(a, swap) if swap else a


# ---------------------------------------------------------------- 공용 무늬
def paw(s, x, y, c='O', big=False):
    if big:
        s.win(x, y, f'''__cc__cc__ __cc__cc__ cc__cc__cc cc_cccc_cc __cccccc__ _cccccccc_ _cccccccc_ __cc__cc__'''.replace('c', c))
    else:
        s.win(x, y, '_c_c_c_ _c_c_c_ _______ __ccc__ _ccccc_ _cc_cc_'.replace('c', c))


def spark(s, x, y, c='2'):
    s.win(x, y, f'__c__ __c__ cc2cc __c__ __c__'.replace('c', '1').replace('2', c))


def star(s, x, y, r, c='T', hi='2', lo='t', ink=True):
    p = []
    for i in range(10):
        a, q = -math.pi / 2 + i * math.pi / 5, r if i % 2 == 0 else r * .5
        p.append((x + math.cos(a) * q, y + math.sin(a) * q))
    m = s.poly(*p)
    s.part(m, c, ((s.X - x) + (s.Y - y) * .6 < -r * .28, hi), ((s.X - x) + (s.Y - y) > r * .62, lo), ink=ink)


def cup(s, y=0, c='T'):
    s.part(s.ell(-6, y - 4, 3, 3.4) & ~s.ell(-6, y - 4, 1.2, 1.6), 't')
    s.part(s.ell(6, y - 4, 3, 3.4) & ~s.ell(6, y - 4, 1.2, 1.6), 't')
    s.part(s.box(-1, y + 2, 1, y + 6), 't')
    s.part(s.box(-4, y + 5, 4, y + 8), 'g', (s.Y < y + 6, 'G'))
    s.part((s.ell(0, y - 5, 6, 8.6)) & (s.Y > y - 7), c, (s.X < -2, '2'), (s.X > 3, 't'))


def shield(s, c, hi, lo, rim='n'):
    m = (s.box(-7, -8, 7, 1) | s.poly((-7, 1), (7, 1), (0, 9)))
    s.part(m, rim, (s.X < -5, 'E'))
    q = (s.box(-5, -6, 5, 1) | s.poly((-5, 1), (5, 1), (0, 6.6)))
    s.part(q, c, (s.X < -2, hi), (s.X > 3, lo), ink=False)


def ticket(s, c, hi, lo):
    m = s.box(-9, -5, 9, 6) & ~s.ell(-9, .5, 2, 2) & ~s.ell(9, .5, 2, 2)
    s.part(m, c, (s.Y < -4, hi), (s.Y > 4, lo))
    for y in range(-4, 6, 2):
        s.part(s.box(4, y, 5, y + 1), lo, ink=False)


def crate(s, c='G', lo='g', band='T', seal='O'):
    s.part(s.box(-8, -1, 8, 7), c, (s.Y > 4, lo))
    s.part((s.ell(0, -1, 8.4, 6.6)) & (s.Y < -1), c, (s.Y < -5, 'Y' if c == 'G' else 'H'))
    for x in (-6, 5):
        s.part(s.box(x, -5, x + 1, 7), band, ink=False)
    s.part(s.box(-8, -2, 8, 0), band, (s.X > 3, 't'), ink=False)
    s.part(s.box(-2, -3, 2, 2), seal, (s.Y < -2, '2'))


def ring(s, r, w, c, hi=None):
    m = s.ell(0, 0, r) & ~s.ell(0, 0, r - w)
    s.part(m, c, *([((s.X + s.Y) < -r * .5, hi)] if hi else []))


def coin(s, c='T', hi='2', lo='t', face=None):
    s.part(s.ell(0, 0, 8.6), c, ((s.X + s.Y) < -6, hi), ((s.X + s.Y) > 6, lo))
    s.part(s.ell(0, 0, 6.4), face or lo, ink=False)


def ribbon(s, c='R', lo='r'):
    s.part(s.poly((-6, 1), (-1, 3), (-3, 9.5), (-5, 7.5), (-8, 8)), c, (s.X < -5, lo))
    s.part(s.poly((6, 1), (1, 3), (3, 9.5), (5, 7.5), (8, 8)), c, (s.X > 5, lo))


CAT = '''
.OO......OO.
.ODO....ODO.
.OPOOOOOOPO.
.OOOdOOdOOO.
OOOOOOOOOOOO
OKKKOOOOKKKO
KCSCKKKKCSCK
KCCCKYYKCCCK
OKKKYWWYKKKO
OOWWWPPWWWOO
.OWWKWWKWWO.
..OWWKKWWO..
'''.replace('.', '_')
COAT = dict(cheese={}, gureum=dict(O='n', D='N', d='N', Y='e', W='U', P='P'),
            kami=dict(O='q', D='N', d='N', Y='n', W='E', P='P'))


def catface(s, x=0, y=0, who='cheese'):
    s.win(x, y, outline(recolor(rows(CAT), COAT[who])))


# ---------------------------------------------------------------- 메뉴
@icon('menu_v13/achievement')
def _(s):
    ribbon(s)
    s.part(s.ell(0, -2, 7), 'T', ((s.X + s.Y) < -5, '2'), ((s.X + s.Y) > 3, 't'))
    paw(s, 0, -2, 'd')


@icon('menu_v13/challenge')
def _(s):
    cup(s)
    paw(s, 0, -3, 'd')


@icon('menu_v13/gear_ticket')
def _(s):
    s.part(s.box(-1, 0, 2, 9), 'T', (s.X > 0, 't'))
    s.part(s.box(2, 6, 6, 9) | s.box(2, 2, 5, 4), 'T', (s.Y > 7, 't'))
    s.part(s.ell(.5, -4, 6), 'T', ((s.X + s.Y) < -7, '2'), ((s.X + s.Y) > 1, 't'))
    paw(s, .5, -4, 'd')


@icon('icons_v14/explore_ticket')
def _(s):
    ticket(s, 'F', 'E', 'f')
    s.part(s.ell(-2, .5, 3.6), 'W')
    s.win(-2, .5, '___R _RR_ _NN_ N___')


@icon('menu_v13/growth')
def _(s):
    s.part(s.poly((-1, -9), (7, -1), (3, -1), (3, 7), (-5, 7), (-5, -1), (-9, -1)), 'F', (s.X < -3, 'E'), (s.X > 1, 'f'))
    spark(s, 6.5, 5.5)


@icon('ui_v13/act_upgrade')
def _(s):
    s.part(s.poly((-1, -9), (7, -1), (3, -1), (3, 7), (-5, 7), (-5, -1), (-9, -1)), 'T', (s.X < -3, '2'), (s.X > 1, 't'))
    spark(s, 6.5, 5.5)


@icon('menu_v13/guild', 'pets_v14/sos')
def _(s):
    s.part(s.box(-8, -8, -6, 9), 'G', (s.X > -7, 'g'))
    s.part(s.poly((-6, -8), (1, -6), (8.5, -8), (8.5, 3), (1, 5), (-6, 3)), 'R', (s.Y < -5, 'H'), (s.Y > 2, 'r'))
    paw(s, 1.5, -1.5, 'W')


def wrench(s):
    s.part(s.poly((-7, -5), (-5, -7), (8, 6), (6, 8)), 'n', (s.X + s.Y < 0, 'E'))
    s.part((s.ell(-6, -6, 3.6) & ~s.poly((-10, -8), (-8, -10), (-5, -7), (-7, -5))), 'E', (s.X > -5, 'n'))


def driver(s):
    s.part(s.poly((5, -7), (7, -5), (-1, 3), (-3, 1)), 'E')
    s.part(s.poly((-2, 0), (2, 4), (-4, 9), (-8, 5)), 'R', (s.X < -4, 'H'))


@icon('menu_v13/hangar', 'ui_v13/act_dismantle')
def _(s):
    driver(s)
    wrench(s)


@icon('menu_v13/research')
def _(s):
    s.part(s.box(-2, -8, 2, -2), 'S')
    s.part(s.box(-3, -9.5, 3, -7), 'G')
    s.part(s.ell(0, 3, 6.6), 'S', (s.Y > 1, 'l'), ((s.Y > 6), 'a'))
    paw(s, 0, 4, 'U')


@icon('menu_v13/launch', 'ui_v13/act_launch')
def _(s):
    s.part(s.poly((-2.5, 5), (2.5, 5), (0, 10)), 'O', (abs(s.X) < 1, '1'))
    s.part(s.poly((-4, 0), (-8.5, 5), (-8, 8), (-3, 5)), 'R', (s.X < -6, 'H'))
    s.part(s.poly((4, 0), (8.5, 5), (8, 8), (3, 5)), 'r')
    s.part(s.ell(0, -1.5, 5.2, 8.2) & (s.Y < 6), 'W', (s.X > 2, 'w'), (s.Y < -6, 'R'), ((s.Y < -6) & (s.X < -1), 'H'))
    s.part(s.ell(0, -1.4, 3.1), 'C', (s.X + s.Y < -3, 'S'))


@icon('menu_v13/mission')
def _(s):
    s.part(s.box(-7, -7, 7, 9), 'G', (s.X > 5, 'g'))
    s.part(s.box(-5, -5, 5, 7), 'W', ink=False)
    s.part(s.box(-3, -9, 3, -5), 'l', (s.Y < -7, 'S'))
    s.win(0, 1, '______ff _____ff_ ff__ff__ _ffff___ __ff____')


@icon('menu_v13/patrol')
def _(s):
    for x in (-4.6, 4.6):
        s.part(s.poly((x - 2.6, -6), (x + 2.6, -6), (x + 4, 3), (x - 4, 3)), 'O', (s.X < x - 1, 'Y'), (s.X > x + 2, 'D'))
        s.part(s.ell(x, 4, 4.4, 3.8), 'N')
        s.part(s.ell(x, 4, 3, 2.6), 'C', (s.X - x + s.Y < 3.4, 'S'), ink=False)
    s.part(s.box(-2, -3, 2, 1), 'd')


def gift(s, c='W', lo='w', bow='R', bowlo='r'):
    s.part(s.box(-7, -1, 7, 8), c, (s.X > 4, lo))
    s.part(s.box(-8, -4, 8, 0), c, (s.X > 5, lo))
    s.part(s.box(-1.5, -4, 1.5, 8), bow, ink=False)
    s.part(s.ell(-3.4, -6, 3, 2.2), bow, (s.X < -4, 'H'))
    s.part(s.ell(3.4, -6, 3, 2.2), bowlo)
    s.part(s.box(-1, -7, 1, -4), bow)


@icon('menu_v13/season')
def _(s):
    gift(s)


@icon('menu_v13/supply')
def _(s):
    crate(s)


@icon('icons_v14/collect_crate')
def _(s):
    crate(s, 'G', 'g', 't', 'T')
    star(s, 0, -4, 4)


@icon('icons_v12/item_elite')
def _(s):
    crate(s, 'd', 'B', 'T', 'M')
    paw(s, 0, 4, 'P')


@icon('menu_v13/trophy_bosses')
def _(s):
    s.part(s.poly((-8, 5), (-9, -5), (-4, 0), (0, -9), (4, 0), (9, -5), (8, 5)), 'T', (s.X < -3, '2'), (s.X > 4, 't'))
    s.part(s.box(-8, 4, 8, 8), 'R', (s.X > 3, 'r'))
    for x, c in ((-5, 'C'), (0, 'W'), (5, 'C')):
        s.part(s.box(x - 1, 5, x + 1, 7), c, ink=False)


CHICK = '''
____TT____
__TTTTTT__
_TTTTTTTT_
_TKTTTTKT_
_TKTDDTKT_
TTTTDDTTTT
TTTTTTTTTT
_TTTTTTTT_
__tTTTTt__
___D__D___
'''


@icon('icons_v14/letter')
def _(s):
    s.part(s.box(-9, -6, 9, 7), 'W', (s.Y > 5, 'w'), (s.X > 7, 'w'))
    for q in (-1, 1):
        s.part(s.poly((q * 9, -6), (q * 7, -6), (0, 1), (0, 3)), 'w', ink=False)
    s.part(s.ell(0, 2, 3.4), 'R', (s.X + s.Y > 3.4, 'r'), (s.ell(-1, 1, 1), 'U'))


@icon('icons_v14/cat')
def _(s):
    s.part(s.ell(0, 0, 9.4), 'l', (s.X + s.Y < -5, 'S'))
    catface(s, 0, 1)


@icon('icons_v14/chick')
def _(s):
    s.win(0, 0, outline(rows('''
___TT___ __TTTT__ _TTTTTT_ _TTTTTT_ TTTTTTTT TTTTTTTT _tTTTTt_ __t__t__''').repeat(2, 0).repeat(2, 1)))
    s.win(0, -1.5, 'KK____KK KK____KK ___DD___ ___DD___')


@icon('ui_v13/act_helpers')
def _(s):
    s.win(-4, 1, outline(rows(CHICK)))
    s.win(4.6, 1, outline(rows(CHICK)))


@icon('menu_v13/trophy_chick_level')
def _(s):
    cup(s, 2)
    s.win(0, -5, outline(rows(CHICK)))


@icon('menu_v13/trophy_flights')
def _(s):
    cup(s, 1)
    s.win(0, -4.4, 'WWWWWWWW WCSCCSCW _W_WW_W_')
    s.win(0, 0, '__R__ _RRR_ RRRRR R___R')


@icon('menu_v13/trophy_gear_owned')
def _(s):
    cup(s, 2)
    s.part(s.poly((-4, -9), (4, -9), (6.5, -6), (0, 2), (-6.5, -6)), 'A', (s.X < -2, 'P'), (s.X > 3, 'u'), (s.Y < -7, 'v'))


@icon('menu_v13/trophy_gear_upgrades')
def _(s):
    cup(s)
    s.win(0, -4, '__F__ _FFF_ FFFFF __F__ __F__ __F__')


@icon('menu_v13/trophy_kills')
def _(s):
    shield(s, 'a', 'l', 'N')
    star(s, 0, -1, 5.4, ink=False)


@icon('menu_v13/trophy_pilot_level')
def _(s):
    cup(s, 2)
    catface(s, 0, -3)


@icon('menu_v13/trophy_stages')
def _(s):
    ribbon(s)
    for i in range(4):
        for j in range(3):
            s.part(s.box(-8 + i * 4, -10 + j * 2, -6 + i * 4, -8 + j * 2) | s.box(-6 + i * 4, -9 + j * 2, -4 + i * 4, -7 + j * 2), 'W' if (i + j) % 2 else 'N', ink=False)
    s.part(s.ell(0, 1, 6), 'T', (s.X + s.Y < -3, '2'), (s.X + s.Y > 5, 't'))
    paw(s, 0, 1, 'd')


@icon('menu_v13/trophy_worlds')
def _(s):
    s.part(s.box(-5, 6, 5, 9), 'g')
    s.part(s.box(-1, 3, 1, 7), 't')
    s.part(s.ell(0, -1, 6.6), 'l', (s.X + s.Y < -5, 'S'), (s.X + s.Y > 4, 'a'))
    s.win(0, -1, '_FFF___F FFFF__FF _FF__FFF __F___FF _FFF____ __FF____')


# ---------------------------------------------------------------- 전투·재화
@icon('icons_v14/bolt')
def _(s):
    s.part(s.poly((1, -9), (7, -9), (3, -2), (8, -2), (-5, 9), (-1, 1), (-7, 1)), 'T', (s.X + s.Y * .4 < -2.4, '2'), (s.X > 3, 't'))


def yarn(s, x, y, r, c='R', lo='r', hi='H'):
    s.part(s.ell(x, y, r), c, ((s.X - x) + (s.Y - y) > r * .7, lo), ((s.X - x) + (s.Y - y) < -r * .8, hi))
    for k in range(-2, 3):
        d = abs((s.X - x) - (s.Y - y) * .6 - k * 3.2) < .55
        s.part(s.ell(x, y, r - 1) & d, lo if k % 2 else hi, ink=False)


@icon('icons_v14/bomb', 'cards_v13/yarn')
def _(s):
    s.part(s.poly((3, -5), (5, -8), (8, -8), (8, -6), (6, -6), (5, -3)), 'n')
    yarn(s, -1.4, 1.8, 7)
    s.win(7.4, -7.6, '_1_1_ __2__ 12U21 __2__ _1_1_')


@icon('icons_v14/calendar')
def _(s):
    s.part(s.box(-8, -7, 8, 8), 'W', (s.X > 6, 'w'), (s.Y < -3, 'R'), ((s.Y < -5), 'H'))
    for x in (-4, 4):
        s.part(s.box(x - 1, -9.4, x + 1, -5), 'n')
    paw(s, 0, 2.6, 'O')


@icon('icons_v14/codex')
def _(s):
    s.part(s.poly((-9, -6), (0, -4), (9, -6), (9, 6), (0, 8), (-9, 6)), 'a')
    s.part(s.poly((-8, -8), (0, -5), (0, 6), (-8, 4)), 'W', (s.X > -2, 'w'))
    s.part(s.poly((8, -8), (0, -5), (0, 6), (8, 4)), 'U', (s.X < 2, 'w'))
    s.win(4.4, -1, '_O_O_ O_O_O _OOO_ _O_O_')
    for y in (-4, -1, 2):
        s.win(-4.5, y, 'nnnn_ __nnn')


@icon('icons_v14/coin')
def _(s):
    coin(s)
    paw(s, 0, 0, '2')


@icon('icons_v14/crosshair', 'cards_v13/attack')
def _(s):
    ring(s, 7.4, 2.2, 'O', 'Y')
    for a, b, c, d in ((-1, -9.6, 1, -4), (-1, 4, 1, 9.6), (-9.6, -1, -4, 1), (4, -1, 9.6, 1)):
        s.part(s.box(a, b, c, d), 'T')
    s.part(s.box(-1, -1, 1, 1), 'R')


@icon('icons_v14/fast_forward')
def _(s):
    s.part(s.poly((0, -8), (9, 0), (0, 8)), 'T', (s.Y > 2, 't'))
    s.part(s.poly((-9, -8), (0, 0), (-9, 8)), 'T', (s.Y < -2, '2'), (s.Y > 2, 't'))


@icon('icons_v14/gem')
def _(s):
    s.part(s.poly((0, -10), (2.6, -2.6), (10, 0), (2.6, 2.6), (0, 10), (-2.6, 2.6), (-10, 0), (-2.6, -2.6)), 'C', (s.X + s.Y < -1, 'S'), (s.X + s.Y > 3, 'c'))
    s.part(s.ell(0, 0, 2), 'U', ink=False)


@icon('icons_v14/gene')
def _(s):
    for y in range(-9, 9):
        a = math.sin(y * .42) * 5
        if y % 3 == 0:
            s.part(s.box(min(a, -a), y, max(a, -a), y + 1), 'W', ink=False)
    for q, c in ((1, 'F'), (-1, 'C')):
        m = np.zeros_like(s.a, bool)
        for y in range(-9, 9):
            a = math.sin(y * .42) * 5 * q
            m |= s.box(a - 1.6, y, a + 1.6, y + 1)
        s.part(m, c)


@icon('icons_v14/heal', 'cards_v13/repair')
def _(s):
    s.part(s.box(-8, -5, 8, 7), 'W', (s.X > 5, 'w'), (s.Y < -3, 'R'), (s.Y > 5, 'R'))
    s.part(s.ell(0, -5.4, 8.4, 3), 'E', (s.Y > -5, 'n'))
    s.win(0, 1.6, '__RR__ __RR__ RRRRRR RRRRRR __RR__ __RR__')


@icon('icons_v14/hourglass')
def _(s):
    s.part(s.poly((-6, -7), (6, -7), (1, 0), (6, 7), (-6, 7), (-1, 0)), 'S', ((s.Y > -4) & (s.Y < 0), 'l'), (s.Y > 4, 'l'), ((abs(s.X) < .6) & (s.Y > 0), 'l'))
    s.part(s.box(-7, -9.4, 7, -7), 'T', (s.X > 2, 't'))
    s.part(s.box(-7, 7, 7, 9.4), 'T', (s.X > 2, 't'))


@icon('icons_v14/key')
def _(s):
    s.part(s.poly((-3, -1), (-1, -3), (8, 6), (6, 8)), 'T', (s.X + s.Y > 8, 't'))
    s.part(s.poly((7, 3), (9, 5), (6, 8), (4, 6)), 't')
    s.part(s.ell(-4, -4, 5) & ~s.ell(-4, -4, 1.8), 'T', (s.X + s.Y < -9, '2'))


def magnet(s, y=0):
    m = (s.ell(0, y - 1, 8) & ~s.ell(0, y - 1, 3.4) & (s.Y < y)) | s.box(-8, y - .5, -3.4, y + 7) | s.box(3.4, y - .5, 8, y + 7)
    s.part(m, 'R', (s.X < -5, 'H'), (s.X > 5, 'r'), (s.Y > y + 3, 'E'), ((s.Y > y + 3) & (s.X > 5), 'n'))


@icon('icons_v14/magnet', 'cards_v13/magnet')
def _(s):
    magnet(s, 1)


@icon('icons_v14/magnet_drop')
def _(s):
    magnet(s, -2)
    for x in (-6, 0, 6):
        s.win(x, 8, '_1 11 1_')


@icon('icons_v14/pause')
def _(s):
    for x in (-7, 2):
        s.part(s.box(x, -8, x + 5, 8), 'W', (s.X > x + 3, 'w'))


@icon('icons_v14/refresh')
def _(s):
    m = s.ell(0, 0, 8) & ~s.ell(0, 0, 4.6)
    s.part(m & (s.Y < -1) | s.poly((3, -4), (10, -4), (6.5, 1)), 'F', (s.X < -3, 'E'))
    s.part(m & (s.Y > 1) | s.poly((-3, 4), (-10, 4), (-6.5, -1)), 'f', (s.X < 0, 'F'))


@icon('icons_v14/relic_dust')
def _(s):
    s.part(s.ell(0, 3.4, 8, 6), 'G', (s.X < -3, 'Y'), (s.X > 4, 'g'))
    s.part(s.box(-4, -5, 4, -1), 'g')
    s.part(s.ell(0, -5.4, 6, 2.4), 'u', (s.X < 0, 'A'))
    s.part(s.box(-5, -3, 5, -1), 'T', ink=False)
    paw(s, 0, 4, 'W')
    spark(s, 7, -7)


@icon('icons_v14/stardust')
def _(s):
    s.part(s.ell(0, 2.6, 7.4, 6.4), 'W', (s.X > 3, 'w'), (s.Y > 6, 'e'))
    s.part(s.poly((-5, -8), (5, -8), (2.4, -3), (-2.4, -3)), 'W', (s.X > 1, 'w'))
    s.part(s.box(-3, -4, 3, -2), 'O')
    star(s, 0, 3, 4.6, ink=False)
    for x, y in ((-7, 7), (7, 7), (8, 3)):
        s.part(s.box(x - 1, y - 1, x + 1, y + 1), 'T')


@icon('icons_v14/rotate')
def _(s):
    s.part(s.box(-5, -9, 5, 9), 'N', ((abs(s.X) < 3.6) & (abs(s.Y) < 7), 'l'), ((s.X + s.Y < -3) & (abs(s.X) < 3.6) & (abs(s.Y) < 7), 'S'))
    s.part(s.box(-9, 1, 5, 4) | s.poly((4, -1.5), (10, 2.5), (4, 6.5)), 'T', (s.Y > 3, 't'))


@icon('icons_v14/season')
def _(s):
    ribbon(s, 'A', 'u')
    star(s, 0, -1.4, 9)
    paw(s, 0, -1, 'd')


@icon('icons_v14/shield', 'cards_v13/hull')
def _(s):
    shield(s, 'l', 'S', 'a')
    paw(s, 0, -1.5, 'U')


@icon('icons_v14/speed')
def _(s):
    s.part(s.poly((1, -5), (9.5, -9), (9, -5), (7, -1), (2, 1)), 'S', (s.Y > -4, 'L'))
    s.part(s.box(-5, -5, 1, 3) | s.ell(-4, 4, 6, 4), 'W', (s.Y > 5, 'w'), (s.Y < -3, 'O'))
    s.win(-6, 4, 'O_O OOO')


@icon('icons_v14/token')
def _(s):
    coin(s, face='R')
    s.win(0, 0, 'WW___WW WWW_WWW _WWWWW_ __WWW__ _WWWWW_ WWW_WWW WW___WW')


@icon('icons_v14/ult_star')
def _(s):
    s.part(s.poly((-3, 0), (3, 0), (8, 10), (-8, 10)), 'Y', (abs(s.X) < 2, '2'), ink=False)
    star(s, 0, -3, 7)


@icon('icons_v11/blueprint')
def _(s):
    s.part(s.box(-6, -7, 9, 7), 'a', (s.Y > 5, 'N'))
    s.part(s.box(-9, -8, -5, 8), 'l', (s.X < -8, 'S'), (s.X > -6.5, 'a'))
    paw(s, 2, 0, 'S')


@icon('icons_v11/churu')
def _(s):
    s.part(s.poly((-9, 5), (-5, 9), (-3, 6), (-6, 3)), 'Y')
    s.part(s.poly((-6, 2), (3, -8), (9, -3), (-2, 7)), 'P', (s.X + s.Y < -4, 'W'), (s.X + s.Y > 3.6, 'p'))
    s.part(s.poly((3, -8), (5, -9.6), (10, -5), (9, -3)), 'R')
    s.win(1.2, -.6, '_W_W_ W_W_W _WWW_ _W_W_')


@icon('icons_v11/egg')
def _(s):
    s.part(s.ell(0, 1, 7.4, 8.6), 'W', (s.X > 3, 'w'), (s.Y > 7, 'w'))
    star(s, -1, 2, 5, 'O', 'Y', 'D', ink=False)
    s.win(3, -4.6, 'K_K__ _K_K_ ___K_')


# ---------------------------------------------------------------- 행동
@icon('ui_v13/act_check')
def _(s):
    s.part(s.poly((-9, 0), (-6, -3), (-2, 1), (6, -8), (9, -5), (-2, 7)), 'F', (s.Y < -3, 'E'), (s.Y > 3, 'f'))


@icon('ui_v13/act_cross')
def _(s):
    s.part(s.poly((-8, -5), (-5, -8), (8, 5), (5, 8)) | s.poly((8, -5), (5, -8), (-8, 5), (-5, 8)), 'R', (s.Y < -3, 'H'), (s.Y > 3, 'r'))


@icon('ui_v13/act_feed')
def _(s):
    for x, y in ((-3, -5), (3, -5), (0, -7), (-5, -2), (5, -2), (0, -3)):
        s.part(s.ell(x, y, 2.6), 'g', (s.X + s.Y < x + y - 1, 'G'))
    s.part(s.poly((-7, -1), (7, -1), (9, 7), (-9, 7)), 'l', (s.Y < 1, 'S'), (s.X > 4, 'a'))
    paw(s, 0, 3.6, 'W')


@icon('ui_v13/act_heart')
def _(s):
    s.part(s.ell(-3.8, -3, 4.6) | s.ell(3.8, -3, 4.6) | s.poly((-8, -1), (8, -1), (0, 8.6)), 'P', (s.X + s.Y < -7, 'U'), (s.X + s.Y > 3, 'p'))


def lock(s, open_):
    m = s.ell(3 if open_ else 0, -4, 5) & ~s.ell(3 if open_ else 0, -4, 2.6) & (s.Y < (-4 if open_ else 0))
    s.part(m | (s.box(-2, -4, .4, 0) if open_ else m), 'n', (s.Y < -7, 'E'))
    s.part(s.box(-7, -1, 7, 9), 'T', (s.X < -5, '2'), (s.X > 4, 't'))
    s.win(0, 4, 'KK KK KK KK')


@icon('ui_v13/act_lock')
def _(s):
    lock(s, False)


@icon('ui_v13/act_unlock')
def _(s):
    lock(s, True)


@icon('ui_v13/act_promote')
def _(s):
    star(s, -1, -1, 8.6)
    s.part(s.poly((5, 0), (9.6, 5), (7, 5), (7, 9), (3, 9), (3, 5), (.4, 5)), 'F')


@icon('ui_v13/icon_home')
def _(s):
    s.part(s.box(-6, -1, 6, 8), 'W', (s.X > 3, 'w'))
    s.part(s.poly((-9.6, 0), (0, -9), (9.6, 0)), 'O', (s.X > 2, 'D'))
    s.part(s.box(-2, 3, 2, 8), 'd', ink=False)


@icon('ui_v13/icon_play')
def _(s):
    s.part(s.poly((-6, -9), (9, 0), (-6, 9)), 'W', (s.Y > 2, 'w'))


@icon('ui_v13/icon_settings')
def _(s):
    m = s.ell(0, 0, 6.6) | s.box(-1.6, -9, 1.6, 9) | s.box(-9, -1.6, 9, 1.6)
    m |= s.poly((-7.4, -5), (-5, -7.4), (7.4, 5), (5, 7.4)) | s.poly((7.4, -5), (5, -7.4), (-7.4, 5), (-5, 7.4))
    s.part(m & ~s.ell(0, 0, 3), 'W', (s.X + s.Y > 5, 'w'))


@icon('ui_v13/icon_stats')
def _(s):
    for x, y, c in ((-7, 2, 'l'), (-2, -3, 'F'), (3, -8, 'O')):
        s.part(s.box(x, y, x + 4, 7), c)
    s.part(s.box(-9, 7, 9, 9), 'W')


# ---------------------------------------------------------------- 상점
@icon('shop_v1/ad')
def _(s):
    s.win(0, -8, 'n____n _n__n_ __nn__')
    s.part(s.box(-9, -6, 9, 7), 'l', (s.Y < -4, 'S'), (s.X > 6, 'a'))
    s.part(s.box(-7, -4, 5, 5), 'N')
    s.part(s.poly((-3, -3), (3, .5), (-3, 4)), 'W', ink=False)
    s.win(7, -1, 'T T K T')


@icon('shop_v1/adpass')
def _(s):
    ticket(s, 'T', '2', 't')
    s.part(s.poly((-4, -3), (2, .5), (-4, 4)), 'W')


@icon('shop_v1/fund')
def _(s):
    s.part(s.poly((-7, -3), (-6, -8), (-2, -5), (2, -5), (6, -8), (7, -3)), 'T')
    s.part(s.ell(0, 1.6, 8.6, 6.8), 'T', (s.X + s.Y < -5, '2'), (s.Y > 5, 't'))
    s.win(0, 0, 'K______K KK____KK ___DD___ __K__K__')
    s.part(s.box(-3, -5.6, 3, -4), 'd', ink=False)


@icon('shop_v1/monthly')
def _(s):
    s.part(s.box(-9, -8, 4, 6), 'W', (s.Y < -5, 'R'))
    paw(s, -2.5, 0, 'O')
    s.part(s.box(1, -1, 9, 9), 'l', (s.Y < 1, 'S'), (s.X > 7, 'a'))
    s.win(5, 5, '_OO_O OOOOO _OO_O')


@icon('shop_v1/starter')
def _(s):
    for x, y in ((-4, -4), (4, -5), (0, -7)):
        s.part(s.ell(x, y, 2.8), 'G', (s.X < x, 'Y'))
    s.part(s.box(-8, -2, 8, 9), 'R', (s.X > 4, 'r'), (s.Y < 0, 'H'))
    s.part(s.box(-1.5, -2, 1.5, 9), 'T', ink=False)


@icon('shop_v1/supporter')
def _(s):
    s.part(s.poly((-9, -4), (-8, -9.6), (-3, -7), (3, -7), (8, -9.6), (9, -4)), 'T')
    s.part(s.box(-9, -7, 9, 9) & ~s.box(-6, -4, 6, 6), 'T', (s.X < -7, '2'), (s.X > 7, 't'))
    star(s, 5, 6, 4.6)


# ---------------------------------------------------------------- 무기·궁극 카드 그림
def shot(s, x, y, a, c='T', n=3):
    for i in range(n):
        q = 3 + i * 2.6
        s.part(s.ell(x + math.cos(a) * q, y + math.sin(a) * q, 1.4), c, ink=False)


def burst(s, x, y, r, c='O', hi='1', n=8):
    p = []
    for i in range(n * 2):
        a, q = i * math.pi / n, r if i % 2 == 0 else r * .58
        p.append((x + math.cos(a) * q, y + math.sin(a) * q))
    s.part(s.poly(*p), c)
    s.part(s.ell(x, y, r * .5), hi, ink=False)


def pawfist(s, x=0, y=0):
    s.part(s.ell(x, y + 1, 6.6, 6), 'O', (s.X < x - 3, 'Y'), (s.Y > y + 5, 'D'))
    paw(s, x, y + 1, 'P')


@icon('icons_v12/paw', 'cards_v13/orbit', w=22, h=22)
def _(s):
    burst(s, 0, 0, 10.6, 'T', '2', 9)
    pawfist(s)


@icon('icons_v12/paw_orbit', 'cards_v13/ult_orbit', w=24, h=24)
def _(s):
    burst(s, 0, 0, 11.8, 'R', 'O', 10)
    pawfist(s)
    for x, y in ((-9, -8), (9, 8)):
        s.part(s.ell(x, y, 2.4), 'P')


def ball(s, x, y, r):
    s.part(s.ell(x, y, r), 'T', (s.X - x + (s.Y - y) * .5 > r * .3, 'l'), (abs(s.X - x + (s.Y - y) * .5) < 1.3, 'R'), (s.X - x + s.Y - y < -r * .9, '2'))


@icon('cards_v13/bounce')
def _(s):
    ball(s, 1, -2, 6.6)
    s.win(-1, 8, 'T___T___T _T_T_T_T_ __T___T__')


@icon('icons_v12/paw_bounce', 'cards_v13/ult_bounce', w=24, h=24)
def _(s):
    ball(s, 1, -3, 7.4)
    ball(s, -7.6, 6.6, 3.2)
    ball(s, 8, 7, 3.2)
    spark(s, -8, -7)


def claw(s, c, hi, lo, k=1.0):
    for i in range(3):
        x = (i - 1) * 5 * k
        s.part((s.ell(x - 3, 0, 8 * k, 9.4 * k)) & ~s.ell(x - 6 * k, -1, 8 * k, 9.4 * k) & (s.X > x - 2), c, (s.Y < -3, hi), (s.Y > 4, lo))


@icon('cards_v13/crescent')
def _(s):
    claw(s, 'O', 'Y', 'D')


@icon('icons_v12/paw_crescent', 'cards_v13/ult_crescent', w=24, h=24)
def _(s):
    claw(s, 'C', 'U', 'c', 1.2)


@icon('cards_v13/laser')
def _(s):
    s.part(s.poly((-9, -7), (-6, -10), (1, -3), (-2, 0)), 'R', (s.X + s.Y < -9, 'H'))
    s.part(s.poly((0, 0), (1.6, -1.6), (8, 5), (6.4, 6.6)), 'P', ink=False)
    burst(s, 6.6, 6.4, 3.4, 'R', 'U', 6)


@icon('icons_v12/paw_laser', 'cards_v13/ult_laser', w=24, h=24)
def _(s):
    for x in (-9, 9):
        s.part(s.box(x - 2.6, -8, x + 2.6, -2), 'a', (s.Y < -5, 'l'))
    s.part(s.poly((-1.6, 0), (1.6, 0), (4, 12), (-4, 12)), 'R', (abs(s.X) < 1.4, 'U'), ink=False)
    s.part(s.ell(0, -4.6, 5.6), 'W', (s.X > 2, 'w'))
    s.part(s.ell(0, -3.6, 2.6), 'R', (s.X + s.Y < -5, 'H'))


@icon('cards_v13/mortar', 'icons_v12/mortar')
def _(s):
    s.part(s.box(-7, 4, 5, 9), 'n', (s.Y > 7, 'N'))
    s.part(s.poly((-7, 5), (1, -6), (6, -2), (0, 7)), 'O', (s.X + s.Y < -3, 'Y'), (s.X - s.Y > 2, 'D'))
    s.part(s.ell(4, -4.6, 3.6, 3), 'd')
    s.part(s.ell(8, -8, 1.8), '1')


@icon('icons_v12/mortar_mount')
def _(s):
    s.part(s.box(-6, -9, 6, 4), 'O', (s.X < -3, 'Y'), (s.X > 3, 'D'))
    s.part(s.ell(0, 5, 7, 4.4), 'O', (s.X < -3, 'Y'))
    s.part(s.ell(0, 5.4, 4.4, 2.8), 'b', ink=False)
    paw(s, 0, -4, 'W')


@icon('cards_v13/ult_mortar', w=24, h=24)
def _(s):
    burst(s, 0, 7, 9, 'O', '1', 9)
    for x in (-8, 0, 8):
        s.part(s.box(x - 1.4, -11, x + 1.4, -5), 'T', ink=False)
        s.part(s.ell(x, -2.6 + abs(x) * -.2, 3.2, 4), 'd', (s.X < x, 'O'))


def gun(s, x, y, flip=1):
    s.part(s.ell(x, y, 5, 5.4), 'W', (s.X * flip > x * flip + 2, 'w'), (s.Y < y - 2.6, 'O'))
    for q in (-2.6, .6):
        a, b = sorted((x + 3 * flip, x + 9 * flip))
        s.part(s.box(a, y + q, b, y + q + 2), 'n', (s.Y < y + q + 1, 'E'))


@icon('cards_v13/vulcan')
def _(s):
    gun(s, -4, 0)
    for y in (-4, 0, 4):
        s.part(s.box(7, y - .6, 9.6, y + .8), '1', ink=False)


@icon('cards_v13/ult_vulcan', w=24, h=24)
def _(s):
    burst(s, 0, 0, 11.6, 'T', '2', 11)
    gun(s, 2.6, -3.6)
    gun(s, -2.6, 4, -1)


@icon('icons_v12/paw_yarn', 'cards_v13/ult_yarn', w=24, h=24)
def _(s):
    burst(s, 1, -1, 11.4, 'O', '1', 10)
    yarn(s, -1, 1.4, 8)


@icon('cards_v13/zap')
def _(s):
    for q in (-1, 1):
        for k in (-1, 0, 1):
            s.part(s.poly((q * 1, k * 1.6), (q * 5, k * 5 - 1.4), (q * 5.4, k * 4 + .6), (q * 9.6, k * 7.4)), 'C', ink=True)
    s.part(s.poly((-2.4, -1.6), (2.4, -1.6), (0, 2)), 'P')


@icon('icons_v12/paw_zap', w=24, h=24)
def _(s):
    for q in (-1, 1):
        for k in (-1, 0, 1):
            s.part(s.poly((q * 1, k * 2), (q * 6, k * 6 - 1.8), (q * 6.6, k * 5 + .8), (q * 11.6, k * 9)), 'T', (abs(s.X) > 7, '2'))
    s.part(s.poly((-3, -2), (3, -2), (0, 2.6)), 'P')


@icon('cards_v13/ult_zap', w=24, h=24)
def _(s):
    for x in (-6, 0, 6):
        s.part(s.poly((x, 1), (x + 3, 1), (x + 1, 6), (x + 3, 6), (x - 2, 12), (x - 1, 7), (x - 3, 7)), 'T')
    s.part(s.ell(-5.6, -3, 5) | s.ell(5.6, -3, 5) | s.ell(0, -5, 6), 'N', (s.Y < -6, 'V'), (s.Y > 0, 'z'))
    s.win(0, -4, 'TT____TT TKT__TKT _TT__TT_')


@icon('icons_v12/cloud')
def _(s):
    s.part(s.poly((-7, -4), (-6, -9), (-2, -5)) | s.poly((7, -4), (6, -9), (2, -5)), 'N')
    s.part(s.ell(-4.6, 1, 5) | s.ell(4.6, 1, 5) | s.ell(0, -1, 6.4), 'N', (s.Y < -4, 'V'), (s.Y > 4, 'z'))
    s.win(0, 0, 'TT__TT KT__TK ______ __PP__')


@icon('cards_v13/cooldown')
def _(s):
    s.part(s.poly((0, -9), (8, -5), (8, 5), (0, 9), (-8, 5), (-8, -5)), 'l', (s.Y < -4, 'S'), (s.X > 1, 'a'))
    s.win(0, 0, '__UUU _UUU_ UUUUU __UU_ _UU__ _U___')


@icon('cards_v13/speed')
def _(s):
    for x in (-3.4, 3.4):
        s.part(s.poly((x - 2.4, 3), (x + 2.4, 3), (x, 10)), 'C', (abs(s.X - x) < 1, 'U'))
        s.part(s.box(x - 3, -4, x + 3, 4), 'O', (s.X < x - 1, 'Y'), (s.Y > 2, 'n'))
        s.part(s.poly((x - 3, -4), (x + 3, -4), (x, -9.6)), 'W')


@icon('icons_v12/item_bullet')
def _(s):
    coin(s, 'C', 'S', 'c', 'a')
    s.win(0, 0, '_S_S_S_ _SSSSS_ _UUUUU_ _UUUUU_ _T_T_T_')


@icon('icons_v12/item_missile')
def _(s):
    coin(s, 'O', 'Y', 'D', 'd')
    s.win(0, 0, '__ll__ _lSSl_ _lKKl_ _lWWl_ __WW__ _l__l_')


@icon('icons_v12/satellite')
def _(s):
    for x in (-7.4, 7.4):
        s.part(s.box(x - 2, -3, x + 2, 3), 'l', (s.Y < 0, 'S'))
    s.part(s.poly((-5, -3), (-4, -8), (0, -5), (4, -8), (5, -3)), 'W')
    s.part(s.ell(0, 0, 5.4), 'W', (s.X > 2, 'w'))
    s.part(s.ell(0, 0, 2.6), 'R', (s.X + s.Y < -1.6, 'H'))


@icon('icons_v12/mothership')
def _(s):
    s.part(s.poly((-7, -3), (-5, -9), (-1, -5)) | s.poly((7, -3), (5, -9), (1, -5)), 'l')
    s.part(s.ell(0, 1, 7.6, 7.6), 'l', (s.X + s.Y < -5, 'S'), (s.Y > 5, 'a'))
    s.part(s.ell(0, 4, 4.4, 3.6), 'W', ink=False)
    s.win(0, -.6, 'KK___KK KK___KK')


@icon('icons_v12/para')
def _(s):
    s.part(s.poly((-7, -3), (-5, -9), (-1, -5)) | s.poly((7, -3), (5, -9), (1, -5)), 'O')
    s.part(s.ell(0, 1, 7.4), 'a', (s.X + s.Y < -5, 'l'), (s.Y > 5, 'O'))
    s.part(s.ell(0, 0, 4), 'W')
    s.part(s.ell(0, 0, 2.2), 'K', (s.X + s.Y < -1, 'C'), ink=False)


@icon('icons_v12/tuna')
def _(s):
    s.part(s.poly((-3, 7), (3, 7), (5, 10), (-5, 10)), 'T')
    s.part(s.poly((-5, -1), (-9, 3), (-5, 4)) | s.poly((5, -1), (9, 3), (5, 4)) | s.poly((-2, -7), (0, -10), (2, -7)), 'T')
    s.part(s.ell(0, 0, 5.4, 8), 'a', (s.X < -3, 'l'), ((s.Y > 1), 'W'), ((s.Y > 1) & (s.X > 3), 'e'))
    s.win(0, -1.6, 'UK__KU KK__KK')


@icon('icons_v12/turret')
def _(s):
    for x in (-3.4, 3.4):
        s.part(s.box(x - 1.6, -9, x + 1.6, -2), 'O', (s.Y < -7, 'd'))
    s.part(s.ell(0, 2, 7.4, 6.4), 'O', (s.X + s.Y < -3, 'Y'), (s.Y > 5, 'D'))
    paw(s, 0, 2.6, 'W')


# ---------------------------------------------------------------- 개조·습성 카드 그림 (v15.6)
def arrow(s, pts, c='R', lo='r', w=1.5, head=4.2):
    """점들을 잇는 굵은 화살표."""
    m = np.zeros_like(s.a, dtype=bool)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
        for i in range(n + 1):
            m |= s.ell(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, w)
    (x0, y0), (x1, y1) = pts[-2:]
    a = math.atan2(y1 - y0, x1 - x0)
    tip = (x1 + math.cos(a) * head, y1 + math.sin(a) * head)
    side = [(x1 + math.cos(a + q) * head, y1 + math.sin(a + q) * head) for q in (2.0, -2.0)]
    m |= s.poly(tip, *side)
    s.part(m, c, (s.Y > max(y0, y1), lo))


def flame(s, x, y, k=1.0):
    s.part(s.poly((x - 6 * k, y + 5 * k), (x - 5 * k, y - 1 * k), (x - 2 * k, y - 3 * k), (x, y - 9 * k), (x + 3 * k, y - 4 * k),
                  (x + 5 * k, y - 5 * k), (x + 6 * k, y + 4 * k), (x + 3 * k, y + 8 * k), (x - 3 * k, y + 8 * k)), 'O', (s.Y > y + 5 * k, 'R'))
    s.part(s.ell(x, y + 4 * k, 3 * k, 3.6 * k), '1', (s.Y > y + 5 * k, '2'), ink=False)


def heart(s, x, y, k=1.0, c='R', hi='H', lo='r'):
    s.part(s.ell(x - 3 * k, y - 2 * k, 3.6 * k) | s.ell(x + 3 * k, y - 2 * k, 3.6 * k)
           | s.poly((x - 6.4 * k, y - .6 * k), (x + 6.4 * k, y - .6 * k), (x, y + 6.6 * k)), c,
           (s.X + s.Y < x + y - 5 * k, hi), (s.X + s.Y > x + y + 4.5 * k, lo))


def cathead(s, x, y, c='O', hi='Y', lo='D', eyes=True):
    for q in (-1, 1):
        s.part(s.poly((x + q * 6, y - 1), (x + q * 6, y - 8), (x + q * 1.4, y - 4)), c)
        s.part(s.box(x + q * 4 - .6, y - 5, x + q * 4 + .6, y - 3.4), 'P', ink=False)
    s.part(s.ell(x, y, 6.6, 5.2), c, (s.Y < y - 3, hi), (s.Y > y + 3, lo))
    s.part(s.ell(x, y + 2.2, 3, 2), 'W', ink=False)
    if eyes:
        for q in (-1, 1):
            s.part(s.box(x + q * 3 - .6, y - 1.4, x + q * 3 + .6, y + .6), 'K', ink=False)
    s.part(s.box(x - .6, y + .6, x + .6, y + 1.6), 'p', ink=False)


@icon('cards_v13/mod_more')
def _(s):
    for x, y in ((-5, 4), (5, 4)):
        s.part(s.ell(x, y, 4), 'T', (s.X - x + s.Y - y < -2, '2'), (s.X - x + s.Y - y > 3, 't'))
    s.part(s.box(-1.6, -9, 1.6, 0) | s.box(-5, -6, 5, -3), 'F', (s.X < -2, 'E'), (s.Y > -4, 'f'))


@icon('cards_v13/mod_big')
def _(s):
    s.part(s.ell(-6, 6, 3), 'T', (s.X + s.Y < -1.4, '2'))
    s.part(s.ell(3, -2, 6.4), 'T', (s.X + s.Y < -3, '2'), (s.X + s.Y > 6, 't'))


@icon('cards_v13/mod_fast')
def _(s):
    for y, c, lo in ((-5, '1', 'T'), (0, 'Y', 'O'), (5, 'O', 'D')):
        s.part(s.poly((-7, y + 3), (0, y - 4), (7, y + 3), (7, y + 6), (0, y), (-7, y + 6)), c, (s.X > 1, lo))


@icon('cards_v13/mod_pierce')
def _(s):
    s.part(s.ell(0, 1, 3.4, 8) & ~s.ell(0, 1, 1.4, 5.4), 'C', (s.X < -1.6, 'S'))
    arrow(s, [(-8, 1), (4, 1)])


@icon('cards_v13/mod_bounce')
def _(s):
    s.part(s.box(-9, 7, 9, 9), 'n', (s.Y < 8, 'E'))
    arrow(s, [(-8, -5), (-3, 4), (1, -3), (5, -6)], w=1.2)
    s.win(-5, 5, 'T_T')


@icon('cards_v13/mod_home')
def _(s):
    m = s.ell(3, -3, 6.6) & ~s.ell(3, -3, 4.2)
    s.part(m, 'R', (s.Y < -5, 'H'))
    s.part(s.ell(3, -3, 1.6), 'R')
    s.part(s.ell(-7, 8, 2) | s.ell(-7.4, 3.6, 1.4) | s.ell(-6, .4, 1.2), 'T', (s.Y < 3, '2'))


@icon('cards_v13/mod_split')
def _(s):
    for x, y in ((-7, -4), (0, -7), (7, -4)):
        s.part(s.ell(x, y, 2.6), 'T', (s.X - x + s.Y - y < -1, '2'))
    s.part(s.ell(0, 6, 3.6), 'O', (s.X + s.Y < 4, 'Y'))
    s.win(0, 0, '1___1___1 _1__1__1_ __1_1_1__')


@icon('cards_v13/mod_back')
def _(s):
    arrow(s, [(-5, 8), (-5, -2), (-3, -6), (1, -7.4), (4, -5), (5, -1), (5, 3)], 'C', 'c')


@icon('cards_v13/mod_hot')
def _(s):
    flame(s, 0, 0)


@icon('cards_v13/mod_cold')
def _(s):
    m = np.zeros_like(s.a, dtype=bool)
    for i in range(3):
        a = i * math.pi / 3 + math.pi / 2
        for q in range(-8, 9):
            m |= s.ell(math.cos(a) * q, math.sin(a) * q, .9)
        for e in (-1, 1):
            for t in (-.8, .8):
                for q in range(3):
                    m |= s.ell(math.cos(a) * e * 4.6 + math.cos(a + t + (math.pi if e < 0 else 0)) * q,
                               math.sin(a) * e * 4.6 + math.sin(a + t + (math.pi if e < 0 else 0)) * q, .8)
    s.part(m, 'S', (s.Y > 3, 'C'))


@icon('cards_v13/mod_fifth')
def _(s):
    for x in (-7, -2.4, 2.4, 7):
        s.part(s.ell(x, 7, 1.7), 'T', (s.Y < 6.4, '2'))
    star(s, 0, -2, 7.4, 'O', 'Y', 'D')


def kibble(s, x, y, k=1.0):
    """건사료: 네 귀 달린 갈색 알."""
    m = s.box(x - 3 * k, y - 1.6 * k, x + 3 * k, y + 1.6 * k)
    for a in (-1, 1):
        for b in (-1, 1):
            m |= s.ell(x + a * 3.2 * k, y + b * 1.7 * k, 2 * k)
    s.part(m, 'G', (s.Y < y - 1.6 * k, 'Y'), (s.Y > y + 1.6 * k, 'g'))


@icon('cards_v13/mod_fetch')
def _(s):
    kibble(s, -3, 3, 1.1)
    kibble(s, 4, -4, 1.0)


@icon('cards_v13/kibble', w=13, h=11)
def _(s):
    kibble(s, 0, 0, 1)


@icon('cards_v13/hab_wiggle', w=22, h=22)
def _(s):
    s.part(s.poly((-1, -4), (-2, -9), (3, -10), (4, -8), (1, -6), (2, -3)), 'O', (s.Y < -8, 'Y'))
    s.part(s.ell(0, 3, 8, 6.6), 'O', (s.Y < -1, 'Y'), (s.Y > 7, 'D'))
    s.part(s.ell(-5, 8, 2.6, 1.8) | s.ell(5, 8, 2.6, 1.8), 'W')
    for x in (-10, 10):
        s.part(s.box(x - .6, -1, x + .6, 4), '1', ink=False)


@icon('cards_v13/hab_hunt', w=22, h=22)
def _(s):
    cathead(s, -3, 4)
    for x in (3, 6, 9):
        s.part(s.poly((x, -9), (x + 1.8, -8), (x - 2.4, 1), (x - 3.4, 0)), 'R', (s.Y < -5, 'H'), ink=False)


@icon('cards_v13/hab_liquid', w=22, h=22)
def _(s):
    s.part(s.ell(0, 6, 10, 3.6), 'O', (s.Y < 4, 'Y'), (s.Y > 7.4, 'D'))
    cathead(s, 0, 0)


@icon('cards_v13/hab_groom', w=22, h=22)
def _(s):
    cathead(s, -2, 3)
    s.part(s.ell(-2, 7.4, 1.4, 1.8), 'P', ink=False)
    heart(s, 6, -6, .62)


@icon('cards_v13/hab_high', w=22, h=24)
def _(s):
    s.part(s.box(-1.6, 1, 1.6, 10), 'G', ((s.Y.astype(int) % 2) == 0, 'g'))
    s.part(s.box(-8, 9, 8, 11), 'l', (s.Y < 10, 'S'))
    s.part(s.box(-8, 1, 8, 4), 'l', (s.Y < 2, 'S'))
    cathead(s, 0, -3)


@icon('cards_v13/hab_push', w=22, h=22)
def _(s):
    s.part(s.poly((-1, -4), (8, -1), (5, 8), (-1, 6)), 'D', (s.X + s.Y < 1, 'O'), (s.X > 6, 'd'))
    s.part(s.ell(3, -6, 3.4) | s.ell(7.6, -5, 2.6), 'F', (s.Y < -7, 'E'))
    s.part(s.ell(-6, 0, 3.6, 3), 'O', (s.Y < -1, 'Y'))
    s.part(s.box(-11, -1.6, -7, 2), 'O')
    s.win(-6, 9, '1_1___1')


@icon('cards_v13/hab_loaf', w=22, h=22)
def _(s):
    s.part(s.ell(0, 5, 10, 4.6) | s.box(-9, 3, 9, 9), 'G', (s.Y < 3, 'Y'), (s.Y > 7.4, 'g'))
    cathead(s, 0, -1)


@icon('cards_v13/hab_thanks', w=22, h=22)
def _(s):
    s.part(s.box(-8, 0, 8, 9), 'l', (s.X < -5, 'L'), (s.X > 5, 'a'))
    s.part(s.box(-9, -4, 9, 0), 'L', (s.Y < -3, 'S'))
    s.part(s.box(-1.6, -4, 1.6, 9), 'R', ink=False)
    heart(s, 0, -6, .7)


@icon('cards_v13/hab_scratch', w=22, h=22)
def _(s):
    s.part(s.box(-4, -9, 4, 7), 'G', ((s.Y.astype(int) % 3) == 0, 'g'), (s.X < -2, 'Y'))
    s.part(s.box(-9, 7, 9, 10), 'l', (s.Y < 8, 'S'))
    for x in (-2, 1, 4):
        for i in range(6):
            s.part(s.ell(x + i * .5, -5 + i * 1.6, .7), 'K', ink=False)


@icon('cards_v13/hab_belly', w=22, h=24)
def _(s):
    s.part(s.ell(0, 5, 9, 6), 'O', (s.X < -6, 'Y'), (s.X > 6, 'D'))
    s.part(s.ell(0, 6, 6, 4.6), 'W', ink=False)
    heart(s, 0, 6.4, .6)
    cathead(s, 0, -3.6)

# 부품 카드 그림
@icon('cards_v13/part_paw', w=22, h=22)
def _(s):
    s.part(s.ell(0, 4, 6.4, 5), 'O', (s.Y < 1, 'Y'), (s.Y > 7, 'D'))
    s.part(s.ell(0, 4.6, 3.4, 2.4), 'P', (s.Y > 5.6, 'p'), ink=False)
    for x, y in ((-7.4, -2), (-2.8, -6), (2.8, -6), (7.4, -2)):
        s.part(s.ell(x, y, 2.6, 3), 'O', (s.Y < y - 1, 'Y'))
        s.part(s.ell(x, y + .4, 1.2, 1.4), 'P', ink=False)


@icon('cards_v13/part_yarn', w=22, h=22)
def _(s):
    s.part(s.ell(0, -1, 8.6), 'M', ((s.X + s.Y) < -7, 'P'), ((s.X + s.Y) > 6, 'm'))
    for q in (-5, -1.6, 1.8, 5.2):
        for i in range(-6, 7):
            x, y = i, q + i * .5
            if x * x + (y + 1) ** 2 < 52:
                s.part(s.ell(x, y, .6), 'P' if q < 1 else 'm', ink=False)
    s.part(s.ell(7, 8.4, 2.6, 1) | s.ell(2.6, 8.8, 2.4, .8), 'M')


@icon('cards_v13/part_fish', w=26, h=20)
def _(s):
    s.part(s.poly((6, 0), (12, -6), (11, 0), (12, 6)), 'a', (s.Y < 0, 'l'))
    s.part(s.ell(-2, 0, 9.4, 5), 'l', (s.Y > 1, 'W'), (s.Y < -3, 'a'))
    for x in (-3, 0, 3, 6):
        s.part(s.box(x - .6, -4, x + .4, -.4) & s.ell(-2, 0, 8.6, 4.4), 'N', ink=False)
    s.part(s.ell(-7.4, -.6, 1.1), 'K', ink=False)
    s.part(s.poly((-2, 4), (2, 4), (1, 7)), 'a')


@icon('cards_v13/burst', w=26, h=26)
def _(s):
    burst(s, 0, 0, 12.6, 'T', '2', 11)


# 고양이 목숨과 추억 조각(그 고양이가 찍힌 사진 한 장)
@icon('ui_v13/life')
def _(s):
    s.part(s.ell(-3.8, -3, 4.8) | s.ell(3.8, -3, 4.8) | s.poly((-8.2, -1), (8.2, -1), (0, 8.8)),
           'R', (s.ell(-4.4, -4, 2, 1.6), 'U'), (s.X + s.Y > 3.4, 'r'))


def memory(fur, dark, sky):
    def f(s):
        s.part(s.box(-8, -9, 8, 9), 'W', (s.X > 6, 'w'), (s.Y > 7, 'w'))
        s.part(s.box(-6, -7, 6, 4), sky, ink=False)
        for q in (-1, 1):
            s.part(s.poly((q * 1.4, -3), (q * 4.6, -6.4), (q * 5, 0)), fur, ink=False)
        s.part(s.ell(0, .8, 5, 4.2) & (s.Y < 4), fur, (s.X > 3, dark), ink=False)
        for q in (-1, 1):
            s.part(s.box(q * 2.4 - .6, -.4, q * 2.4 + .6, 1.8), 'K' if fur != 'q' else 'T', ink=False)
        s.part(s.box(-.6, 2, .6, 3), 'P', ink=False)
        s.win(0, 6.4, 'R_R_R _RRR_')
    return f


for _i, _c in enumerate((('O', 'D', 'L'), ('n', 'N', 'S'), ('q', 'K', 'A'))):
    icon(f'ui_v13/memory_{_i}')(memory(*_c))
