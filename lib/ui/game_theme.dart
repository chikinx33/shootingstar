import 'package:flutter/material.dart';

/// v15 visual identity: **dots at night** (user 2026-12-26: everything in the
/// game is dots; concept `.local/pixel_concept_v14/lobby_A.png`).
///
/// A dark indigo cat room, plates with one cream dot line, and a single gold
/// action per screen. Everything lies on the dots of `lib/art/dot_screen.dart`.
/// This file is the single source of colours, type sizes, spacing and radii
/// for lib/ui (`tools/qa/check_ui_tokens.py` keeps new literals out). See
/// docs/UI_DESIGN_SYSTEM.md.
abstract final class GameColors {
  // ── Paper (surfaces) ─────────────────────────────────────────────────
  /// Bars, insets, empty tracks: warm deep paper.
  static const night = Color(0xFF10133C);

  /// Lettering on the gold action.
  static const onAction = Color(0xFF1A1236);

  /// Light paper: overlays, input fields, popup bodies.
  static const ink = Color(0xFF181C52);

  /// Card paper: panels and cards.
  static const panel = Color(0xFF20256A);

  /// Empty slots, inactive tabs, disabled things.
  static const steel = Color(0xFF2B3078);

  /// Selected row / highlighted card.
  static const raised = Color(0xFF3B4196);

  /// The bold sticker outline and the text colour (dark brown).
  static const outline = Color(0xFFF6E9C8);

  /// Dark-brown veil over pictures (dialog backdrops).
  static const scrim = Color(0xCC0A0C2C);

  /// Paper under popups and HUD plates (95%).
  static const nightGlass = Color(0xF2181C52);

  // ── Accent tones (read as text on cream; also accent fills) ──────────
  /// Key facts, levels, the "best" highlight: deep honey.
  static const gold = Color(0xFFFFB31A);
  static const goldSoft = Color(0xFFFFD25A);
  static const goldLight = Color(0xFFFFE9A0);
  static const goldDeep = Color(0xFFE88A12);

  /// Outline/shadow under coloured lettering (= outline).
  static const goldShadow = Color(0xFF0A0C2C);

  // ── Cat warmth ───────────────────────────────────────────────────────
  static const cream = Color(0xFFFFF4D6);
  static const cheese = Color(0xFFFFA63D);
  static const ember = Color(0xFFFF8A4A);

  // ── Meaning tones (GameTone) ─────────────────────────────────────────
  /// Neutral rules and numbers.
  static const sky = Color(0xFF5CC8F5);

  /// Threats, costs that hurt, warnings.
  static const danger = Color(0xFFFF6470);

  /// Rewards, unlocks, bonuses.
  static const good = Color(0xFF7ED66A);

  /// Rare / ultimate things.
  static const arcane = Color(0xFFC48CFF);

  /// Hints and secondary notes.
  static const muted = Color(0xFF9C98D0);

  // ── Text (dark brown on paper) ───────────────────────────────────────
  static const text = Color(0xFFFFF4D6);
  static const textSoft = Color(0xFFC4BEEC);
  static const textDim = Color(0xFF8582BE);

  /// Text placed straight on a coloured or dark picture (rare).
  static const textOnDark = Color(0xFFFFF4D6);

  // ── Sticker fills (pastel) ───────────────────────────────────────────
  /// The one main action per screen.
  static const coral = Color(0xFFFFB31A);
  static const butter = Color(0xFF4A50B0);
  static const mint = Color(0xFF1F6A62);
  static const peach = Color(0xFF3F3590);
  static const lavender = Color(0xFF56409C);
  static const skyPale = Color(0xFF2A62A0);
  static const blush = Color(0xFF86305E);

  /// Solid offset shadow under stickers.
  static const stickerShadow = Color(0xFF0A0C2C);
}

/// Sticker geometry: outline width and the solid drop under a sticker.
abstract final class GameSticker {
  static const line = 8 / 3;
  static const lineSmall = 4 / 3;
  static const drop = 0.0;
}

/// The type scale (logical px). Nothing else is used for `fontSize`.
abstract final class GameType {
  /// Hero numbers on result / reward moments.
  static const hero = 32.0;

  /// Screen titles and big ribbons.
  static const title = 32.0;

  /// Lobby ribbons and big headings.
  static const display = 16.0;

  /// Popup titles, section ribbons.
  static const heading = 16.0;

