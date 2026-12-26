"""게임의 모든 도트 그림을 한 번에 굽는다: assets/art/

  python tools/pixel_art/build.py            전부 다시 굽기
  python tools/pixel_art/build.py --menus    집 지도만 빼고 굽기(빠름)
  python tools/pixel_art/build.py --sheet P  확인용 확대 시트를 P에 저장

sprites.json: 이름 → [초당 장수, [x, y, 폭, 높이, 중심x, 중심y], ...]
글자 한 칸이 화면의 도트 한 칸이라 크기를 바꾸거나 부드럽게 늘리지 않는다."""
import json
import pathlib
import sys

import numpy as np
from PIL import Image

import sprites
from palette import COL

ART_ROOT = pathlib.Path(__file__).resolve().parents[2] / 'assets/art'
OUT = ART_ROOT / 'pixel_v1'
SHEET_W = 512
FPS = {'enemy': 5, 'boss': 3, 'part': 3, 'pet': 6, 'chick': 4, 'drone': 10, 'item': 2, 'ship': 12, 'titan': 8}


def rgba(a):
    im = np.zeros((*a.shape, 4), np.uint8)
    for c in np.unique(a):
        if c != '.':
            im[a == c] = (*COL[c], 255)
    return im


def pack(art=None):
    cells = []
    for name, (a, cx, cy) in (art or sprites.everything()).items():
        ys, xs = np.nonzero(a != '.')
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        cells.append((name, a[y0:y1, x0:x1], int(cx - x0), int(cy - y0)))
    order = sorted(cells, key=lambda c: (-c[1].shape[0], c[0]))
    x = y = shelf = 0
    at = {}
    for name, a, _, _ in order:
        h, w = a.shape
        if x + w > SHEET_W:
            x, y, shelf = 0, y + shelf + 1, 0
        at[name] = (x, y)
        x, shelf = x + w + 1, max(shelf, h)
    sheet = np.zeros((y + shelf, SHEET_W, 4), np.uint8)
    book = {}
    for name, a, cx, cy in cells:
        x, y = at[name]
        h, w = a.shape
        sheet[y:y + h, x:x + w] = rgba(a)
        base = name.split('#')[0]
        book.setdefault(base, [FPS.get(base.split('-')[0].rstrip('0123456789'), 6)]).append([x, y, w, h, cx, cy])
    return sheet, book


def save(name, im):
    Image.fromarray(im).save(OUT / f'{name}.webp', 'WEBP', lossless=True, quality=100, method=6, exact=True)


def crop(a):
    y, x = np.nonzero(a != '.')
    return a[y.min():y.max() + 1, x.min():x.max() + 1]


def picture(name, im):
    f = ART_ROOT / (name + '.webp')
    f.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(im).save(f, 'WEBP', lossless=True, quality=100, method=6, exact=True)
    return f


def menus():
    """메뉴 그림: 모듈마다 ART(assets/art 아래 이름 → 칸 배열)."""
    import cats, icons, parts, people, scenes, titan
    for m in (icons, cats, people, parts, scenes, titan):
        for name, a in m.ART.items():
            whole = m is scenes or name.startswith(('cats_v11/', 'houses_v12/owner'))
            picture(name, rgba(a if whole else crop(a)))


def forks():
    import ground
    import houses
    import roads
    for n in range(2):
        ground.LEAF[:] = houses.AUTUMN if n else ['leaf']
        g = roads.fork(bool(n))
        ground.LEAF[:] = ['leaf']
        for time, night in (('day', False), ('night', True)):
            save(f'fork_{n}_{time}', g.render(night))


def grounds():
    import houses
    for n in range(2):
        g = houses.streets(n)
        for time, night in (('day', False), ('night', True)):
            save(f'street_{n}_{time}', g.render(night))
    forks()
    for i in range(20):
        g = houses.build(i)
        for time, night in (('day', False), ('night', True)):
            im = g.render(night)
            save(f'house_{i}_{time}', im)
            if not night:                                         # 지도·목록에 쓰는 집 사진
                picture(f'houses_v12/house_{i}', im[116:212, 24:148])


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    sheet, book = pack()
    if '--sheet' in sys.argv:
        im = Image.fromarray(sheet)
        im.resize((im.width * 3, im.height * 3), 0).save(sys.argv[sys.argv.index('--sheet') + 1])
        return
    save('sprites', sheet)
    (OUT / 'sprites.json').write_text(json.dumps(book, separators=(',', ':')), encoding='utf-8')
    import titan
    titan.bake()
    menus()
    import town
    town.bake()
    import hangar
    hangar.bake()
    if '--menus' not in sys.argv:
        grounds()
    total = sum(f.stat().st_size for f in ART_ROOT.rglob('*.*'))
    print(sheet.shape, f'{total / 1024:.0f} KB')


if __name__ == '__main__':
    main()
