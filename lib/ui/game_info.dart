import '../l10n/app_language.dart';

import 'package:flutter/material.dart';

import 'game_theme.dart';
import 'game_ui.dart';

/// v12.14 labelled information (user 2026-10-26: text must read as organised
/// game info, not a stack of same-white lines). Every value carries a label,
/// facts sit in their own tiles instead of one "a · b · c" string, and the
/// tone colour tells what kind of information it is.
enum GameTone {
  /// Key facts: names, levels, owned counts.
  gold(GameColors.gold),

  /// Neutral rules and numbers.
  sky(GameColors.sky),

  /// Threats, costs that hurt, warnings.
  danger(GameColors.danger),

  /// Rewards, unlocks, bonuses.
  good(GameColors.good),

  /// Hints and secondary notes.
  muted(GameColors.muted);

  const GameTone(this.color);
  final Color color;
}

/// Paper inset that groups one piece of information inside a panel, tinted
/// with its tone (v13 sticker flat).
class GameInset extends StatelessWidget {
  const GameInset({
    super.key,
    required this.child,
    this.tone,
    this.padding = const EdgeInsets.fromLTRB(10, 8, 10, 10),
  });
  final Widget child;
  final GameTone? tone;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Color.lerp(GameColors.ink, tone?.color ?? GameColors.sky, .1),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: (tone?.color ?? GameColors.textDim).withValues(alpha: .6),
        width: 2,
      ),
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// A small coloured label pill: "노리는 보스", "집사", "공략".
class GameTag extends StatelessWidget {
  const GameTag(
    this.text, {
    super.key,
    this.tone = GameTone.gold,
    this.solid = false,
  });
  final String text;

  /// Over a picture: an opaque plate, so the letters stay readable.
  final bool solid;
  final GameTone tone;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: solid ? GameColors.ink : tone.color.withValues(alpha: .2),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tone.color, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
        child: Text(
          tr(text),
          maxLines: 1,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: tone.color,
            fontSize: GameUi.caption,
            height: GameType.line,
            shadows: const [],
          ),
        ),
      ),
    );
  }
}

/// One labelled value of a [GameFactRow].
class GameFact {
  const GameFact(this.label, this.value, {this.tone = GameTone.sky});
  final String label, value;
  final GameTone tone;
}

/// Facts side by side in equal tiles: label above, big value below. Replaces
/// strings such as "3분 · 보스 1회 · 위험도 1".
class GameFactRow extends StatelessWidget {
  const GameFactRow(this.facts, {super.key});
  final List<GameFact> facts;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < facts.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: GameInset(
                tone: facts[i].tone,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tr(facts[i].label),
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: facts[i].tone.color,
                          fontSize: GameUi.caption,
                          height: GameType.line,
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tr(facts[i].value),
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: GameColors.text,
                          fontSize: GameType.subheading,
                          height: GameType.line,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A labelled group: tag on top, then its lines. [lead] is the main line
/// (white, bold); [detail] reads as a softer explanation.
class GameInfoBlock extends StatelessWidget {
  const GameInfoBlock({
    super.key,
    required this.label,
    this.lead,
    this.detail,
    this.children = const [],
    this.tone = GameTone.gold,
  });
  final String label;
  final String? lead, detail;
  final List<Widget> children;
  final GameTone tone;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return GameInset(
      tone: tone,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: GameTag(label, tone: tone)),
          if (lead != null) ...[
            const SizedBox(height: 4),
            Text(
              tr(lead!),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: GameColors.text,
                fontSize: GameType.label,
                height: GameType.line,
              ),
            ),
          ],
          if (detail != null) ...[
            const SizedBox(height: 2),
            Text(
              tr(detail!),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: GameTone.muted.color,
                fontSize: GameUi.caption,
                height: GameType.line,
              ),
            ),
          ],
          ...children,
        ],
      ),
    );
  }
}

/// A character's own words in a cream speech bubble, so flavour text never
/// looks like a rule or a stat. [speaker] names who says it.
class GameQuote extends StatelessWidget {
  const GameQuote(this.text, {super.key, this.speaker});
  final String text;
  final String? speaker;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GameColors.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GameColors.goldShadow, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (speaker != null)
              Text(
                tr(speaker!),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFB2541A),
                  fontSize: GameUi.caption,
                  height: GameType.line,
                  shadows: [],
                ),
              ),
            Text(
              '“${tr(text)}”',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: GameColors.goldShadow,
                fontSize: GameUi.body,
                height: GameType.line,
                shadows: [],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A quiet one-line hint below the facts ("집을 지키면 다음 집이 열립니다").
class GameHint extends StatelessWidget {
  const GameHint(this.text, {super.key, this.tone = GameTone.muted});
  final String text;
  final GameTone tone;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Text(
      tr(text),
      textAlign: TextAlign.center,
      style: TextStyle(
        color: tone.color,
        fontSize: GameUi.caption,
        height: GameType.line,
      ),
    );
  }
}

/// One reward amount as a chip: picture (when the item has one), name and
/// amount. Rewards read as items, not as a "20 츄르 · 별가루 2" sentence.
class GameRewardChip extends StatelessWidget {
  const GameRewardChip(this.name, this.amount, {super.key, this.image});
  final String name;
  final int amount;
  final String? image;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GameColors.ink,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: GameColors.outline, width: 1.5),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(image == null ? 12 : 4, 2, 12, 2),
        // a chip in a narrow cell shrinks as one piece instead of overflowing
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (image != null) ...[
                Image.asset(
                  image!,
                  width: 30,
                  height: 30,
                  filterQuality: FilterQuality.medium,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                tr(name),
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: GameTone.muted.color,
                  fontSize: GameUi.caption,
                  height: GameType.line,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$amount',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: GameColors.text,
                  fontSize: GameType.label,
                  height: GameType.line,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Running text that breaks between words only. Flutter may break Korean in
/// the middle of a word, so the lines are packed here.
class KeepWordsText extends StatelessWidget {
  const KeepWordsText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final full = DefaultTextStyle.of(context).style.merge(style);
      final painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      );
      bool fits(String line) {
        painter.text = TextSpan(text: line, style: full);
        painter.layout();
        return painter.width <= box.maxWidth;
      }

      final out = <String>[];
      for (final paragraph in text.split('\n')) {
        var line = '';
        for (final word in paragraph.split(' ')) {
          final next = line.isEmpty ? word : '$line $word';
          if (line.isEmpty || fits(next)) {
            line = next;
          } else {
            out.add(line);
            line = word;
          }
        }
        out.add(line);
      }
      painter.dispose();
      return Text(
        out.join('\n'),
        semanticsLabel: text,
        textAlign: TextAlign.center,
        style: style,
      );
    },
  );
}
