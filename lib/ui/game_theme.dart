import 'package:flutter/material.dart';

/// v13 visual identity — **"스티커 플랫" (sticker flat)**, chosen by the
/// user on 2026-12-11 from generated mockups (.local/ui_mockups_v13).
///
/// Simple bold-line pastel pictures, and UI pieces that look like die-cut
/// stickers on them: flat pastel fills, the same thick dark-brown outline
/// as the art, and a solid (unblurred) offset shadow. Text is dark brown on
/// cream. Only one coral main action per screen. The heavy metal/gold
/// raster frames of v12 are gone (user: "frames are too thick").
///
/// Token names are kept from v12.21 so screens did not have to change:
/// "night/ink/panel" are now the paper surfaces, "gold/sky/good/..." are
/// the accent tones (deep enough to read as text on cream), and the
/// sticker fills live under "Sticker fills". Battle effects stay retro
/// pixel dots (v12.18).
///
/// This file is the single source of colours, type sizes, spacing and
/// radii for lib/ui. Screens use these names instead of raw literals
/// (`tools/qa/check_ui_tokens.py` keeps new literals out). See
/// docs/UI_DESIGN_SYSTEM.md "시각 정체성".
abstract final class GameColors {
  // ── Paper (surfaces) ─────────────────────────────────────────────────
  /// Bars, insets, empty tracks: warm deep paper.
  static const night = Color(0xFFF3E2C7);

  /// Light paper: overlays, input fields, popup bodies.
  static const ink = Color(0xFFFFF8EC);

  /// Card paper: panels and cards.
  static const panel = Color(0xFFFFF4E0);

  /// Empty slots, inactive tabs, disabled things.
  static const steel = Color(0xFFE8D6BC);

  /// Selected row / highlighted card.
  static const raised = Color(0xFFFFE9A8);

  /// The bold sticker outline and the text colour (dark brown).
  static const outline = Color(0xFF4A2E22);

  /// Dark-brown veil over pictures (dialog backdrops).
  static const scrim = Color(0x994A2E22);

  /// Paper under popups and HUD plates (95%).
  static const nightGlass = Color(0xF2FFF4E0);

  // ── Accent tones (read as text on cream; also accent fills) ──────────
  /// Key facts, levels, the "best" highlight: deep honey.
  static const gold = Color(0xFFD9850B);
  static const goldSoft = Color(0xFFFFD966);
  static const goldLight = Color(0xFFFFF0B8);
  static const goldDeep = Color(0xFFF2A01C);

  /// Outline/shadow under coloured lettering (= outline).
  static const goldShadow = Color(0xFF4A2E22);

  // ── Cat warmth ───────────────────────────────────────────────────────
  static const cream = Color(0xFFFFF4E0);
  static const cheese = Color(0xFFFFB86B);
  static const ember = Color(0xFFF2734F);

  // ── Meaning tones (GameTone) ─────────────────────────────────────────
  /// Neutral rules and numbers.
  static const sky = Color(0xFF2F86C7);

  /// Threats, costs that hurt, warnings.
  static const danger = Color(0xFFE0473F);

  /// Rewards, unlocks, bonuses.
  static const good = Color(0xFF2E9E5B);

  /// Rare / ultimate things.
  static const arcane = Color(0xFF8A5CD6);

  /// Hints and secondary notes.
  static const muted = Color(0xFF8A6A55);

  // ── Text (dark brown on paper) ───────────────────────────────────────
  static const text = Color(0xFF4A2E22);
  static const textSoft = Color(0xFF7A5A46);
  static const textDim = Color(0xFFA88C76);

  /// Text placed straight on a coloured or dark picture (rare).
  static const textOnDark = Color(0xFFFFFFFF);

  // ── Sticker fills (pastel) ───────────────────────────────────────────
  /// The one main action per screen.
  static const coral = Color(0xFFFF8066);
  static const butter = Color(0xFFFFD966);
  static const mint = Color(0xFF9BE3BC);
  static const peach = Color(0xFFFFC7A6);
  static const lavender = Color(0xFFCBB8F5);
  static const skyPale = Color(0xFFA8D8F7);
  static const blush = Color(0xFFFFB3C1);

  /// Solid offset shadow under stickers.
  static const stickerShadow = Color(0xFF4A2E22);
}

/// Sticker geometry: outline width and the solid drop under a sticker.
abstract final class GameSticker {
  static const line = 2.5;
  static const lineSmall = 2.0;
  static const drop = 3.0;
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

/// Corner radii of sticker shapes.
abstract final class GameRadius {
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 20.0;
  static const pill = 999.0;

  static BorderRadius all(double r) => BorderRadius.circular(r);
}
