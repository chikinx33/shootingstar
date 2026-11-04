// Still pictures for the skill-card screen, which spins, scales and tints them itself: "glow" (a soft dithered
// disc), "rays" (a sunburst), "ring" (a thin halo), "sparkle" (a four-point star), "flare" (a rainbow lens flare),
// "lightning" (a forked bolt), "particles" (a scatter of gold glints) and "vortex" (a violet spiral). The tinted
// ones (glow, rays, ring, sparkle) are near-white so the tint shows. One frame, 64 x 64 dots.

import { Rng, rand, fit, TAU, sparkle, bolt, forks, hex } from "../core/index.js";
import { PAL8 } from "./_pal.js";

export const meta = { name: "UI still", size: [64, 64], origin: [32, 32], duration: 1 / 24, loop: false, fps: 24, options: { kind: "glow" } };

const CREAM = ["#5a4a30", "#a08a60", "#d8c8a0", "#f4ead0", "#fffaf0", "#ffffff"];
const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
const dith = (x, y, a) => a * 16 > BAYER[(((y % 4) + 4) % 4) * 4 + (((x % 4) + 4) % 4)] + 0.5;

export function draw(p, t, o) {
  const W = fit(CREAM, 6), R = new Rng(17);
  switch (o.kind) {
    case "glow":
      p.shade(-30, -30, 30, 30, (x, y) => {
        const d = Math.hypot(x, y) / 30;
        if (d > 1) return 0;
        const a = (1 - d) ** 1.4;
        return dith(x, y, a * 1.3) ? W[Math.min(5, 3 + Math.floor(a * 3))] : 0;
      });
      p.glow(0, 0, 30, W[4], 0.6);
      break;
    case "rays":
      for (let i = 0; i < 16; i++) {
        const a = (i / 16) * TAU, L = i % 2 ? 22 : 30, w = i % 2 ? 2.5 : 4;
        const ux = Math.cos(a), uy = Math.sin(a), nx = -uy, ny = ux;
        p.poly([[nx * w, ny * w], [ux * L, uy * L], [-nx * w, -ny * w]], W[3]);
        p.line(0, 0, ux * (L - 3), uy * (L - 3), W[5]);
      }
      p.circle(0, 0, 7, W[4]);
      p.circle(0, 0, 4, W[5]);
      p.glow(0, 0, 28, W[4], 0.55);
      break;
    case "ring":
      p.ring(0, 0, 26, 3, W[3]);
      p.ring(0, 0, 25, 1, W[5]);
      p.ring(0, 0, 28, 1, W[1], 0.7);
      for (let i = 0; i < 4; i++) { const a = (i / 4) * TAU + 0.6; sparkle(p, Math.cos(a) * 26, Math.sin(a) * 26, 3, W[5], W[4], 0.4); }
      p.glowRing(0, 0, 26, 5, W[4], 0.45);
      break;
    case "sparkle":
      for (const [dx, dy, L] of [[1, 0, 28], [-1, 0, 28], [0, 1, 28], [0, -1, 28]])
        for (let d = 0; d <= L; d++) {
          const w = Math.max(0, Math.round(3.5 * (1 - d / L) ** 1.6));
          for (let s = -w; s <= w; s++) p.px(dx * d + dy * s, dy * d + dx * s, d < 6 ? W[5] : Math.abs(s) === w && w > 0 ? W[2] : W[4]);
        }
      sparkle(p, 0, 0, 5, W[5], W[4], 0.8);
      p.glow(0, 0, 22, W[4], 0.6);
      break;
    case "flare": {
      const RB = ["#ff5a5a", "#ff8a3d", "#ffd84a", "#7dff8a", "#5be9ff", "#5fa2dc", "#b45bff", "#ff4fa3"].map(hex);
      for (let i = 0; i < 16; i++) {
        const a = (i / 16) * TAU, L = i % 4 === 0 ? 30 : i % 2 ? 14 : 20, c = RB[i % 8];
        for (let d = 3; d <= L; d++) p.dot(Math.cos(a) * d, Math.sin(a) * d, d < L * 0.4 ? hex("#ffffff") : c, d > L * 0.75 ? 0.6 : 1);
        p.glowLine(0, 0, Math.cos(a) * L * 0.8, Math.sin(a) * L * 0.8, 3, c, 0.25);
      }
      p.circle(0, 0, 4, hex("#ffffff"));
      p.glow(0, 0, 16, hex("#fff09a"), 0.7);
      break;
    }
    case "lightning": {
      const C = fit(PAL8.cyan, 6);
      const path = bolt(R, -26, 26, 24, -27, { jag: 0.3, depth: 5 });
      for (const f of forks(R, path, { count: 5, len: 12, jag: 0.35 })) (p.polyline(f, C[3]), f.forEach(([x, y]) => p.light(x, y, C[3], 0.35)));
      for (const [ox, oy, c] of [[1, 1, C[1]], [1, 0, C[3]], [0, 1, C[3]], [0, 0, C[5]]]) p.polyline(path.map(([x, y]) => [x + ox, y + oy]), c);
      path.forEach(([x, y]) => p.glow(x, y, 4, C[3], 0.25));
      break;
    }
    case "particles": {
      const C = fit(PAL8.gold, 6);
      for (let i = 0; i < 40; i++) {
        const a = rand(3, i) * TAU, d = 28 * Math.sqrt(rand(5, i)), x = Math.cos(a) * d, y = Math.sin(a) * d;
        if (i < 6) sparkle(p, x, y, R.int(2, 4), C[5], C[3], 0.4);
        else if (i < 20) p.rect(Math.round(x), Math.round(y), 2, 2, R.chance(0.5) ? C[4] : C[3]);
        else p.px(x, y, R.chance(0.5) ? C[3] : C[2]);
      }
      sparkle(p, 0, 0, 4, C[5], C[4], 0.7);
      p.glow(0, 0, 20, C[3], 0.4);
      break;
    }
    case "vortex": {
      const C = fit(PAL8.violet, 6), P = fit(PAL8.pink, 6);
      for (let arm = 0; arm < 3; arm++)
        for (let s = 0; s < 1; s += 0.004) {
          const a = arm * (TAU / 3) + s * 9, d = 3 + s * 27, w = 1 + s * 3;
          for (let k = -w; k <= w; k += 1) {
            const x = Math.cos(a) * (d + k), y = Math.sin(a) * (d + k), e = Math.abs(k) / (w + 0.5);
            p.dot(x, y, e < 0.3 ? (s < 0.4 ? P[4] : C[4]) : e < 0.7 ? C[3] : C[1], 1);
          }
        }
      for (let i = 0; i < 10; i++) { const a = R.range(0, TAU), d = R.range(8, 30); p.px(Math.cos(a) * d, Math.sin(a) * d, C[5]); }
      p.circle(0, 0, 3, P[5]);
      p.glow(0, 0, 26, C[3], 0.4);
      break;
    }
  }
}
