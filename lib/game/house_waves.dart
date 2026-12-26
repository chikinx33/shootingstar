part of 'engine.dart';

/// House stages: one fixed portrait screen while the street scrolls under it.
/// The foes come in hand-written waves (lib/game/foe_waves.dart), each around
/// one question.
/// Extra field beyond each side of the 420 view; the camera pans into it as
/// the cat nears an edge (classic vertical-shooter side scroll).
const sideReach = 56.0;
const _panHalf = 210 + sideReach - 26;

extension HouseWaves on GameEngine {
  bool get screenMode => unifiedModules && !legacyArena;

  /// Every real battle is drawn on the pixel stage.
  bool get pixelStage => screenMode;

  /// The hard version of a house is the same place at night.
  bool get nightStage => pixelStage && challenge;

  /// Fixed screen origin in world space: the cat starts in the lower third.
  Offset get screenOrigin => Offset(690, 1200 - viewportHeight * .74);
  Rect get screenRect => screenOrigin & Size(420, viewportHeight);

  /// Street scroll in px (the neighbourhood moves down under the cat).
  double get mapScroll => elapsed * 34 + roadAhead;

  /// The whole flyable field: the view plus [sideReach] on each side.
  Rect get fieldRect => Rect.fromLTRB(
    screenOrigin.dx - sideReach,
    screenOrigin.dy,
    screenOrigin.dx + 420 + sideReach,
    screenOrigin.dy + viewportHeight,
  );

  /// Horizontal camera pan, ±[sideReach] at the field edges.
  double get screenPan =>
      ((position.dx - (screenOrigin.dx + 210)) * sideReach / _panHalf).clamp(
        -sideReach,
        sideReach,
      );

  void keepOnScreen() {
    final r = fieldRect.deflate(26);
    position = Offset(
      position.dx.clamp(r.left, r.right),
      position.dy.clamp(r.top + 40, r.bottom),
    );
  }

  /// [point] kept inside the flyable field.
  Offset clampToField(Offset point) {
    final r = fieldRect.deflate(26);
    return Offset(
      point.dx.clamp(r.left, r.right),
      point.dy.clamp(r.top + 40, r.bottom),
    );
  }

  /// The field point that ends up under [view] (420-wide view units) once
  /// the camera has panned: the cat settles exactly under a following finger.
  Offset screenToField(Offset view) {
    const k = sideReach / _panHalf;
    final o = screenOrigin, centre = o.dx + 210;
    final r = fieldRect.deflate(26);
    return Offset(
      ((view.dx + o.dx - centre * k) / (1 - k)).clamp(r.left, r.right),
      (o.dy + view.dy).clamp(r.top + 40, r.bottom),
    );
  }

  /// 0..1 veil of passing clouds that hides the street/house swap before a
  /// boss (and back to the streets after one).
  double get cloudCover {
    if (!screenMode) return 0;
    double veil(double u) => u < .4
        ? _smooth(u / .4)
        : u < .7
        ? 1
        : _smooth((1 - u) / .3);
    if (_cloudOut > 0) return veil(1 - _cloudOut / 2.6);
    if (!bossIncoming) return 0;
    return veil(1 - ((nextBossAt - elapsed) / 3).clamp(0.0, 1.0));
  }

  void updateHouseMap(double dt) {
    if (!screenMode) return;
    // a restored checkpoint mid-boss fight is already on the boss map
    if (boss != null && _cloudOut <= 0) houseMapShown = true;
    if (_cloudOut > 0) {
      _cloudOut = math.max(0, _cloudOut - dt);
      if (_cloudOut < 1.3) houseMapShown = false;
      return;
    }
    if (bossIncoming && !houseMapShown && nextBossAt - elapsed <= 1.5) {
      // Under the full veil: the boss map takes over and the leftover
      // formation with its shots is swept away.
      houseMapShown = true;
      for (final e in enemies) {
        if (e.kind != 3) e.retired = true;
        // what a thief was still holding stays with the house
        if (e.prey?.state == KeepState.carried) _dropKeep(e.prey, e.position);
      }
      _pending.clear();
      yarns.clear();
      zones.clear();
      shots.removeWhere((s) => s.hostile);
      return;
    }
    if (houseMapShown &&
        boss == null &&
        !bossIncoming &&
        !resolvingBoss &&
        !_bossDefeated &&
        elapsed < duration &&
        _bossWave < requiredBosses) {
      _cloudOut = 2.6; // back to the streets for the next leg
    }
  }

  /// The first house eases a new pilot in.
  bool get gentleOpening =>
      screenMode && stageIndex == 0 && campaignLoop == 0 && !challenge;

