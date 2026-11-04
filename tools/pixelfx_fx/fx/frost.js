// A patch of frost left on the ground, seen from above, played by its remaining life: a pale disc with six
// crystal arms and a glint that dithers out as it melts. One-shot.

import { fit, seg, sparkle } from "../core/index.js";

export const meta = {
  name: "Frost", size: [24, 24], origin: [12, 12], duration: 1.0, loop: false, fps: 12,
  options: { palette: ["#0c2a4a", "#2a5f94", "#5fa2dc", "#9fe2ff", "#e0f6ff", "#ffffff"], r: 5 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), r = o.r, k = seg(t, 0, meta.duration), a = 1 - k;
  p.disc(0, 0, r, C[3], 0.35 * a);
  for (let i = 0; i < 6; i++) {
    const g = (i * Math.PI) / 3, L = r * (0.6 + 0.4 * (i % 2)) * (1 - k * 0.4);
    p.line(0, 0, Math.cos(g) * L, Math.sin(g) * L, C[4], a);
  }
  if (k < 0.3) sparkle(p, -1, -1, 2, C[5], C[4]);
  p.glow(0, 0, r, C[3], 0.2 * a);
}
