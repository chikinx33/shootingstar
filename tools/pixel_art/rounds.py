"""모두가 같은 판을 나는 자리: 새벽 세 시의 거실, 거대 보스 소동의 빨래방 (docs/UI_DESIGN_SYSTEM.md).

  python tools/pixel_art/rounds.py            assets/art/round_v16/ 굽기
  python tools/pixel_art/rounds.py --look P   확인용 합성 그림을 P에 저장

배경은 아래 끝이 기준이고, 화면이 길면 위쪽 벽이 더 보인다."""
import json
import pathlib
import sys

import numpy as np
from PIL import Image

import cats
from sprites import S
from town import T, W, over, sprite

OUT = pathlib.Path(__file__).resolve().parents[2] / 'assets/art/round_v16'
H = 262


def room():
    """불 꺼진 거실. 달빛만 창으로 든다."""
    g = T(W, H)
    f = H - 30
    g.put(g.X > -1, 'wall', 1)
    g.put(g.nx % 18 < 9, 'wall', 0)
    for j in range(12):
        for i in range(8):
            g.stamp(i * 18 + 3 + (j % 2) * 9, H - 40 - j * 18, ('.#.', '###', '.#.'), 'roofb', 1)
    # 걸레받이와 마루
    g.solid(g.box(-2, f - 9, W + 2, f), 'fence', 1, (g.Y < f - 8, 2))
    g.rect(0, f, W, H, 'wood', 1)
    for j in range(4):
        g.rect(0, f + j * 8, W, f + j * 8 + 1, 'wood', 0)
    # 창: 달과 지붕들
    x0, y0, x1, y1 = 5, H - 156, 41, H - 104
    g.solid(g.box(x0, y0, x1, y1), 'fence', 2, (g.Y < y0 + 1, 3))
    m = g.box(x0 + 3, y0 + 3, x1 - 3, y1 - 3)
    g.put(m, 'water', 0)
    g.put(m & g.ell(x0 + 24, y0 + 15, 7), 'toy', 3)
    g.put(m & g.ell(x0 + 27, y0 + 12.6, 6), 'water', 0)
    for a, b in ((7, 8), (12, 20), (18, 27), (28, 28), (8, 30)):
        g.px(x0 + a, y0 + b, 'white', 3)
    g.put(m & (g.poly((x0, y1), (x0 + 11, y1 - 15), (x0 + 22, y1)) | g.box(x0 + 20, y1 - 12, x1, y1)), 'far', 2)
    g.put(m & g.box(x0 + 24, y1 - 9, x0 + 28, y1 - 5), 'toy', 2)
    g.put(m & (g.box(x0 + 17, y0, x0 + 19, y1) | g.box(x0, y0 + 24, x1, y0 + 26)), 'fence', 2)
    g.solid(g.box(x0 - 3, y1, x1 + 3, y1 + 4), 'fence', 2, (g.Y < y1 + 1, 3))
    # 커튼
    g.solid(g.box(x0 - 6, y0 - 6, x1 + 6, y0 - 2), 'wood', 2)
    for q, x in ((1, x0 - 4), (-1, x1 + 4)):
        m = g.poly((x, y0 - 2), (x + q * 11, y0 - 2), (x + q * 5, y0 + 30), (x + q * 7, y1 + 8), (x, y1 + 8))
        g.solid(m, 'roof', 1, (g.nx % 4 == 0, 0), (g.box(0, y0 + 28, W, y0 + 31), 3))
    # 바닥에 떨어진 달빛
    g.put(g.poly((30, f), (64, f), (80, H), (36, H)) & (g.nx - g.ny * 2 // 5 < 200), 'wood', 2)
    # 생선 액자와 캣타워 끝
    x0, y0 = 95, H - 150
    g.solid(g.box(x0, y0, x0 + 33, y0 + 25), 'roofy', 2, (g.Y < y0 + 1, 3))
    g.solid(g.box(x0 + 3, y0 + 3, x0 + 30, y0 + 22), 'water', 1)
    g.stamp(x0 + 7, y0 + 8, ('...######....#', '.##########.##', '#.############', '##############', '.##########.##', '...######....#'), 'white', 2)
    g.px(x0 + 10, y0 + 10, 'white', 0)
    g.solid(g.box(108, H - 108, 114, f), 'fence', 2, ((g.ny % 3) == 0, 1))
    g.solid(g.box(96, H - 113, 126, H - 107), 'pink', 1, (g.Y < H - 111, 2))
    # 천장
    g.solid(g.box(-2, -2, W + 2, H - 214), 'wood', 1, (g.Y > H - 217, 0))
    return g.render(True)


def laundromat():
    """빨래방: 하늘색 타일 벽, 빨랫줄, 양옆에 겁먹은 보통 세탁기."""
    g = T(W, H)
    f = H - 30
    g.put(g.X > -1, 'glass', 3)
    for j in range(H // 9 + 1):
        g.rect(0, H - 34 - j * 9, W, H - 33 - j * 9, 'glass', 2)
        for i in range(9):
            x = i * 18 + (j % 2) * 9
            g.rect(x, H - 34 - j * 9, x + 1, H - 25 - j * 9, 'glass', 2)
    # 색 띠
    g.solid(g.box(-2, H - 118, W + 2, H - 112), 'rooft', 2, (g.Y < H - 117, 3), (g.Y > H - 113, 1), ink=1)
    # 바닥
    g.solid(g.box(-2, f - 3, W + 2, f + 1), 'white', 2)
    for j in range(5):
        for i in range(9):
            g.rect(i * 16 + (j % 2) * 8 - 8, f + 1 + j * 7, i * 16 + (j % 2) * 8, f + 8 + j * 7, 'rooft', 2)
            g.rect(i * 16 + (j % 2) * 8, f + 1 + j * 7, i * 16 + (j % 2) * 8 + 8, f + 8 + j * 7, 'white', 2)
    # 양옆 보통 세탁기 두 층
    for x in (-8, 111):
        for y in (f - 34, f - 67):
            g.solid(g.box(x, y, x + 32, y + 32), 'white', 2, (g.X > x + 29, 1), (g.Y > y + 29, 1), (g.Y < y + 7, 1))
            g.solid(g.ell(x + 16, y + 18, 10), 'flat', 2)
            g.solid(g.ell(x + 16, y + 18, 7.4), 'water', 1, (g.Y > y + 20, 0), (g.ell(x + 13, y + 14, 2.4, 1.6), 3), ink=0)
            g.rect(x + 22, y + 2, x + 27, y + 4, 'toy', 1)
    # 빨랫줄
    for i in range(W):
        y = H - 186 + round(7 * np.sin(i / W * np.pi))
        g.px(i, y, 'wood', 1)
    for x, mat, kind in ((30, 'roofb', 1), (52, 'pink', 0), (76, 'roofy', 1), (98, 'rooft', 0), (119, 'toy', 1)):
        y = H - 185 + round(7 * np.sin((x + 6) / W * np.pi))
        if kind:                                                  # 양말 한 짝
            m = g.box(x, y, x + 5, y + 11) | g.ell(x + 5, y + 11, 5, 3)
        else:                                                     # 셔츠
            m = g.box(x + 2, y, x + 13, y + 15) | g.poly((x + 2, y), (x - 3, y + 6), (x + 1, y + 8), (x + 4, y + 4)) \
                | g.poly((x + 13, y), (x + 18, y + 6), (x + 14, y + 8), (x + 11, y + 4))
        g.solid(m, mat, 2, (g.X < x + 4, 3), ((g.Y > y + 9) & (g.Y < y + 12), 1))
        g.px(x + 3, y - 1, 'wood', 3); g.px(x + (4 if kind else 11), y - 1, 'wood', 3)
    # 천장
    g.solid(g.box(-2, -2, W + 2, H - 226), 'rooft', 1, (g.Y > H - 229, 0))
    return g.render(False)


def clock():
    """고양이 시계: 세 시."""
    s = S(47, 47, 23.5, 26)
    for q in (-1, 1):
        s.part(s.poly((q * 19, -4), (q * 17, -24), (q * 4, -14)), 'O', ((s.X * q > 15), 'D'))
        s.part(s.poly((q * 15.6, -10), (q * 14.6, -18), (q * 8, -14)), 'P', ink=False)
    s.part(s.ell(0, 0, 21, 19.4), 'O', (s.X < -15, 'Y'), (s.X + s.Y > 18, 'D'))
    for q in (-1, 1):
        for k in (-3, 1.4, 5.8):
            s.part(s.box(min(q * 17, q * 21), k, max(q * 17, q * 21), k + 1.6) & s.ell(0, 0, 21, 19.4), 'd', ink=False)
    s.part(s.ell(0, 0, 15, 14.6), 'W', (s.X + s.Y > 14, 'w'))
    for k in range(12):
        a = k * np.pi / 6
        x, y = np.sin(a) * 12, -np.cos(a) * 11.6
        big = k % 3 == 0
        s.part(s.box(x - (1 if big else .5), y - (1 if big else .5), x + (1 if big else .5), y + (1 if big else .5)), 'K' if big else 'V', ink=False)
    s.part(s.box(-1, -10, 1, 1), 'K', ink=False)
    s.part(s.box(0, -1, 8, 1), 'R', ink=False)
    s.part(s.ell(0, 0, 2, 2), 'K', ink=False)
    return s.a


def tail(t):
    """시계추 꼬리: 왼쪽, 가운데, 오른쪽."""
    q = t - 1
    s = S(27, 18, 13.5, 0)
    for i in range(15):
        x = q * 7.5 * (i / 14) ** 1.3
        s.part(s.ell(x, 1 + i, 2.6, 2), 'O', (s.X > x + 1, 'D'))
    for i in range(15):
        x = q * 7.5 * (i / 14) ** 1.3
        s.part(s.ell(x, 1 + i, 2.6, 2), 'O' if i < 10 else 'W', (s.X > x + 1, 'D' if i < 10 else 'w'), ink=False)
    return s.a


def pictures():
    from giant import drum
    return dict(clock=clock(), **{f'tail-{t}': tail(t) for t in range(3)}, **{f'washer-{t}': drum(t, 0) for t in (0, 1)})


def look(path):
    P, shots = pictures(), []
    for h in (162, 210):
        im = room()[H - h:].copy()
        over(im, sprite(P['tail-0' if h < 200 else 'tail-2']), 54, h - 114)
        over(im, sprite(P['clock']), 44, h - 158)
        over(im, sprite(cats.ART['cats_v11/cheese_side']), 46, h - 96)
        im[h - 69:h - 4, 8:127] = (240, 220, 180, 255)
        shots.append(np.concatenate([np.zeros((210 - h, W, 4), np.uint8), im]))
        im = laundromat()[H - h:].copy()
        over(im, sprite(P['washer-0']), 19, h - 151)
        over(im, sprite(cats.ART['cats_v11/kami_side']), 6, h - 96)
        im[h - 69:h - 4, 8:127] = (240, 220, 180, 255)
        shots.append(np.concatenate([np.zeros((210 - h, W, 4), np.uint8), im]))
    im = Image.fromarray(np.concatenate(shots, 1)[..., :3])
    im.resize((im.width * 4, im.height * 4), 0).save(path)


def bake():
    OUT.mkdir(parents=True, exist_ok=True)

    def save(name, im):
        Image.fromarray(im).save(OUT / f'{name}.webp', 'WEBP', lossless=True, quality=100, method=6, exact=False)

    from hangar import sheet
    im, book = sheet({k: (a, 0, 0) for k, a in pictures().items()}, 256)
    save('props', im)
    (OUT / 'props.json').write_text(json.dumps(book, separators=(',', ':')), encoding='utf-8')
    save('room', room()); save('laundromat', laundromat())
    print(f'{sum(f.stat().st_size for f in OUT.iterdir()) / 1024:.0f} KB')


if __name__ == '__main__':
    look(sys.argv[2]) if '--look' in sys.argv else bake()
