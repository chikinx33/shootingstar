import 'package:flutter/material.dart';

/// v12.21 visual identity (user 2026-12-11: "establish the game's visual
/// identity, systematise every UI and keep it consistent").
///
/// Concept — **"다락방 비밀 기지의 밤"**: while the humans sleep, the guardian
/// cats run a secret base in the attic. Every screen is a night-sky navy
/// board framed in guardian gold, warmed by the cats' cream and cheese tones.
/// Battle effects stay retro pixel dots (v12.18).
///
/// This file is the single source of colours, type sizes, spacing and
/// radii for lib/ui. Screens use these names instead of raw literals
/// (`tools/qa/check_ui_tokens.py` keeps new literals out). See
/// docs/UI_DESIGN_SYSTEM.md "시각 정체성".
abstract final class GameColors {
  // ── Night (surfaces, darkest first) ──────────────────────────────────
  /// Deepest night: bars, scrims, the bottom navigation.
  static const night = Color(0xFF0B1830);

  /// Dark board fill: overlays, insets, input fields.
  static const ink = Color(0xFF14263B);

  /// Raised board: panels and cards.
  static const panel = Color(0xFF293F56);

  /// Steel: empty slots, inactive tabs, tracks.
  static const steel = Color(0xFF3C5872);

  /// Selected navigation / highlighted row.
  static const raised = Color(0xFF2A465F);

  /// Hard outline of kit pieces and lettering.
  static const outline = Color(0xFF111722);

  /// Translucent night scrim over pictures (80%).
  static const scrim = Color(0xCC0B1830);

  /// Night glass under popups and HUD plates (90%).
  static const nightGlass = Color(0xE60B1830);

  // ── Guardian gold (titles, key facts, the main action) ───────────────
  static const gold = Color(0xFFFFD447);
  static const goldSoft = Color(0xFFFFE07A);
  static const goldLight = Color(0xFFFFF6C2);
  static const goldDeep = Color(0xFFFFB627);

  /// Dark brown outline under gold lettering.
  static const goldShadow = Color(0xFF3A1A06);

  // ── Cat warmth (speech, the cats' own things) ────────────────────────
  static const cream = Color(0xFFFFF3D6);
  static const cheese = Color(0xFFFFC56B);
  static const ember = Color(0xFFFF8A5C);

  // ── Meaning tones (GameTone) ─────────────────────────────────────────
  /// Neutral rules and numbers.
  static const sky = Color(0xFF73D8FF);

  /// Threats, costs that hurt, warnings.
  static const danger = Color(0xFFFF7A6B);

  /// Rewards, unlocks, bonuses.
  static const good = Color(0xFF7DE08A);

  /// Rare / ultimate things.
  static const arcane = Color(0xFFD9A8FF);

  /// Hints and secondary notes.
  static const muted = Color(0xFFB4C2D6);

  // ── Text ─────────────────────────────────────────────────────────────
  static const text = Color(0xFFF8FAFF);
  static const textSoft = Color(0xFFC6D3E2);
  static const textDim = Color(0xFF8A98AE);
}

/// The type scale (logical px). Nothing else is used for `fontSize`.
abstract final class GameType {
  /// Hero numbers on result / reward moments.
  static const hero = 40.0;

  /// Screen titles and big ribbons.
  static const title = 28.0;

  /// Lobby ribbons and big headings.
  static const display = 24.0;

  /// Popup titles, section ribbons.
  static const heading = 22.0;

  /// Secondary decisions, emphasised values.
  static const subheading = 20.0;

  /// Ordinary actions and tabs.
  static const label = 18.0;

  /// Body text.
  static const body = 16.0;

  /// Narrow-cell actions.
  static const compact = 15.0;

  /// Captions, slot sub-lines.
  static const caption = 14.0;

  /// Smallest metadata (HUD numbers, badges).
  static const micro = 12.0;

  static const scale = [
    micro,
    caption,
    compact,
    body,
    label,
    subheading,
    heading,
    display,
    title,
    hero,
  ];

  static TextStyle style(
    double size, {
    Color color = GameColors.text,
    FontWeight weight = FontWeight.w800,
    double? height,
  }) => TextStyle(
    fontFamily: 'NotoSansKR',
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
  );
}

/// Spacing steps. Screen sides 12 (decisions 16), between buttons 12.
abstract final class GameSpace {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 24.0;
}

/// Corner radii of code-drawn shapes (kit pieces carry their own).
abstract final class GameRadius {
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 20.0;
  static const pill = 999.0;

  static BorderRadius all(double r) => BorderRadius.circular(r);
}
