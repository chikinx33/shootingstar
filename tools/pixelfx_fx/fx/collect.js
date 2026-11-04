// A pickup pop seen from above: a white plus-star, a small ring that snaps out, four dots thrown diagonally that
// twinkle out. One-shot, short.

import { fit, seg, ease, sparkle } from "../core/index.js";

export const meta = {
  name: "Collect", size: [40, 40], origin: [20, 20], duration: 0.42, loop: false, fps: 24,
  options: { palette: ["#06303a", "#0e6a80", "#1eb0cc", "#5be9ff", "#c4f8ff", "#ffffff"], r: 7 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), r = o.r, k = seg(t, 0, 0.3);
  if (k < 1) p.ring(0, 0, r * (0.3 + ease.outExpo(k)), 1, k < 0.4 ? C[5] : C[3], 1 - k);
  if (t < 0.15) sparkle(p, 0, 0, r * 0.8 * (1 - t / 0.15) + 1, C[5], C[4]);
  const u = seg(t, 0.05, 0.42);
  for (let i = 0; i < 4; i++) {
    if (u <= 0 || u >= 1) break;
    const a = Math.PI / 4 + (i * Math.PI) / 2, d = r * (0.6 + ease.outQuad(u) * 0.9);
    const on = Math.floor(t * 24 + i) % 2 === 0;
    p.dot(Math.cos(a) * d, Math.sin(a) * d, on ? C[5] : C[3], 1 - u * 0.5);
  }
  p.glow(0, 0, r * 1.5, C[3], 0.5 * (1 - k));
}
