// What an enemy suffers, seen from above, as a loop around its centre: "burning" (little flames licking up round
// it with embers), "frozen" (ice shards set round it that glint in turn, a frost ring), "poisoned" (green bubbles
// that swell and pop round it). `r` is the enemy's radius in dots.

import { fit, TAU, rand, sparkle } from "../core/index.js";
import { PAL8, FIRE } from "./_pal.js";

export const meta = {
  name: "Status", size: [48, 48], origin: [24, 24], duration: 1.0, loop: true, fps: 12,
  options: { kind: "burning", r: 8 },
};

export function draw(p, t, o) {
  const r = o.r, u = t / meta.duration;
  if (o.kind === "burning") {
    const C = fit(FIRE, 7);
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * TAU + 0.4, x = Math.cos(a) * r * 0.9, y = Math.sin(a) * r * 0.9;
      const ph = (u * 3 + i * 0.37) % 1, hgt = 2 + Math.round(2 * Math.sin(ph * Math.PI));
      p.rect(x - 1, y - hgt + 1, 2, hgt, C[3]);
      p.px(x, y - hgt, C[5]);
      p.px(x - 1, y, C[2]);
      if (ph < 0.3) p.px(x, y - hgt - 1, C[6]);
      p.glow(x, y - 1, 4, C[4], 0.35);
    }
    for (let i = 0; i < 4; i++) {
      const k = (u + rand(7, i)) % 1, a = rand(7, i, 1) * TAU;
      p.dot(Math.cos(a) * r * 0.6, Math.sin(a) * r * 0.6 - k * r * 1.2, k < 0.5 ? C[5] : C[3], 1 - k);
    }
  } else if (o.kind === "frozen") {
    const C = fit(PAL8.sky, 6);
    p.ring(0, 0, r + 1, 1, C[2], 0.75);
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * TAU - Math.PI / 2, x = Math.cos(a) * (r + 1), y = Math.sin(a) * (r + 1);
      const hot = Math.floor(u * 5) === i;
      p.poly([[x, y - 3], [x + 1.5, y], [x, y + 3], [x - 1.5, y]], C[0]);
      p.poly([[x, y - 2], [x + 1, y], [x, y + 2], [x - 1, y]], hot ? C[5] : C[3]);
      if (hot) sparkle(p, x, y - 2, 2, C[5], C[4]);
    }
    p.glow(0, 0, r * 1.4, C[3], 0.25);
  } else {
    const C = fit(PAL8.green, 6);
    for (let i = 0; i < 6; i++) {
      const k = (u * 2 + rand(11, i)) % 1, a = (i / 6) * TAU + rand(11, i, 1), d = r * (0.6 + rand(11, i, 2) * 0.4);
      const x = Math.cos(a) * d, y = Math.sin(a) * d - k * 3, n = k < 0.8 ? 1 + Math.round(k * 1.5) : 0;
      if (n) (p.circle(x, y, n + 0.5, C[1]), p.circle(x, y, n - 0.3, C[3]), p.px(x - 1, y - 1, C[5]));
      else p.ring(x, y, 2, 1, C[4], 0.7);
    }
    p.glow(0, 0, r * 1.2, C[3], 0.2);
  }
}
