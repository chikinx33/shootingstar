// The bomb chick's egg about to burst, seen from above: a cream egg with a dark rim, a shine top-left, a crack that
// grows and a fuse spark that blinks faster. Loop.

import { fit, TAU } from "../core/index.js";

export const meta = {
  name: "Egg", size: [16, 18], origin: [8, 9], duration: 0.5, loop: true, fps: 12,
  options: { palette: ["#3a2410", "#a07850", "#e8d2b0", "#fff4e0", "#ffffff", "#ffd84a"] },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), u = t / meta.duration, on = Math.sin(u * TAU * 2) > 0;
  p.ellipse(0, 0.5, 3.5, 4.5, C[0]);
  p.ellipse(0, 0.5, 2.6, 3.6, C[2]);
  p.ellipse(-0.4, -0.2, 1.6, 2.4, C[3]);
  p.px(-1, -2, C[4]);
  p.polyline([[-2, 1], [-1, 0], [0, 1], [1, 0], [2, 1]], C[1]);
  if (on) (p.px(0, -4, C[5]), p.glow(0, -4, 3, C[5], 0.6));
}
