"""거대 보스 소동의 대왕 세탁기. 확대하지 않고 제 크기로 찍은 도트다.

판 크기 98×92칸, 중심 (49, 46). 통의 창은 중심에서 (0, 9), 반지름 27.
giant-0~2 세탁·헹굼·탈수, giant-open 문이 열린 틈, giant-done 다 끝난 얼굴.

  python tools/pixel_art/giant.py --look P    확인용 확대 그림을 P에 저장"""
import math
import sys

import numpy as np

from sprites import S, dots

HOLE = (0, 9)


def body(shake=0, lamp=0):
    s = S(98, 92, 49 + shake, 46)
    # 발
    for x in (-30, 30):
        s.part(s.box(x - 7, 36, x + 7, 43), 'N', (s.Y < 38, 'n'))
    # 물 호스 둘
    for k in (-1, 1):
        s.part(s.poly((k * 38, -26), (k * 46, -22), (k * 46, 14), (k * 38, 18)), 'l', (s.X * k > 43, 'a'),
               ((s.Y.astype(int) % 6) == 0, 'a'))
        s.part(s.box(min(k * 37, k * 47), 13, max(k * 37, k * 47), 20), 'n', (s.Y > 17, 'N'))
    # 몸통
    m = s.box(-39, -42, 39, 38) & s.ell(0, -2, 41, 42, 11)
    s.part(m, 'E', (s.X < -34, 'W'), ((s.X > 32) | (s.Y > 33), 'e'))
    # 윗판과 조작부
    top = s.box(-39, -42, 39, -23) & s.ell(0, -2, 41, 42, 11)
    s.part(top, 'L', (s.Y < -39, 'S'), ((s.X > 33) | (s.Y > -26), 'l'))
    # 세제 서랍
    s.part(s.box(-34, -38, -17, -28), 'W', (s.Y > -31, 'w'))
    s.part(s.box(-29, -34, -22, -32), 'V', ink=False)
    # 돌림 손잡이와 불 셋
    s.part(s.ell(28, -33, 5), 'W', (s.X + s.Y > -3, 'w'))
    a = lamp * math.tau / 3 - math.pi / 2
    for i in range(1, 5):
        s.part(s.ell(28 + math.cos(a) * i, -33 + math.sin(a) * i, .9), 'R', ink=False)
    # 시계 칸 (숫자는 게임이 쓴다)
    s.part(s.box(-13, -39, 19, -27), 'q')
    # 문 테
    x, y = HOLE
    s.part(s.ell(x, y, 27), 'n', (s.X + s.Y > 22, 'N'), (s.X + s.Y < -10, 'W'))
    return s


def drum(t, way):
    """way 0 세탁, 1 헹굼, 2 탈수."""
    s = body(shake=(t * 2 - 1) if way == 2 else 0, lamp=way)
    x, y = HOLE
    m = s.ell(x, y, 21.5)
    s.part(m, 'l' if way < 2 else 'N')
    r, a = np.hypot(s.X - x, s.Y - y), np.arctan2(s.Y - y, s.X - x)
    if way == 2:                                                  # 소용돌이
        swirl = ((a / math.tau * 4 + r / 11 - t * .5) % 1) < .5
        s.part(m & swirl, 'a', (r > 15, 'l'), ink=False)
        s.part(m & (((a / math.tau * 4 + r / 11 - t * .5) % 1) < .1), 'S', ink=False)
    else:
        wave = y - 3 + np.round(np.sin(s.X * .3 + t * math.pi) * 1.6)
        s.part(m & (s.Y < wave), 'q' if way else 'N', ink=False)
        s.part(m & (s.Y > y + 11), 'a', ink=False)
        # 물에 뜬 빨래
        for i, (u, v, c, d) in enumerate(((-12, 13, 'R', 'r'), (11, 14, 'T', 't'), (0, 17, 'P', 'p'))):
            w = v + (1 if (i + t) % 2 else 0)
            s.part(m & s.ell(x + u, y + w, 6.5, 3.6), c, (s.Y > y + w + 1, d), ink=False)
        if way == 0:                                              # 거품
            for i in range(9):
                u = -18 + i * 4.6
                h = -3 + (1.4 if (i + t) % 2 else 0)
                s.part(m & s.ell(x + u, y + h, 3.5), 'W', (s.Y > y + h + 1.2, 'S'), ink=False)
        else:                                                     # 쏟아지는 맑은 물
            for i in range(5):
                u = -14 + i * 7
                s.part(m & s.box(x + u, y - 20, x + u + 1.6, y - 4) & ((s.Y.astype(int) + t * 3) % 6 < 4), 'S', ink=False)
    s.part(m & s.ell(x - 9, y - 12, 6, 3.4), 'S', ink=False)
    dots(s, x, y + 1, 8, 'U' if way == 2 else 'K', 4, 9)
    if way == 0:                                                  # 거품 위에서도 눈이 보이게
        s.win(x, y + 9, 'KKKK')
    return s.a


