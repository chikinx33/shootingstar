import 'dart:async';

import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../data/content.dart';
import '../data/chick_nest.dart';
import '../data/content_catalog.dart' show petNames;
import '../data/profile.dart';
import '../data/cat_tower.dart';
import '../data/part_kit.dart';
import '../data/shop_ledger.dart';
import '../data/star_book.dart';
import '../data/contest.dart';
import '../data/round_book.dart';
import 'ad_offer.dart';
import '../game/engine.dart';
import '../game/developer_battle.dart';
import '../game/battle_painter.dart';
import '../game/flight_coach.dart';
import 'fork_signs.dart';
import '../services/ops.dart';
import '../services/telemetry.dart';
import '../services/sound.dart';
import '../main.dart';
import 'components.dart';
import 'battle_hud.dart';
import 'dot_hud.dart';
import '../art/hangar_art.dart';
import '../art/town_art.dart';
import '../art/dot_screen.dart';
import '../art/pixel_stage.dart';
import 'boss_intro_card.dart';
import 'launch_assembly.dart';
import 'ultimate_banner.dart';
import '../art/ship_sprite_art.dart';
import '../art/flight_scene_art.dart';
import 'game_motion.dart';
import 'game_decor.dart';
import 'card_box.dart';
import 'battle_statistics.dart';
import '../art/game_art.dart';
import '../data/campaign_rewards.dart';
import 'campaign_reward_views.dart';
import 'control_settings_screen.dart';
import '../data/fleet_journal.dart';
import '../art/game_icons.dart';
import 'game_slots.dart';
import 'paw_button.dart';
import 'nap_sheet.dart';
import 'result_yard.dart';
import 'round_words.dart';
import 'kraft.dart';
import 'sky_text.dart';
import '../data/control_preferences.dart';
import 'game_theme.dart';

class BattleScreen extends StatefulWidget {
  /// Battle pictures for [stageIndex]: enemies, the house stage and its
  /// world. The lobby starts this in the background, so launching usually
  /// finds everything decoded; the battle screen awaits the same futures.
  static Future<void> warmArt(int stageIndex) => Future.wait([
    GameArt.loadBattle(),
    FlightSceneArt.ensureHouse(stageIndex),
  ]);

  const BattleScreen({
    super.key,
    required this.profile,
    this.training = false,
    this.challenge = false,
    this.sortie = Sortie.house,
    this.engineFactory,
    this.developerConfig,
    this.presentationAutoplay = false,
  });
  final Profile profile;
  final DeveloperBattleConfig? developerConfig;
  final bool training;
  final bool challenge;

  /// A house, or a round everybody flies.
  final Sortie sortie;

  /// Only standalone effect replays bypass the input-release slow motion.
  final bool presentationAutoplay;

  /// Allows isolated QA/replay entrypoints to exercise the real battle UI.
  /// The production app does not supply a factory or read QA URL parameters.
  final GameEngine Function()? engineFactory;
  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late GameEngine game;
  late final Ticker _ticker;
  late final GameSound sound;
  Duration _previous = Duration.zero;
  double _fpsTime = 0, _fps = 0;

  /// Real seconds of flight: the signs on the field keep their pace while the
  /// flight itself is slowed down.
  double _wall = 0;
  int _fpsFrames = 0;
  final FocusNode _focus = FocusNode();
  final Set<LogicalKeyboardKey> _keys = {};
  Offset? _anchor, _stick;
  int? _pointer;

  /// v12.20 F1: the in-flight coach of the first two counted flights.
  FlightCoach? _coach;
  bool _rewarded = false;
  bool _returning = false;
  bool _statisticsOpen = false;
  String? _selectedUpgrade;
  int reward = 0;
  CampaignRewardReceipt? _campaignReceipt;
  String _runId = '';

  /// Runs that count: recorded in the flight log and given settings access.
  bool get _recordsRun =>
      p.persistsProgress &&
      !widget.training &&
      widget.engineFactory == null &&
      !widget.presentationAutoplay;
  String get _flightKind =>
      _book?.kind ??
      (widget.challenge
          ? 'challenge'
          : p.nightSortie
          ? 'night'
          : 'day');
  bool _artLoading = false;
  bool _artError = false;
  String? _adStatus;
  Profile get p => widget.profile;
  bool get controlsLocked => blocked || game.resolvingBoss;

  /// v12.9.3: the sortie intro (roof, clouds, assembly) holds the run.
  bool _intro = false, _liveMotion = false, _motionChecked = false;
  bool get _introAllowed =>
      _liveMotion &&
      !p.reducedEffects &&
      !widget.presentationAutoplay &&
      widget.engineFactory == null &&
      game.moduleLoadout != null;
  bool get blocked =>
      _intro ||
      _artLoading ||
      _artError ||
      game.paused ||
      game.choices.isNotEmpty ||
      game.finished;
  bool get _held =>
      widget.presentationAutoplay ||
      controlsLocked ||
      _pointer != null ||
      _keys.isNotEmpty;

  /// The flight waits for a finger it has not had yet, or that a card, a
  /// pause or a scene took away. Lifting it on purpose is a crouch instead.
  bool _waiting = true;

