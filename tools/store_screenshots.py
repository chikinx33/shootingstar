"""Phone screenshots for the stores (1080x1920), Korean and English, taken from
the real screens by test/dot_gallery_test.dart.

    python tools/store_screenshots.py [ko|en]
"""
import os
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
# store order: what one does, what is special, what one collects
PICK = ('flown', 'deal', 'robot', 'flown2', 'lobby1', 'gear', 'giant2', 'chicks1')


def shots(lang: str) -> None:
    raw = ROOT / '.local/store_shots' / lang
    raw.mkdir(parents=True, exist_ok=True)
    tmp = str(ROOT / '.local/tmp')
    env = os.environ | {
        'PIXEL_LANG': lang, 'PIXEL_TALL': '640', 'PIXEL_SHOTS': str(raw),
        'PIXEL_ONLY': ','.join('lobby' if n.startswith('lobby') else n for n in PICK),
        'TEMP': tmp, 'TMP': tmp, 'PUB_CACHE': str(ROOT / '.pub-cache'),
    }
    subprocess.run([shutil.which('flutter'), '--no-version-check', 'test', '--no-pub',
                    'test/dot_gallery_test.dart'], cwd=ROOT, env=env, check=True)
    keep(lang)


def keep(lang: str) -> None:
    out = ROOT / 'store/screenshots' / ('ko-KR' if lang == 'ko' else 'en-US')
    for old in out.glob('*.png'):
        old.unlink()
    out.mkdir(parents=True, exist_ok=True)
    for i, name in enumerate(PICK, 1):
        shutil.copy(ROOT / '.local/store_shots' / lang / f'ui-{name}.png', out / f'{i:02}_{name}.png')
        print(out / f'{i:02}_{name}.png')


if __name__ == '__main__':
    for code in sys.argv[1:] or ('ko', 'en'):
        shots(code)
