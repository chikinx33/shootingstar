// A small thruster flame seen from above, blowing down from (0, 0): a white root, a body that stretches and
// shrinks, a ragged tip that sheds a dot now and then. Loop.

import { fit, TAU } from "../core/index.js";

export const meta = {
  name: "Jet", size: [16, 28], origin: [8, 4], duration: 0.25, loop: true, fps: 24,
  options: { palette: ["#06303a", "#0e6a80", "#1eb0cc", "#5be9ff", "#c4f8ff", "#ffffff"], s: 6, w: 2 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), ph = (t / meta.duration) * TAU, L = o.s * (0.8 + 0.25 * Math.sin(ph)), w = o.w;
  p.poly([[-w, 0], [w, 0], [0, L]], C[2]);
  p.poly([[-w + 0.5, 0], [w - 0.5, 0], [0, L * 0.65]], C[3]);
  p.line(0, 0, 0, L * 0.35, C[5]);
  if (Math.sin(ph * 2) > 0.3) p.px(0, L + 1, C[2]);
  p.glow(0, L * 0.3, w + L * 0.5, C[3], 0.4);
}
