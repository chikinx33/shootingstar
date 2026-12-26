import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/raster_assets.dart';
import 'game_theme.dart';
import 'kraft.dart';

/// Canonical logical-pixel sizes. See docs/UI_DESIGN_SYSTEM.md before UI work.
abstract final class GameUi {
  static const primaryHeight = 72.0;
  static const secondaryHeight = 64.0;
  static const actionMaxWidth = 264.0;
  static const primaryLabel = 32.0;
  static const secondaryLabel = 16.0;
  static const primaryIcon = 36.0;
  static const secondaryIcon = 32.0;

  /// A picture inside a button is drawn large (user 2026-10-25): it fills
  /// the panel's height instead of sitting beside the text as a small glyph.
  static const primaryImage = 53.0;
  static const secondaryImage = 50.0;
  static const buttonHeight = 60.0;
  static const buttonLabel = 16.0;
  static const compactHeight = 48.0;
  static const compactLabel = 16.0;
  static const body = 16.0;
  static const caption = 16.0;
  static const minimumLabel = 16.0;
  static const navigationIcon = 44.0;
  static const navigationLabel = 16.0;

  /// Only for narrow inventory/research cells, never a screen's main action.
  static ButtonStyle get compactButton => FilledButton.styleFrom(
    minimumSize: const Size(48, compactHeight),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
    textStyle: const TextStyle(fontFamily: 'Mulmaru', fontSize: compactLabel),
  );
}

/// A bounded, visibly thick action. Text wraps and grows instead of shrinking.
/// The minimum height belongs to the painted panel, not an invisible hit area.
class GameActionButton extends StatelessWidget {
  const GameActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.displayLabel,
    this.icon,
    this.primary = false,
    this.panelColor,
    this.leading,
    this.image,
    this.compact = false,
    this.cheese = false,
  });

  final String label;

  /// Optional concise visible wording; the full label remains accessible.
  final String? displayLabel;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;
  final Color? panelColor;

  /// Big letters are for one or two words; longer actions use one step.
  bool get _short {
    final text = tr(displayLabel ?? label);
    final wide = text.runes.fold(0, (n, c) => n + (c > 0x2000 ? 2 : 1));
    return wide <= 11;
  }

  final Widget? leading;

  /// An illustration asset shown before the label at [GameUi.primaryImage]
  /// or [GameUi.secondaryImage]; the panel's padding shrinks to fit it.
  final String? image;

  /// Narrow-cell size (see [GameUi.compactHeight]/[GameUi.compactLabel]); the
  /// button fills the width it is given up to [GameUi.actionMaxWidth].
  final bool compact;

  /// The rebuilt screens' one big action: a slab of cheese, screen wide.
  final bool cheese;

  Widget _panel(Widget child) => cheese
      ? CheeseSlab(child: child)
      : RasterPanel(
          skin: onPressed == null ? 4 : (primary ? 2 : 3),
          color: panelColor,
          child: child,
        );

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Align(
      alignment: Alignment.center,
      widthFactor: 1,
      heightFactor: 1,
      child: LayoutBuilder(
        builder: (context, box) => ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: compact && box.hasBoundedWidth
                ? math.min(box.maxWidth, GameUi.actionMaxWidth)
                : 0,
            maxWidth: cheese ? double.infinity : GameUi.actionMaxWidth,
          ),
          child: FilledButton(
            style: FilledButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor: Colors.transparent,
              foregroundColor: GameColors.text,
              disabledBackgroundColor: Colors.transparent,
              elevation: 0,
              side: BorderSide.none,
            ).copyWith(backgroundBuilder: (context, states, child) => child!),
            onPressed: audible(onPressed, cue: buttonCue(label)),
            child: Opacity(
              opacity: onPressed == null ? .58 : 1,
              child: _panel(
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: compact
                        ? GameUi.compactHeight
                        : primary
                        ? GameUi.primaryHeight
                        : GameUi.secondaryHeight,
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      // a picture takes room, so its sides are a little tighter
                      horizontal: compact ? 8 : (image == null ? 18 : 14),
                      vertical: compact ? 6 : (image == null ? 14 : 4),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (image != null) ...[
                          Image.asset(
                            image!,
                            width: primary
                                ? GameUi.primaryImage
                                : GameUi.secondaryImage,
                            height: primary
                                ? GameUi.primaryImage
                                : GameUi.secondaryImage,
                            filterQuality: FilterQuality.medium,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(width: 10),
                        ] else if (leading != null || icon != null) ...[
                          leading ??
                              RasterIcon(
                                icon!,
                                size: primary
                                    ? GameUi.primaryIcon
                                    : GameUi.secondaryIcon,
                                color: primary && onPressed != null
                                    ? GameColors.onAction
                                    : null,
                              ),
                          const SizedBox(width: 12),
                        ],
                        Flexible(
                          child: Semantics(
                            label: tr(label),
                            excludeSemantics: true,
                            child: Text(
                              tr(displayLabel ?? label),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Mulmaru',
                                fontSize: compact
                                    ? GameUi.compactLabel
                                    : primary && _short
                                    ? GameUi.primaryLabel
                                    : GameUi.secondaryLabel,
                                height: GameType.line,
                                color: primary && onPressed != null
                                    ? GameColors.onAction
                                    : GameColors.text,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
