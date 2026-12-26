"""캣타워: 방 벽(층마다 되풀이)과 기둥·발판·고양이·선물 그림 (docs/UI_DESIGN_SYSTEM.md '캣타워').

굽기는 hangar.py가 함께 한다.  python tools/pixel_art/tower.py P  확인용 합성 그림을 P에 저장"""
import sys

import numpy as np
from PIL import Image

import cats
from sprites import S, recolor
from town import T, W, over, sprite

STEP, FLOOR = 30, 150                                            # lib/ui/cat_tower_screen.dart와 맞춘다
WHO = ('cheese', 'gureum', 'kami')


# ---------------------------------------------------------------- 방
def room(night):
    """한 층 높이의 벽. 위아래로 이어 붙는다."""
    g = T(W, FLOOR)
    g.put(g.X > -1, 'wall', 2)
    g.put((g.nx % 18 < 9), 'wall', 3)
    for j in range(5):                                           # 발자국 무늬
        for i in range(8):
            x, y = i * 18 + 4 + (j % 2) * 9, j * 30 + 12
            g.stamp(x - 1, y, ('#.#', '...', '###', '###'), 'wall', 2 if (j % 2) == 0 else 1)
    # 창문: 바깥 하늘과 나무
    for x, y in ((8, 74),):
        g.solid(g.box(x, y, x + 28, y + 34), 'wood', 2, (g.Y < y + 2, 3), (g.X > x + 26, 1))
        m = g.box(x + 3, y + 3, x + 25, y + 31)
        g.put(m, 'water', 2 if not night else 0); g.put(m & (g.Y > y + 22), 'far', 2)
        g.put(m & g.ell(x + 8, y + 25, 6, 6), 'leaf', 2); g.put(m & g.ell(x + 20, y + 27, 7, 6), 'leaf', 1)
        if night:
            g.put(m & g.ell(x + 18, y + 9, 3.4), 'toy', 3); g.put(m & g.ell(x + 20, y + 8, 2.8), 'water', 0)
        else:
            g.put(m & (g.ell(x + 17, y + 11, 6, 2.4) | g.ell(x + 15, y + 9, 3, 2.4)), 'white', 3)
        g.rect(x + 13, y + 3, x + 15, y + 31, 'wood', 2); g.rect(x + 3, y + 16, x + 25, y + 18, 'wood', 2)
        g.solid(g.box(x - 2, y + 33, x + 30, y + 37), 'wood', 3, (g.Y > y + 35, 2))
    # 액자: 생선 그림
    x, y = 103, 22
    g.solid(g.box(x, y, x + 24, y + 19), 'wood', 2, (g.Y < y + 2, 3))
    g.rect(x + 3, y + 3, x + 21, y + 16, 'white', 2)
    g.put(g.ell(x + 11, y + 9.5, 5.4, 3.2) | g.poly((x + 14, y + 9.5), (x + 19, y + 6), (x + 19, y + 13)), 'water', 1)
    g.px(x + 8, y + 9, 'white', 3)
    # 층을 나누는 몰딩
    g.solid(g.box(-2, FLOOR - 6, W + 2, FLOOR - 1), 'wood', 3, (g.Y > FLOOR - 3, 2))
    return g.render(night)


