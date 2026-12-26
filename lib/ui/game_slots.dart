import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/game_icons.dart';
import '../art/toon_assets.dart';
import '../art/hangar_art.dart';
import '../data/fleet_journal.dart';
import '../data/part_kit.dart';
import 'game_ui.dart';
import 'game_theme.dart';
import 'part_tile.dart';

/// v12.15 mobile-game reward language (user 2026-10-26, compared with a
/// typical mobile attendance popup): a reward is a picture slot with a
/// "×N" badge, never a sentence; state is an overlay (받음 check, 오늘 glow,
/// 잠김 lock); days have a coloured header band; cumulative goals are a
/// milestone track. Names stay available to screen readers.
class GameReward {
  const GameReward(this.asset, this.amount, this.name, {this.rarity = -1})
    : part = null;

  /// Parts for the craft, on the colour of their grade.
  GameReward.part(KitPiece piece, this.amount)
    : asset = '',
      name = piece.kind.name,
      rarity = piece.grade,
      part = piece;

  /// Alike ones on one slot.
  static List<GameReward> parts(List<KitPiece> found) => [
    for (final piece in found.toSet())
      GameReward.part(piece, found.where((p) => p == piece).length),
  ];
  final KitPiece? part;
  final String asset, name;
  final int amount;

  /// Slot rim: -1 neutral kit slot, 0..5 gray→red.
  final int rarity;

  /// The pictures of a currency bundle, biggest first.
  static List<GameReward> of(FleetReward r) => [
    if (r.credits > 0) GameReward(GameIcons.churu, r.credits, '츄르'),
    if (r.plans > 0) GameReward(GameIcons.stardust, r.plans, '별가루'),
    if (r.gearKeys > 0)
      GameReward(GameIcons.gearTicket, r.gearKeys, '상자 열쇠', rarity: 2),
    if (r.eggs > 0) GameReward(GameIcons.petTicket, r.eggs, '펫 구조권', rarity: 3),
    if (r.collectionKeys > 0)
      GameReward(
        GameIcons.collectTicket,
        r.collectionKeys,
        '수집품 보급권',
        rarity: 3,
      ),
    if (r.food > 0) GameReward(GameIcons.food, r.food, '먹이'),
  ];
}

enum SlotState { open, today, claimed, locked }

/// One reward picture in a kit slot with its amount badge and state overlay.
class GameRewardSlot extends StatelessWidget {
  const GameRewardSlot(
    this.reward, {
    super.key,
    this.size = 64,
    this.state = SlotState.open,
  });
  final GameReward reward;
  final double size;
  final SlotState state;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final dim = state == SlotState.claimed || state == SlotState.locked;
    return Semantics(
      label: '${tr(reward.name)} ${reward.amount}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: dim ? .5 : 1,
                child: reward.part != null
                    ? CustomPaint(
                        painter: PartTilePainter(
                          face: Kraft.rarity[reward.rarity],
                        ),
                        child: HangarPicture(
                          reward.part!.kind.picture(small: true),
                        ),
                      )
                    : ToonRarityFrame(
                        rank: reward.rarity < 0 ? 0 : reward.rarity,
                        // the number lies over the foot of the slot
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(4, 4, 4, size * .24),
                          child: GameIconImage(reward.asset, size: size),
                        ),
                      ),
              ),
            ),
            Positioned(
              right: -4,
              bottom: -6,
              child: AmountBadge(reward.amount, size: size * .26),
            ),
            if (state == SlotState.claimed)
              Positioned.fill(
                child: Center(
                  child: GameIconImage(GameIcons.check, size: size * .62),
                ),
              ),
            if (state == SlotState.locked)
              Positioned(
                left: -2,
                top: -2,
                child: GameIconImage(GameIcons.lock, size: size * .36),
              ),
          ],
        ),
      ),
    );
  }
}

/// "×N" in outlined white on a dark pill, sized to the slot.
class AmountBadge extends StatelessWidget {
  const AmountBadge(this.amount, {super.key, this.size = 16});
  final int amount;
  final double size;
  @override
  Widget build(BuildContext context) {
    final label = '×$amount';
    final style = TextStyle(
      fontSize: GameType.step(size),
      height: GameType.line,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GameColors.nightGlass,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        child: Stack(
          children: [
            // the outline is a raw RichText: only the fill is a Text widget
            RichText(
              textAlign: TextAlign.center,
              textScaler: MediaQuery.textScalerOf(context),
              text: TextSpan(
                text: label,
                style: DefaultTextStyle.of(context).style.merge(
                  style.copyWith(
                    color: GameColors.night,
                    shadows: GameType.rim(16, GameColors.night),
                  ),
                ),
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: style.copyWith(color: GameColors.text),
            ),
          ],
        ),
      ),
    );
  }
}

/// A day (or step) card: coloured header band with its label, the reward
/// slots below. Today glows gold and is the tap target; claimed days dim
/// under a check; future days are plain.
class GameDayCard extends StatelessWidget {
  const GameDayCard({
    super.key,
    required this.label,
    required this.rewards,
    this.state = SlotState.open,
    this.slotSize = 56,
    this.onTap,
    this.grand = false,
  });

  /// The last, biggest reward of a cycle: purple band and gold rim.
  final bool grand;
  final String label;
  final List<GameReward> rewards;
  final SlotState state;
  final double slotSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final today = state == SlotState.today;
    final band = today
        ? GameColors.goldDeep
        : grand
        ? const Color(0xFF8E4FD6)
        : GameColors.steel;
    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: GameColors.ink,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: today
              ? GameColors.goldSoft
              : grand
              ? GameColors.goldDeep
              : GameColors.night,
          width: today || grand ? 3 : 2,
        ),
        boxShadow: today
            ? const [BoxShadow(color: Color(0x88FFC928), spreadRadius: 8 / 3)]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: band,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(11),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                tr(label),
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: today ? GameColors.goldShadow : GameColors.text,
                  fontSize: GameUi.caption,
                  height: GameType.line,
                  shadows: const [],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            // rewards sit side by side; slots shrink to fit the card
            child: LayoutBuilder(
              builder: (context, box) {
                final n = math.max(1, rewards.length);
                final side = math.min(
                  slotSize,
                  (box.maxWidth - 6 * (n - 1)) / n,
                );
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < rewards.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      GameRewardSlot(
                        rewards[i],
                        size: side,
                        state: state == SlotState.claimed
                            ? SlotState.claimed
                            : SlotState.open,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: onTap != null,
      label: tr(label),
      child: GestureDetector(
        onTap: audible(onTap),
        child: today ? _Pulse(child: card) : card,
      ),
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});
  final Widget child;
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  @override
  void initState() {
    super.initState();
    // a few beats, then rest (tests and screenshots settle)
    _c.repeat(reverse: true, count: 6);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(
      begin: 1.0,
      end: 1.04,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
    child: widget.child,
  );
}
