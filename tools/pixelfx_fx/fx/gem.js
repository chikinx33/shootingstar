// An experience gem seen from above: a faceted diamond that turns (its width breathes), a lit left face and a
// shaded right face that swap as it turns, a dark rim, and a glint that runs across once a loop. Loop.

import { fit, TAU, sparkle } from "../core/index.js";

export const meta = {
  name: "Gem", size: [24, 28], origin: [12, 14], duration: 1.2, loop: true, fps: 24,
  options: { palette: ["#0b2a12", "#1e6a2a", "#36a844", "#7ee88a", "#c8ffc4", "#ffffff"], s: 6 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), u = t / meta.duration, h = o.s, w = Math.max(1, Math.round(h * 0.62 * (0.55 + 0.45 * Math.abs(Math.cos(u * TAU)))));
  const flip = Math.cos(u * TAU) < 0;
  p.poly([[0, -h - 1], [w + 1, 0], [0, h + 1], [-w - 1, 0]], C[0]);
  p.poly([[0, -h], [0, h], [-w, 0]], flip ? C[2] : C[4]);
  p.poly([[0, -h], [w, 0], [0, h]], flip ? C[4] : C[2]);
  p.line(0, -h + 1, 0, h - 1, C[3]);
  p.px(flip ? 1 : -1, -Math.round(h * 0.4), C[5]);
  if (u > 0.7 && u < 0.85) sparkle(p, 0, -h * 0.4, 2 + h * 0.3 * Math.sin(((u - 0.7) / 0.15) * Math.PI), C[5], C[4]);
  p.glow(0, 0, h * 1.6, C[3], 0.3);
}
