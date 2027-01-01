import 'part_kit.dart';

/// Original earned rewards. No premium currency, checkout or ad entitlement.
class FleetReward {
  const FleetReward({
    this.credits = 0,
    this.plans = 0,
    this.gearKeys = 0,
    this.collectionKeys = 0,
    this.parts = const {},
  });
  final int credits, plans, gearKeys, collectionKeys;

  /// Named parts, KitPiece.id → how many: never a surprise.
  final Map<String, int> parts;
  List<(KitPiece, int)> get pieces => [
    for (final e in parts.entries) (KitPiece.of(e.key)!, e.value),
  ];
  String get summary => [
    if (credits > 0) '$credits 츄르',
    if (plans > 0) '별가루 $plans',
    if (gearKeys > 0) '상자 열쇠 $gearKeys',
    if (collectionKeys > 0) '수집품 보급권 $collectionKeys',
    for (final (piece, n) in pieces)
      '${piece.kind.name} (${piece.gradeName})${n > 1 ? ' ×$n' : ''}',
  ].join(' · ');
}
