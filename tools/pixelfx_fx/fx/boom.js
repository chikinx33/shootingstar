// An explosion seen from above: a one-frame white flash, a churning fireball that swells, cools from the rim in
// and tears into holes, a shock ring, sparks thrown flat in every direction and a few smoke puffs. No floor, no
// gravity.

import { Particles, Lights, P, PF, Rng, fit, seg, ease, fbm, clamp, sparkle, WHITE } from "../core/index.js";

export const meta = {
  name: "Boom", size: [96, 96], origin: [48, 48], duration: 0.8, loop: false, fps: 24,
  options: { palette: ["#4a1118", "#8c1d1c", "#cc3a1a", "#f2701f", "#ffae35", "#ffe27a", "#fff8d6"], r: 12, seed: 3 },
};

export function create(o) {
  const C = fit(o.palette, 7), R = new Rng(o.seed), r = o.r, seed = o.seed * 7.3;
  const ps = new Particles({ rng: R, gravity: 0, sparks: [C[6], C[5], C[3]] }), lights = new Lights();
  lights.add(0, 0, r * 2.2, C[5], 0.55, 0.28);
  for (let i = 0; i < Math.round(4 + r * 0.6); i++) {
    const a = R.range(0, Math.PI * 2), sp = R.range(0.8, 1.2) * r * 4;
    ps.spawn(P.FIRE, Math.cos(a) * r * 0.5, Math.sin(a) * r * 0.5, Math.cos(a) * sp, Math.sin(a) * sp, R.range(0.2, 0.35), 0, R.range(0.8, 1.4) * Math.max(1, r / 9), 0, R.chance(0.15) ? PF.SMOKES : 0);
  }
  for (let i = 0; i < Math.round(4 + r * 0.5); i++) {
    const a = R.range(0, Math.PI * 2), sp = R.range(1, 1.6) * r * 6;
    ps.spawn(P.SPARK, 0, 0, Math.cos(a) * sp, Math.sin(a) * sp, R.range(0.18, 0.4));
  }
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      const ring = seg(t, 0, 0.3);
      if (ring < 1) p.ring(0, 0, r * (0.5 + 1.3 * ease.outExpo(ring)), Math.max(1, r * 0.2 * (1 - ring)), ring < 0.35 ? WHITE : C[5], 1 - ring);
      if (t < 0.045) p.circle(0, 0, r * 0.85, WHITE);
      const life = seg(t, 0.03, 0.55);
      if (t >= 0.045 && life < 1) {
        const R0 = r * (0.7 + 0.5 * ease.outQuart(life));
        p.shade(-R0 - 1, -R0 - 1, R0 + 1, R0 + 1, (x, y) => {
          const d = Math.hypot(x, y) / R0;
          if (d > 1) return 0;
          const n = fbm(x * 0.3 + t * 2, y * 0.3 - t * 2, seed);
          const heat = 1.15 - d * 0.9 - life * 1.05 + (n - 0.5) * 0.7;
          return heat <= 0 ? 0 : C[clamp(Math.floor(heat * 7), 0, 6)];
        });
      }
      ps.draw(p);
      if (t < 0.1) sparkle(p, 0, 0, r * 1.1 * (1 - t / 0.1), WHITE, C[5]);
      lights.draw(p);
    },
  };
}