  /// The questions put to the player so far, in order.
  List<String> get playedWaves => List.unmodifiable(_drawn);

  /// A chief still in the sky (one at a time).
  bool get midBossAlive =>
      enemies.any((e) => e.elite && e.hp > 0 && !e.retired);

  void directWaves(double dt) {
    if (giantHunt) return _awaitGiant(dt);
    if (_stepFork(dt)) return;
    if (bossIncoming || elapsed >= duration) return;
    _waveTimer += dt;
    while (_pending.isNotEmpty &&
        _pending.first.at <= _waveTimer &&
        enemies.length < FoeWork.foeLimit) {
      final entry = _pending.removeAt(0);
      final foe = hire(entry.job, entry.x, drift: entry.drift);
      if (nightTricks &&
          (foe.elite || (entry.job.heavy && waveDice.nextDouble() < .5))) {
        foe
          ..habit =
              NightHabit.values[waveDice.nextInt(NightHabit.values.length)]
          ..habitHits = 14;
      }
      enemies.add(foe);
      if (_denLeft == 1 && entry.job == FoeJob.thief) _bringLoot(foe);
      if (foe.elite) {
        pickupNotice = '중간 보스 등장!';
        noticeTime = 1.8;
        onEvent?.call('warning');
      }
    }
    if (_pending.isNotEmpty) return;
    final busy = enemies
        .where((e) => e.hp > 0 && !e.retired && e.job != FoeJob.dust)
        .length;
    if (_waveTimer < (smallHours ? 11 : 15) && (busy > 1 || enemies.length > 6))
      return;
    _waveGap -= dt;
    if (_waveGap > 0) return;
    if (_handDue) {
      if (!_hushing(dt)) _dealAfterWave();
      return;
    }
    if (_forkDue) {
      if (!_clearing(dt)) openFork();
      return;
    }
    _waveGap = .6;
    _startWave();
  }

  void _startWave() {
    _waveId++;
    _waveTimer = 0;
    waveNoticeTime = 0;
    _rollWave();
    final den = _denLeft > 0;
    if (!den) denPays = false;
    final card = den ? _denWave() : _drawCard();
    _drawn.add(card.asks);
    final mirror = waveDice.nextBool();
    final line = [
      for (final e in card.entries) mirror ? e.mirrored() : e,
      if (nightTricks) ..._nightExtra(card),
      // the later it gets, the more dust blows along with every errand
      if (_lateness > .3 && !gentleOpening)
        ...escort(2.6, waveDice.nextBool() ? 90 : 330),
      ..._pressing(card),
      if (_startZoomies()) ...[...escort(.8, 90), ...escort(1.6, 330)],
    ];
    if ((_chiefDue || _waveId % (gentleOpening ? 7 : 5) == 0) &&
        !den &&
        !midBossAlive) {
      _chiefDue = false;
      line.add(const Entry(1.2, FoeJob.chief, 210));
    }
    line.sort((a, b) => a.at.compareTo(b.at));
    _chicksSeeThemCome();
    _pending
      ..clear()
      ..addAll(line);
    _waveTimer = -_sentryLead(line);
    _missedReturn();
    _waveSize = line.length;
    final debut = _debut;
    if (card.level == 0 && debut != null && card.jobs.contains(debut)) {
      final hint = debutHints[debut];
      if (hint != null && _hinted.add(debut)) {
        pickupNotice = hint;
        noticeTime = 2.4;
      }
    }
  }

  /// At night a third errand joins every wave and thieves work in pairs.
  List<Entry> _nightExtra(WaveCard card) {
    final others = _known
        .where(
          (j) =>
              !card.jobs.contains(j) &&
              j != FoeJob.dust &&
              j != FoeJob.laundry &&
              j != FoeJob.fixer,
        )
        .toList();
    return [
      if (others.isNotEmpty)
        Entry(
          2.4,
          others[waveDice.nextInt(others.length)],
          waveDice.nextBool() ? 90 : 330,
        ),
      for (final e in card.entries)
        if (e.job == FoeJob.thief)
          Entry(e.at + .5, FoeJob.thief, e.x < 210 ? e.x + 70 : e.x - 70),
    ];
  }

