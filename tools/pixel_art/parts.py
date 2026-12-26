"""정비 화면의 부품 그림: 전투에서 쓰는 기체 부품을 그대로 떼어 보인다(크기만 두 배)."""
import numpy as np

from icons import ART as ICONS, shield
from sprites import S, everything, rows, ship_layers

ART = {}


def crop(a):
    y, x = np.nonzero(a != '.')
    return a[y.min():y.max() + 1, x.min():x.max() + 1]


def double(a):
    return a.repeat(2, 0).repeat(2, 1)


def scale2x(a):
    """칸을 두 배로 늘리되 계단 모서리를 한 칸씩 다듬는다(EPX)."""
    p = np.pad(a, 1, mode='edge')
    c, u, d, l, r = p[1:-1, 1:-1], p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
    o = double(a)
    for (dy, dx, m, v) in ((0, 0, (l == u) & (l != d) & (u != r), u), (0, 1, (u == r) & (u != l) & (r != d), r),
                           (1, 0, (d == l) & (d != r) & (l != u), l), (1, 1, (r == d) & (r != u) & (d != l), d)):
        o[dy::2, dx::2] = np.where(m, v, c)
    return o


FILES = dict(nose='nose', armor='armor', wing_l='wing_left', engine_l='engine_left')
for hull, kit in ((0, 'sunshine'), (1, 'night'), (2, 'bloom')):
    L = ship_layers(hull)
    for k, f in FILES.items():
        ART[f'ship_parts/{kit}/{f}'] = scale2x(crop(L[f'{k}@{kit}']))
    ART[f'ship_parts/{kit}/missile'] = scale2x(crop(L['missile_l@fish']))
    ART[f'ship_parts/{kit}/reargun'] = scale2x(crop(L['rear_gun@mortar']))
    ART[f'ship_parts/{kit}/winggun'] = scale2x(crop(L['gun_l@vulcan']))
    body = ('sunshine', 'cloud', 'nightfall')[hull]
    ART[f'ship_parts/{body}/base'] = crop(L['base'])
    ART[f'ship_parts/{body}/canopy'] = crop(L['canopy'])
    m = S(20, 20, 10, 10)
    c = 'OYD' if hull == 0 else 'lSa' if hull == 1 else 'NnZ'
    m.part(m.box(-3, -9, 3, 1), c[0], (m.X < -1, c[1]), (m.X > 1, c[2]), (m.Y < -7, 'n'))
    m.part(m.box(-6, 0, 6, 7), 'E', (m.X < -3, 'U'), (m.X > 3, 'e'), (m.Y > 5, c[0]))
    m.part(m.box(-2, 2, 2, 5), 'R', (m.X > 0, 'r'))
    ART[f'ship_parts/{body}/maingun'] = m.a
E_ = everything()
ART['ship_parts/sunshine/drone'] = E_['drone#0'][0]
ART['ship_parts/sunshine/shield'] = scale2x(crop(E_['ship0-shield@shield'][0]))
for i in range(4):
    ART[f'ship_parts/sunshine/flame_{i + 1}'] = crop(E_[f'ship0-flame_l#{i}'][0])


def orb(name, c, hi, lo, mark):
    s = S(20, 20, 10, 10)
    for a, b in ((0, -8), (0, 8), (-8, 0), (8, 0)):
        s.part(s.box(a - 2, b - 2, a + 2, b + 2), 'T', (s.X > a, 't'))
    s.part(s.ell(0, 0, 8), 'N', (s.X + s.Y < -5, 'n'))
    s.part(s.ell(0, 0, 6), c, (s.X + s.Y < -4, hi), (s.X + s.Y > 4, lo))
    s.win(0, 0, mark)
    ART['ship_parts/orbs/' + name] = s.a


orb('armor', 'n', 'E', 'V', 'WWWWWW WWWWWW WWWWWW _WWWW_ __WW__')
orb('capacitor', 'T', '2', 't', '___WW __WW_ _WWWW __WW_ _WW__ _W___')
orb('repair', 'F', 'E', 'f', '__WW__ __WW__ WWWWWW WWWWWW __WW__ __WW__')
orb('sensor', 'R', 'H', 'r', '__WW__ _W__W_ W_WW_W W_WW_W _W__W_ __WW__')
orb('shield', 'C', 'S', 'c', '_WWWW_ W____W W____W W____W _W__W_ __WW__')

# 적·대장·병아리·미사일은 전투 그림과 같은 것을 쓴다
for i in range(11):
    ART[f'enemies_v14/enemy_{i}'] = crop(E_[f'enemy-{i}#0'][0])
for i in range(10):
    ART[f'enemies_v14/boss_{i}'] = crop(E_[f'boss-{i}#0'][0])
for i in range(9):
    ART[f'pets_v14/pet_{i}'] = crop(E_[f'pet-{i}#0'][0])
ART['pets_v14/chute'] = crop(E_['chick-chute#0'][0])
ART['pets_v14/feathers'] = scale2x(crop(E_['chick-feathers#0'][0]))
f = S(18, 20, 9, 10)
f.part(f.ell(0, -.6, 5, 7.4), 'l', (f.X > 1.6, 'a'), (f.X < -2, 'S'), (f.Y > 2, 'W'))
f.part(f.poly((-5, 9), (0, 5), (5, 9)), 'T')
for q in (-1, 1):
    f.part(f.poly((q * 4, 0), (q * 8, 3), (q * 4, 4)), 'T')
f.win(0, -3, 'KK__KK KK__KK')
ART['houses_v12/missile_fish'] = f.a


def pedestal():
    """정비 화면의 받침: 불 켜진 둥근 판."""
    s = S(78, 30, 39, 13)
    s.part(s.ell(0, 5, 38, 10), 'Z', (s.Y > 9, 'z'))
    s.part(s.ell(0, 0, 38, 10.6), 'N', (s.Y < -6, 'n'))
    s.part(s.ell(0, 0, 31, 7.8), 'Z', (s.ell(0, 1, 29, 6.4), 'z'))
    for i in range(-3, 4):
        s.win(i * 10, 9.6 + 2.6 - abs(i) * abs(i) * .55, 'OT')
    return s.a


ART['ui_v13/pedestal'] = pedestal()
