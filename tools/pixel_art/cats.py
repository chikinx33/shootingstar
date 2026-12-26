"""수호묘 세 마리: 앉은 모습, 얼굴, 표정과 소품. 이름은 assets/art 아래 경로."""
import numpy as np

from icons import ART as ICONS, spark, wrench
from sprites import S, recolor

ART = {}
# 털 바탕·밝은 털·그늘·줄무늬 / 목도리 / 고글 띠
COATS = dict(
    cheese=(dict(), 'R', 'r', 'H'),
    gureum=(dict(O='n', Y='v', D='N', d='N'), 'l', 'a', 'S'),
    kami=(dict(O='q', Y='N', D='z', d='z'), 'a', 'N', 'l'),
)


def head(s, x, y, who='cheese', mood='smile', gear=True):
    """머리 하나(폭 26칸). (x, y)는 얼굴 가운데."""
    for q in (-1, 1):
        s.part(s.poly((x + q * 12, y - 4), (x + q * 10.6, y - 14.6), (x + q * 2.6, y - 9)), 'O', ((s.X - x) * q > 9.6, 'D'))
        s.part(s.poly((x + q * 10.2, y - 7), (x + q * 9.2, y - 12), (x + q * 5.6, y - 8.6)), 'P', ink=False)
    m = s.ell(x, y, 13, 10.6, 2.3)
    s.part(m, 'O', (s.X < x - 9.6, 'Y'), (s.X > x + 9.6, 'D'), (s.Y > y + 8, 'D'))
    # 줄무늬와 하얀 주둥이
    if who == 'cheese':
        for q in (-1, 1):
            for k in (0, 3.4):
                s.part(m & s.box(min(x + q * 9, x + q * 13), y - 1 + k, max(x + q * 9, x + q * 13), y + .6 + k), 'd', ink=False)
    white = m & (s.ell(x, y + 6.6, 8.4, 5.4))
    if who == 'kami':
        white |= m & s.poly((x, y - 4), (x + 5, y + 6), (x - 5, y + 6))
    s.part(white, 'W', (s.Y > y + 8.6, 'w'), ink=False)
    eye = 'f' if who != 'cheese' else 'K'
    ex = 6
    if mood in ('smile', 'glasses', 'work'):
        for q in (-1, 1):
            c = x + q * ex
            s.part(s.box(c - 1.5, y - 1, c + 1.5, y + 3), 'K' if who != 'kami' else 'U', ink=False)
            if who == 'kami':
                s.part(s.box(c - .5, y - 1, c + .5, y + 3), 'K', ink=False)
            else:
                s.part(s.box(c - 1.5, y - 1, c - .5, y + 0), 'U', ink=False)
    elif mood in ('joy', 'wink'):
        for q in (-1, 1):
            s.win(x + q * ex, y + 1, '_KK_ K__K')
    elif mood == 'cry':
        for q in (-1, 1):
            s.win(x + q * ex, y + 1, 'K__K _KK_')
            s.part(s.box(x + q * ex - 1, y + 3, x + q * ex + 1, y + 8), 'L', (s.Y < y + 5, 'S'), ink=False)
    if mood == 'glasses':
        for q in (-1, 1):
            c = x + q * ex
            s.part(s.box(c - 3.5, y - 3, c + 3.5, y + 4) & ~s.box(c - 2.5, y - 2, c + 2.5, y + 3), 'K', ink=False)
        s.part(s.box(x - 3, y, x + 3, y + 1), 'K', ink=False)
    s.part(s.box(x - 1, y + 3, x + 1, y + 4), 'p', ink=False)
    if mood in ('joy',):
        s.win(x, y + 6.4, 'K_KK_K KKKKKK _KRRK_ __KK__')
    elif mood == 'cry':
        s.win(x, y + 6, '__KK__ _K__K_')
    else:
        s.win(x, y + 5.4, 'K_KK_K _K__K_')
    for q in (-1, 1):
        s.part(s.box(x + q * 9 - 1, y + 4, x + q * 9 + 1, y + 5), 'P', ink=False)
    if not gear:
        return
    if who == 'gureum':
        s.part(s.ell(x, y - 2, 14.4, 11.6) & ~s.ell(x, y - 1, 12.8, 10.2) & (s.Y < y - 4), 'W', (s.X > x + 4, 'w'))
        for q in (-1, 1):
            s.part(s.ell(x + q * 13, y + .4, 2.8, 4.6), 'W', ((s.X - x) * q > 13.4, 'l'))
        return
    band = 'B' if who == 'cheese' else 'N'
    s.part(m & (s.Y < y - 3.4) & (s.Y > y - 7.6), band, ink=False)
    if who == 'kami':
        s.part(m & (s.Y <= y - 7), 'N', (s.Y < y - 9, 'V'), ink=False)
    for q in (-1, 1):
        s.part(s.ell(x + q * 4.8, y - 5.6, 4.4, 3.4), 'G' if who == 'cheese' else 'n')
        s.part(s.ell(x + q * 4.8, y - 5.6, 2.9, 2), 'C', ((s.X - x - q * 4.8) + (s.Y - y + 5.6) < -1, 'S'), ink=False)


