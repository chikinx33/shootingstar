import 'dart:math' as math;
import 'dart:convert';

import '../game/engine.dart';
import 'flight_record.dart';

import 'package:flutter/foundation.dart';

import 'cat_gear.dart';
import 'chick_nest.dart';
import 'cat_tower.dart';
import 'part_kit.dart';
import 'day_favors.dart';
import 'old_debts.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'content.dart';
import 'run_rewards.dart';
import 'cloud_sync.dart';
import '../services/commerce_controller.dart';
import 'content_systems.dart';
import 'campaign_rewards.dart';
import 'fleet_journal.dart';
import 'shop_ledger.dart';
import 'boss_gear.dart';
import 'content_catalog.dart';
import 'control_preferences.dart';
import 'aircraft_assembly.dart';
import 'ship_modules.dart';
import 'cat_memories.dart';
import 'nine_lives.dart';
import 'round_book.dart';
import 'star_book.dart';

part 'module_profile.dart';
part 'developer_profile.dart';

class Profile extends ChangeNotifier with ContentSystems, ShopSystems {
  @override
  void contentChanged() {
    _syncAssemblyPets();
    _changed();
  }

  Profile._(this._prefs, {this.developerMode = false});
  @override
  final bool developerMode;
  static const developerStorageKey = 'shootingstar.developer.v1';
  Profile? developerSession, _developerOwner;
  bool _developerClosed = false;
  Map<String, dynamic> developerSettings = {};
  void _notifySessionChange() {
    if (!_disposed) notifyListeners();
  }

  /// Detached, memory-only copy. Never attach CloudSync to this profile.
  static Profile developerCopy(Profile source) {
    final copy = Profile._(null, developerMode: true)
      .._restore(jsonDecode(jsonEncode(source.exportProgress())));
    copy._unlockDeveloperContent();
    return copy;
  }

  /// Isolated animation rehearsal. No preferences, cloud client or developer
  /// owner is attached; successful demo transactions cannot persist anywhere.
  static Profile presentationCopy(Profile source) => Profile._(null)
    .._restore(jsonDecode(jsonEncode(source.exportProgress())))
    .._presentationOnly = true;

  bool _presentationOnly = false;
  final List<FlightRecord> _flightRecords = [];
  List<FlightRecord> get flightHistory => List.unmodifiable(_flightRecords);
  void recordFlight(String runId, GameEngine game) {
    if (developerMode ||
        _presentationOnly ||
        game.training ||
        !game.finished ||
        game.elapsed < 5 ||
        _processedRunIds.contains(runId) ||
        _flightRecords.any((r) => r.id == runId)) {
      return;
    }
    _flightRecords.insert(
      0,
      FlightRecord(
        id: runId,
        stage: game.stageIndex,
        loop: game.campaignLoop,
        armament: game.armament,
        level: game.level,
        kills: game.kills,
        seconds: game.elapsed.floor(),
        bosses: game.bossesDefeated,
        victory: game.victory,
        defeated: game.hp <= 0,
        cause: game.lastDamageSource,
        savedAt: DateTime.now().toUtc(),
        damage: game.damageByWeapon,
      ),
    );
    if (_flightRecords.length > 8) {
      _flightRecords.removeRange(8, _flightRecords.length);
    }
  }

  CloudSync? online;
  CommerceController? commerce;
  int _verifiedAdCredits = 0;
  ControlPreferences controls = const ControlPreferences();
  bool restoringBackup = false;
  bool get canExportProgressBackup => !developerMode && !_presentationOnly;
  static const manualBackupKey = '$storageKey.beforeManualRestore';

  static Map<String, dynamic> normalizeBackupProgress(
    Map<String, dynamic> value,
  ) {
    final copy = Profile._(null).._restore(value);
    copy.guildToken = '';
    copy.guildNickname = '';
    copy.guildReports.clear();
    copy._verifiedAdCredits = 0;
    return copy.exportProgress();
  }

  /// Normal play with device storage (not developer or presentation mode):
  /// runs are recorded and progress can be restored.
  bool get persistsProgress =>
      !developerMode && !_presentationOnly && _prefs != null;

  String? get backupRestoreBlock {
    if (!persistsProgress) return '일반 진행의 저장소를 사용할 수 있어야 복원할 수 있습니다.';
    if (online != null &&
        (!online!.ready ||
            online!.signedIn ||
            online!.boundId.isNotEmpty ||
            online!.busy ||
            online!.inBattle ||
            online!.conflict != null)) {
      return '계정 진행을 보호하기 위해 연결·동기화를 마치고 로그아웃한 게스트 상태에서 복원하세요.';
    }
    if (restoringBackup) return '진행 복원이 끝날 때까지 기다려 주세요.';
    return null;
  }

  Map<String, dynamic>? previousManualBackup() {
    final value = _prefs?.getString(manualBackupKey);
    try {
      final decoded = value == null ? null : jsonDecode(value);
      return decoded is Map<String, dynamic>
          ? normalizeBackupProgress(decoded)
          : null;
    } catch (_) {
      return null;
    }
  }

