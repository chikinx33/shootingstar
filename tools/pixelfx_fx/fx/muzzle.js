// A muzzle flash seen from above, firing up: a white diamond that throws a short forward spike and two side
// flicks on the first frame, then shrinks to a hot dot. One-shot, three frames.

import { fit, WHITE } from "../core/index.js";

export const meta = {
  name: "Muzzle", size: [20, 24], origin: [10, 16], duration: 0.125, loop: false, fps: 24,
  options: { palette: ["#3a2406", "#8a5a0c", "#d89a1c", "#ffd84a", "#fff09a", "#ffffff"], s: 4 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), s = o.s, f = Math.floor(t * 24);
  if (f === 0) {
    p.poly([[0, -s * 2], [s * 0.6, -s * 0.4], [0, s * 0.3], [-s * 0.6, -s * 0.4]], C[4]);
    p.line(0, -s * 2, 0, 0, WHITE);
    p.line(-s, -s * 0.2, -s * 0.4, -s * 0.5, C[3]);
    p.line(s, -s * 0.2, s * 0.4, -s * 0.5, C[3]);
    p.glow(0, -s * 0.6, s * 2.4, C[3], 0.7);
  } else if (f === 1) {
    p.poly([[0, -s * 1.2], [s * 0.4, -s * 0.3], [0, s * 0.2], [-s * 0.4, -s * 0.3]], C[3]);
    p.px(0, -s * 0.5, WHITE);
    p.glow(0, -s * 0.4, s * 1.6, C[3], 0.45);
  } else {
    p.px(0, -1, C[4]);
    p.glow(0, -1, s, C[2], 0.25);
  }
}
