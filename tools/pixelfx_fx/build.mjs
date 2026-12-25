// Bakes the game's pixel effects into two atlases with one layout: color (drawn normally) and light (added with
// BlendMode.plus, so glow still shows on the bright daytime stages). Frames are trimmed to what any frame of the
// effect draws, then shelf-packed.
//
// v15 (user 2026-12-26: the whole game is real dots): one texel per dot, flat colour and light steps, no
// smoothing. Each clip records `unit`, the world units one texel covers.
//
//   node tools/pixelfx_fx/build.mjs                 every entry in catalog.mjs -> assets/concept/fx_v15 + assets/art/fx_v15
//   node tools/pixelfx_fx/build.mjs --preview a,b   contact sheets of some entries in .local/pixelfx-preview
//
// After a full build run `python tools/png_to_webp.py assets/art/fx_v15` (lossless for this folder).

import { mkdirSync, writeFileSync, copyFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { createFrame, clearFrame, createFx } from "./core/index.js";
import { encodePNG } from "./png.mjs";
import { CATALOG, UI_STILLS, DOT, RES } from "./catalog.mjs";

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, "..", "..");
const ATLAS_W = 1024, GAP = 1, SUPER = 1;

const args = process.argv.slice(2);
const previewAt = args.indexOf("--preview");
const only = previewAt >= 0 ? new Set((args[previewAt + 1] ?? "").split(",").filter(Boolean)) : null;

/** RGBA bytes of one frame: color unpremultiplied, light as color with alpha = its brightest channel. */
function split(frame) {
  const n = frame.w * frame.h, color = new Uint8Array(n * 4), light = new Uint8Array(n * 4);
  for (let i = 0; i < n; i++) {
    const c = frame.color[i], l = frame.light[i], j = i * 4;
    color[j] = c & 255; color[j + 1] = (c >>> 8) & 255; color[j + 2] = (c >>> 16) & 255; color[j + 3] = c >>> 24;
    const r = l & 255, g = (l >>> 8) & 255, b = (l >>> 16) & 255, a = Math.max(r, g, b);
    if (a) (light[j] = (r * 255) / a), (light[j + 1] = (g * 255) / a), (light[j + 2] = (b * 255) / a), (light[j + 3] = a);
  }
  return { color, light };
}

/** A frame shrunk q times by averaging q x q blocks (colour weighted by its alpha): the anti-aliasing pass. */
function shrink(f, q) {
  if (q === 1) return f;
  const w = f.w / q, h = f.h / q, out = createFrame(w, h), n = q * q;
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      let r = 0, g = 0, b = 0, a = 0, lr = 0, lg = 0, lb = 0;
      for (let dy = 0; dy < q; dy++)
        for (let dx = 0; dx < q; dx++) {
          const i = (y * q + dy) * f.w + x * q + dx, c = f.color[i], l = f.light[i], ca = c >>> 24;
          r += (c & 255) * ca; g += ((c >>> 8) & 255) * ca; b += ((c >>> 16) & 255) * ca; a += ca;
          lr += l & 255; lg += (l >>> 8) & 255; lb += (l >>> 16) & 255;
        }
      const j = y * w + x;
      if (a) out.color[j] = (Math.round(a / n) << 24) | (Math.round(b / a) << 16) | (Math.round(g / a) << 8) | Math.round(r / a);
      if (lr || lg || lb) out.light[j] = (255 << 24) | (Math.round(lb / n) << 16) | (Math.round(lg / n) << 8) | Math.round(lr / n);
    }
  return out;
}

// v15: dots are on or off. Colour keeps two strengths, light three flat steps, so no soft glow is left.
const step = (v, at) => at.reduce((out, [from, to]) => (v >= from ? to : out), 0);
function flatten(f) {
  for (let i = 0; i < f.w * f.h; i++) {
    const c = f.color[i], a = step((c >>> 24) / 255, [[0.3, 0.55], [0.62, 1]]);
    f.color[i] = a ? ((Math.round(a * 255) << 24) | (c & 0xffffff)) >>> 0 : 0;
    const l = f.light[i], r = l & 255, g = (l >>> 8) & 255, b = (l >>> 16) & 255, m = Math.max(r, g, b);
    const k = m ? (step(m / 255, [[0.2, 0.24], [0.45, 0.5], [0.8, 0.9]]) * 255) / m : 0;
    f.light[i] = k ? ((255 << 24) | (Math.round(b * k) << 16) | (Math.round(g * k) << 8) | Math.round(r * k)) >>> 0 : 0;
  }
  return f;
}