  /// Persist before changing live state. The previous snapshot is retained and
  /// a failed write leaves both the live profile and current saved game intact.
  Future<void> restoreGuestBackup(Map<String, dynamic> progress) async {
    final blocked = backupRestoreBlock;
    if (blocked != null) throw StateError(blocked);
    restoringBackup = true;
    String? previous;
    bool attemptedWrite = false;
    try {
      await _pendingSave;
      final original = jsonEncode(_snapshot(includeLocal: true));
      previous = original;
      final next = normalizeBackupProgress(progress);
      if (!await _prefs!.setString(manualBackupKey, original)) {
        throw StateError('현재 진행을 안전하게 보관하지 못해 복원을 중단했습니다.');
      }
      // Account/session changes or local edits during the first disk write
      // invalidate this operation. Never replace a moving target.
      restoringBackup = false;
      final moved =
          backupRestoreBlock != null ||
          original != jsonEncode(_snapshot(includeLocal: true));
      restoringBackup = true;
      if (moved) throw StateError('현재 진행이 바뀌었습니다. 다시 확인해 주세요.');
      attemptedWrite = true;
      if (!await _prefs.setString(storageKey, jsonEncode(next))) {
        throw StateError('기기 저장에 실패해 복원을 중단했습니다.');
      }
      _flightRecords.clear();
      claimedMissions.clear();
      clearedChallenges.clear();
      _processedRunIds.clear();
      equippedTech.clear();
      assistingPets.clear();
      _restore(next);
      saveError = null;
      _notifySessionChange();
    } catch (_) {
      if (attemptedWrite && previous != null) {
        // Legacy SharedPreferences updates its cache before the platform
        // result. Restore that cache and attempt the original disk write too.
        try {
          await _prefs!.setString(storageKey, previous);
        } catch (_) {
          /* previous snapshot remains separately stored */
        }
        saveError =
            '복원 저장에 실패했습니다. 현재 진행을 유지하며 복원 전 백업을 보관했습니다. 기기 저장 공간을 확인하세요.';
      }
      rethrow;
    } finally {
      restoringBackup = false;
    }
  }

  void updateControls(ControlPreferences value) {
    controls = ControlPreferences.restore(value.toJson());
    _changed();
  }

  void rebindVerifiedAdCredits() => _verifiedAdCredits = 0;

  /// Only CloudSync calls this after an authenticated server save. This is an
  /// application counter for free credits, never evidence of paid ownership.
  void acceptVerifiedAdCredits(int total) {
    if (developerMode || _presentationOnly || total <= _verifiedAdCredits) {
      return;
    }
    credits = (credits + total - _verifiedAdCredits).clamp(0, 9999999);
    _verifiedAdCredits = total;
  }

  static Map<String, dynamic> freshProgress() => Profile._(null)._snapshot();
  Map<String, dynamic> exportProgress() {
    final value = _snapshot();
    (value['content'] as Map).remove('guildToken');
    return value;
  }

  Future<void> replaceProgress(
    Map<String, dynamic> value, {
    bool preserveFlightHistory = false,
  }) async {
    if (!preserveFlightHistory) _flightRecords.clear();
    claimedMissions.clear();
    clearedChallenges.clear();
    _processedRunIds.clear();
    equippedTech.clear();
    assistingPets.clear();
    final normalized = Profile._(null).._restore(value);
    _restore(normalized._snapshot());
    await save();
  }

  static const storageKey = 'shootingstar.profile.v1';
  final SharedPreferences? _prefs;
  final Set<String> _processedRunIds = {};
  Future<void> _pendingSave = Future<void>.value();
  bool _disposed = false;
  @override
  int get credits => developerMode ? 1000000 : _credits;
  @override
  set credits(int value) {
    if (!developerMode) _credits = value;
  }

  int _credits = 150;
  int selectedShip = 0, selectedStage = 0, equipment = 0;

  /// Lifetime tallies nothing else keeps.
  int bossesBeaten = 0, merges = 0;

  /// 오늘의 부탁, and whose letters were opened.
  DayFavors favors = DayFavors();
  Set<int> openedLetters = {};

  /// 새벽 세 시, open once five houses are safe.
  RoundBook hours = RoundBook.hours();
  bool get hoursOpen => clearedStages.length >= 5;

  /// 거대 보스 소동, once eight houses are safe, on Saturday and Sunday.
  RoundBook giant = RoundBook.giant();
  bool giantOpen(DateTime now) =>
      clearedStages.length >= 8 && RoundBook.weekend(now);

  /// This week's page of [book], a new one if the week has turned.
  RoundBook page(RoundBook book) {
    refreshContentClock(DateTime.now());
    book.turn(
      RoundBook.roundOf(
        DateTime.fromMillisecondsSinceEpoch(lastClock, isUtc: true),
      ),
    );
    return book;
  }

  /// A flight of [book]'s round is over. It costs no life and guards no
  /// house; what it pays is what its own page still promised.
  FleetReward finishRound(
    RoundBook book, {
    required String runId,
    required String round,
    required int score,
    required int seconds,
    required int kills,
    int pounces = 0,
    int bats = 0,
  }) {
    lifeLost = false;
    newStars = newMemories = 0;
    lastFinds = const [];
    lastCampaignReward = null;
    if (_processedRunIds.contains(runId)) return const FleetReward();
    _processedRunIds.add(runId);
    if (_processedRunIds.length > 100) {
      _processedRunIds.remove(_processedRunIds.first);
    }
    totalKills += kills.clamp(0, 100000);
    _favor(Favor.chase, kills);
    _favor(Favor.pounce, pounces);
    _favor(Favor.yarn, bats);
    var churu = 0, plans = 0, keys = 0;
    // a flight that ran past Monday belongs to the week it began in
    if (page(book).round == round) {
      for (final p in book.add(score, seconds: seconds, hull: selectedShip)) {
        churu += p.gift.credits;
        plans += p.gift.plans;
        keys += p.gift.gearKeys;
      }
    }
    final got = _deliverCampaignReward(
      FleetReward(credits: churu, plans: plans, gearKeys: keys),
    );
    _changed();
    return got;
  }

