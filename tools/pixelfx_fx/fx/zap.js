// An electric hit seen from above: a knot of tiny white zigzags crackling round the point, three short forks that
// snap out and back, a flash ring. One-shot.

import { Rng, fit, seg, bolt } from "../core/index.js";

export const meta = {
  name: "Zap", size: [48, 48], origin: [24, 24], duration: 0.35, loop: false, fps: 24,
  options: { palette: ["#06303a", "#0e6a80", "#1eb0cc", "#5be9ff", "#c4f8ff", "#ffffff"], r: 7, seed: 5 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), r = o.r, f = Math.floor(t * 24), R = new Rng(o.seed + f * 13);
  const k = seg(t, 0, meta.duration);
  for (let i = 0; i < 3; i++) {
    const a = R.range(0, Math.PI * 2), L = r * (0.5 + R.next() * 0.7) * (1 - k * 0.6);
    const path = bolt(R, 0, 0, Math.cos(a) * L, Math.sin(a) * L, { jag: 0.35, depth: 3 });
    p.polyline(path, i === 0 ? C[5] : C[4]);
    for (const [x, y] of path) p.light(x, y, C[3], 0.5);
  }
  if (k < 0.5) p.ring(0, 0, r * (0.4 + k), 1, k < 0.25 ? C[5] : C[3], 1 - k * 2);
  p.glow(0, 0, r * 1.2, C[3], 0.5 * (1 - k));
}