  /// Secondary decisions, emphasised values.
  static const subheading = 16.0;

  /// Ordinary actions and tabs.
  static const label = 16.0;

  /// Body text.
  static const body = 16.0;

  /// Narrow-cell actions.
  static const compact = 16.0;

  /// Captions, slot sub-lines.
  static const caption = 16.0;

  /// Smallest metadata (HUD numbers, badges).
  static const micro = 16.0;

  /// Line height of all lettering: 16 dots for 12-dot letters.
  static const line = 4 / 3;

  static const scale = [body, title];

  static TextStyle style(
    double size, {
    Color color = GameColors.text,
    double? height,
  }) => TextStyle(
    fontFamily: 'Mulmaru',
    fontSize: size,
    letterSpacing: 0,
    color: color,
    height: height,
  );

  /// Every Material style in one of the two letter sizes, without the
  /// fractional letter spacing that would push letters off the dot grid.
  static final theme = () {
    TextStyle text(double size, [Color color = GameColors.text]) => TextStyle(
      fontFamily: 'Mulmaru',
      fontSize: size,
      height: line,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
      color: color,
    );
    final big = text(title), small = text(body);
    return TextTheme(
      displayLarge: big,
      displayMedium: big,
      displaySmall: big,
      headlineLarge: big,
      headlineMedium: big,
      headlineSmall: big,
      titleLarge: big,
      titleMedium: small,
      titleSmall: small,
      bodyLarge: small,
      bodyMedium: small,
      bodySmall: text(body, GameColors.textSoft),
      labelLarge: small,
      labelMedium: small,
      labelSmall: small,
    );
  }();

  /// Whole font steps only: the letters are dots, too.
  static double step(double size) => size >= 23 ? title : body;

  /// A hard one-dot rim round lettering of [size].
  static List<Shadow> rim(double size, [Color color = GameColors.goldShadow]) {
    final d = step(size) / 12;
    return [
      for (final (x, y) in const [
        (-1.0, 0.0),
        (1.0, 0.0),
        (0.0, -1.0),
        (0.0, 1.0),
        (-1.0, -1.0),
        (1.0, -1.0),
        (-1.0, 1.0),
        (1.0, 1.0),
        (0.0, 2.0),
        (1.0, 2.0),
        (-1.0, 2.0),
      ])
        Shadow(color: color, offset: Offset(x * d, y * d)),
    ];
  }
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

/// Cardboard, tape and cheese: what the rebuilt screens are made of.
abstract final class Kraft {
  static const face = Color(0xFFE8BC80), shade = Color(0xFFD09A5C);
  static const lip = Color(0xFF9A6238), rib = Color(0xFFB87C48);
  static const tape = Color(0xFFFFF1D8), ink = Color(0xFF3A2028);
  static const soft = Color(0xFF7A4C38);
  static const cheese = Color(0xFFFF9F2A), cheeseLit = Color(0xFFFFC45A);
  static const cheeseDim = Color(0xFFEE8420), cheeseLip = Color(0xFFB8502C);
  static const tomato = Color(0xFFE83A48), leaf = Color(0xFF3F8F58);
  static const white = Color(0xFFFFFFFF), dark = Color(0xFF1A1236);

  /// Behind a part in its box: from the first grade to the sixth; [plain]
  /// for parts without a rarity.
  static const rarity = [
    Color(0xFFBCB4C8),
    Color(0xFF7CC454),
    Color(0xFF62B0F0),
    Color(0xFFB48AE4),
    Color(0xFFFFC23C),
    Color(0xFFFF7A9C),
  ];
  static const plain = Color(0xFF8CB8A4);

  /// Better than what is on, not enough to pay, an empty place.
  static const good = Color(0xFF1F7440), lack = Color(0xFFB01030);
  static const hole = Color(0x661A1236);
}

/// Colours of the lobby's street that are not in its pictures.
abstract final class GameTown {
  /// The sky above (and until) its picture.
  static const daySky = Color(0xFF4AA4F0), nightSky = Color(0xFF0A0C2C);

  /// The hangar's roof below its picture.
  static const dayRoof = Color(0xFFE06A4A), nightRoof = Color(0xFF7A4078);

  /// Over a house that cannot be reached yet.
  static const unlit = Color(0x99182048);

  /// Dust under landing paws.
  static const puff = Color(0xFFF4ECDC);
}