  /// The board stands in the town from the first guarded house on.
  bool get favorsOpen => clearedStages.isNotEmpty;

  @override
  bool refreshContentClock(DateTime now) {
    final changed = super.refreshContentClock(now);
    if (favors.day == dayKey) return changed;
    final before = favors.day;
    final owed = favors.advance(
      dayKey,
      night: clearedStages.isNotEmpty,
      merge: _kit.nextMerge != null,
    );
    if (owed != null) {
      mail.add(
        RewardMail(
          'favors-$before',
          '부탁 게시판',
          line: '어제는 고마웠다냥!',
          credits: owed.credits,
          plans: owed.plans,
          gearKeys: owed.gearKeys,
        ),
      );
    }
    return true;
  }

  void _favor(Favor what, [int n = 1]) => favors.count(what, n);

  @override
  bool claimPatrol(DateTime now) {
    if (!super.claimPatrol(now)) return false;
    _favor(Favor.turf);
    _changed();
    return true;
  }

  bool takeFavors() {
    refreshContentClock(DateTime.now());
    final gift = favors.pay();
    if (gift == null) return false;
    _deliverCampaignReward(gift);
    _changed();
    return true;
  }

  /// Unopened letters: what was sent, newest first, then the neighbours'.
  Iterable<RewardMail> get letters sync* {
    yield* mail.reversed.where((m) => !m.claimed);
    for (final l in houseLetters) {
      if (!clearedStages.contains(l.stage) || openedLetters.contains(l.stage)) {
        continue;
      }
      yield RewardMail(
        'house-${l.stage}',
        l.from,
        line: l.line,
        credits: l.gift.credits,
        plans: l.gift.plans,
        gearKeys: l.gift.gearKeys,
      );
    }
  }

  bool openMail(Iterable<String> ids) {
    final opened = [
      for (final m in letters)
        if (ids.contains(m.id)) m,
    ];
    for (final m in opened) {
      if (mail.contains(m)) {
        m.claimed = true;
      } else {
        openedLetters.add(int.parse(m.id.substring(6)));
      }
      _deliverCampaignReward(m.gift);
    }
    if (opened.isEmpty) return false;
    _changed();
    return true;
  }

  /// The guardian cats' prologue was shown (first launch only).
  bool prologueSeen = false;

  void markPrologueSeen() {
    if (prologueSeen) return;
    prologueSeen = true;
    _changed();
  }

  /// Parts and places (docs/REBUILD_DESIGN.md, 11.1); read through [kit].
  PartKit _kit = PartKit.starter();

  /// The parts and the places that hold them. Equipment handed out by older
  /// rewards becomes parts the moment anybody looks.
  @override
  PartKit get kit {
    final kit = _kit;
    for (final gear in inventory) {
      if (gear.id <= kit.seen) continue;
      kit.seen = gear.id;
      if (gear.spec >= legacyModulePartIds.length) continue;
      kit.give(
        KitKind.ofPart(legacyModulePartIds[gear.spec])!,
        gear.rank.clamp(0, 3),
      );
    }
    return kit;
  }

  /// One-time messages about save changes (v12.11 slot rework), shown once
  /// in the lobby and then dropped; never saved.
  final List<String> updateNotices = [];
  void addUpdateNotice(String text) => updateNotices.add(text);

  /// The parts the last flight brought home (result screen).
  List<KitPiece> lastFinds = const [];

  AircraftAssembly _assembly = AircraftAssembly.initial(0);
  AircraftAssembly get aircraftAssembly {
    return AircraftAssembly(hull: selectedShip, modules: moduleLoadout);
  }

  Map<String, int> get aircraftSupportLevels => {
    for (final id in aircraftAssembly.parts.values.where(
      (id) => AircraftAssembly.petKind(id) >= 0,
    ))
      id: petLevels[AircraftAssembly.petKind(id)],
  };
  void _syncAssemblyPets() {
    final desired = {
      activePet,
      ...assistingPets,
    }.where((i) => i >= 0 && i < 3 && petLevels[i] > 0).toSet();
    final actual = _assembly.parts.entries
        .where((e) => supportMounts.contains(e.key))
        .map((e) => AircraftAssembly.petKind(e.value))
        .toSet();
    if (setEquals(desired, actual)) return;
    final next = Map<AircraftMount, String>.of(_assembly.parts);
    next.removeWhere(
      (m, id) =>
          supportMounts.contains(m) &&
          !desired.contains(AircraftAssembly.petKind(id)),
    );
    for (final id in desired) {
      if (next.values.contains(AircraftAssembly.petParts[id])) continue;
      final free = supportMounts.where((m) => !next.containsKey(m));
      if (free.isNotEmpty) next[free.first] = AircraftAssembly.petParts[id];
    }
    _assembly = AircraftAssembly(hull: selectedShip, parts: next);
  }

  bool setAircraftAssembly(AircraftAssembly value) {
    if (value.modules != null) {
      if (!unlockedShips.contains(value.hull)) return false;
      selectedShip = value.hull;
      _changed();
      return true;
    }
    if (!unlockedShips.contains(value.hull) ||
        !value.parts.containsKey(AircraftMount.main))
      return false;
    final pets = value.parts.entries
        .where((e) => supportMounts.contains(e.key))
        .map((e) => AircraftAssembly.petKind(e.value))
        .toList();
    if (pets.any((i) => i < 0 || i >= 3 || petLevels[i] <= 0)) return false;
    selectedShip = value.hull;
    _assembly = value;
    activePet = pets.contains(activePet)
        ? activePet
        : pets.isEmpty
        ? -1
        : pets.first;
    assistingPets = pets.where((i) => i != activePet).toSet();
    _changed();
    return true;
  }

