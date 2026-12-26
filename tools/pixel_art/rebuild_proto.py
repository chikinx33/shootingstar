"""전면 재설계 1단계 시험판 그림 (docs/REBUILD_DESIGN.md 14장).

굽기: python tools/pixel_art/rebuild_proto.py [--sheet 경로]
결과: assets/art/rebuild/proto.webp + proto.json (sprites.json과 같은 형식)"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from palette import COL                                          # noqa: E402
from sprites import S, rows, spritz, robot_vacuum, sprayer       # noqa: E402

OUT = Path(__file__).resolve().parents[2] / 'assets/art/rebuild'


# ---------------------------------------------------------------- 악당 얼굴
def dots(s, x, y, d, c='K', w=2, h=3):
    """점눈: 눈썹·흰자·눈동자 없이 한 색 점 둘. 밝은 몸엔 K, 어두운 화면엔 U."""
    for k in (-1, 1):
        s.win(x + k * d, y, ' '.join([c * w] * h))


def screen(a, x0, y0, x1, y1, d, c='U'):
    """이미 그린 어두운 얼굴 창을 비우고 점눈만 켠다."""
    a = a.copy()
    m = np.isin(a[y0:y1, x0:x1], list('KqMWm'))
    a[y0:y1, x0:x1][m] = 'q'
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    for x in (cx - d - 1, cx + d - 1):
        a[cy - 1:cy + 2, x:x + 2] = c
    return a


def spritz_face(s):
    dots(s, 0, -1, 9, w=4, h=6)
    s.win(0, 4, 'KKKK')


# ---------------------------------------------------------------- 살림
def teddy():
    s = S(17, 17, 8.5, 9)
    for k in (-1, 1):
        s.part(s.ell(k * 4.4, -5, 2.4), 'G', (s.ell(k * 4.4, -5, 1.1), 'W'))
        s.part(s.ell(k * 5, 4.6, 2.2), 'G', (s.Y > 5, 'g'))
    s.part(s.ell(0, 3.4, 4.6, 4.2), 'G', (s.ell(0, 3.8, 2.6), 'W'), (s.X > 3, 'g'))
    s.part(s.ell(0, -2.4, 5.4, 4.4), 'G', (s.ell(0, -1, 2.4, 1.8), 'W'), (s.X > 4, 'g'))
    s.win(0, -2, 'K...K ..K..')
    s.win(0, 1.8, 'R.R RRR')
    return s.a


def ball():
    s = S(15, 15, 7.5, 7.5)
    s.part(s.ell(0, 0, 6), 'U', (s.X + s.Y > 4, 'e'))
    s.win(0, 0, '..KKK.. .KKKKK. ..KKK.. ...K... ..K.K..')
    s.win(-4.6, -1, 'K K'); s.win(4.6, -1, 'K K'); s.win(0, 5, 'KKK')
    return s.a


def stand_fan(t):
    s = S(17, 21, 8.5, 7.5)
    s.part(s.box(-1, 5, 1, 11), 'n')
    s.part(s.box(-4.5, 10.5, 4.5, 12.5), 'E', (s.X > 1, 'e'))
    s.part(s.ell(0, 0, 6.6), 'E', (s.X + s.Y > 5, 'e'))
    s.part(s.ell(0, 0, 5.2), 'l', ink=False)
    an = np.arctan2(s.Y, s.X) + t * math.pi / 3
    s.part(s.ell(0, 0, 5) & (np.sin(an * 3) > 0), 'S', ink=False)
    s.part(s.ell(0, 0, 1.3), 'R', ink=False)
    return s.a


# ---------------------------------------------------------------- 적
def dust(t):                                                     # 먼지봉투: 통통한 종이봉투
    s = S(17, 17, 8.5, 9)
    s.part(s.poly((-5, -6), (5, -6), (7, 5), (4.6, 7), (-4.6, 7), (-7, 5)), 'E', (s.X > 3, 'e'), (s.Y < -4, 'n'))
    s.part(s.box(-3, -8 + t, 3, -5), 'N')
    dots(s, 0, 0, 3)
    s.win(0, 5, 'M.M.M' if t else '.M.M.')
    return s.a


def thief_shut():                                                # 빈손: 뚜껑을 닫아 단단하다
    a = thief(1).copy()
    s = S(23, 25, 11.5, 9)
    s.a = a
    s.part(s.ell(0, -1.5, 8, 5, 2.6), 'n', (s.X > 4, 'N'), (s.Y < -4, 'E'))
    s.part(s.box(-6, -.6, 6, .6), 'M', ink=False)
    return s.a


def thief(t):                                                    # 집게손: 손청소기 + 큰 집게
    s = S(23, 25, 11.5, 9)
    s.part(s.box(-2, -8, 2, -4), 'N')
    s.part(s.ell(0, -1, 8, 6, 2.6), 'A', (s.X > 4, 'u'), (s.Y < -4, 'v'))
    s.part(s.ell(0, -1, 5.4, 3, 3), 'q', ink=False)
    dots(s, 0, -1, 2.6, 'U')
    s.part(s.box(-1.4, 5, 1.4, 9), 'n')
    w = 5.6 if t == 0 else 3.4                                   # 0 벌림, 1 쥠
    for k in (-1, 1):
        s.part(s.poly((k * 1, 8), (k * w, 9), (k * (w + 1), 12.6), (k * (w - 2.2), 15), (k * (w - 2), 12), (k * 1, 10.6)), 'T', (s.Y > 12, 't'))
    return s.a


def spinner(t):                                                  # 털실 뽑기: 물레 얼굴에 털실 바구니
    s = S(25, 23, 12.5, 11.5)
    for k in (-1, 1):
        s.part(s.box(k * 9 - 1.6, -8 + (t if k > 0 else 1 - t), k * 9 + 1.6, 4), 'G', (s.X > k * 9 + .4, 'g'))
    s.part(s.ell(0, 0, 8.4, 8, 3), 'P', (s.X > 4, 'p'), (s.Y < -5, 'W'))
    s.part(s.ell(0, -1.6, 6, 3.6, 3), 'q', ink=False)
    dots(s, 0, -1.6, 2.6, 'U')
    s.part(s.ell(0, 7, 4.6, 3.6), 'T', (s.X + s.Y > 8, 't'))
    s.win(0, 6.6, '2..2.. .2..2. ..2..2')
    return s.a


# ---------------------------------------------------------------- 탄
def yarn(t):                                                     # 털실탄: 노란 털실공
    s = S(13, 13, 6.5, 6.5)
    s.part(s.ell(0, 0, 5), 'T', (s.X + s.Y > 3, 't'))
    g = ('.2..2. ..2..2 2..2.. .2..2.', '2..2.. .2..2. ..2..2 2..2..', '..2..2 2..2.. .2..2. ..2..2')[t]
    s.win(0, 0, g)
    s.a[(s.a == '2') & ~s.ell(0, 0, 4.6)] = 'T'
    return s.a


def shot(t):                                                     # 위험탄: 붉은 테두리 흰 심 마름모
    s = S(9, 9, 4.5, 4.5)
    d = abs(s.X) + abs(s.Y)
    s.part(d < 4.1, 'R', (d < (2.2 if t else 2.6), 'U'))
    return s.a


def my_shot():
    return rows('.K. KUK K2K K1K K1K KOK .K.')


def reflected(t):
    a = yarn(t).copy()
    a[a == 'T'] = 'S'; a[a == 't'] = 'C'; a[a == '2'] = 'U'
    return a


FISH_UP = ('....KK... ...KllK.. ..KlLLaK. ..KUKLaK. ..KLLlaK. ..KSLlaK. ..KSLlaK. ..KSLlaK. '
           '...KlaK.. ...KlaK.. ..KlaKaK. ..KKK.KK.')
FISH_DI = ('.....KKKK. ....KllLaK ...KlLKUaK ..KlLLLlaK .KlSLLlaK. KKSSLlaK.. KaKSlaK... KlaKaK.... .KaaK..... ..KKK.....')


# ---------------------------------------------------------------- 부품 (기체에 붙는 모습 = 카드 그림)
def my_yarn(t):
    a = yarn(t).copy()
    a[a == 'T'] = 'P'; a[a == 't'] = 'p'; a[a == '2'] = 'W'
    return a


def part_fish(k=0):                                              # 고등어 상자: 머리 내민 고등어 둘
    s = S(17, 19, 8.5, 9.5)
    for dx in (-2.8, 2.8):
        s.part(s.ell(dx, -2, 2.4, 6), 'l', (s.X > dx + .6, 'a'), ((s.X < dx - .6) & (s.Y > -4), 'S'))
        s.win(dx - .4, -4.6, 'KU')
    s.part(s.box(-6.5, 1, 6.5, 7.5), 'G', (s.X > 3, 'g'), (s.Y < 2.4, 'W'))
    s.win(0, 4.6, 'K.K.K K.K.K')
    return s.a


def part_yarn(k=0):                                              # 털실 바구니
    s = S(17, 17, 8.5, 9)
    s.part(s.ell(0, -2.4, 5.6, 5), 'P', (s.X + s.Y > 1, 'p'))
    s.win(0, -4, 'W..W..W .W..W.. ..W..W.')
    s.part(s.poly((-7, 0), (7, 0), (5, 7), (-5, 7)), 'G', (s.X > 3, 'g'), (s.Y < 1.4, 'W'))
    s.win(0, 4, 'g.g.g .g.g. g.g.g')
    return s.a


def part_rod(k=0):                                               # 낚싯대: 대 + 깃털
    s = S(19, 23, 9.5, 13)
    s.part(s.poly((-1.4, 8), (1.6, 8), (4, -9), (2.4, -9)), 'G', (s.X > 2, 'g'))
    s.part(s.ell(-1.6, 4, 2.6), 'n', (s.ell(-1.6, 4, 1), 'U'))
    s.part(s.poly((-6.4, -10), (-2.4, -11.4), (-1.4, -6), (-4.4, -2.4), (-7, -5)), 'R', (s.X > -4, 'H'), (s.Y > -5, 'T'))
    s.win(.6, -10, 'KKK')
    return s.a


def part_bell(k=0):                                              # 방울
    s = S(17, 17, 8.5, 9)
    s.part(s.box(-2, -8, 2, -5), 'R')
    s.part(s.ell(0, 0, 6.4, 6), 'T', (s.X + s.Y > 4, 't'), ((s.X < -2) & (s.Y < -2) & (s.X + s.Y > -8), '2'))
    s.win(0, 2, 'KKKKKKK ...K... ..KKK..')
    return s.a


# ---------------------------------------------------------------- 표시
MODS = dict(
    more='...KKK...... ..KUUUK..... ..KUUUKKKK.. ..KUUUKUUUK. ..KUUUKUUUK. ...KKKKUUUK. .......KKK..',
    bounce='K........... KU.........K KU.....U..UK KU....U.U.UK KU...U...UUK KU..U.....UK KU.U.......K KUU......... K...........',
    pierce='......KK.... ......KUK... KKKKKKKUUK.. UUUUUUUUUUK. KKKKKKKUUK.. ......KUK... ......KK....',
    big='...KKKKKK... .KKUUUUUUKK. KUUUUUUUUUUK KUUUUUUUUUUK KUUUUUUUUUUK KUUUUUUUUUUK .KKUUUUUUKK. ...KKKKKK...',
    fast='KK...KK..... KUK..KUK.... .KUK..KUK... ..KUK..KUK.. .KUK..KUK... KUK..KUK.... KK...KK.....',
    split='.....KK..... .....UU..... .....UU..... ..K..UU..K.. .KUU.UU.UUK. KUU..UU..UUK KU...UU...UK .....KK.....')
PAW = '...KK.KK... ..KTTKTTK.. KKKTTKTTKKK KTTKKKKKTTK KTTKTTTKTTK .KKTTTTTKK. ..KTTTTTK.. ..KTTTTTK.. ...KKKKK...'
KIB = '.KK. KGGK KGgK .KK.'
HAND = ('...KK....... ..KUUK...... ..KUUK...... ..KUUKKK.... ..KUUUUUKK.. KKKUUUUUUUK. KUUUUUUUUUK. .KUUUUUUUUK. ..KUUUUUUK.. ..KKKKKKKK..')


def everything():
    out = {}

    def add(n, a, cx=None, cy=None):
        out[n] = (a, a.shape[1] / 2 if cx is None else cx, a.shape[0] / 2 if cy is None else cy)

    add('keep-teddy#0', teddy()); add('keep-ball#0', ball())
    for t in (0, 1):
        add(f'keep-fan#{t}', stand_fan(t))
        add(f'dust#{t}', dust(t)); add(f'thief#{t}', thief(t), 11.5, 9); add(f'spinner#{t}', spinner(t)); add(f'shot#{t}', shot(t))
    for t in (0, 1):
        add(f'boss#{t}', spritz(t, spritz_face), 30, 34)
        add(f'robot#{t}', screen(robot_vacuum(t), 6, 6, 17, 11, 3), 11, 10)
        add(f'sprayer#{t}', screen(sprayer(t), 4, 7, 15, 12, 2), 9, 9)
    for t in range(3):
        add(f'yarn#{t}', yarn(t)); add(f'back-yarn#{t}', reflected(t))
    for t in range(3):
        add(f'my-yarn#{t}', my_yarn(t))
    add('thief-shut#0', thief_shut(), 11.5, 9); add('my-shot#0', my_shot()); add('fish-up#0', rows(FISH_UP)); add('fish-di#0', rows(FISH_DI))
    for n, f in (('fish', part_fish), ('yarn', part_yarn), ('rod', part_rod), ('bell', part_bell)):
        add(f'part-{n}#0', f())
    for n, g in MODS.items():
        add(f'mod-{n}#0', rows(g))
    add('paw#0', rows(PAW)); add('paw-empty#0', np.where(rows(PAW) == 'T', 'V', rows(PAW)))
    add('kibble#0', rows(KIB)); add('hand#0', rows(HAND), 3, 0)
    return out


def rgba(a):
    o = np.zeros((*a.shape, 4), np.uint8)
    for k in np.unique(a):
        if k != '.':
            o[a == k] = (*COL[k], 255)
    return Image.fromarray(o)


def main():
    items = sorted(((n, rgba(a), cx, cy) for n, (a, cx, cy) in everything().items()), key=lambda q: -q[1].height)
    W, x, y, h, place = 160, 0, 0, 0, {}
    for n, im, cx, cy in items:
        if x + im.width > W:
            x, y, h = 0, y + h + 1, 0
        place[n] = (x, y, im, cx, cy); x += im.width + 1; h = max(h, im.height)
    sheet = Image.new('RGBA', (W, y + h))
    book = {}
    for n in sorted(place):
        px, py, im, cx, cy = place[n]
        sheet.paste(im, (px, py))
        book.setdefault(n.split('#')[0], [6]).append([px, py, im.width, im.height, int(cx), int(cy)])
    OUT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT / 'proto.webp', lossless=True, quality=100, method=6, exact=True)
    (OUT / 'proto.json').write_text(json.dumps(book, separators=(',', ':')), encoding='utf-8')
    if '--sheet' in sys.argv:
        b = Image.new('RGBA', sheet.size, (127, 154, 104, 255)); b.alpha_composite(sheet)
        b.resize((b.width * 8, b.height * 8), 0).convert('RGB').save(sys.argv[sys.argv.index('--sheet') + 1])
    print(sheet.size, len(book))


if __name__ == '__main__':
    main()
