// The game's eight effect ramps, dark rim to white-hot core. lib/art/pixel_fx.dart matches any Color to the
// nearest of these by its [3] step, so keep the two lists in step.

export const PAL8 = {
  gold: ["#3a2406", "#8a5a0c", "#d89a1c", "#ffd84a", "#fff09a", "#ffffff"],
  cyan: ["#06303a", "#0e6a80", "#1eb0cc", "#5be9ff", "#c4f8ff", "#ffffff"],
  sky: ["#0c2a4a", "#2a5f94", "#5fa2dc", "#9fe2ff", "#e0f6ff", "#ffffff"],
  pink: ["#2a0618", "#6e1240", "#c42a78", "#ff4fa3", "#ff9ccc", "#ffffff"],
  violet: ["#1c0a36", "#4a1c88", "#8a3ce0", "#b45bff", "#e0b4ff", "#ffffff"],
  orange: ["#3a1206", "#8a300c", "#e0601c", "#ff8a3d", "#ffc88a", "#ffffff"],
  green: ["#0b2a12", "#1e6a2a", "#36a844", "#7dff8a", "#c8ffc4", "#ffffff"],
  red: ["#2a0608", "#7a1018", "#d42a30", "#ff5a5a", "#ffb0a0", "#ffffff"],
};

export const FIRE = ["#4a1118", "#8c1d1c", "#cc3a1a", "#f2701f", "#ffae35", "#ffe27a", "#fff8d6"];
export const PLASMA = ["#1c0a36", "#3a1c88", "#5a3ce0", "#8a6cff", "#5be9ff", "#c4f8ff", "#ffffff"];