  int attackLevel = 0, hullLevel = 0, magnetLevel = 0;
  Set<int> unlockedShips = {0}, clearedStages = {};
  int campaignLoop = 0, pilotLevel = 0, pilotXp = 0;
  int selectedArmament = 0, selectedPilot = 0;
  CampaignRewardBook campaignRewards = CampaignRewardBook();
  CampaignRewardReceipt? lastCampaignReward;
  StarBook stars = StarBook();
  CatMemories memories = CatMemories();
  NineLives lives = NineLives.restore(
    null,
    DateTime.now().toUtc().millisecondsSinceEpoch,
  );

  /// The clock the lives run by: setting the device back gains nothing.
  int get lifeClock =>
      math.max(lastClock, DateTime.now().toUtc().millisecondsSinceEpoch);

  int get livesLeft => lives.count(lifeClock);

  /// What the last flight did to them, and the memories it brought.
  bool lifeLost = false;
  int newMemories = 0;

  /// A paw print on [cat]'s page, for its memories.
  bool stampCat(int cat) {
    if (!unlockedShips.contains(cat) || !memories.stamp(cat)) return false;
    _changed();
    return true;
  }

  /// Every guarded house adds a churu an hour, one with all three stars two.
  @override
  int get territoryIncome =>
      super.territoryIncome +
      clearedStages.length +
      clearedStages.where((stage) => stars.of(stage) == 3).length;

  /// Stars the last flight won on top of the house's best.
  int newStars = 0;
  BossGearBook bossGear = BossGearBook();
  Set<int> cycleClears = {};
  Set<int> get activeClears => campaignLoop == 0 ? clearedStages : cycleClears;
  int get pilotXpNeeded => 120 + pilotLevel * 40;

  void selectPilot(int id) {
    if (id >= 0 && id < pilots.length) {
      selectedPilot = id;
      _changed();
    }
  }

  /// [soundEnabled]/[volume] are the sound effects; background music has
  /// its own switch and level (v12.8).
  bool onboarded = false, reducedEffects = false, soundEnabled = true;
  bool musicEnabled = true;
  double volume = .5, musicVolume = .5;
  int runs = 0, bestKills = 0;
  int totalKills = 0;
  @override
  int get blueprints => developerMode ? 100000 : _blueprints;
  @override
  set blueprints(int value) {
    if (!developerMode) _blueprints = value;
  }

  int _blueprints = 0;
  Set<int> claimedMissions = {}, clearedChallenges = {};
  static const gearNames = ['주무장', '조준 센서', '출력 코어', '선체 장갑', '보호 벨트', '추진 장치'];
  static const rankNames = ['일반', '우수', '희귀', '엘리트', '에픽', '전설'];

  String? saveError;

  static Future<Profile> load({
    @visibleForTesting Future<SharedPreferences> Function()? preferencesLoader,
  }) async {
    SharedPreferences? prefs;
    try {
      prefs = await (preferencesLoader ?? SharedPreferences.getInstance)();
    } catch (_) {
      return Profile._(null)
        ..saveError = '저장소를 사용할 수 없습니다. 이번 진행은 앱을 종료하면 사라집니다.';
    }
    final raw = prefs.getString(storageKey);
    if (raw == null) {
      return Profile._(prefs)..refreshContentClock(DateTime.now());
    }
    try {
      final profile = await _read(prefs, raw);
      await _keepCopy(prefs, raw);
      return profile;
    } catch (_) {
      // Never write over a save that could not be read: the original is put
      // aside first, then the newest copy that still opens takes its place.
      try {
        await prefs.setString(brokenKey, raw);
      } catch (_) {}
      for (final key in copyKeys) {
        final copy = prefs.getString(key);
        if (copy == null) continue;
        try {
          final profile = await _read(prefs, copy);
          profile.recovered = true;
          profile.updateNotices.add(recoveredNotice);
          await profile.save();
          return profile;
        } catch (_) {}
      }
      return Profile._(prefs)
        ..recovered = true
        ..saveError = '저장 데이터를 읽지 못해 기본 상태로 시작합니다.'
        ..refreshContentClock(DateTime.now());
    }
  }

  /// The unreadable original, kept for support, and the last two saves that
  /// opened: the newest one, and one from an earlier day.
  static const recoveredNotice = '저장이 깨져 얼마 전 기록으로 되돌렸다냥!';
  static const brokenKey = '$storageKey.broken';
  static const copyKeys = ['$storageKey.copy', '$storageKey.copyBefore'];

  /// This launch did not open its own save: a copy or a fresh start took its
  /// place, so a cloud save must be offered, never overwritten.
  bool recovered = false;