/** Light cut off by the canvas edge shows as a box in the game: ease it out over the last few pixels. */
function edgeFade(f, E = 6) {
  for (let y = 0; y < f.h; y++)
    for (let x = 0; x < f.w; x++) {
      const e = Math.min(x, y, f.w - 1 - x, f.h - 1 - y);
      if (e >= E) continue;
      const i = y * f.w + x, l = f.light[i];
      if (!(l & 0xffffff)) continue;
      const u = (e + 0.5) / E, k = u * u * (3 - 2 * u);
      f.light[i] = (l & 0xff000000) | Math.round((l & 255) * k) | (Math.round(((l >>> 8) & 255) * k) << 8) | (Math.round(((l >>> 16) & 255) * k) << 16);
    }
}

async function render(entry) {
  const mod = await import(pathToFileURL(join(HERE, "fx", entry.fx + ".js")).href);
  const meta = { fps: 24, loop: false, duration: 1, ...mod.meta };
  const fps = entry.fps ?? meta.fps, [W0, H0] = entry.size ?? meta.size, [OX0, OY0] = entry.origin ?? meta.origin;
  const S = entry.res ?? RES, K = S * SUPER;
  const W = W0 * S, H = H0 * S, OX = OX0 * S, OY = OY0 * S;
  const n = entry.ui ? 1 : Math.max(1, Math.round(meta.duration * fps));
  const inst = createFx(mod, { x: OX0 * K, y: OY0 * K, ...(entry.options ?? {}) });
  const frame = createFrame(W0 * K, H0 * K), frames = [];
  frame.S = K;
  for (let i = 0; i < n; i++) {
    if (i > 0) inst.update(1 / fps);
    clearFrame(frame);
    inst.draw(frame);
    edgeFade(frame, 6 * K);
    frames.push(split(flatten(shrink(frame, SUPER))));
  }
  // trim to the union of what every frame draws, color or light
  let x0 = W, y0 = H, x1 = -1, y1 = -1;
  for (const f of frames)
    for (let y = 0; y < H; y++)
      for (let x = 0; x < W; x++) {
        const j = (y * W + x) * 4 + 3;
        if (f.color[j] || f.light[j]) (x0 = Math.min(x0, x)), (y0 = Math.min(y0, y)), (x1 = Math.max(x1, x)), (y1 = Math.max(y1, y));
      }
  if (x1 < 0) throw new Error(`${entry.name}: draws nothing`);
  if (entry.ui) (x0 = 0), (y0 = 0), (x1 = W - 1), (y1 = H - 1); // stills stay centred
  const w = x1 - x0 + 1, h = y1 - y0 + 1;
  const crop = (src) => {
    const out = new Uint8Array(w * h * 4);
    for (let y = 0; y < h; y++) out.set(src.subarray(((y + y0) * W + x0) * 4, ((y + y0) * W + x1 + 1) * 4), y * w * 4);
    return out;
  };
  return { entry, fps, loop: !!meta.loop, unit: DOT / S, w, h, px: OX - x0, py: OY - y0, frames: frames.map((f) => ({ color: crop(f.color), light: crop(f.light) })) };
}

function pack(effects) {
  // tallest first onto shelves
  const cells = [];
  for (const e of effects) e.frames.forEach((f, i) => cells.push({ e, i, f }));
  cells.sort((a, b) => b.e.h - a.e.h || a.e.entry.name.localeCompare(b.e.entry.name) || a.i - b.i);
  let x = 0, y = 0, shelf = 0;
  for (const c of cells) {
    if (x + c.e.w > ATLAS_W) (x = 0), (y += shelf + GAP), (shelf = 0);
    c.x = x; c.y = y;
    x += c.e.w + GAP;
    shelf = Math.max(shelf, c.e.h);
  }
  const H = y + shelf;
  const color = new Uint8Array(ATLAS_W * H * 4), light = new Uint8Array(ATLAS_W * H * 4);
  for (const c of cells)
    for (let r = 0; r < c.e.h; r++) {
      const s = r * c.e.w * 4, d = ((c.y + r) * ATLAS_W + c.x) * 4;
      color.set(c.f.color.subarray(s, s + c.e.w * 4), d);
      light.set(c.f.light.subarray(s, s + c.e.w * 4), d);
    }
  const json = { version: 2, size: [ATLAS_W, H], effects: {} };
  for (const e of effects) {
    const mine = cells.filter((c) => c.e === e).sort((a, b) => a.i - b.i);
    json.effects[e.entry.name] = { fps: e.fps, loop: e.loop, unit: e.unit, size: [e.w, e.h], pivot: [e.px, e.py], frames: mine.map((c) => [c.x, c.y]) };
  }
  return { W: ATLAS_W, H, color, light, json };
}