def sit(s, x, y, who='cheese', mood='smile', paws='down', gear=True):
    """앉은 몸(폭 24, 키 20)과 머리. (x, y)는 발바닥 가운데."""
    _, r, rl, rh = COATS[who]
    # 꼬리
    s.part(s.poly((x - 8, y - 3), (x - 14, y - 5), (x - 17, y - 11), (x - 13, y - 13), (x - 11.6, y - 9), (x - 6, y - 7)), 'O', (s.Y > y - 5, 'D'))
    s.part(s.ell(x - 15.4, y - 13, 3.4, 3.6), 'W' if who != 'gureum' else 'v', (s.X > x - 14, 'w'))
    # 몸
    b = s.ell(x, y - 7, 9.4, 9) & (s.Y < y - .5) | s.box(x - 8, y - 5, x + 8, y - .5)
    s.part(b, 'O', (s.X < x - 6, 'Y'), (s.X > x + 6, 'D'))
    if who == 'cheese':
        for k in (0, 3.2):
            s.part(b & s.box(x + 5, y - 9 + k, x + 9, y - 7.6 + k), 'd', ink=False)
    s.part(s.ell(x - .5, y - 7, 4.6, 6.4), 'W', (s.X > x + 2.4, 'w'), ink=False)
    for q in (-4, 4):
        s.part(s.box(x + q - 3, y - 4, x + q + 3, y), 'W', (s.Y > y - 1.2, 'w'))
        s.part(s.box(x + q - .5, y - 2, x + q + .5, y), 'K', ink=False)
    if paws == 'up':
        for q in (-1, 1):
            s.part(s.ell(x + q * 10, y - 13, 3, 4.4), 'O', (s.Y < y - 14.6, 'W'))
    head(s, x, y - 24, who, mood, gear)
    # 목도리
    s.part(s.box(x - 9, y - 15, x + 9, y - 11.4), r, (s.Y < y - 14, rh), (s.X > x + 5, rl))
    s.part(s.poly((x - 9, y - 14), (x - 15, y - 13), (x - 14, y - 9), (x - 8, y - 11.4)), r, (s.Y > y - 11.6, rl))


def make(name, who='cheese', mood='smile', w=40, h=42, x=None, paws='down', prop=None, gear=True):
    s = S(w, h)
    sit(s, x if x is not None else w / 2 + 2, h - 2, who, mood, paws, gear)
    if prop:
        prop(s)
    ART[name] = recolor(s.a, COATS[who][0])


for who in COATS:
    make(f'cats_v11/{who}_side', who)
    f = S(26, 26)
    f.part(f.box(0, 0, 26, 26), 'l' if who == 'cheese' else 'P' if who == 'gureum' else 'T', ink=False)
    head(f, 13, 16, who)
    ART[f'cats_v11/{who}_face'] = recolor(f.a, COATS[who][0])


def _icon(s, name, x, y):
    g = ICONS[name]
    s.win(x, y, g)


def _pause(s):
    s.part(s.box(36, 19, 38, 34), 'G')
    s.part(s.ell(37, 13, 7.4), 'R', (s.X + s.Y < 46, 'H'))
    for q in (-2.4, 2.4):
        s.part(s.box(37 + q - 1, 10, 37 + q + 1, 16), 'U', ink=False)


def _stats(s):
    s.part(s.box(31, 22, 45, 40), 'G', (s.X > 43, 'g'))
    s.part(s.box(33, 24, 43, 38), 'W', ink=False)
    for i, (c, t) in enumerate((('l', 33), ('F', 30), ('O', 27))):
        s.part(s.box(34 + i * 3, t, 36 + i * 3, 37), c, ink=False)


make('ui_v13/cat_defeat', mood='cry')
make('ui_v13/cat_hangar', mood='wink', w=48, x=20, prop=lambda s: _icon(s, 'ui_v13/act_dismantle', 38, 24))
make('ui_v13/cat_pause', mood='wink', w=48, x=20, prop=_pause)
make('ui_v13/cat_stats', mood='glasses', w=48, x=20, prop=_stats)
make('ui_v13/cat_supply', mood='joy', w=48, x=20, paws='up', prop=lambda s: _icon(s, 'menu_v13/supply', 37, 32))
make('ui_v13/cat_victory', mood='joy', w=48, x=20, paws='up', prop=lambda s: (_icon(s, 'menu_v13/challenge', 38, 13), spark(s, 4, 6), spark(s, 44, 30)))
# 모모 할아버지(이야기) : 회색 고양이, 흰 수염과 모자
_m = S(40, 42)
sit(_m, 22, 40, 'gureum', 'wink')
_m.part(_m.box(10, 2, 34, 7), 'N', (_m.Y < 4, 'V'))
_m.part(_m.box(8, 7, 36, 9), 'T', (_m.X > 26, 't'))
for q in (-1, 1):
    _m.part(_m.poly((22, 20), (22 + q * 10, 22), (22 + q * 6, 27), (22, 25)), 'U', (_m.Y > 24, 'e'))
_m.part(_m.box(21, 19, 23, 20), 'p', ink=False)
ART['story_v11/momo'] = recolor(_m.a, COATS['gureum'][0])
