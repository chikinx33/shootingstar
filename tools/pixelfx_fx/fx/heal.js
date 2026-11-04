// Healing seen from above: a green ring blooms out, plus-shaped motes rise past it, twinkle and fade. One-shot.

import { Rng, fit, seg, ease, sparkle } from "../core/index.js";

export const meta = {
  name: "Heal", size: [72, 80], origin: [36, 44], duration: 0.9, loop: false, fps: 24,
  options: { palette: ["#0b2a12", "#1e6a2a", "#36a844", "#7dff8a", "#c8ffc4", "#ffffff"], r: 14, seed: 4 },
};

function plus(p, x, y, n, c, rim) {
  p.rect(x - n, y - 1, n * 2 + 1, 3, rim);
  p.rect(x - 1, y - n, 3, n * 2 + 1, rim);
  p.line(x - n + 1, y, x + n - 1, y, c);
  p.line(x, y - n + 1, x, y + n - 1, c);
}

export function draw(p, t, o) {
  const C = fit(o.palette, 6), r = o.r, R = new Rng(o.seed);
  const k = seg(t, 0, 0.5);
  if (k < 1) p.ring(0, 0, r * (0.4 + 0.8 * ease.outQuart(k)), Math.max(1, 2 * (1 - k)), k < 0.3 ? C[5] : C[3], 1 - k);
  for (let i = 0; i < 5; i++) {
    const x = R.range(-r, r), d = R.range(0, 0.3), u = seg(t, d, d + 0.55);
    if (u <= 0 || u >= 1) continue;
    const y = R.range(-r * 0.2, r * 0.5) - ease.outQuad(u) * r * 1.6;
    plus(p, Math.round(x), Math.round(y), u < 0.6 ? 2 : 1, u < 0.4 ? C[5] : C[4], C[1]);
    p.glow(x, y, 5, C[3], 0.4 * (1 - u));
  }
  if (t < 0.12) sparkle(p, 0, 0, 4, C[5], C[3]);
}
