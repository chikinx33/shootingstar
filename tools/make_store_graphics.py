"""Google Play graphics: the 512px icon from web/icons/Icon-512.png, and the
1024x500 feature graphic drawn in the game's own dots (tools/pixel_art/cover.py).

Run: python tools/make_store_graphics.py
"""
import pathlib
import subprocess
import sys

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[1]

if __name__ == '__main__':
    icon = Image.open(ROOT / 'web/icons/Icon-512.png').convert('RGBA')
    icon.save(ROOT / 'store/icon_512.png')
    subprocess.run([sys.executable, 'cover.py'], cwd=ROOT / 'tools/pixel_art', check=True)
