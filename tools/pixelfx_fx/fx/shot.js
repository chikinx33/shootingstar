// A player bolt seen from above, flying up: a dark-rimmed capsule with a white-hot core, a flickering tip
// and a short broken trail. Loop.

import { fit, TAU } from "../core/index.js";

export const meta = {
  name: "Shot", size: [24, 40], origin: [12, 18], duration: 0.25, loop: true, fps: 24,
  options: { palette: ["#0a3040", "#14708c", "#24b4d8", "#65e7ff", "#c4f8ff", "#ffffff"], len: 7, wid: 3 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), L = o.len, W = o.wid, ph = (t / meta.duration) * TAU;
  const top = -L / 2, bot = L / 2;
  // trail: three broken dashes that slide back
  for (let i = 0; i < 3; i++) {
    const u = ((t / meta.duration + i / 3) % 1), y = bot + 1 + u * L * 0.9;
    p.dot(0, y, u < 0.5 ? C[3] : C[2], 1 - u);
  }
  // rim, body, core
  p.ellipse(0, 0, W / 2 + 1, L / 2 + 1, C[1]);
  p.ellipse(0, 0, W / 2, L / 2, C[3]);
  p.line(0, top + 1, 0, bot - 1, C[4]);
  p.line(0, top + 1, 0, top + Math.max(1, L * 0.35), C[5]);
  if (Math.sin(ph) > 0) p.px(0, top, C[5]);
  p.glow(0, top + 1, W + 2, C[3], 0.5);
  p.glow(0, 0, W + L * 0.4, C[2], 0.25);
}
