// Every bullet shape seen from above, pointing up: bean, oval, orb, diamond, star and crescent. A dark rim keeps
// it readable on the bright daytime streets, the body beats between two steps, a white-hot core sits forward and
// a glint runs over it. `s` is its length in dots. Loop.

import { fit, TAU, clamp } from "../core/index.js";

export const meta = {
  name: "Shape", size: [48, 48], origin: [24, 24], duration: 0.25, loop: true, fps: 24,
  options: { palette: ["#3a2406", "#8a5a0c", "#d89a1c", "#ffd84a", "#fff09a", "#ffffff"], shape: "bean", s: 6 },
};

/** Inside test and a 0..1 "depth" (0 at the rim, 1 at the centre line) for each shape, in local dots. */
function field(shape, s) {
  const h = s / 2;
  switch (shape) {
    case "bean": {
      const w = Math.max(1.5, s * 0.22);
      return (x, y) => {
        const cy = clamp(y, -h + w, h - w), d = Math.hypot(x, y - cy) / w;
        return d <= 1 ? 1 - d : -1;
      };
    }
    case "oval": {
      const w = Math.max(1.5, s * 0.31);
      return (x, y) => {
        const d = Math.hypot(x / w, y / h);
        return d <= 1 ? 1 - d : -1;
      };
    }
    case "orb": {
      const r = Math.max(1.5, h * 0.85);
      return (x, y) => {
        const d = Math.hypot(x, y) / r;
        return d <= 1 ? 1 - d : -1;
      };
    }
    case "diamond": {
      const w = Math.max(1.5, h * 0.58);
      return (x, y) => {
        const d = Math.abs(x) / w + Math.abs(y) / h;
        return d <= 1 ? 1 - d : -1;
      };
    }
    case "star": {
      return (x, y) => {
        const a = Math.atan2(y, x), r = Math.hypot(x, y);
        const reach = h * (0.42 + 0.58 * Math.pow(Math.abs(Math.cos(a * 2)), 3));
        return r <= reach ? 1 - r / reach : -1;
      };
    }
    case "crescent": {
      // a blade: the outer disc minus a bite pushed back (down)
      const bite = h * 0.86, off = h * 0.42;
      return (x, y) => {
        const out = Math.hypot(x, y) / h, inn = Math.hypot(x, y - off) / bite;
        if (out > 1 || inn < 1) return -1;
        return Math.min(1 - out, (inn - 1) * 1.6) * 3;
      };
    }
  }
  throw new Error(`unknown shape ${shape}`);
}

export function draw(p, t, o) {
  const C = fit(o.palette, 6), s = o.s, h = s / 2 + 1.5, f = field(o.shape, s);
  const beat = Math.sin((t / meta.duration) * TAU) > 0;
  const glint = Math.floor((t / meta.duration) * 6) % 6;
  // the rim is every empty dot that touches the shape
  p.shade(-h - 1, -h - 1, h + 1, h + 1, (x, y) => {
    const v = f(x, y);
    if (v >= 0) {
      const core = o.shape === "crescent" ? v > 0.55 : v > 0.55 && y < h * 0.35;
      if (core) return C[5];
      if (v > 0.28) return C[4];
      return beat ? C[3] : C[2];
    }
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (f(x + dx, y + dy) >= 0) return C[0];
    return 0;
  });
  // a glint that slides down the left side
  const gy = -h + 1 + glint * (s / 6);
  for (let x = -h; x <= 0; x++) if (f(x, gy) >= 0) { p.px(x + 1, gy, C[5]); break; }
  p.glow(0, o.shape === "crescent" ? -s * 0.25 : 0, s * 0.7 + 1.5, C[3], beat ? 0.24 : 0.18);
}
