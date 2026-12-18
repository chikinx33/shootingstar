"""새 앱 아이콘(투명 원본 1장)을 스토어·웹·안드로이드·iOS 규격으로 내보낸다.

사용: python tools/make_app_icon.py store/icon_master_1024.png . <256 사본 경로>
원본 그림: store/icon_master_1024.png (투명, 꽉 참, codex-imagegen 2026-12-12). 생성 원본 1254px는 .local/app_icon_v13/master_final.png
배경이 꼭 필요한 곳(Play 스토어, iOS, 웹 maskable, 안드로이드 적응형 배경)만
로비 창밖 하늘 라벤더(BG)를 깔고, 나머지는 투명으로 둔다.
"""
import os
import sys

from PIL import Image

BG = (0xB7, 0x94, 0xEE)  # 로비(lobby_P1) 창밖 하늘
BG_HEX = '#B794EE'


def trim(im):
    a = im.getchannel('A').point(lambda v: 255 if v > 8 else 0)
    return im.crop(a.getbbox())


def fit(art, size, fill, bg=None):
    """art를 size 정사각 캔버스 가운데에 긴 변이 size*fill이 되게 놓는다."""
    s = size * fill / max(art.size)
    a = art.resize((max(1, round(art.width * s)), max(1, round(art.height * s))), Image.LANCZOS)
    c = Image.new('RGBA', (size, size), (*bg, 255) if bg else (0, 0, 0, 0))
    c.alpha_composite(a, ((size - a.width) // 2, (size - a.height) // 2))
    return c


def opaque(im):
    return im.convert('RGB')


def save(im, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path, optimize=True)
    print(path, im.size, im.mode)


def main():
    src, root, copy256 = sys.argv[1:4]
    art = trim(Image.open(src).convert('RGBA'))
    full = 0.96  # 투명 아이콘: 캔버스에 꽉 차게(가장자리 2%만 남김)

    # 1. 원본(투명, 꽉 참) 1024와 요청받은 256 사본
    master = fit(art, 1024, full)
    save(master, os.path.join(root, 'store', 'icon_master_1024.png'))
    save(fit(art, 256, full), copy256)

    # 2. Google Play 512: 배경을 꽉 채운 정사각(구글이 모서리를 둥글게 깎는다)
    save(opaque(fit(art, 512, 0.84, BG)), os.path.join(root, 'store', 'icon_512.png'))
    for lang in ('en', 'ko'):
        save(opaque(fit(art, 512, 0.84, BG)), os.path.join(root, 'store', 'play', f'icon_{lang}.png'))

    # 3. iOS 1024: 알파 채널 없는 불투명 PNG(앱스토어 업로드 규격)
    save(opaque(fit(art, 1024, 0.84, BG)), os.path.join(root, 'store', 'ios', 'AppIcon-1024.png'))

    # 4. 웹: any는 투명 꽉 참, maskable은 배경 + 가운데 80% 안
    web = os.path.join(root, 'web')
    for n in (192, 512):
        save(fit(art, n, full), os.path.join(web, 'icons', f'Icon-{n}.png'))
        save(opaque(fit(art, n, 0.72, BG)), os.path.join(web, 'icons', f'Icon-maskable-{n}.png'))
    # iPhone 웹 홈 화면(apple-touch-icon): 투명 부분이 검게 보여 배경을 깐다
    save(opaque(fit(art, 180, 0.84, BG)), os.path.join(web, 'icons', 'Icon-apple-180.png'))
    save(fit(art, 64, full), os.path.join(web, 'favicon.png'))
    fit(art, 48, full).save(os.path.join(web, 'favicon.ico'), sizes=[(16, 16), (32, 32), (48, 48)])

    # 5. 안드로이드
    res = os.path.join(root, 'android', 'app', 'src', 'main', 'res')
    dens = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
    for d, k in dens.items():
        # API 24~25: 일반 아이콘(48dp), 투명 꽉 참
        save(fit(art, round(48 * k), full), os.path.join(res, f'mipmap-{d}', 'ic_launcher.png'))
        # API 26+: 적응형 앞그림(108dp). 가운데 66dp 원이 항상 보이는 안전 구역
        save(fit(art, round(108 * k), 0.55), os.path.join(res, f'mipmap-{d}', 'ic_launcher_foreground.png'))
    os.makedirs(os.path.join(res, 'mipmap-anydpi-v26'), exist_ok=True)
    with open(os.path.join(res, 'mipmap-anydpi-v26', 'ic_launcher.xml'), 'w', encoding='utf-8') as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n'
                '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
                '    <background android:drawable="@color/ic_launcher_background"/>\n'
                '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
                '</adaptive-icon>\n')
    with open(os.path.join(res, 'values', 'ic_launcher_background.xml'), 'w', encoding='utf-8') as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
                f'    <!-- 앱 아이콘 배경: 로비 창밖 하늘 라벤더 (v13 앱 아이콘) -->\n'
                f'    <color name="ic_launcher_background">{BG_HEX}</color>\n</resources>\n')

    # 6. iOS 앱 아이콘 세트: 3번과 같은 불투명 그림을 Contents.json의 크기마다 내보낸다
    iconset = os.path.join(root, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')
    if os.path.isdir(iconset):
        import json
        ios_master = opaque(fit(art, 1024, 0.84, BG))
        with open(os.path.join(iconset, 'Contents.json'), encoding='utf-8') as f:
            entries = json.load(f)['images']
        for e in entries:
            px = round(float(e['size'].split('x')[0]) * int(e['scale'][0]))
            save(ios_master.resize((px, px), Image.LANCZOS), os.path.join(iconset, e['filename']))
    print('done')


if __name__ == '__main__':
    main()
