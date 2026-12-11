// Every effect the game plays, by the name lib/art/pixel_fx.dart asks for. A name is `<effect>-<colour>-<size>`
// wherever the game picks colour and size at run time (PixelFx.nearest finds the closest one), plain otherwise.
// `size`/`origin` override the effect's canvas for its big variants; `ui` entries are single stills for the
// skill-card screen, exported upscaled as their own files instead of into the atlas.

import { PAL8, FIRE, PLASMA } from "./fx/_pal.js";

export const DOT = 3; // world units per dot, chosen 2026-11-04 from the 2/3/4 scale mock-up
// v13.1: texels per dot. A dot spans about 8 screen pixels on a phone, so one texel per dot looked like a small
// picture blown up; 4 keeps bullets and gems sharp. The big, soft one-shots use BIG_RES to stay in budget.
export const RES = 4;
const MID_RES = 3, BIG_RES = 2;
const COLORS = Object.keys(PAL8);
const each = (list, fn) => list.flatMap(fn);

// Smooth sprites scale cleanly, so a few bakes per shape are enough; the game scales the nearest one.
export const SHAPE_SIZES = {
  bean: [5, 8, 12],
  oval: [5, 8, 12],
  orb: [5, 8, 12],
  diamond: [5, 8, 12],
  star: [5, 8],
  crescent: [12, 24], // drawn at MID_RES: wide blades
};
const SHAPES = each(Object.entries(SHAPE_SIZES), ([shape, sizes]) =>
  each(COLORS, (c) => sizes.map((s) => ({ name: `${shape}-${c}-${s}`, fx: "shape", options: { shape, s, palette: PAL8[c] }, ...(shape === "crescent" ? { res: MID_RES } : {}) }))),
);

export const BOOM_SIZES = [9, 20, 42];
const box = (r) => Math.ceil((r * 1.9 + 6) / 8) * 16;
const BOOMS = [
  ...BOOM_SIZES.map((r) => ({ name: `boom-fire-${r}`, fx: "boom", options: { r, palette: FIRE }, size: [box(r), box(r)], origin: [box(r) / 2, box(r) / 2], res: r > 20 ? 1.5 : r > 9 ? BIG_RES : MID_RES, fps: 16 })),
  { name: "boom-plasma-20", fx: "boom", options: { r: 20, palette: PLASMA, seed: 5 }, size: [box(20), box(20)], origin: [box(20) / 2, box(20) / 2], res: BIG_RES, fps: 16 },
];

const SPARKS = each(COLORS, (c) => [3, 5].map((r) => ({ name: `spark-${c}-${r}`, fx: "spark", options: { r, palette: PAL8[c] }, res: MID_RES })));
const MUZZLES = COLORS.map((c) => ({ name: `muzzle-${c}`, fx: "muzzle", options: { palette: PAL8[c] } }));
const JETS = each(COLORS, (c) => [[4, 1.5], [7, 2.5]].map(([s, w]) => ({ name: `jet-${c}-${s}`, fx: "jet", options: { s, w, palette: PAL8[c] } })));
const MOTES = [
  { name: "mote-fire", fx: "mote", options: { palette: ["#4a1118", "#8c1d1c", "#f2701f", "#ffae35", "#ffe27a", "#fff8d6"] } },
  ...["gold", "cyan", "pink", "violet", "green"].map((c) => ({ name: `mote-${c}`, fx: "mote", options: { palette: PAL8[c] } })),
];
// experience gems: grade 0 green, 1 blue, 2 gold; the house stages draw them bigger
const GEM_PAL = [PAL8.green, PAL8.sky, PAL8.gold];
const GEMS = each([0, 1, 2], (g) => [
  { name: `gem-${g}`, fx: "gem", options: { s: 3 + g * 0.6, palette: GEM_PAL[g] }, fps: 12 },
  { name: `gem-${g}-big`, fx: "gem", options: { s: 5 + g, palette: GEM_PAL[g] }, size: [36, 40], origin: [18, 20], fps: 12 },
]);
const CUES = [
  { name: "heal", fx: "heal", res: MID_RES },
  ...["cyan", "gold", "green", "pink"].map((c) => ({ name: `collect-${c}`, fx: "collect", options: { palette: PAL8[c] }, res: MID_RES })),
  ...["gold", "violet", "red", "cyan"].map((c) => ({ name: `levelup-${c}`, fx: "levelup", options: { palette: PAL8[c] }, res: BIG_RES, fps: 16 })),
  ...["cyan", "gold", "violet"].map((c) => ({ name: `zap-${c}`, fx: "zap", options: { palette: PAL8[c] } })),
  { name: "egg", fx: "egg" },
  { name: "frost", fx: "frost", res: MID_RES },
];
const STATUS = each(["burning", "frozen", "poisoned"], (kind) => [6, 10].map((r) => ({ name: `status-${kind}-${r}`, fx: "status", options: { kind, r }, res: MID_RES })));

export const CATALOG = [...SHAPES, ...BOOMS, ...SPARKS, ...MUZZLES, ...JETS, ...MOTES, ...GEMS, ...CUES, ...STATUS];

/** Stills for the skill-card screen: assets/art/fx_v15/ui_<kind>.webp, 64 dots at 4 texels each. */
export const UI_STILLS = ["glow", "rays", "vortex", "ring", "sparkle", "particles", "lightning", "flare"].map((kind) => ({
  name: `ui-${kind}`, fx: "ui", options: { kind }, ui: true, res: 4,
}));
