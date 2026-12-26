import 'dart:async';

import 'package:flutter/material.dart';

import '../art/ship_sprite_art.dart';
import '../art/town_art.dart';
import '../data/nine_lives.dart';
import '../data/profile.dart';
import '../data/shop_ledger.dart';
import '../l10n/app_language.dart';
import 'ad_offer.dart';
import 'game_theme.dart';
import 'kraft.dart';

/// 고양이 목숨: how many of the nine are there and when the next is back.
/// Nothing is sold here.
Future<void> showNap(BuildContext context, Profile p) => showDialog<void>(
  context: context,
  builder: (_) => NapSheet(profile: p),
);

class NapSheet extends StatefulWidget {
  const NapSheet({super.key, required this.profile});
  final Profile profile;

  @override
  State<NapSheet> createState() => _NapSheetState();
}

class _NapSheetState extends State<NapSheet> {
  Timer? _clock;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_clock == null && ShipSpriteArt.liveMotion(context)) {
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  static String clock(int millis) {
    final s = (millis / 1000).ceil();
    return '${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final p = widget.profile;
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) {
        final now = p.lifeClock, left = p.lives.count(now);
        final wait = p.lives.next(now);
        Text word(String text, {double size = GameType.body, Key? key}) => Text(
          text,
          key: key,
          textAlign: TextAlign.center,
          style: GameType.style(size, color: Kraft.ink),
        );
        return KraftSheet(
          title: left == 0 ? '낮잠' : '고양이 목숨',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TownPicture(
                left == 0
                    ? 'nap-${p.selectedShip.clamp(0, 2)}'
                    : 'perch-${p.selectedShip.clamp(0, 2)}',
                cells: const Size(48, 46),
              ),
              const SizedBox(height: 12),
              Semantics(
                label: message('목숨 {0}/{1}', [left, NineLives.most]),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < NineLives.most; i++) ...[
                        if (i > 0) const SizedBox(width: 8 / 3),
                        TownPicture(
                          i < left ? 'life-1' : 'life-0',
                          cells: const Size(11, 10),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (p.lives.safe(now))
                word(tr('처음 이틀은 다쳐도 멀쩡하다냥!'))
              else if (left == NineLives.most)
                word(tr('아홉 개 다 있다냥!'))
              else ...[
                word(tr(left == 0 ? '푹 자고 다시 지키자냥…' : '쉬면 하나씩 돌아온다냥')),
                const SizedBox(height: 4),
                word(
                  clock(wait),
                  size: GameType.title,
                  key: const Key('nap-clock'),
                ),
                if (p.commerce?.offerVisible(AdOffer.life) == true) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 64,
                    child: AdOfferButton(
                      profile: p,
                      offer: AdOffer.life,
                      reward: tr('목숨 +1'),
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
