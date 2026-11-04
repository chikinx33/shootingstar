// A power-up burst seen from above (level up, evolution, synergy, ultimate, boss phase): a white flash, eight
// rays that shoot out and taper, a double ring that blooms, and sparkles that pop around it and twinkle out.
// One-shot.

import { Rng, fit, seg, ease, sparkle, flare, WHITE } from "../core/index.js";

export const meta = {
  name: "Level up", size: [128, 128], origin: [64, 64], duration: 1.0, loop: false, fps: 24,
  options: { palette: ["#3a2406", "#8a5a0c", "#d89a1c", "#ffd84a", "#fff09a", "#ffffff"], r: 26, seed: 8 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), r = o.r, R = new Rng(o.seed);
  if (t < 0.06) p.circle(0, 0, r * 0.45, WHITE);
  const rays = seg(t, 0.02, 0.5);
  if (rays > 0 && rays < 1) {
    const len = r * (0.4 + 0.9 * ease.outQuart(rays)), back = r * 0.25 + len * ease.inQuad(rays) * 0.9;
    for (let i = 0; i < 8; i++) {
      const a = (i * Math.PI) / 4 + Math.PI / 8, ux = Math.cos(a), uy = Math.sin(a), L = i % 2 ? len * 0.7 : len;
      p.line(ux * back, uy * back, ux * L, uy * L, (u) => (u > 0.7 ? C[5] : C[3]));
    }
  }
  const ring = seg(t, 0, 0.6);
  if (ring < 1) {
    const rr = r * (0.3 + 0.75 * ease.outExpo(ring));
    p.ring(0, 0, rr, Math.max(1, 3 * (1 - ring)), ring < 0.3 ? WHITE : C[4], 1 - ring);
    p.ring(0, 0, rr * 0.7, 1, C[3], (1 - ring) * 0.8);
  }
  for (let i = 0; i < 9; i++) {
    const a = R.range(0, Math.PI * 2), d = R.range(0.5, 1.05) * r, at = R.range(0.12, 0.55), u = seg(t, at, at + 0.4);
    if (u <= 0 || u >= 1) continue;
    sparkle(p, Math.cos(a) * d, Math.sin(a) * d, 1 + 3 * Math.sin(u * Math.PI), C[5], C[3]);
  }
  if (t < 0.22) flare(p, 0, 0, r * 0.6 * (1 - t / 0.22), 0.8, [WHITE, C[5], C[4], C[3]]);
  p.glow(0, 0, r * 1.3, C[3], 0.5 * (1 - seg(t, 0, 0.7)));
}