  /// Nothing hunts the cat at a fork: the clock runs, finger or not.
  double _pace(double real) => game.screenMode && game.fork != null
      ? game.catClock(real, held: true)
      : game.screenMode
      ? game.catClock(
          real,
          held: _held,
          waiting: _waiting && !_held,
          long: p.controls.longCrouch,
        )
      : _held
      ? 1
      : CatPounce.waitPace;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    p.commerce?.addListener(_commerceChanged);
    sound = GameSound(p);
    _newGame();
    _artLoading = GameArt.ready && !GameArt.battleReady;
    _loadArt();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_motionChecked) {
      _motionChecked = true;
      _liveMotion = ShipSpriteArt.liveMotion(context);
      _intro = _introAllowed;
    }
  }

  /// The page of the round being flown, and how far it stood at the start.
  RoundBook? _book;
  String _round = '';
  int _seenScore = 0, _bestBefore = 0;
  int get _score => game.giantHunt ? game.told : game.reached;
  FleetReward _roundGift = const FleetReward();
  late final Contest _contest = Contest(p.online);

  /// What the round tells on its way: a prize won, the old best passed.
  void _roundNews() {
    final book = _book;
    final was = _seenScore, now = _score;
    if (book == null || now == was) return;
    _seenScore = now;
    final prize = book.prizes.any(
      (e) => e.goal > was && e.goal <= now && e.goal > _bestBefore,
    );
    final passed = _bestBefore > 0 && was <= _bestBefore && now > _bestBefore;
    if (!prize && !passed) return;
    game
      ..pickupNotice = prize ? '선물 하나 벌었다냥!' : '최고 기록을 넘었다냥!'
      ..noticeTime = 2;
    sound.play('chest');
    HapticFeedback.mediumImpact();
  }

  void _newGame() {
    _book = switch (widget.sortie) {
      Sortie.house => null,
      Sortie.hours => p.page(p.hours),
      Sortie.giant => p.page(p.giant),
    };
    _round = _book?.round ?? '';
    _bestBefore = _book?.best ?? 0;
    _seenScore = 0;
    _roundGift = const FleetReward();
    final seed = RoundBook.seedOf(_round);
    if (p.online != null) p.online!.inBattle = true;
    _adStatus = null;
    _runId = DateTime.now().microsecondsSinceEpoch.toString();
    // a retry flies the intro again (the first run decides after layout)
    _intro =
        _motionChecked &&
        _liveMotion &&
        !p.reducedEffects &&
        !widget.presentationAutoplay &&
        widget.engineFactory == null;
    // Equipped cat gear: stats for this run and its sprites on the ship.
    final kit = p.kit;
    ShipSpriteArt.look = p.craftLook;
    game =
        widget.engineFactory?.call() ??
        GameEngine(
          stageIndex: _book == null ? p.selectedStage : seed % 10,
          sortie: widget.sortie,
          round: seed,
          shipIndex: p.selectedShip,
          aircraft: p.aircraftAssembly,
          supportLevels: p.aircraftSupportLevels,
          attackLevel: 0,
          hullLevel: 0,
          magnetLevel: p.magnetLevel,
          equipmentIndex: -1,
          training: widget.training,
          challenge: widget.challenge,
          gearDamage: kit.attack + CatTower.attack(kit.tower),
          gearHull: kit.hull + CatTower.hull(kit.tower),
          startingWeapon: 'gun',
          campaignLoop: p.campaignLoop,
          armament: p.moduleLoadout.signature,
          armamentLevel: 0,
          growth: RunGrowth.of(
            kit,
            prints: p.memories.printsOf(p.selectedShip),
          ),
          mainPrecisionLink: false,
          mainCycleLink: false,
          bossSetWorld: -1,
          // the cat is the pilot: its fixed trait grows with its prints
          pilot: catTraitFor(p.selectedShip).id,
          traitLevel: catTraitLevel(p.memories.printsOf(p.selectedShip)),
          hurtGuard: kit.guard,
          bonusPickup: kit.pickup + .3 * (kit.perks[KitPerk.breeze] ?? 0),
          bonusCooldown: 0,
          damageReduction: .07 * (kit.perks[KitPerk.fur] ?? 0),
          regeneration: false,
          petKind: p.activePet,
          petLevel: p.equippedPetLevel,
          petRank: p.equippedPetRank,
          petAwakePower: ChickNest.powerOf(p.equippedPetRank),
          petAwakeCooldown: ChickNest.restOf(p.equippedPetRank),
          // v12.17: every deploy card is rescued in turn during the run
          chickRoster: [
            for (final id in p.deployedChicks)
              if (p.chickOwned(id))
                ChickLoadout(
                  id,
                  level: p.petLevels[id],
                  rank: p.petRanks[id],
                  awakePower: ChickNest.powerOf(p.nest.feathers(id)),
                  awakeCooldown: ChickNest.restOf(p.nest.feathers(id)),
                ),
          ],
        );
    // v12.16 real sorties shed their parts in the intro and earn them back
    if (widget.engineFactory == null && !widget.presentationAutoplay) {
      game.startDisassembled();
    }
    // v12.20 F1/F4 (user 2026-12-11: the first five minutes): the first
    // counted flight teaches flying by doing and keeps new paw weapons and
    // the star cannon back; the second one introduces the star cannon.
    final fresh =
        _recordsRun && !p.developerMode && !widget.challenge && _book == null;
    game.firstFlight = fresh && p.runs == 0;
    _coach = !fresh || p.runs > 1
        ? null
        : p.runs == 0
        ? FlightCoach()
        : (FlightCoach()..lesson = FlightLesson.ultimate);
    game.onEvent = (event) {
      sound.play(event, armament: game.armament);
      switch (event) {
        case 'titan-lock' || 'zoomies':
          HapticFeedback.mediumImpact();
        case 'titan-head' || 'titan-slam':
          HapticFeedback.heavyImpact();
      }
    };
    game.visuals.onSound = sound.cue;
    sound.beginFlight(paused: game.paused);
    if (_recordsRun && !p.developerMode) {
      Ops.instance.event('flight_start', value: p.runs, label: _flightKind);
      Telemetry.event('flight_start', {'kind': _flightKind});
    }
    _rewarded = false;
    _selectedUpgrade = null;
    reward = 0;
    _campaignReceipt = null;
    p.lastLoot = "";
    _clearInput();
  }

  /// The +50% offer fits under the reward of a paying campaign sortie.
  bool get _adOfferShown =>
      _recordsRun &&
      !widget.training &&
      reward > 0 &&
      p.commerce?.offerVisible(AdOffer.runBonus) == true;

  void _commerceChanged() {
    if (mounted && game.finished) {
      setState(() => _adStatus = p.commerce?.status);
    }
  }

  Future<void> _loadArt() async {
    await RasterAssets.load();
    try {
      await Future.wait([
        BattleScreen.warmArt(game.stageIndex),
        // skill cards decode now, not when the first draft is dealt
        if (mounted)
          for (final name in CardPictures.all) ...[
            precacheImage(AssetImage(CardPictures.asset(name)), context),
            TownArt.fetch(name),
          ],
        HangarArt.load(),
        TownArt.load(game.stageIndex, night: game.nightStage),
      ]);
    } catch (_) {
      if (mounted) setState(() => _artError = true);
    } finally {
      if (mounted) setState(() => _artLoading = false);
    }
  }

  void _tick(Duration time) {
    final dt = (time - _previous).inMicroseconds / 1000000;
    _previous = time;
    if (!mounted) return;
    final wasActive = !blocked;
    if (!blocked) {
      _wall += dt.clamp(0.0, .05);
      sound.startMusic(boss: game.boss != null && !game.finished);
      final dev = p.developerMode ? widget.developerConfig : null;
      _coach?.observe(
        game,
        dt.clamp(0.0, .05),
        pressed: _pointer != null || _keys.isNotEmpty,
      );
      if (game.hitStop > 0) {
        // v12.19 S4: an elite's fall or a boss phase break holds the
        // field for a beat (the shake keeps easing out meanwhile)
        game.hitStop = (game.hitStop - dt.clamp(0.0, .05)).clamp(0.0, 1.0);
        game.shake = (game.shake - dt.clamp(0.0, .05)).clamp(0.0, 1.0);
      } else if (dev == null) {
        final realStep = dt.clamp(0.0, .05);
        game.update(realStep * _pace(realStep), presentationDelta: realStep);
      } else {
        final scaled = dt.clamp(0, .04) * dev.speed;
        final steps = dev.speed.ceil().clamp(1, 4);
        for (var i = 0; i < steps && !blocked; i++) {
          game.update(
            scaled / steps * _pace(dt.clamp(0.0, .04) / steps),
            presentationDelta: dt.clamp(0.0, .04) / steps,
          );
          if (dev.autoChoose && game.choices.isNotEmpty) {
            if (game.handKind == HandKind.shop) {
              game.leaveStall();
            } else {
              game.chooseUpgrade(game.choices.first.id);
            }
          }
          if (dev.autoChoose) game.takeRoad(0);
        }
        _fpsTime += dt;
        _fpsFrames++;
        if (_fpsTime >= .5) {
          _fps = _fpsFrames / _fpsTime;
          _fpsTime = 0;
          _fpsFrames = 0;
        }
      }
      if (game.choices.isNotEmpty || game.finished || game.resolvingBoss) {
        _clearInput();
      }
      _roundNews();
    }
    final needsReward = game.finished && !_rewarded;
    if (needsReward) {
      sound.pauseMusic();
      _rewarded = true;
      if (p.online != null) p.online!.inBattle = false;
      if (_recordsRun && _book == null) p.recordFlight(_runId, game);
      if (_recordsRun && !p.developerMode) {
        Ops.instance.event(
          'flight_end',
          value: game.stageIndex,
          label: _book != null
              ? _flightKind
              : game.victory
              ? 'win'
              : 'lose',
        );
        Telemetry.event('flight_end', {
          'kind': _flightKind,
          'reached': game.stageIndex + 1,
          'won': game.victory ? 1 : 0,
        });
      }
      if (_book case final book?) {
        _roundGift = p.finishRound(
          book,
          runId: _runId,
          round: _round,
          score: _score,
          seconds: game.combatTime.floor(),
          kills: game.kills,
          pounces: game.pouncesMade,
          bats: game.yarnsReturned,
        );
        unawaited(_contest.ask(book));
      } else {
        reward = p.completeRun(
          runId: _runId,
          victory: game.victory,
          stageIndex: game.stageIndex,
          kills: game.kills,
          level: game.level,
          seconds: game.elapsed.floor(),
          bossesDefeated: game.bossesDefeated,
          creditBonus: (game.passives['gold'] ?? 0) * .08,
          training: widget.training,
          challenge: widget.challenge,
          deployedPet: game.petKind,
          kept: game.keepsMask,
          pounces: game.pouncesMade,
          bats: game.yarnsReturned,
        );
        if (!widget.training) {
          _campaignReceipt = p.lastCampaignReward;
        }
      }
    }
    if (wasActive || needsReward) setState(() {});
  }

  void _clearInput() {
    _waiting = true;
    _keys.clear();
    _anchor = null;
    _stick = null;
    _pointer = null;
    game.input = Offset.zero;
    game.steerTarget = null;
    _dragFinger = null;
    _dragCat = null;
  }

  /// The finger went up: the cat crouches. In drag steering a quick tap has
  /// no slide in it, so it is the pounce.
  void _lift(Offset local, double width) {
    final tap =
        _dragSteer &&
        _tapFrom != null &&
        _wall - _tapAt < .22 &&
        (local - _tapFrom!).distance < 14;
    _clearInput();
    _waiting = false;
    if (!tap) return;
    final view = local * (420 / width);
    game.pounceTo(game.screenToField(view), touched: game.camera + view);
  }

  double _tapAt = 0;
  Offset? _tapFrom;

  bool get _followTouch => p.controls.followTouch && game.screenMode;
  bool get _dragSteer => !p.controls.followTouch && game.screenMode;
  Offset? _dragFinger, _dragCat;

  /// Drag steering: the cat moves by the finger slide (scaled), with no
  /// joystick hold-and-drift, so it stops the moment the finger stops.
  void _drag(Offset local, double width) {
    final from = _dragFinger, cat = _dragCat;
    if (from == null || cat == null) return;
    final slide = (local - from) * (420 / width * p.controls.dragScale);
    final wanted = cat + slide;
    final target = game.clampToField(wanted);
    // Pinned at an edge: re-base so reversing responds immediately.
    if (target != wanted) _dragCat = target - slide;
    game.steerGlide = false;
    game.steerTarget = target;
    _stick = local;
  }

  /// Follow-touch steering: the cat flies to just above the finger.
  /// A mouse hides nothing, so the craft goes right under the cursor
  /// (v13.1.3 user 2026-12-18: the click point sat too far from the craft).
  void _follow(Offset local, double width, PointerDeviceKind kind) {
    final view = local * (420 / width);
    final lift = kind == PointerDeviceKind.mouse
        ? 0.0
        : ControlPreferences.followLift;
    game.steerGlide = true;
    game.steerTarget = game.screenToField(view - Offset(0, lift));
    _stick = local;
  }

  void _pause() {
    if (game.finished) return;
    setState(() {
      game.setPaused(true);
      _clearInput();
      sound.stop();
      sound.play('pause');
    });
  }

  void _resume() {
    if (_statisticsOpen || game.finished) return;
    setState(() {
      game.setPaused(false);
      _clearInput();
      sound.startMusic(boss: game.boss != null);
      sound.play('resume');
    });
    _focus.requestFocus();
  }

  Future<void> _showStatistics() async {
    if (_statisticsOpen || (!game.paused && !game.finished)) return;
    setState(() {
      _statisticsOpen = true;
      _clearInput();
    });
    try {
      final snapshot = BattleStatisticsSnapshot.fromGame(game);
      await showDialog<void>(
        context: context,
        builder: (_) => BattleStatisticsDialog(snapshot: snapshot),
      );
    } finally {
      if (mounted) {
        setState(() {
          _statisticsOpen = false;
          _clearInput();
        });
        _focus.requestFocus();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (_statisticsOpen) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space && game.hasCommonUltimate) {
      if (event is KeyDownEvent && !controlsLocked) {
        setState(() {
          game.activateCommonUltimate();
        });
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyP) {
      if (event is KeyDownEvent) {
        game.paused ? _resume() : _pause();
      }
      return KeyEventResult.handled;
    }
    final controls = {
      LogicalKeyboardKey.keyW,
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.keyS,
      LogicalKeyboardKey.keyD,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
    };
    if (!controls.contains(key)) return KeyEventResult.ignored;
    if (controlsLocked) {
      _clearInput();
      return KeyEventResult.handled;
    }
    _waiting = false;
    if (event is KeyUpEvent) {
      _keys.remove(key);
    } else {
      _keys.add(key);
    }
    final x =
        (_keys.contains(LogicalKeyboardKey.keyD) ||
                _keys.contains(LogicalKeyboardKey.arrowRight)
            ? 1.0
            : 0.0) -
        (_keys.contains(LogicalKeyboardKey.keyA) ||
                _keys.contains(LogicalKeyboardKey.arrowLeft)
            ? 1.0
            : 0.0);
    final y =
        (_keys.contains(LogicalKeyboardKey.keyS) ||
                _keys.contains(LogicalKeyboardKey.arrowDown)
            ? 1.0
            : 0.0) -
        (_keys.contains(LogicalKeyboardKey.keyW) ||
                _keys.contains(LogicalKeyboardKey.arrowUp)
            ? 1.0
            : 0.0);
    game.input = Offset(x, y);
    return KeyEventResult.handled;
  }

  @override
  void didChangeMetrics() {
    if (mounted && !blocked) _pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    p.commerce?.removeListener(_commerceChanged);
    _ticker.dispose();
    _contest.dispose();
    sound.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return _artLoading || _artError
        ? Scaffold(
            body: Center(
              child: _artError
                  ? GamePages(
                      centerContent: true,
                      children: [
                        Text(
                          tr('출격 그림을 불러오지 못했습니다. 연결을 확인한 뒤 다시 시도해 주세요.'),
                          textAlign: TextAlign.center,
                        ),
                        GameActionButton(
                          label: '다시 불러오기',
                          onPressed: audible(() {
                            setState(() {
                              _artError = false;
                              _artLoading = true;
                            });
                            _loadArt();
                          }),
                        ),
                      ],
                    )
                  : Text(tr('출격 준비 중'), textAlign: TextAlign.center),
            ),
          )
        : PopScope(
            canPop: game.finished && p.commerce?.busy != true,
            onPopInvokedWithResult: (didPop, result) {
              if (!didPop) _pause();
            },
            child: Scaffold(
              body: Focus(
                autofocus: true,
                focusNode: _focus,
                onKeyEvent: _key,
                onFocusChange: (focused) {
                  if (!focused &&
                      !game.finished &&
                      !game.paused &&
                      game.choices.isEmpty) {
                    _pause();
                  }
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: _phoneBar,
                      child: CustomPaint(
                        painter: EavesPainter(
                          night: game.nightStage,
                          pan: game.camera.dx - game.screenOrigin.dx,
                        ),
                      ),
                    ),
                    // the street ends above the phone's own strip: nothing to
                    // guard or to touch lies under it
                    Padding(
                      padding: EdgeInsets.only(bottom: _phoneBar),
                      child: LayoutBuilder(
                        builder: (context, bounds) {
                          game.viewportHeight =
                              bounds.maxHeight * 420 / bounds.maxWidth;
                          return ClipRect(
                            key: const Key('battle-playing-viewport'),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Listener(
                                  key: const Key('battle-touch-field'),
                                  onPointerDown: (e) {
                                    if (controlsLocked || _pointer != null) {
                                      return;
                                    }
                                    _focus.requestFocus();
                                    _pointer = e.pointer;
                                    final back = !_waiting;
                                    _waiting = false;
                                    if (_followTouch) {
                                      _follow(
                                        e.localPosition,
                                        bounds.maxWidth,
                                        e.kind,
                                      );
                                      if (back) {
                                        game.pounceTo(
                                          game.steerTarget!,
                                          touched:
                                              game.camera +
                                              e.localPosition *
                                                  (420 / bounds.maxWidth),
                                        );
                                      }
                                      return;
                                    }
                                    if (_dragSteer) {
                                      _tapAt = _wall;
                                      _tapFrom = back ? e.localPosition : null;
                                      _dragFinger = e.localPosition;
                                      _dragCat = game.position;
                                      game.steerTarget = game.position;
                                      _stick = e.localPosition;
                                      return;
                                    }
                                    _anchor = e.localPosition;
                                    _stick = _anchor;
                                  },
                                  onPointerMove: (e) {
                                    if (controlsLocked ||
                                        e.pointer != _pointer) {
                                      return;
                                    }
                                    if (_followTouch) {
                                      _follow(
                                        e.localPosition,
                                        bounds.maxWidth,
                                        e.kind,
                                      );
                                      return;
                                    }
                                    if (_dragSteer) {
                                      _drag(e.localPosition, bounds.maxWidth);
                                      return;
                                    }
                                    if (_anchor == null) return;
                                    // Keep the captured drag alive at the edge.
                                    // Clearing it here abruptly switched flight to 5% time.
                                    final local = Offset(
                                      e.localPosition.dx.clamp(
                                        0.0,
                                        bounds.maxWidth,
                                      ),
                                      e.localPosition.dy.clamp(
                                        0.0,
                                        bounds.maxHeight,
                                      ),
                                    );
                                    final steering = p.controls.steer(
                                      _anchor!,
                                      local,
                                    );
                                    _anchor = steering.anchor;
                                    _stick = local;
                                    game.input = steering.input;
                                  },
                                  onPointerUp: (e) {
                                    if (e.pointer == _pointer) {
                                      _lift(e.localPosition, bounds.maxWidth);
                                    }
                                  },
                                  onPointerCancel: (e) {
                                    if (e.pointer == _pointer) {
                                      _clearInput();
                                      _waiting = false;
                                    }
                                  },
                                  child: MouseRegion(
                                    onExit: (_) {
                                      if (_pointer == null) return;
                                      _clearInput();
                                      _waiting = false;
                                    },
                                    child: Semantics(
                                      label: tr('전투 영역'),
                                      container: true,
                                      child: RepaintBoundary(
                                        child: CustomPaint(
                                          painter: BattlePainter(
                                            game,
                                            reducedEffects: p.reducedEffects,
                                            hideHero: _intro,
                                            mirrored: p.controls.leftActions,
                                            showHitCore:
                                                _pointer != null ||
                                                _keys.isNotEmpty,
                                          ),
                                          size: Size.infinite,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (!widget.presentationAutoplay)
                                  BossIntroCard(
                                    world: game.worldIndex,
                                    arrival: game.bossArrivals,
                                    name: game.giantHunt ? '대왕 세탁기' : null,
                                  ),
                                if (!widget.presentationAutoplay)
                                  VacuumKingTransmission(
                                    defeat: game.bossDefeats,
                                  ),
                                if (game.ultimateShow > 0)
                                  UltimateBanner(
                                    name: game.ultimateBanner,
                                    over: '융합!',
                                    t: game.ultimateShow / 1.6,
                                  ),
                                if (game.titanScene case final s?
                                    when s.age >= s.eyes && s.age < s.leap)
                                  UltimateBanner(
                                    name: game.ultimateName,
                                    over: '대합체!',
                                    t: 1 - (s.age - s.eyes) / (s.leap - s.eyes),
                                    at: .94,
                                    band: true,
                                  ),
                                if (_intro)
                                  SortieIntro(
                                    key: ValueKey('launch-$_runId'),
                                    hull: game.shipIndex,
                                    hidden: ShipSpriteArt.hiddenFor(
                                      game.moduleLoadout,
                                    ),
                                    shed: game.assembleInFlight
                                        ? InFlightAssembly.allLayers
                                        : const {},
                                    look: ShipSpriteArt.look,
                                    target: game.position - game.camera,
                                    stage: game.stageIndex,
                                    night: game.nightStage,
                                    onCue: sound.play,
                                    onDone: () {
                                      if (mounted) {
                                        setState(() => _intro = false);
                                      }
                                    },
                                  ),
                                Positioned.fill(
                                  child: ForkSigns(
                                    game: game,
                                    size: bounds.biggest,
                                  ),
                                ),
                                // over the sortie too: the pause sign is always there
                                Positioned(
                                  top: MediaQuery.paddingOf(context).top,
                                  left: 0,
                                  right: 0,
                                  child: _hud(),
                                ),
                                if (game.resolvingBoss)
                                  IgnorePointer(
                                    child: Center(
                                      child: Opacity(
                                        opacity:
                                            game.bossResolution!.time <
                                                BossResolution.clearAt
                                            ? 0
                                            : ((game.bossResolution!.time -
                                                          BossResolution
                                                              .clearAt) *
                                                      4)
                                                  .clamp(0.0, 1.0),
                                        child: SkyTitle(
                                          game.bossResolution!.message,
                                          key: const Key('boss-clear-banner'),
                                          color: Kraft.cheeseLit,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (_anchor != null && !controlsLocked)
                                  Positioned(
                                    left: _anchor!.dx - 44,
                                    top: _anchor!.dy - 44,
                                    child: IgnorePointer(
                                      child: const DotRing(88),
                                    ),
                                  ),
                                if (_stick != null && !controlsLocked)
                                  Positioned(
                                    left: _stick!.dx - 15,
                                    top: _stick!.dy - 15,
                                    child: IgnorePointer(
                                      child: const DotRing(30),
                                    ),
                                  ),
                                if (!widget.presentationAutoplay &&
                                    !controlsLocked &&
                                    game.fork == null &&
                                    game.titanScene == null &&
                                    game.hasCommonUltimate)
                                  // v12.16: small, beside the craft;
                                  // faint while charging, vivid when full
                                  Positioned(
                                    left:
                                        ((game.position - game.camera).dx *
                                                    bounds.maxWidth /
                                                    420 +
                                                // clear of the craft, or of
                                                // the robot's elbows
                                                (game.titanUp ? 56 : 0) *
                                                    (p.controls.leftActions
                                                        ? -1
                                                        : 1) +
                                                (p.controls.leftActions
                                                    ? -92
                                                    : 44))
                                            .clamp(0.0, bounds.maxWidth - 48),
                                    top:
                                        ((game.position - game.camera).dy *
                                                    bounds.maxWidth /
                                                    420 -
                                                24)
                                            .clamp(0.0, bounds.maxHeight - 48),
                                    child: PawButton(
                                      key: const Key('common-ultimate'),
                                      time: _wall,
                                      charge: game.titanUp
                                          ? game.titanLeft * 100
                                          : game.ultimateCharge,
                                      fed: game.chargeFlash > 0,
                                      ready: game.ultimateReady,
                                      firing: game.ultimateRemaining > 0,
                                      onPressed: !game.ultimateReady
                                          ? null
                                          : () {
                                              setState(() {
                                                game.activateCommonUltimate();
                                                // the robot waits for the thumb
                                                _clearInput();
                                              });
                                              _focus.requestFocus();
                                            },
                                    ),
                                  ),
                                if (!controlsLocked && game.pilotHasActive)
                                  Positioned(
                                    right: p.controls.leftActions ? null : 12,
                                    left: p.controls.leftActions ? 12 : null,
                                    bottom: 64,
                                    width: 128,
                                    child: KraftButton(
                                      label: game.pilotAbilityCooldown > 0
                                          ? '고유 ${game.pilotAbilityCooldown.ceil()}초'
                                          : game.pilotAbilityLabel,
                                      onPressed: game.pilotAbilityCooldown > 0
                                          ? null
                                          : () {
                                              setState(() {
                                                game.activatePilotAbility();
                                                _clearInput();
                                              });
                                              _focus.requestFocus();
                                            },
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    if (game.choices.isNotEmpty &&
                        !game.finished &&
                        !game.paused)
                      SafeArea(child: _upgrades()),
                    if (_overlayUp) _bottomShade(context),
                    if (game.paused && !game.finished) _pausePanel(),
                    if (game.finished)
                      SafeArea(bottom: false, child: _result()),
                  ],
                ),
              ),
            ),
          );
  }

  String get _coachHint =>
      _coach == null ||
          widget.presentationAutoplay ||
          controlsLocked ||
          game.finished
      ? ''
      : _coach!.hint(game);

  bool get _waveBannerShown =>
      game.boss == null &&
      (game.waveNoticeTime > 0 || game.bossIncoming) &&
      !widget.presentationAutoplay &&
      !controlsLocked;

  /// v13.1.6: the engine's short combat notices (rear attack, mid-boss,
  /// chick rescued, core open...) were set but never drawn. Notices the
  /// ultimate banner or the boss-clear banner already say stay hidden.
  String get _combatNotice {
    if (game.noticeTime <= 0 ||
        game.pickupNotice.isEmpty ||
        widget.presentationAutoplay ||
        controlsLocked ||
        game.finished ||
        game.resolvingBoss ||
        game.pickupNotice == game.ultimateBanner) {
      return '';
    }
    return game.pickupNotice;
  }

  /// The phone's own strip (gestures or three buttons): the board of a result
  /// runs under it, its buttons stay above.
  double get _phoneBar {
    final bar = MediaQuery.paddingOf(context).bottom;
    return (bar / Dots.cell).ceilToDouble() * Dots.cell;
  }

  bool get _overlayUp => game.finished || game.choices.isNotEmpty;

  /// The dark sheets stop at the safe area; this fills the phone's own strip.
  Widget _bottomShade(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    bottom: 0,
    height: _phoneBar,
    child: ColoredBox(color: ink.withValues(alpha: .94)),
  );

  /// One thing at a time: what just happened, who is coming, what the boss is
  /// up to, or the coach's hint.
  Widget _word() {
    if (game.fork?.stage == ForkStage.wait) {
      return const SkyLine('어느 길로 갈까냥?', key: Key('fork-hint'));
    }
    if (_combatNotice.isNotEmpty) {
      return SkyLine(
        _combatNotice,
        key: const Key('battle-combat-notice'),
        color: Kraft.cheeseLit,
      );
    }
    if (_waveBannerShown) {
      final near = game.bossIncoming;
      return SkyLine(
        game.waveLabel,
        key: const Key('battle-wave-banner'),
        hop: near ? 'boss' : null,
        color: near && (_wall * 3).floor().isEven ? Kraft.tomato : Kraft.tape,
      );
    }
    if (_bossWord.isNotEmpty) {
      return SkyLine(_bossWord, key: const Key('battle-boss-cue'));
    }
    if (_coachHint.isNotEmpty) {
      return SkyLine(_coachHint, key: const Key('battle-coach-hint'));
    }
    return const SizedBox.shrink();
  }

  /// How to hurt this boss: said once its name has crossed, and again when
  /// the answer changes.
  String _bossSaid = '';
  double _bossSaidAt = 0;
  String get _bossWord {
    if (!game.screenMode || game.boss == null || controlsLocked) {
      _bossSaid = '';
      return '';
    }
    if (_bossSaid != game.bossCue) {
      _bossSaidAt = _wall + (_bossSaid.isEmpty ? 1.5 : 0);
      _bossSaid = game.bossCue;
    }
    final since = _wall - _bossSaidAt;
    return since >= 0 && since < 2.6 ? _bossSaid : '';
  }

  Widget _hud() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      BattleHud(
        game: game,
        time: _wall,
        quiet: _intro,
        onPause: game.finished ? null : _pause,
      ),
      IgnorePointer(
        child: Padding(
          // under the washing machine, whose display is the score
          padding: EdgeInsets.fromLTRB(
            12,
            game.giantHunt && game.boss != null ? 250 : 4,
            12,
            4,
          ),
          child: _word(),
        ),
      ),
      if (p.developerMode && widget.developerConfig?.showPerformance == true)
        IgnorePointer(
          child: SkyText(
            message("TEST · {0} FPS · 적 {1} · 탄 {2} · 효과 {3}", [
              _fps.toStringAsFixed(0),
              game.enemies.length,
              game.shots.length,
              game.sparks.length,
            ]),
            key: const Key('developer-performance'),
          ),
        ),
    ],
  );

  Future<void> _chooseUpgrade(String id) async {
    if (_selectedUpgrade != null || !game.choices.any((c) => c.id == id)) {
      return;
    }
    if (game.paused) return;
    _coach?.selected = true;
    setState(() {
      game.chooseUpgrade(id);
      _selectedUpgrade = null;
      _clearInput();
    });
    _focus.requestFocus();
  }

  Widget _upgrades() => CardBox(
    game: game,
    sets: ShipSpriteArt.look,
    onChoose: _chooseUpgrade,
    onReroll: () => setState(game.rerollChoices),
    onLeave: () => setState(() {
      game.leaveStall();
      _clearInput();
    }),
  );

  /// The flight at rest: the cat with its stop sign on a sheet of cardboard,
  /// one big way back and three small ones out.
  Widget _pausePanel() {
    Widget small(String key, String label, String full, VoidCallback onTap) =>
        Expanded(
          child: KraftButton(
            key: Key(key),
            label: label,
            semanticLabel: full,
            height: 56,
            onPressed: audible(onTap, cue: buttonCue(full)),
          ),
        );
    return ColoredBox(
      color: Kraft.dark.withValues(alpha: .72),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 328),
            child: PopIn(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MascotImage(Mascot.pause, size: 112),
                  KraftBox(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          tr('일시정지'),
                          textAlign: TextAlign.center,
                          style: GameType.style(
                            GameType.title,
                            color: Kraft.ink,
                          ),
                        ),
                        gap(8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            DotIcon(
                              game.nightStage ? 'icon-moon' : 'icon-sun',
                              dot: Dots.cell,
                              cells: 9,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                tr(
                                  widget.training
                                      ? '45초 훈련'
                                      : _book != null
                                      ? RoundWords.of(_book!).title
                                      : stages[game.stageIndex].name,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: GameType.style(
                                  GameType.body,
                                  color: Kraft.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Text(
                              _clock(game.elapsed),
                              textAlign: TextAlign.center,
                              style: GameType.style(
                                GameType.body,
                                color: Kraft.soft,
                              ),
                            ),
                          ],
                        ),
                        if (game.deck case final deck?) ...[
                          gap(12),
                          DeckRow(deck),
                        ],
                        gap(16),
                        SizedBox(
                          height: 80,
                          child: CheeseButton(
                            label: '계속 비행',
                            onPressed: audible(_resume),
                          ),
                        ),
                        gap(12),
                        Row(
                          children: [
                            small(
                              'pause-battle-statistics',
                              '통계',
                              '전투 통계',
                              _showStatistics,
                            ),
                            if (_recordsRun) ...[
                              const SizedBox(width: 8),
                              small(
                                'pause-settings',
                                '설정',
                                '조작·음향 설정',
                                () async {
                                  _clearInput();
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          ControlSettingsScreen(profile: p),
                                    ),
                                  );
                                  if (mounted) {
                                    _clearInput();
                                    setState(() {});
                                  }
                                },
                              ),
                            ],
                            const SizedBox(width: 8),
                            small(
                              'pause-return',
                              '귀환',
                              '귀환 · 현재 보상 정산',
                              () => setState(() {
                                game.abandon();
                                _clearInput();
                              }),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool get _campaignComplete =>
      _book == null &&
      game.victory &&
      game.stageIndex == 99 &&
      !widget.training &&
      !widget.challenge;

  /// What this run actually paid, as reward pictures: the churu plus every
  /// campaign bonus the receipt delivered.
  List<GameReward> get _earned {
    var plans = 0, gear = 0, collect = 0;
    for (final (_, r)
        in _campaignReceipt?.entries ?? const <(String, FleetReward)>[]) {
      plans += r.plans;
      gear += r.gearKeys;
      collect += r.collectionKeys;
    }
    final items = GameReward.of(
      FleetReward(
        credits: reward,
        plans: plans,
        gearKeys: gear,
        collectionKeys: collect,
      ),
    );
    if (p.newMemories > 0) {
      items.insert(
        items.isEmpty ? 0 : 1,
        GameReward(
          GameIcons.memories[game.shipIndex.clamp(0, 2)],
          p.newMemories,
          '추억 조각',
        ),
      );
    }
    if (p.lastRescue case final kind? when !widget.training) {
      // the chick the boss had in its sack
      items.add(
        GameReward(
          'assets/art/pets_v14/pet_$kind.webp',
          p.lastRescueCount,
          petNames[kind],
          rarity: 3,
        ),
      );
    }
    if (items.isEmpty) items.add(GameReward(GameIcons.churu, 0, '츄르'));
    return widget.training
        ? items
        : [...items, ...GameReward.parts(widget.profile.lastFinds)];
  }

  /// The end of a flight is a scene (docs/REBUILD_DESIGN.md 13.5 ⑤): the
  /// yard with the things that stayed, and under it, on one board, what was
  /// found and where to go next.
  Widget _result() => _book != null ? _roundResult(_book!) : _houseResult();

  /// The night is over: how far it went counts up over the sleeping house.
  Widget _roundResult(RoundBook book) {
    final score = _score, fresh = score > _bestBefore;
    final words = RoundWords.of(book);
    final prize = book.next;
    final gifts = GameReward.of(_roundGift);
    final bar = _phoneBar;
    final foot = 53 * Dots.cell + 16 + bar;
    return Semantics(
      container: true,
      label: words.score(score),
      child: Stack(
        children: [
          Positioned.fill(
            child: ResultYard(
              key: ValueKey('result-$_runId'),
              stage: game.stageIndex,
              night: game.nightStage,
              hull: game.shipIndex.clamp(0, 2),
              win: true,
              things: const [],
              kept: 0,
              stars: false,
              foot: Dots.snapCell(foot),
              live: _liveMotion && !p.reducedEffects,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 8,
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  key: ValueKey('count-$_runId'),
                  tween: Tween(begin: 0, end: score.toDouble()),
                  duration: Duration(
                    milliseconds: _liveMotion && !p.reducedEffects ? 900 : 0,
                  ),
                  curve: Curves.easeOutCubic,
                  onEnd: () {
                    if (!fresh || !mounted) return;
                    sound.play('level');
                    HapticFeedback.mediumImpact();
                  },
                  builder: (context, v, _) => GameLettering(
                    words.score(v.round()),
                    key: const Key('round-score'),
                    size: 32,
                    colors: const [GameColors.goldLight, GameColors.goldDeep],
                  ),
                ),
                gap(10),
                PopIn(
                  delay: 1000,
                  child: KraftBox(
                    face: Kraft.tape,
                    shade: Kraft.face,
                    ribs: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: AnimatedBuilder(
                      animation: _contest,
                      builder: (context, _) {
                        final place = _contest.table?.place ?? 0;
                        return Column(
                          children: [
                            _said(fresh ? words.fresh : words.best(book.best)),
                            if (place > 0)
                              _said(message('지금 {0}등이다냥!', [place])),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: Dots.snapCell(foot),
            child: KraftBox(
              padding: EdgeInsets.fromLTRB(8, 14, 8, 8 + bar),
              child: Column(
                children: [
                  SizedBox(
                    height: 58,
                    child: Row(
                      children: [
                        const SizedBox(width: 48),
                        Expanded(
                          child: gifts.isEmpty
                              ? Center(
                                  child: _said(
                                    prize == null
                                        ? '선물은 다 받았다냥!'
                                        : words.promise(prize.goal),
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    for (final (i, r) in gifts.indexed) ...[
                                      if (i > 0) const SizedBox(width: 6),
                                      PopIn(
                                        delay: 1200 + i * 140,
                                        child: GameRewardSlot(
                                          r,
                                          size: Dots.snapCell(56) - 1,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                        ),
                        _RoundAction(
                          key: const Key('result-battle-statistics'),
                          label: '전투 통계',
                          image: 'assets/art/ui_v13/icon_stats.webp',
                          onPressed: _showStatistics,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: GameActionButton(
                          key: const Key('round-again'),
                          primary: true,
                          label: '한 번 더!',
                          onPressed: audible(_flyAgain),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _RoundAction(
                        key: const Key('result-return'),
                        label: '돌아가기',
                        image: 'assets/art/ui_v13/icon_home.webp',
                        onPressed: _goHome,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _said(String text) => Text(
    tr(text),
    textAlign: TextAlign.center,
    style: GameType.style(GameType.body, color: Kraft.ink),
  );

  Widget _houseResult() {
    final win = game.victory, night = game.nightStage;
    final kept = game.keepsMask;
    final counts = !widget.training;
    final offer = _adOfferShown;
    final note = p.saveError ?? _adStatus;
    final bar = _phoneBar;
    final foot = Dots.snapCell(
      158 + bar + (offer ? 66.0 : 0) + (note != null ? 24 : 0),
    );
    final earned = _earned;
    final again = win && counts && !night && StarBook.count(kept) < 3;
    return Semantics(
      container: true,
      label: counts && win
          ? message('승리, 별 {0}개', [StarBook.count(kept)])
          : tr(win ? '승리' : '패배'),
      child: Stack(
        children: [
          Positioned.fill(
            child: ResultYard(
              key: ValueKey('result-$_runId'),
              stage: game.stageIndex,
              night: night,
              hull: game.shipIndex.clamp(0, 2),
              win: win,
              things: houseKeeps[game.stageIndex % houseKeeps.length],
              kept: kept,
              stars: counts,
              foot: foot,
              live: _liveMotion && !p.reducedEffects,
              lives: p.lifeLost ? p.livesLeft : null,
              onLife: () {
                sound.play('shield');
                HapticFeedback.mediumImpact();
              },
              onStar: (n) {
                sound.play('star-$n');
                HapticFeedback.lightImpact();
              },
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 8,
            child: Center(
              heightFactor: 1,
              child: Column(
                children: [
                  PopIn(
                    child: GameLettering(
                      widget.training
                          ? '훈련 비행'
                          : _campaignComplete
                          ? '모든 동네 완주!'
                          : !win
                          ? '다음엔 이긴다냥!'
                          : kept == 7
                          ? '몽땅 지켰다냥!'
                          : '집을 지켰다냥!',
                      size: 32,
                      colors: win
                          ? const [GameColors.goldLight, GameColors.goldDeep]
                          : const [GameColors.text, GameColors.textDim],
                    ),
                  ),
                  if (!win && game.lastDamageSource.isNotEmpty) ...[
                    gap(10),
                    PopIn(
                      delay: 300,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: KraftBox(
                          face: Kraft.tape,
                          shade: Kraft.face,
                          ribs: false,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Text(
                            tr(game.damageAdvice),
                            key: const Key('result-advice'),
                            textAlign: TextAlign.center,
                            style: GameType.style(
                              GameType.body,
                              color: Kraft.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: foot,
            child: KraftBox(
              padding: EdgeInsets.fromLTRB(8, 14, 8, 8 + bar),
              child: Column(
                children: [
                  SizedBox(
                    height: 58,
                    child: Row(
                      children: [
                        // the slots stay in the middle while they fit there
                        if (earned.length < 5) const SizedBox(width: 48),
                        Expanded(child: _found(earned)),
                        _RoundAction(
                          key: const Key('result-battle-statistics'),
                          label: '전투 통계',
                          image: 'assets/art/ui_v13/icon_stats.webp',
                          onPressed: _showStatistics,
                        ),
                      ],
                    ),
                  ),
                  if (offer) ...[
                    gap(8),
                    SizedBox(
                      height: 58,
                      child: AdOfferButton(
                        profile: p,
                        offer: AdOffer.runBonus,
                        reward: message('+{0} 츄르', [
                          ShopSystems.runBonus(reward),
                        ]),
                        runId: _runId,
                        runCredits: reward,
                      ),
                    ),
                  ],
                  if (note != null)
                    SizedBox(
                      height: 24,
                      child: Center(
                        child: Text(
                          tr(note),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: GameType.style(
                            GameType.body,
                            color: Kraft.lack,
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  Row(
                    children: [
                      if (again) ...[
                        _RoundAction(
                          key: const Key('result-again'),
                          label: '다시 지키기',
                          icon: Icons.refresh,
                          onPressed: _busy
                              ? null
                              : () {
                                  p.selectStage(game.stageIndex);
                                  _flyAgain();
                                },
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(child: _onward(win, night)),
                      if (!(win && night)) ...[
                        const SizedBox(width: 6),
                        _RoundAction(
                          key: const Key('result-return'),
                          label: '동네로',
                          image: 'assets/art/ui_v13/icon_home.webp',
                          onPressed: _busy ? null : _goHome,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool get _busy => p.commerce?.busy == true;

  void _goHome() {
    if (_returning) return;
    _returning = true;
    Navigator.of(context).pop(false);
  }

  void _flyAgain() {
    if (_recordsRun && _book == null && p.livesLeft == 0) {
      showNap(context, p);
      return;
    }
    sound.play('click');
    // v12.17: the next house's street and map load before it flies (was a
    // blank sky)
    setState(() {
      _newGame();
      _artLoading = true;
    });
    _loadArt();
    _focus.requestFocus();
  }

  /// The one big action. A won night leads home: the next house is by day.
  Widget _onward(bool win, bool night) {
    final home = win && night && !widget.training;
    return GameActionButton(
      key: home ? const Key('result-return') : null,
      primary: true,
      onPressed: audible(
        _busy
            ? null
            : home
            ? _goHome
            : _flyAgain,
      ),
      label: home
          ? '동네로'
          : widget.training
          ? '다시 출격'
          : _campaignComplete
          ? '다음 회차'
          : win
          ? '다음 집으로'
          : '다시 지키기',
    );
  }

  /// What the flight brought, as pictures; a tap opens the receipt.
  Widget _found(List<GameReward> earned) {
    if (widget.training) {
      return Center(
        key: const Key('result-reward'),
        child: Text(
          tr('훈련 보상 없음'),
          textAlign: TextAlign.center,
          style: GameType.style(GameType.body, color: Kraft.ink),
        ),
      );
    }
    final wait = game.victory && _liveMotion
        ? (ResultScene.finish(game.keepsMask) * 1000).round()
        : 200;
    final receipt = _campaignReceipt;
    return Semantics(
      button: receipt != null,
      child: GestureDetector(
        key: const Key('result-rewards'),
        behavior: HitTestBehavior.opaque,
        onTap: receipt == null
            ? null
            : audible(() => showCampaignRewardReceipt(context, receipt)),
        child: LayoutBuilder(
          builder: (context, box) {
            final n = earned.length, space = n > 4 ? 2 * Dots.dot : 6.0;
            final size = Dots.snapCell(
              math.min(56, (box.maxWidth - 4 - space * (n - 1)) / n) - 1,
            );
            return Row(
              key: const Key('result-reward'),
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < n; i++) ...[
                  if (i > 0) SizedBox(width: space),
                  PopIn(
                    delay: wait + i * 140,
                    child: GameRewardSlot(earned[i], size: size),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A small way out beside the big one: only its picture; the label is read
/// out.
class _RoundAction extends StatelessWidget {
  const _RoundAction({
    super.key,
    required this.label,
    this.image,
    this.icon,
    required this.onPressed,
  });
  final String label;
  final String? image;
  final IconData? icon;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: tr(label),
      excludeSemantics: true,
      onTap: audible(onPressed, cue: buttonCue(label)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: audible(onPressed, cue: buttonCue(label)),
        child: Opacity(
          opacity: onPressed == null ? .5 : 1,
          child: SizedBox(
            width: 56,
            child: KitRound(
              size: 56,
              child: image != null
                  ? GameIconImage(image!, size: 34)
                  : RasterIcon(icon!, size: 32),
            ),
          ),
        ),
      ),
    );
  }
}

String _clock(double seconds) {
  final v = seconds.floor();
  return '${(v ~/ 60).toString().padLeft(2, '0')}:${(v % 60).toString().padLeft(2, '0')}';
}

/// More courses of the roof at the foot of the street, for the strip under
/// the phone's own bar.
class EavesPainter extends CustomPainter {
  const EavesPainter({required this.night, required this.pan});
  final bool night;

  /// How far the street is pushed aside, in field pixels.
  final double pan;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    c.save();
    c.clipRect(Offset.zero & size);
    c.drawRect(Offset.zero & size, Paint()..color = Kraft.dark);
    // the picture is a 4-dot ridge over two courses of 4; each one drawn
    // hides the ridge of the one below it
    final rows = (size.height / (8 * Dots.cell)).ceil();
    for (var i = rows - 1; i >= 0; i--) {
      PixelStage.sprite(
        c,
        night ? 'eaves-night' : 'eaves-day',
        Offset(
          size.width / 2 - pan * size.width / 420,
          (i * 8 - 4 + 6) * Dots.cell,
        ),
        scale: 2,
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(EavesPainter old) => old.night != night || old.pan != pan;
}