/** A contact strip per effect on a mid-grey and a dark ground, at 4x, for looking at. */
function preview(e) {
  const k = 4, cols = Math.min(e.frames.length, 8), rows = Math.ceil(e.frames.length / cols) * 2;
  const cw = e.w * k + 4, ch = e.h * k + 4, W = cols * cw, H = rows * ch, img = new Uint8Array(W * H * 4);
  const grounds = [[150, 170, 140], [24, 26, 38]];
  e.frames.forEach((f, i) => {
    for (const [gi, bg] of grounds.entries()) {
      const ox = (i % cols) * cw + 2, oy = (Math.floor(i / cols) * 2 + gi) * ch + 2;
      for (let y = 0; y < e.h * k; y++)
        for (let x = 0; x < e.w * k; x++) {
          const s = ((((y / k) | 0) * e.w) + ((x / k) | 0)) * 4, d = ((oy + y) * W + ox + x) * 4;
          const a = f.color[s + 3] / 255, la = f.light[s + 3] / 255;
          for (let ch2 = 0; ch2 < 3; ch2++) img[d + ch2] = Math.min(255, f.color[s + ch2] * a + bg[ch2] * (1 - a) + f.light[s + ch2] * la);
          img[d + 3] = 255;
        }
    }
  });
  return encodePNG(W, H, img);
}

/** A UI still: light flattened onto color in one straight-alpha image, upscaled k times nearest. */
function still(e, k = 4) {
  const f = e.frames[0], W = e.w * k, H = e.h * k, img = new Uint8Array(W * H * 4);
  for (let y = 0; y < H; y++)
    for (let x = 0; x < W; x++) {
      const s = (((y / k) | 0) * e.w + ((x / k) | 0)) * 4, d = (y * W + x) * 4;
      const a = f.color[s + 3] / 255, la = f.light[s + 3] / 255, A = Math.min(1, a + la * (1 - a));
      if (A <= 0) continue;
      for (let c = 0; c < 3; c++) img[d + c] = Math.min(255, (f.color[s + c] * a + f.light[s + c] * la) / A);
      img[d + 3] = Math.round(A * 255);
    }
  return encodePNG(W, H, img);
}

const save = (file, buf) => (mkdirSync(dirname(file), { recursive: true }), writeFileSync(file, buf), file);

const ALL = [...CATALOG, ...UI_STILLS];
const entries = only ? ALL.filter((c) => only.has(c.name) || only.has(c.fx)) : ALL;
const effects = [];
for (const entry of entries) effects.push(await render(entry));

if (only) {
  const dir = join(ROOT, ".local", "pixelfx-preview");
  for (const e of effects) {
    console.log(save(join(dir, e.entry.name + ".png"), preview(e)), `${e.frames.length}f ${e.w}x${e.h}`);
    // --dump: every frame as its own color and light PNG, pivot in the file name, for mock-ups
    if (args.includes("--dump"))
      e.frames.forEach((f, i) => {
        save(join(dir, e.entry.name, `${i}_c_${e.px}_${e.py}.png`), encodePNG(e.w, e.h, f.color));
        save(join(dir, e.entry.name, `${i}_l_${e.px}_${e.py}.png`), encodePNG(e.w, e.h, f.light));
      });
  }
} else {
  const a = pack(effects.filter((e) => !e.entry.ui));
  for (const e of effects.filter((e) => e.entry.ui)) {
    const file = e.entry.name.replace("ui-", "ui_") + ".png";
    copyFileSync(save(join(ROOT, "assets", "concept", "fx_v15", file), still(e, 1)), save(join(ROOT, "assets", "art", "fx_v15", file), Buffer.alloc(0)));
  }
  const concept = join(ROOT, "assets", "concept", "fx_v15"), art = join(ROOT, "assets", "art", "fx_v15");
  save(join(concept, "fx_color.png"), encodePNG(a.W, a.H, a.color));
  save(join(concept, "fx_light.png"), encodePNG(a.W, a.H, a.light));
  copyFileSync(join(concept, "fx_color.png"), save(join(art, "fx_color.png"), Buffer.alloc(0)));
  copyFileSync(join(concept, "fx_light.png"), join(art, "fx_light.png"));
  save(join(art, "fx_atlas.json"), JSON.stringify(a.json));
  console.log(`${effects.length} effects, ${effects.reduce((s, e) => s + e.frames.length, 0)} frames, atlas ${a.W}x${a.H}`);
}
