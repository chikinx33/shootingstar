part of 'engine.dart';

/// 거대 보스 소동: one washing machine as big as a house, on Saturday and
/// Sunday. It cannot be beaten, only told off: the score is how hard it was
/// hit before its three programs are over. Everybody starts with the same
/// part that weekend, so what is compared is what they made of it.
extension GiantFight on GameEngine {
  static const programs = 3, work = 25.0, rest = 6.0, cycle = work + rest;
  static const lasts = cycle * programs, farewell = 2.6;

  /// It fills the sky more than a flock of planes may.
  static const shotLimit = 110;

  /// How much its drops hurt: many small slaps, so that a slip is felt and
  /// forgiven.
  static const sting = .85;

  /// Cards before it comes, and what they may be redrawn for.
  static const hands = 4, kibble = 60;

  bool get giantHunt => sortie == Sortie.giant;

  /// The part of the weekend, both of its changes on it: ready to fuse.
  /// A paw that circles the craft would never reach it.
  static RareCard partOf(int round) {
    final kinds = [
      for (final k in RunKind.values)
        if (k != RunKind.paw) k,
    ];
    final kind = kinds[round % kinds.length];
    final fits = RunMod.fits(kind);
    final at = round ~/ kinds.length;
    return RareCard(kind, [
      fits[at % fits.length],
      fits[(at + 1 + round % (fits.length - 1)) % fits.length],
    ]);
  }

  /// 0 wash, 1 rinse, 2 spin.
  int get giantProgram => (giantClock ~/ cycle).clamp(0, programs - 1);

  /// Its door stands open: it does nothing, and every hit goes in deeper.
  bool get giantOpen =>
      boss != null && giantClock < lasts && giantClock % cycle >= work;
  bool get giantDone => giantClock >= lasts;
  double get giantLeft => math.max(0, lasts - giantClock);

  /// A pounce into the open door. The cat that leaps most often bites least,
  /// so that all three can stand at the top of the table.
  double get doorBite => const [7.0, 2.2, 3.0][shipIndex.clamp(0, 2)];

  /// What it has taken so far.
  int get told => giantScore.round();

  String get _giantCue => giantOpen
      ? '문이 열렸다냥! 덮쳐라!'
      : switch (giantProgram) {
          0 => '거품 틈으로 나가라냥!',
          1 => '물줄기 줄에서 비켜라냥!',
          _ => '빙빙 돈다냥! 같이 돌아라!',
        };

  Offset get _giantHome => screenOrigin + const Offset(210, 226);

  /// Before it comes: the weekend's part, then hand after hand.
  void _awaitGiant(double dt) {
    houseMapShown = true;
    final d = deck;
    if (d == null || boss != null || finished) return;
    _giantWait += dt;
    if (d.parts.isEmpty) {
      if (_giantWait < .8) return;
      _playCard(partOf(round).id);
      d
        ..boxes = hands
        ..kibble = kibble;
      _giantWait = 0;
      return;
    }
    if (d.boxes > 0 || mergingPart != null || _giantWait < 1) return;
    enemies
      ..clear()
      ..add(Foe(screenOrigin + const Offset(210, -170), 1e12, 24, 104, 3));
    boss!.maxHp = boss!.hp;
    _bossSpawned = true;
    // everybody gets the grand merge once, and who swats well twice
    _ultimateCharge = math.max(_ultimateCharge, 40);
    _hbAct = 1.2;
    _hbBig = 0;
    _hbTurn = _hbStep = 0;
    bossArrivals++;
    _event('boss');
  }

  void _moveGiant(Foe b, double dt) {
    final home = _giantHome;
    if (giantDone) {
      b.position += Offset(0, giantClock > lasts + 1 ? -420 * dt : 0);
      return;
    }
    var goal = home, pace = 260.0;
    if (_bossArrived(b)) {
      pace = 90;
      if (giantProgram == 1 && !giantOpen) {
        // it lines its hoses up, then holds still while they pour
        goal = Offset(b.targetPoint?.dx ?? home.dx, home.dy);
        pace = _hbStep == 0 ? 170 : 0;
      } else if (!giantOpen) {
        goal = home + Offset(math.sin(b.phase * .7) * 60, 0);
      }
    }
    final d = goal - b.position;
    b.position += _unit(d) * math.min(d.distance, pace * dt);
  }

