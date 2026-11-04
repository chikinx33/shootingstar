// A hit seen from above: a two-frame star flash at the point of impact, a thin ring, and a few sparks thrown
// flat away from it that stretch, slow and cool.

import { Particles, Lights, P, Rng, fit, seg, sparkle, WHITE } from "../core/index.js";

export const meta = {
  name: "Spark", size: [48, 48], origin: [24, 24], duration: 0.4, loop: false, fps: 24,
  options: { palette: ["#3d1012", "#a8301a", "#ff8a2a", "#ffc46a", "#fff3a6", "#ffffff"], r: 5, seed: 2 },
};

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), r = o.r;
  const ps = new Particles({ rng: R, gravity: 0, sparks: [C[5], C[4], C[2]] }), lights = new Lights();
  lights.add(0, 0, r * 2.2, C[3], 0.4, 0.15);
  for (let i = 0; i < 5; i++) {
    const a = R.range(0, Math.PI * 2), sp = R.range(1, 1.8) * r * 12;
    ps.spawn(P.SPARK, 0, 0, Math.cos(a) * sp, Math.sin(a) * sp, R.range(0.15, 0.32));
  }
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      const k = seg(t, 0, 0.18);
      if (t < 0.18) p.ring(0, 0, r * (0.5 + k), 1, k < 0.5 ? WHITE : C[3], 1 - k);
      if (t < 0.09) sparkle(p, 0, 0, r * (1 - t / 0.09) + 1, WHITE, C[4]);
      ps.draw(p);
      lights.draw(p);
    },
  };
}