def floor(night):
    g = T(W, 40)
    g.put(g.Y > -1, 'wood', 2)
    g.put(g.ny % 8 == 0, 'wood', 1)
    for j in range(5):
        g.put((g.ny // 8 == j) & ((g.nx + j * 17) % 40 == 0), 'wood', 1)
    g.put(g.Y < 2, 'wood', 0)
    m = g.ell(67, 16, 54, 11)
    g.solid(m, 'pink', 2, (g.ell(67, 16, 48, 8), 3))
    return g.render(night)


# ---------------------------------------------------------------- 캣타워
def post():
    s = S(12, 10, 6, 0)
    s.part(s.box(-5, -1, 5, 11), 'G', (np.floor(s.Y - .3 * s.X + 40) % 5 < 1, 'g'), (s.X > 3, 'g'), (s.X < -3, 'Y'))
    return s.a


CLOTH = (('P', 'p', 'W'), ('F', 'f', '2'), ('L', 'a', 'S'), ('T', 't', '2'))


def shelf(k):
    c, lo, hi = CLOTH[k]
    s = S(40, 13, 20, 2)
    s.part(s.box(-17, 0, 17, 8), c, (s.Y < 1.6, hi), (s.Y > 5.6, lo))
    for x in range(-15, 16, 5):                                  # 방울 술
        s.part(s.ell(x, 8.6, 1.7, 1.6), 'W', (s.X > x + .4, 'w'), ink=False)
    return s.a


def cushion(k):
    c, lo, hi = CLOTH[k]
    s = S(66, 19, 33, 6)
    s.part(s.box(-30, 3, 30, 12), 'G', (s.Y < 4.6, 'Y'), (s.Y > 9.4, 'g'))
    s.part(s.ell(0, 0, 25, 5) & (s.Y < 3.6), c, (s.Y < -2.6, hi), (s.Y > 1.8, lo))
    s.part(s.ell(-27, 7.4, 2), 'T', ink=False); s.part(s.ell(27, 7.4, 2), 'T', ink=False)
    return s.a


def base():
    s = S(72, 16, 36, 2)
    s.part(s.box(-33, 0, 33, 12), 'G', (s.Y < 2, 'Y'), (s.Y > 9, 'g'))
    s.part(s.box(-33, 3, 33, 5), 'P', ink=False)
    return s.a


def house():
    """맨 위의 숨숨집."""
    s = S(66, 48, 33, 46)
    s.part(s.box(-26, -30, 26, 0), 'P', (s.X > 18, 'p'), (s.Y > -4, 'p'))
    s.part(s.poly((-31, -28), (0, -45), (31, -28)), 'R', (s.Y > -31, 'r'), (s.X + s.Y < -44, 'H'))
    s.part(s.ell(0, -13, 12, 12) & (s.Y < 0), 'b', (s.ell(0, -8, 10, 8), 'K'))
    s.part(s.ell(0, -36, 3.6), 'T', (s.X + s.Y > -35, 't'))
    return s.a


def cat(who, up):
    key = f'_tower_{who}'
    cats.make(key, who, 'joy' if up else 'smile', w=44, h=46, x=24, paws='up' if up else 'down')
    return cats.ART.pop(key)


# ---------------------------------------------------------------- 발판 위의 선물
def _heart(s, x=0, y=0, k=1.0):
    return s.ell(x - 2.6 * k, y - 1.6 * k, 3 * k) | s.ell(x + 2.6 * k, y - 1.6 * k, 3 * k) | s.poly((x - 5.4 * k, y - .4 * k), (x + 5.4 * k, y - .4 * k), (x, y + 5.6 * k))


def prizes():
    out = {}

    def new(name):
        s = out[name] = S(22, 20, 11, 10)
        return s

    s = new('attack')                                            # 발톱 자국 셋
    for x in (-5, 0, 5):
        s.part(s.poly((x + 2.6, -7), (x + 1, -7), (x - 2.6, 7), (x - 1.2, 7)), 'O', (s.Y < -2, 'Y'))
    s = new('hull')
    s.part(_heart(s, 0, 0, 1.1), 'P', (s.X + s.Y < -4, 'W'), (s.X + s.Y > 3, 'p'))
    s.part(s.box(-1, -3, 1, 4) | s.box(-3.4, -.6, 3.4, 1.6), 'U', ink=False)
    s = new('redraw')                                            # 뒤집는 카드 두 장
    s.part(s.box(-7, -7, 2, 5), 'L', (s.X < -5, 'S'))
    s.part(s.box(-2, -4, 7, 8), 'W', (s.Y > 6, 'w'))
    s.part(s.poly((0, 3), (2.5, -1), (5, 3)), 'M', ink=False); s.part(s.box(1.6, 2, 3.4, 5.6), 'M', ink=False)
    s = new('heart')
    s.part(_heart(s, 0, -.6, 1.35), 'R', (s.X + s.Y < -5, 'H'), (s.X + s.Y > 4, 'r'))
    s.part(s.box(-4.6, -4.6, -2.6, -2.6), 'U', ink=False)
    s = new('habit')                                             # 고양이 머리
    s.part(s.poly((-7, -8), (-1.6, -4), (-7, 1)) | s.poly((7, -8), (1.6, -4), (7, 1)) | s.ell(0, 0, 7.6, 6.4), 'O', (s.X > 4, 'D'), (s.X < -5, 'Y'))
    s.part(s.box(-4, -1.4, -2, .8) | s.box(2, -1.4, 4, .8), 'K', ink=False); s.part(s.ell(0, 3, 3, 2.2), 'W', ink=False); s.part(s.box(-.8, 1.6, .8, 2.8), 'p', ink=False)
    s = new('kibble')                                            # 밥그릇
    s.part(s.ell(0, -1.6, 7, 3.6), 'g', ((np.floor(s.X) + np.floor(s.Y)) % 3 == 0, 'G'))
    s.part(s.poly((-8.6, -1), (8.6, -1), (6.4, 7), (-6.4, 7)), 'C', (s.Y > 4.6, 'c'), (s.X < -5, 'S'))
    s = new('thanks')                                            # 사람 손과 하트
    s.part(s.box(-8, 2, 6, 7), 's', (s.Y > 5, 'h')); s.part(s.box(4, 1, 9, 8), 'l', (s.X > 7, 'a'))
    s.part(_heart(s, -2, -3.4, .8), 'R', (s.X + s.Y < -7.4, 'H'))
    s = new('ready')                                             # 톱니와 번개
    a = np.arctan2(s.Y, s.X)
    s.part(s.ell(0, 0, 7.6) & ((np.cos(a * 8) > -.2) | s.ell(0, 0, 6)), 'n', (s.X + s.Y < -4, 'E'), (s.X + s.Y > 5, 'N'))
    s.part(s.poly((1.6, -5.4), (-3.6, 1), (-.4, 1), (-1.6, 5.8), (3.8, -1.2), (.6, -1.2)), 'T', (s.Y > 1, 't'))
    s = new('paw')
    s.part(s.ell(0, 3, 5.6, 4.6), 'P', (s.X + s.Y > 5, 'p'))
    for x, y in ((-7, -1), (-2.6, -5), (2.6, -5), (7, -1)):
        s.part(s.ell(x, y, 2.3, 2.6), 'P', (s.X > x + .8, 'p'))
    return {f'prize-{k}': s.a for k, s in out.items()}


def pictures():
    out = {'tower-post': post(), 'tower-base': base(), 'tower-house': house(), **prizes()}
    for k in range(4):
        out[f'tower-shelf-{k}'] = shelf(k); out[f'tower-big-{k}'] = cushion(k)
    for h, who in enumerate(WHO):
        out[f'cat-sit-{h}'] = cat(who, False); out[f'cat-up-{h}'] = cat(who, True)
    return out


def look(path):
    P, shots = pictures(), []
    names = ['attack', 'hull', 'attack', 'hull', 'redraw', 'heart', 'habit', 'kibble', 'thanks', 'ready', 'paw']
    for night in (False, True):
        im = np.concatenate([room(night), room(night), floor(night)])
        base_y = FLOOR * 2 + 14
        for y in range(20, base_y, 10):
            over(im, sprite(P['tower-post']), 61, y)
        over(im, sprite(P['tower-base']), 31, base_y - 6)
        for n in range(1, 11):
            y, big = base_y - n * STEP, n % 5 == 0
            x = 67 if big else 67 + (28 if n % 2 else -28)
            a = P[f'tower-big-{n // 5 % 4}' if big else f'tower-shelf-{n // 5 % 4}']
            over(im, sprite(a), x - a.shape[1] // 2, y - (6 if big else 2))
            a = P['prize-' + names[n - 1]]; over(im, sprite(a), x - 11, y - 22 - (4 if big else 0))
        a = P[f'cat-sit-{int(night)}']; over(im, sprite(a), 67 + 28 - 24, base_y - STEP - 45)
        a = P[f'cat-up-2']; over(im, sprite(a), 4, base_y - STEP - 45)
        shots.append(im)
    im = Image.fromarray(np.concatenate(shots, 1)[..., :3])
    im.resize((im.width * 3, im.height * 3), 0).save(path)


if __name__ == '__main__':
    look(sys.argv[1])