  void _workGiant(double dt) {
    final b = boss;
    if (b == null || !_bossArrived(b) && giantClock == 0) return;
    final was = giantOpen, before = giantProgram;
    giantClock += dt;
    if (giantDone) {
      if (giantClock - dt < lasts) {
        _calmDown(b);
        pickupNotice = '빨래 끝이다냥!';
        noticeTime = farewell;
        onEvent?.call('chest');
      }
      if (giantClock >= lasts + farewell && !finished) {
        finished = true;
        victory = true;
      }
      return;
    }
    if (giantOpen) {
      if (!was) {
        _calmDown(b);
        hitStop = .08;
        shake = math.max(shake, .3);
        visuals.emit(CombatCueKind.bossPhase, b.position, radius: 140);
        if (giantProgram < programs - 1) {
          supplies.add(Supply(b.position + const Offset(0, 130), 0));
        }
      }
      return;
    }
    if (giantProgram != before) {
      deck!.boxes++;
      b.targetPoint = null;
      _hbAct = 1;
      _hbBig = 0;
      _hbTurn = _hbStep = 0;
    }
    // a handful of drops right at the cat, a beat after the big one
    if (_splash > 0 && (_splash -= dt) <= 0) {
      _fan(b.position + const Offset(0, 28), 5, .17, 235);
    }
    _hbAct -= dt;
    b.tell = _hbAct < .5 ? math.max(0, _hbAct) : 0;
    final mouth = b.position + const Offset(0, 28);
    switch (giantProgram) {
      case 0:
        if (_hbAct > 0) return;
        _hbTurn++;
        switch (_hbTurn % 4) {
          case 0:
            // laundry comes flying: a paw sends it back
            _roll(b, mouth, 190, turn: .35);
            _roll(b, mouth, 190, turn: -.35);
            if (_hbTurn > 6) _roll(b, mouth, 230);
            _hbAct = 1.3;
          case 2:
            _fan(mouth, 7, .24, 200);
            _hbAct = 1.3;
          default:
            _ring(
              mouth,
              26,
              165,
              _toCat(mouth) + (_hbTurn % 4 == 1 ? .6 : -.6),
              .9,
            );
            if (_hbTurn > 8) _splash = .55;
            _hbAct = 1.6;
        }
      case 1:
        const reach = 131.0;
        final hoses = [
          for (final k in const [-1.0, 1.0]) b.position + Offset(k * reach, 64),
        ];
        if (_hbStep == 0) {
          if (_hbAct > 0) {
            // one hose over the cat, the other wherever that leaves it
            final side = _hbTurn.isEven ? 1.0 : -1.0;
            b.targetPoint = Offset(
              (lure.dx + side * reach).clamp(
                screenRect.left + 60,
                screenRect.right - 60,
              ),
              b.position.dy,
            );
            return;
          }
          _hbStep = 1;
          _hbAct = .95;
          for (final h in hoses) {
            dangerLines.add(DangerLine(h, math.pi / 2, .95, beam: true));
          }
          onEvent?.call('enemy-charge');
        } else if (_hbStep == 1) {
          if (_hbAct > 0) return;
          for (final h in hoses) {
            _beam(h, math.pi / 2, seconds: .9);
          }
          _splash = .5;
          _hbStep = 2;
          _hbAct = .15;
        } else {
          if (_hbAct > 0) return;
          _fan(mouth, 7, .3, 190);
          _hbTurn++;
          _hbStep = 0;
          _hbAct = 1;
        }
      case _:
        // four arms of water going round, then the other way, and now and
        // then a splash right at the cat
        if (_hbAct > 0) return;
        _hbTurn++;
        final way = (_hbTurn ~/ 30).isEven ? 1 : -1;
        _hbAct = _hbTurn % 30 == 0 ? .9 : .16;
        _hbBig += .27 * way;
        for (var i = 0; i < 4; i++) {
          danger(mouth, _hbBig + math.pi / 2 * i, 180);
        }
        if (_hbTurn % 15 == 0) _splash = .05;
        if (_hbTurn % 5 == 0) onEvent?.call('enemy-fire');
    }
  }

  /// Nothing of its doing is left in the air.
  void _calmDown(Foe b) {
    _cancelHostileShots();
    dangerLines.clear();
    zones.clear();
    yarns.removeWhere((y) => !y.toy);
    b
      ..tell = 0
      ..targetPoint = null;
    _splash = 0;
    _hbStep = 0;
    _hbAct = 1;
  }
}
