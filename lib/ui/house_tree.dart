import 'package:flutter/material.dart';

import '../data/houses.dart';
import '../data/star_book.dart';
import '../l10n/app_language.dart';
import 'audio_feedback.dart';
import 'dot_hud.dart';
import 'game_theme.dart';
import '../art/raster_assets.dart';

/// v12 neighbourhood map: the ten houses of one neighbourhood as a tech
/// tree. The road runs from the first house at the top (the one you can
/// play now is in view first) down to the cats' own home; clearing a house
/// opens the next one.
class HouseTree extends StatelessWidget {
  const HouseTree({
    super.key,
    required this.firstStage,
    required this.selected,
    required this.cleared,
    required this.available,
    required this.onPick,
    this.nightWaits,
    this.stars,
  });
  final StarBook? stars;
  final int firstStage;
  final int selected;
  final bool Function(int stage) cleared, available;

  /// Guarded by day, its night still open to win (v14).
  final bool Function(int stage)? nightWaits;
  final void Function(int stage) onPick;

  // zig-zag lanes for houses 0..9, top to bottom
  static const lanes = [0.0, .62, 0.0, -.62, 0.0, .62, 0.0, -.62, 0.0, 0.0];

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final rows = <Widget>[];
    for (var n = 0; n < 10; n++) {
      rows.add(
        Align(
          alignment: Alignment(lanes[n], 0),
          child: HouseNode(
            key: ValueKey('house-node-${firstStage + n}'),
            stage: firstStage + n,
            selected: selected == firstStage + n,
            cleared: cleared(firstStage + n),
            available: available(firstStage + n),
            nightWaits: nightWaits?.call(firstStage + n) ?? false,
            stars: stars,
            onPressed: () => onPick(firstStage + n),
          ),
        ),
      );
      if (n < 9) {
        rows.add(
          SizedBox(
            height: 26,
            child: CustomPaint(
              size: Size.infinite,
              painter: _RoadPainter(
                from: lanes[n],
                to: lanes[n + 1],
                open: cleared(firstStage + n),
              ),
            ),
          ),
        );
      }
    }
    return Column(children: rows);
  }
}

/// A house's three stars by day or by night.
class StarRow extends StatelessWidget {
  const StarRow(this.count, {super.key, required this.night});
  final int count;
  final bool night;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DotIcon(night ? 'icon-moon' : 'icon-sun', dot: 8 / 3),
      for (var i = 0; i < 3; i++) ...[
        const SizedBox(width: 4),
        DotIcon(i < count ? 'star-1' : 'star-0', dot: 8 / 3, cells: 7),
      ],
    ],
  );
}

class _RoadPainter extends CustomPainter {
  _RoadPainter({required this.from, required this.to, required this.open});
  final double from, to;
  final bool open;
  @override
  void paint(Canvas canvas, Size size) {
    double x(double a) => size.width / 2 + a * (size.width / 2 - 70);
    final start = Offset(x(from), 0), end = Offset(x(to), size.height);
    final paint = Paint()
      ..color = open ? GameColors.gold : const Color(0x66FFFFFF)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final d = end - start;
    const dash = 9.0;
    final steps = (d.distance / dash).floor();
    for (var i = 0; i < steps; i += 2) {
      canvas.drawLine(
        start + d * (i / steps),
        start + d * ((i + 1) / steps),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.from != from || old.to != to || old.open != open;
}

class HouseNode extends StatelessWidget {
  const HouseNode({
    super.key,
    required this.stage,
    required this.selected,
    required this.cleared,
    required this.available,
    required this.onPressed,
    this.nightWaits = false,
    this.stars,
  });

  /// Shown under a house once it is guarded, in place of a word.
  final StarBook? stars;
  final int stage;
  final bool selected, cleared, available, nightWaits;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final house = houseOf(stage);
    final status = selected
        ? '선택 중'
        : nightWaits
        ? '밤 열림'
        : cleared
        ? '지켜 냄'
        : available
        ? '출격 가능'
        : '잠김';
    final border = selected
        ? GameColors.gold
        : cleared
        ? GameColors.good
        : GameColors.goldShadow;
    return Semantics(
      button: true,
      selected: selected,
      enabled: available,
      label: '${tr(house.place)} · ${tr(status)}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: audible(available ? onPressed : null),
        child: Opacity(
          opacity: available ? 1 : .55,
          child: SizedBox(
            width: 136,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 128,
                      height: 88,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: border, width: 4),
                        boxShadow: [
                          if (selected)
                            const BoxShadow(
                              color: Color(0x99FFC93C),
                              spreadRadius: 8 / 3,
                            ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ColorFiltered(
                        colorFilter: available
                            ? const ColorFilter.mode(
                                Colors.transparent,
                                BlendMode.dst,
                              )
                            : const ColorFilter.matrix([
                                .33, .33, .33, 0, 0, //
                                .33, .33, .33, 0, 0,
                                .33, .33, .33, 0, 0,
                                0, 0, 0, 1, 0,
                              ]),
                        child: Image.asset(
                          houseMap(stage),
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -.5),
                          cacheWidth: 256,
                        ),
                      ),
                    ),
                    Positioned(
                      left: -8,
                      bottom: -10,
                      child: Image.asset(
                        houseOwner(stage),
                        width: 50,
                        height: 50,
                        cacheWidth: 128,
                        fit: BoxFit.contain,
                      ),
                    ),
                    if (!available || cleared && stars == null)
                      Positioned(
                        right: -6,
                        top: -6,
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: cleared
                              ? const Color(0xFF3FAF5A)
                              : GameColors.goldShadow,
                          child: RasterIcon(
                            cleared ? Icons.check : Icons.lock,
                            size: 18,
                            color: GameColors.text,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  tr(house.place),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: GameType.body,
                    height: GameType.line,
                  ),
                ),
                if (stars != null && cleared)
                  for (final night in const [false, true])
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: StarRow(
                        stars!.of(stage, night: night),
                        night: night,
                      ),
                    )
                else
                  Text(
                    tr(status),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: GameType.caption,
                      height: GameType.line,
                      color: selected ? GameColors.gold : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