  static Future<void> _keepCopy(SharedPreferences prefs, String raw) async {
    try {
      final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);
      const dayKey = '$storageKey.copyDay';
      final last = prefs.getString(copyKeys[0]);
      if (last != null && prefs.getString(dayKey) != today) {
        await prefs.setString(copyKeys[1], last);
      }
      await prefs.setString(copyKeys[0], raw);
      await prefs.setString(dayKey, today);
    } catch (_) {
      // No room for a copy: the save itself is what counts.
    }
  }

  /// Opens one stored save; throws if it is not a whole one.
  static Future<Profile> _read(SharedPreferences prefs, String raw) async {
    final profile = Profile._(prefs);
    bool migrated = false;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid profile');
    }
    profile._restore(decoded);
    // Saves write 'legacyAircraft'; only a save with neither that nor
    // 'moduleFleet' is from before the modular aircraft. One-time slot
    // refunds (updateNotices) are written back too.
    if (profile.updateNotices.isNotEmpty) migrated = true;
    if (decoded['aircraft'] == null &&
        decoded['moduleFleet'] == null &&
        decoded['kit'] == null) {
      final backupKey = '$storageKey.beforeModularAircraft';
      if (!prefs.containsKey(backupKey)) await prefs.setString(backupKey, raw);
      migrated = true;
    }
    if (decoded['_flights'] is List) {
      for (final raw in (decoded['_flights'] as List).take(8)) {
        final entry = FlightRecord.restore(raw);
        if (entry != null &&
            !profile._flightRecords.any((r) => r.id == entry.id)) {
          profile._flightRecords.add(entry);
        }
      }
    }
    if (decoded['armamentProgressionVersion'] != 1) {
      final backupKey = '$storageKey.beforeArmamentProgression';
      if (!prefs.containsKey(backupKey)) {
        await prefs.setString(backupKey, raw);
      }
      migrated = true;
    }
    final content = decoded['content'];
    if (content is! Map || content['advancedProgressionVersion'] != 1) {
      final backupKey = '$storageKey.beforeAdvancedProgression';
      if (!prefs.containsKey(backupKey)) {
        await prefs.setString(backupKey, raw);
      }
      migrated = true;
    }
    if (decoded['kit'] == null) {
      final backupKey = '$storageKey.beforePartKit';
      if (!prefs.containsKey(backupKey)) {
        await prefs.setString(backupKey, raw);
      }
      migrated = true;
    }
    if (decoded['campaignVersion'] != 1) {
      final backupKey = '$storageKey.beforeCampaign';
      if (!prefs.containsKey(backupKey)) {
        await prefs.setString(backupKey, raw);
      }
      migrated = true;
    }
    profile.refreshContentClock(DateTime.now());
    if (migrated) await profile.save();
    return profile;
  }

  static int _integer(dynamic value, int fallback, int maximum) =>
      value is num && value.isFinite
      ? value.toInt().clamp(0, maximum)
      : fallback;
  void _restore(Map<String, dynamic> data) {
    restoreContent(data);
    totalKills = _integer(data['totalKills'], 0, 9999999);
    blueprints = _integer(data['blueprints'], 0, 999999);
    for (final id
        in (data['claimedMissions'] is List
            ? data['claimedMissions'] as List
            : [])) {
      if (id is int && id >= 0 && id < 4) claimedMissions.add(id);
    }
    for (final id
        in (data['clearedChallenges'] is List
            ? data['clearedChallenges'] as List
            : [])) {
      if (id is int && id >= 0 && id < stages.length) clearedChallenges.add(id);
    }
    final processedIds = data['processedRunIds'];
    if (processedIds is List) {
      final validIds = processedIds
          .whereType<String>()
          .where((id) => id.isNotEmpty && id.length <= 200)
          .toSet()
          .toList();
      _processedRunIds.addAll(
        validIds.skip(validIds.length > 100 ? validIds.length - 100 : 0),
      );
    }
    credits = _integer(data['credits'], 150, 9999999);
    _verifiedAdCredits = _integer(data['verifiedAdCredits'], 0, 1000000000);
    attackLevel = _integer(data['attackLevel'], 0, maxUpgradeLevel);
    hullLevel = _integer(data['hullLevel'], 0, maxUpgradeLevel);
    magnetLevel = _integer(data['magnetLevel'], 0, maxUpgradeLevel);
    runs = _integer(data['runs'], 0, 9999999);
    bestKills = _integer(data['bestKills'], 0, 9999999);
    Set<int> validSet(dynamic value, int length) => value is List
        ? value.whereType<int>().where((v) => v >= 0 && v < length).toSet()
        : <int>{};
    unlockedShips = validSet(data['unlockedShips'], ships.length)..add(0);
    clearedStages = validSet(data['clearedStages'], stages.length);
    if (clearedStages.contains(0)) starterTechUnlocked = true;
    selectedShip = _integer(data['selectedShip'], 0, ships.length - 1);
    if (!unlockedShips.contains(selectedShip)) selectedShip = 0;
    try {
      _assembly = AircraftAssembly.decode(
        data['legacyAircraft'] ?? data['aircraft'],
        hull: selectedShip,
      );
      final sanitized = Map<AircraftMount, String>.of(_assembly.parts);
      sanitized[AircraftMount.main] = 'cannon';
      sanitized.removeWhere(
        (m, id) =>
            supportMounts.contains(m) &&
            petLevels[AircraftAssembly.petKind(id)] <= 0,
      );
      _assembly = AircraftAssembly(hull: selectedShip, parts: sanitized);
      final pets = sanitized.entries
          .where((e) => supportMounts.contains(e.key))
          .map((e) => AircraftAssembly.petKind(e.value))
          .toList();
      activePet = pets.contains(activePet)
          ? activePet
          : pets.isEmpty
          ? -1
          : pets.first;
      assistingPets = pets.where((i) => i != activePet).toSet();
    } catch (_) {
      _assembly = AircraftAssembly.initial(
        selectedShip,
        pets: {
          activePet,
          ...assistingPets,
        }.where((i) => i >= 0 && i < 3 && petLevels[i] > 0),
      );
    }
    selectedStage = _integer(data['selectedStage'], 0, stages.length - 1);
    campaignLoop = _integer(data['campaignLoop'], 0, 9999);
    pilotLevel = _integer(data['pilotLevel'], 0, 200);
    pilotXp = _integer(data['pilotXp'], 0, 100000);
    selectedArmament = _integer(
      data['selectedArmament'],
      0,
      armaments.length - 1,
    );
    // v12.17: the old main-gun collection ('armamentCollection') is ignored
    selectedPilot = _integer(data['selectedPilot'], 0, pilots.length - 1);
    campaignRewards = CampaignRewardBook.restore(data['campaignRewards']);
    bossGear = BossGearBook.restore(data['bossGear']);
    lastCampaignReward = null;
    if (data['campaignVersion'] != 1) {
      // Old IDs 0/1/2 were whole worlds; preserve their completed content.
      final legacy = clearedStages.where((i) => i < 3).toList();
      clearedStages = {
        for (final world in legacy)
          for (int n = 0; n < 10; n++) world * 10 + n,
      };
      selectedStage = (selectedStage.clamp(0, 2)) * 10;
      final oldChallenges = clearedChallenges.where((i) => i < 3).toList();
      clearedChallenges.clear();
      clearedChallenges.addAll(oldChallenges.map((i) => i * 10 + 9));
    }
    cycleClears = data['cycleClears'] is List
        ? validSet(data['cycleClears'], 100)
        : {...clearedStages};
    stars = StarBook.restore(data['stars'], clearedStages, clearedChallenges);
    memories = CatMemories.restore(data['memories']);
    if (data['memories'] == null) {
      // v15.13: the cat's old level comes back as memories of its flights
      memories.add(selectedShip, math.min(pilotLevel, CatMemories.whole));
    }
    lives = NineLives.restore(data['lives'], lifeClock);
    if (!canStage(selectedStage)) selectedStage = 0;
    _night = data['nightSortie'] == true;
    equipment = _integer(data['equipment'], 0, equipmentOptions.length - 1);
    onboarded = data['onboarded'] == true;
    reducedEffects = data['reducedEffects'] == true;
    soundEnabled = data['soundEnabled'] is bool
        ? data['soundEnabled'] as bool
        : true;
    final savedVolume = data['volume'];
    volume = savedVolume is num && savedVolume.isFinite
        ? savedVolume.toDouble().clamp(0, 1)
        : .5;
    // saves from before v12.8 had one switch: music starts the same
    musicEnabled = data['musicEnabled'] is bool
        ? data['musicEnabled'] as bool
        : soundEnabled;
    final savedMusic = data['musicVolume'];
    musicVolume = savedMusic is num && savedMusic.isFinite
        ? savedMusic.toDouble().clamp(0, 1)
        : volume;
    controls = ControlPreferences.restore(data['controls']);
    prologueSeen = data['prologueSeen'] == true;
    final tallies = data['quests'];
    int tally(String key) =>
        _integer(tallies is Map ? tallies[key] : null, 0, 9999999);
    bossesBeaten = tally('bosses');
    merges = tally('gearUpgrades');
    _kit = PartKit.restore(data['kit']) ?? _kitFromOld(data);
    favors = DayFavors.restore(data['favors']);
    openedLetters = validSet(data['openedLetters'], 100);
    hours = RoundBook.hours()..restore(data['smallHours']);
    giant = RoundBook.giant()..restore(data['giant']);
    if (data['favors'] == null) {
      final owed = oldDebts(data);
      if (owed.summary.isNotEmpty) {
        mail.add(
          RewardMail(
            'old-debts',
            '모모 대장',
            line: '밀린 선물이다냥.\n한 번에 보낸다냥!',
            credits: owed.credits,
            plans: owed.plans,
            gearKeys: owed.gearKeys,
          ),
        );
      }
    }
    // the chicks are not fed any more: what was left of their food
    if (data['content'] case {'petLevels': _, 'petFood': final int food}
        when food > 0) {
      mail.add(
        RewardMail(
          'old-feed',
          '모모 대장',
          line: '병아리들이 다 컸다냥.\n남은 먹이는 츄르로 바꿨다냥!',
          credits: food.clamp(0, 99999),
        ),
      );
    }
  }

  Map<String, dynamic> _snapshot({bool includeLocal = false}) => {
    if (includeLocal && _flightRecords.isNotEmpty)
      '_flights': _flightRecords.map((r) => r.toJson()).toList(),
    'version': 4,
    'campaignVersion': 1,
    'campaignLoop': campaignLoop,
    'cycleClears': cycleClears.toList()..sort(),
    'pilotLevel': pilotLevel,
    'pilotXp': pilotXp,
    'selectedArmament': selectedArmament,
    'armamentProgressionVersion': 1,
    'campaignRewardsVersion': 1,
    'campaignRewards': campaignRewards.toJson(),
    'stars': stars.toJson(),
    'memories': memories.toJson(),
    'lives': lives.toJson(),
    'bossGearVersion': 1,
    'bossGear': bossGear.toJson(),
    'selectedPilot': selectedPilot,
    'content': contentSnapshot(),
    'gearRanks': gearRanks,
    'gearLevels': gearLevels,
    'gearCopies': gearCopies,
    'totalKills': totalKills,
    'blueprints': blueprints,
    'claimedMissions': claimedMissions.toList(),
    'clearedChallenges': clearedChallenges.toList(),
    'credits': credits,
    'verifiedAdCredits': _verifiedAdCredits,
    'selectedShip': selectedShip,
    'legacyAircraft': _assembly.toJson(),
    'kit': kit.toJson(),
    'prologueSeen': prologueSeen,
    'quests': {'bosses': bossesBeaten, 'gearUpgrades': merges},
    'favors': favors.toJson(),
    'openedLetters': openedLetters.toList()..sort(),
    'smallHours': hours.toJson(),
    'giant': giant.toJson(),
    'selectedStage': selectedStage,
    'nightSortie': nightSortie,
    'equipment': equipment,
    'attackLevel': attackLevel,
    'hullLevel': hullLevel,
    'magnetLevel': magnetLevel,
    'unlockedShips': unlockedShips.toList()..sort(),
    'clearedStages': clearedStages.toList()..sort(),
    'onboarded': onboarded,
    'reducedEffects': reducedEffects,
    'soundEnabled': soundEnabled,
    'volume': volume,
    'musicEnabled': musicEnabled,
    'musicVolume': musicVolume,
    'controls': controls.toJson(),
    'runs': runs,
    'bestKills': bestKills,
    'processedRunIds': _processedRunIds.toList(),
  };

  Future<void> save() {
    if (_presentationOnly) return Future<void>.value();
    if (developerMode) return _saveDeveloperSession();
    final encoded = jsonEncode(_snapshot(includeLocal: true));
    _pendingSave = _pendingSave.then((_) async {
      try {
        if (_prefs == null) {
          saveError = '저장소를 사용할 수 없습니다. 이번 진행은 앱을 종료하면 사라집니다.';
          if (!_disposed) notifyListeners();
          return;
        }
        final success = await _prefs.setString(storageKey, encoded);
        if (!success) throw StateError('Storage rejected write');
        saveError = null;
      } catch (_) {
        saveError = '진행 저장에 실패했습니다. 브라우저 저장 공간을 확인하세요.';
      }
      if (!_disposed) notifyListeners();
    });
    return _pendingSave;
  }

  void _changed() {
    if (developerMode) _refillDeveloperResources();
    online?.changed();
    if (!_disposed) notifyListeners();
    save();
  }

  bool canStage(int index) =>
      index >= 0 &&
      index < stages.length &&
      (developerMode || index == 0 || activeClears.contains(index - 1));
  bool unlockShip(int index) {
    if (index < 0 ||
        index >= ships.length ||
        unlockedShips.contains(index) ||
        credits < ships[index].unlockCost) {
      return false;
    }
    credits -= ships[index].unlockCost;
    unlockedShips.add(index);
    _changed();
    return true;
  }

  int upgradeLevel(String kind) => switch (kind) {
    'attack' => attackLevel,
    'hull' => hullLevel,
    'magnet' => magnetLevel,
    _ => -1,
  };
  bool buyUpgrade(String kind) {
    final level = upgradeLevel(kind);
    if (level < 0 || level >= maxUpgradeLevel || credits < upgradeCost(level)) {
      return false;
    }
    credits -= upgradeCost(level);
    switch (kind) {
      case 'attack':
        attackLevel++;
      case 'hull':
        hullLevel++;
      case 'magnet':
        magnetLevel++;
    }
    _changed();
    return true;
  }

  void selectShip(int index) {
    if (unlockedShips.contains(index) && index >= 0 && index < ships.length) {
      selectedShip = index;
      _changed();
    }
  }

  /// v14 (user 2026-12-26): day is the normal run, and guarding a house by
  /// day opens its night, the hard run.
  bool nightOpen(int index) => clearedStages.contains(index);
  bool _night = false;

  /// The next sortie flies at night.
  bool get nightSortie => _night && nightOpen(selectedStage);

  void selectStage(int index, {bool night = false}) {
    if (canStage(index)) {
      selectedStage = index;
      _night = night && nightOpen(index);
      _changed();
    }
  }

  void selectEquipment(int index) {
    if (index >= 0 && index < equipmentOptions.length) {
      equipment = index;
      _changed();
    }
  }

  void finishOnboarding() {
    onboarded = true;
    _changed();
  }

  void updateSettings({
    bool? soundEnabled,
    bool? reducedEffects,
    double? volume,
    bool? musicEnabled,
    double? musicVolume,
  }) {
    if (soundEnabled != null) this.soundEnabled = soundEnabled;
    if (reducedEffects != null) this.reducedEffects = reducedEffects;
    if (volume != null && volume.isFinite) this.volume = volume.clamp(0, 1);
    if (musicEnabled != null) this.musicEnabled = musicEnabled;
    if (musicVolume != null && musicVolume.isFinite) {
      this.musicVolume = musicVolume.clamp(0, 1);
    }
    _changed();
  }

  int completeRun({
    required bool victory,
    required int stageIndex,
    required int kills,
    required int level,
    required int seconds,
    required bool training,
    String? runId,
    bool challenge = false,
    int bossesDefeated = 0,
    double creditBonus = 0,
    int? deployedPet,

    /// Which of the house's three things stayed, one bit each.
    int kept = 0,
    int pounces = 0,
    int bats = 0,
  }) {
    lastCampaignReward = null;
    newStars = newMemories = 0;
    lifeLost = false;
    lastFinds = const [];
    if (training ||
        !canStage(stageIndex) ||
        (challenge && !clearedStages.contains(stageIndex))) {
      return 0;
    }
    if (runId != null) {
      if (runId.isEmpty ||
          runId.length > 200 ||
          _processedRunIds.contains(runId)) {
        return 0;
      }
      _processedRunIds.add(runId);
      if (_processedRunIds.length > 100) {
        _processedRunIds.remove(_processedRunIds.first);
      }
    }
    final safeKills = kills.clamp(0, 100000);
    final progressSeconds = seconds.clamp(0, stages[stageIndex].duration);
    final bosses = bossesDefeated.clamp(0, stages[stageIndex].bossCount);
    final payout = RunRewards(
      seconds: progressSeconds,
      kills: safeKills,
      bosses: bosses,
      victory: victory,
    );
    final reward =
        (payout.credits *
                (1 + (creditBonus.isFinite ? creditBonus.clamp(0, .4) : 0)))
            .floor();
    final beforeCredits = credits;
    credits = (credits + reward).clamp(0, 9999999);
    final baseCredits = credits - beforeCredits;
    if (seconds >= 15 || kills > 0) runs++;
    totalKills += safeKills;
    if (payout.eligible) {
      recordContentRun(
        runId: runId ?? 'run-$runs',
        kills: safeKills,
        seconds: progressSeconds,
        victory: victory,
        bossesDefeated: bosses,
        stageIndex: stageIndex,
        challenge: challenge,
      );
      if (stageIndex == 0 && (bosses > 0 || victory)) {
        starterTechUnlocked = true;
      }
    }
    final receiptEntries = <(String, FleetReward)>[];
    final newRewards = campaignRewards.settle(
      stage: stageIndex,
      bosses: bosses,
      clear:
          !challenge &&
          victory &&
          progressSeconds >= stages[stageIndex].duration &&
          bosses >= stages[stageIndex].bossCount,
      eligible: payout.eligible,
    );
    for (final (title, extra) in newRewards) {
      receiptEntries.add((title, _deliverCampaignReward(extra)));
    }
    if (!victory && seconds >= NineLives.mercy)
      lifeLost = lives.lose(lifeClock);
    if (victory) {
      newMemories = challenge ? 2 : 1;
      memories.add(selectedShip, newMemories);
      final before = stars.total;
      newStars = stars.record(stageIndex, kept, night: challenge);
      if (newStars > 0) {
        final keys = stars.total ~/ StarBook.step - before ~/ StarBook.step;
        receiptEntries.add((
          '새 별',
          _deliverCampaignReward(
            FleetReward(
              credits: challenge ? 0 : newStars * 20,
              plans: challenge ? newStars : 0,
              gearKeys: keys,
            ),
          ),
        ));
      }
      if (challenge && clearedChallenges.add(stageIndex)) {
        receiptEntries.add((
          '첫 밤 지킴',
          _deliverCampaignReward(const FleetReward(plans: 3)),
        ));
      }
    }
    if (payout.eligible) {
      lastCampaignReward = CampaignRewardReceipt(baseCredits, receiptEntries);
      bossGear.record(stageIndex ~/ 10, bosses);
    }
    if (safeKills > bestKills) bestKills = safeKills;
    if (payout.eligible) {
      pilotXp += progressSeconds ~/ 3 + bosses * 40 + (victory ? 80 : 0);
      while (pilotLevel < 200 && pilotXp >= pilotXpNeeded) {
        pilotXp -= pilotXpNeeded;
        pilotLevel++;
      }
      if (pilotLevel == 200) pilotXp = 0;
    }
    if (payout.eligible) {
      bossesBeaten += bosses;
      _favor(Favor.chase, safeKills);
      _favor(Favor.boss, bosses);
      _favor(Favor.pounce, pounces);
      _favor(Favor.yarn, bats);
      if (victory) {
        final saved = [
          for (var i = 0; i < 3; i++)
            if (kept & (1 << i) != 0) i,
        ].length;
        _favor(Favor.win);
        _favor(Favor.things, saved);
        if (saved == 3) _favor(Favor.whole);
        if (challenge) _favor(Favor.night);
      }
      final rng = math.Random(runs * 7919 + stageIndex * 131 + totalKills);
      final world = stageIndex ~/ 10;
      final first = kit.fitted[KitPlace.tip];
      lastFinds = [
        if (victory && clearedStages.isEmpty && !challenge && first != null)
          // the first win of all: enough for the first merge
          for (var i = 0; i < 2; i++) kit.give(first.kind, first.grade)
        else if (victory) ...[
          kit.find(rng, world: world, boss: stageIndex % 10 == 9),
          kit.find(rng, world: world),
        ] else if (progressSeconds >= 120)
          kit.find(rng, world: world),
      ];
    }
    if (victory && !challenge) {
      clearedStages.add(stageIndex);
      cycleClears.add(stageIndex);
      if (stageIndex == 99) {
        campaignLoop = (campaignLoop + 1).clamp(0, 9999);
        cycleClears.clear();
        selectedStage = 0;
      } else {
        selectedStage = stageIndex + 1;
      }
    }
    _changed();
    return credits - beforeCredits;
  }

  bool claimBossGear(int world) {
    if (world < 0 ||
        world >= 10 ||
        bossGear.pending(world) <= 0 ||
        inventory.length >= 240) {
      return false;
    }
    final gear = grantItem(bossGear.nextSpec(world), rank: 2);
    if (gear == null) return false;
    gear.locked = true;
    bossGear.claimed[world]++;
    lastLoot = '${gear.definition.name} · 희귀 · 보호 잠금 · 보관 탭에서 장착';
    _changed();
    return true;
  }

  FleetReward _deliverCampaignReward(FleetReward r) {
    int delta(int value, int amount, int cap) =>
        ((value + amount).clamp(0, cap) - value).clamp(0, amount);
    final actual = FleetReward(
      credits: delta(credits, r.credits, 9999999),
      plans: delta(blueprints, r.plans, 999999),
      gearKeys: delta(gearKeys, r.gearKeys, 99999),
      collectionKeys: delta(collections.keys, r.collectionKeys, 99999),
    );
    credits += actual.credits;
    blueprints += actual.plans;
    gearKeys += actual.gearKeys;
    collections.keys += actual.collectionKeys;
    return actual;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
