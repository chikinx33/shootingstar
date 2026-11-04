// A flying ember seen from above, played by its remaining life: a white-hot 2x2 dot that cools to one dim dot and
// winks out. The game moves it; the sheet only ages it. One-shot.

import { fit, seg } from "../core/index.js";

export const meta = {
  name: "Mote", size: [12, 12], origin: [6, 6], duration: 0.5, loop: false, fps: 24,
  options: { palette: ["#3a1206", "#8a300c", "#e0601c", "#ff8a3d", "#ffc88a", "#ffffff"] },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), k = seg(t, 0, meta.duration);
  if (k < 0.3) (p.rect(-1, -1, 2, 2, C[5]), p.px(-1, -1, C[4]));
  else if (k < 0.6) (p.rect(-1, -1, 2, 2, C[3]), p.px(0, -1, C[4]));
  else if (k < 0.85) p.px(0, 0, C[2]);
  else p.dot(0, 0, C[1], 0.6);
  p.glow(0, 0, 4, C[3], 0.45 * (1 - k));
}
