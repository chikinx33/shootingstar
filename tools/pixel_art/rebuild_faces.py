"""악당 얼굴 전후 비교판 (지금 게임 그림은 바꾸지 않는다).

python tools/pixel_art/rebuild_faces.py 저장경로.png"""
import sys

import numpy as np
from PIL import Image, ImageDraw

import bosses
from rebuild_proto import dots, rgba, spritz_face
from sprites import spritz

# 이름: (눈 높이, 벌어짐, 색, 너비, 높이, 입 높이)
LOOK = dict(
    dryan=(-7, 7, 'K', 4, 6, 1), cucumber=(-6, 7, 'K', 4, 6, -1), bubbles=(5, 9, 'K', 4, 6, 10),
    cage=(0, 9, 'U', 3, 5, None), clipper=(0, 6, 'K', 3, 5, 5), lemon=(-5, 8, 'K', 4, 5, 3),
    cone=(-8, 5, 'U', 3, 4, None), speaker=(-15, 4, 'U', 2, 5, None), rumbar=(-2, 8, 'U', 4, 6, None))


def after(f, t):
    if f is spritz:
        return spritz(t, spritz_face)
    y, d, c, w, h, mouth = LOOK[f.__name__]
    old = bosses.eyes, bosses.grin
    bosses.eyes = lambda s, *_: (dots(s, 0, y, d, c, w, h), mouth and s.win(0, mouth, c * 4))
    bosses.grin = lambda *_: None
    try:
        return f(t)
    finally:
        bosses.eyes, bosses.grin = old


def main():
    k, cw, ch = 3, 64, 70
    o = Image.new('RGBA', (cw * 5, (ch * 2 + 8) * 2), (127, 154, 104, 255))
    for i, f in enumerate(bosses.BOSSES):
        x, y = i % 5 * cw + 1, i // 5 * (ch * 2 + 8) + 2
        o.alpha_composite(rgba(f(0)), (x, y))
        o.alpha_composite(rgba(after(f, 0)), (x, y + ch))
    o.resize((o.width * k, o.height * k), 0).convert('RGB').save(sys.argv[1])


if __name__ == '__main__':
    main()