  /// No wave comes twice in a flight while another is left. A house starts
  /// with something plain, then shows what is new here, then mixes.
  WaveCard _drawCard() {
    final known = _known, debut = _debut;
    final fits = waveCards.where((c) => known.containsAll(c.jobs)).toList();
    if (_waveId == 1) return fits.first;
    if (_waveId == 2 && debut != null) {
      return fits.firstWhere((c) => c.level == 0 && c.jobs.contains(debut));
    }
    final late = _lateness;
    final depth = smallHours ? 9 : math.min(9, stageIndex);
    final top = (1.2 + late * 2.4 + depth * .14).floor().clamp(1, 4);
    var pool = fits
        .where((c) => c.level <= top && !_drawn.contains(c.asks))
        .toList();
    if (pool.isEmpty) {
      pool = fits.where((c) => !_drawn.contains(c.asks)).toList();
    }
    if (pool.isEmpty) {
      _drawn.clear();
      pool = fits.where((c) => c.level > 0).toList();
    }
    // lean towards the hardest it may draw and towards what is new here
    double weight(WaveCard c) =>
        1.0 +
        c.level * c.level * .5 * late +
        (debut != null && c.jobs.contains(debut) ? 2 : 0) +
        (c.jobs.contains(FoeJob.thief) ? 1 : 0);
    var roll = waveDice.nextDouble() * pool.fold(0.0, (a, c) => a + weight(c));
    for (final c in pool) {
      roll -= weight(c);
      if (roll <= 0) return c;
    }
    return pool.last;
  }

  /// Field drops (user 2026-10-24): items are not random timers any more.
  /// The last plane of a fully destroyed formation drops one item; a
  /// mid-boss drops its own golden supply box.
  void houseDrop(Foe e, bool wiped) {
    if (e.elite) {
      supplies.add(Supply(e.position, 9));
      return;
    }
    // however fast the waves fall, supplies come about three a minute
    if (!wiped || supplies.length >= 5 || elapsed < _nextDropAt) return;
    _nextDropAt = elapsed + 20;
    final options = <(int, double)>[
      if (planKey('gun') != null && !ult('gun')) (7, 3),
      if (deck == null && missileGrowth.any((id) => !ult(id))) (8, 3),
      (0, hp < maxHp * .4 ? 4 : (hp < maxHp * .75 ? 2 : .5)),
      if (crystals.length > 6) (1, 1.5),
      (2, 1),
    ];
    var roll = random.nextDouble() * options.fold(0.0, (sum, o) => sum + o.$2);
    for (final (kind, weight) in options) {
      roll -= weight;
      if (roll <= 0) {
        supplies.add(Supply(e.position, kind));
        return;
      }
    }
  }

  /// Items and gems drift down with the street; the cat must fly to them.
  void driftHouseLoot(double dt) {
    final bottom = fieldRect.bottom + 30;
    for (final s in supplies) {
      // the boss chest waits where it fell; field items flow with the street
      if (s.kind != 3) s.position += Offset(0, 34 * dt);
    }
    supplies.removeWhere((s) => s.kind != 3 && s.position.dy > bottom);
    crystals.removeWhere((c) => c.dy > bottom);
  }

  /// True when [e] was the last of its formation and nobody slipped away:
  /// a whole-wave wipe pays a bonus crystal and a cheer.
  bool waveWiped(Foe e) {
    if (e.waveId < 0 || e.waveId == _waveId && _pending.isNotEmpty) {
      return false;
    }
    if (_leakedWaves.contains(e.waveId)) return false;
    final rest = enemies.any(
      (o) => !identical(o, e) && o.waveId == e.waveId && o.hp > 0 && !o.retired,
    );
    if (rest) return false;
    _leakedWaves.add(e.waveId);
    final purr = growth.perk(KitPerk.purr);
    if (purr > 0 && hp > 0) hp = math.min(maxHp, hp + maxHp * .025 * purr);
    pickupNotice = '싹 치웠다냥!';
    noticeTime = 1.2;
    _chicksSawItClean();
    return true;
  }
}

/// The one line a new foe is met with, at the house it first shows up.
const debutHints = {
  FoeJob.thief: '도둑이다냥! 살림을 되찾아!',
  FoeJob.spinner: '털실은 덮쳐서 튕겨라냥!',
  FoeJob.robot: '정면은 막는다냥! 덮쳐라!',
  FoeJob.clipper: '붉은 줄에서 비켜라냥!',
  FoeJob.alarm: '시계가 울리기 전에 꺼라냥!',
  FoeJob.dryer: '바람이다냥! 버텨!',
  FoeJob.laundry: '빨래는 덮쳐서 찢어라냥!',
  FoeJob.iron: '지붕 위 다리미를 조심해라냥!',
  FoeJob.fixer: '고치는 줄을 지나가 끊어라냥!',
  FoeJob.washer: '세탁기냐 도둑이냐, 골라라냥!',
};

double _smooth(double t) {
  final u = t.clamp(0.0, 1.0);
  return u * u * (3 - 2 * u);
}