def opened(t, done=False):
    s = body(lamp=0)
    x, y = HOLE
    # 왼쪽으로 열린 문
    s.part(s.ell(x - 33, y, 8, 25), 'n', (s.X < x - 37, 'W'), (s.X > x - 28, 'N'))
    s.part(s.ell(x - 33, y, 4.6, 20), 'l', (s.Y < y - 8, 'S'))
    m = s.ell(x, y, 22)
    s.part(m, 'z', (s.ell(x + 2, y + 2, 18), 'q'))
    # 안에 구겨진 빨래
    for u, v, c, d in ((-11, 15, 'R', 'r'), (10, 16, 'T', 't'), (0, 13, 'W', 'w')):
        s.part(m & s.ell(x + u, y + v, 9, 5), c, (s.Y > y + v + 2, d))
    s.part(m & s.box(x - 5, y + 11, x - 3, y + 14), 'P', ink=False)
    if done:                                                      # 다 끝난 얼굴: 눈이 한 줄로 감긴다
        for k in (-1, 1):
            s.part(s.box(x + k * 8 - 3, y - 1, x + k * 8 + 3, y + 1), 'U', ink=False)
    else:
        dots(s, x, y - 1 - t, 8, 'U', 4, 8)
        s.win(x, y + 6, 'UUU UUU')
    return s.a


LED = ('.##. #..# #..# #..# #..# #..# .##.', '..#. .##. ..#. ..#. ..#. ..#. .###', '.##. #..# ...# ..#. .#.. #... ####',
       '###. ...# ...# .##. ...# ...# ###.', '#..# #..# #..# #### ...# ...# ...#', '#### #... ###. ...# ...# #..# .##.',
       '.##. #... #... ###. #..# #..# .##.', '#### ...# ..#. ..#. .#.. .#.. .#..', '.##. #..# #..# .##. #..# #..# .##.',
       '.##. #..# #..# .### ...# ...# .##.')


def led(n, c):
    s = S(4, 7, 2, 3.5)
    for j, r in enumerate(LED[n].split()):
        for i, k in enumerate(r):
            if k == '#':
                s.a[j, i] = c
    return s.a


def register(add):
    for n in range(10):
        add(f'led-{n}', led(n, 'C'))
    for way in range(3):
        for t in (0, 1):
            add(f'giant-{way}#{t}', drum(t, way))
    for t in (0, 1):
        add(f'giant-open#{t}', opened(t))
    add('giant-done', opened(0, True))


if __name__ == '__main__':
    from PIL import Image

    from build import rgba
    A = [drum(0, 0), drum(1, 1), drum(0, 2), drum(1, 2), opened(0), opened(0, True)]
    im = np.concatenate([np.concatenate([rgba(a) for a in A[i:i + 3]], 1) for i in (0, 3)])
    bg = np.zeros((*im.shape[:2], 3), np.uint8) + np.array([48, 58, 100], np.uint8)
    on = im[..., 3] > 0
    bg[on] = im[on][:, :3]
    im = Image.fromarray(bg)
    im.resize((im.width * 4, im.height * 4), 0).save(sys.argv[2])
