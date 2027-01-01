"""Phone screenshots for the stores, Korean and English, taken from the real
screens by test/dot_gallery_test.dart.

    python tools/store_screenshots.py [ko|en]          # Google Play, 1080x1920
    python tools/store_screenshots.py --ios [ko|en]    # App Store, 1320x2868 and 1206x2622
    python tools/store_screenshots.py --counter        # the shop, for the review of the App Store goods
"""
import os
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
# store order: what one does, what is special, what one collects
PICK = ('day', 'deal', 'robot', 'road', 'night', 'lobby1', 'gear', 'giant2')


# folder names of Game-Management/play/ios_screenshots.mjs: points of the phone
IPHONES = {'large': (440, 956), 'medium': (402, 874)}


def shots(lang: str, phone: str = '', pick: tuple = PICK) -> None:
    raw = ROOT / '.local/store_shots' / (phone + lang)
    raw.mkdir(parents=True, exist_ok=True)
    tmp = str(ROOT / '.local/tmp')
    env = os.environ | {
        'PIXEL_LANG': lang, 'PIXEL_TALL': '640', 'PIXEL_BARS': '0,0', 'PIXEL_SHOTS': str(raw),
        'PIXEL_ONLY': ','.join('lobby' if n.startswith('lobby') else n for n in pick),
        'TEMP': tmp, 'TMP': tmp, 'PUB_CACHE': str(ROOT / '.pub-cache'),
    }
    if phone:
        env['PIXEL_WIDE'], env['PIXEL_TALL'] = map(str, IPHONES[phone])
    subprocess.run([shutil.which('flutter'), '--no-version-check', 'test', '--no-pub',
                    'test/dot_gallery_test.dart'], cwd=ROOT, env=env, check=True)
    if pick is PICK:
        keep(lang, phone)


def keep(lang: str, phone: str = '') -> None:
    out = ROOT / 'store/screenshots' / ('ko-KR' if lang == 'ko' else 'en-US')
    if phone:
        out = ROOT / 'store/ios' / lang / phone
    for old in out.glob('*.png'):
        old.unlink()
    out.mkdir(parents=True, exist_ok=True)
    for i, name in enumerate(PICK, 1):
        shutil.copy(ROOT / '.local/store_shots' / (phone + lang) / f'ui-{name}.png', out / f'{i:02}_{name}.png')
        print(out / f'{i:02}_{name}.png')


if __name__ == '__main__':
    if '--counter' in sys.argv:
        shots('en', 'large', ('counter',))
        shutil.copy(ROOT / '.local/store_shots/largeen/ui-counter.png', ROOT / 'store/ios/iap_shop_en.png')
        sys.exit()
    ios = '--ios' in sys.argv
    for code in [a for a in sys.argv[1:] if a != '--ios'] or ('ko', 'en'):
        for size in IPHONES if ios else ('',):
            shots(code, size)
