# pixelfx_fx

`core/` is copied from [pixelfx](https://github.com/patch-gg/pixelfx) (MIT License, Copyright (c) 2026 Patch,
Copyright (c) 2026 Hugo Duprez; see `LICENSE`). `core/act.js` follows the timing of
[Hollow Crown](https://github.com/rehan-remade/hollow-crown) (MIT License, Copyright (c) 2026 rehan-remade).

`fx/`, `catalog.mjs` and `build.mjs` are this game's own effects and bake step:

```
node tools/pixelfx_fx/build.mjs                  # catalog -> assets/concept/fx_v15 (PNG) + assets/art/fx_v15
python tools/png_to_webp.py assets/art/fx_v15    # lossless WebP, never resized (EXACT in png_to_webp.py)
node tools/pixelfx_fx/build.mjs --preview a,b    # contact sheets in .local/pixelfx-preview
```
