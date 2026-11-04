// An enemy bullet seen from above: a round shot with a dark rim so it reads on bright ground, a lit body,
// a white core and a highlight; the rim beats bright and dark. Loop.

import { fit, TAU } from "../core/index.js";

export const meta = {
  name: "Orb", size: [32, 32], origin: [16, 16], duration: 0.4, loop: true, fps: 24,
  options: { palette: ["#2a0618", "#6e1240", "#c42a78", "#ff4fa3", "#ff9ccc", "#ffffff"], r: 4 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), r = o.r, beat = Math.sin((t / meta.duration) * TAU) > 0;
  p.circle(0, 0, r + 1, C[0]);
  p.circle(0, 0, r, beat ? C[3] : C[2]);
  p.circle(0, 0, r * 0.62, C[4]);
  p.circle(0, 0, Math.max(0.8, r * 0.3), C[5]);
  p.px(-Math.round(r * 0.45), -Math.round(r * 0.45), C[5]);
  p.glow(0, 0, r * 2.4, C[3], beat ? 0.45 : 0.3);
}
