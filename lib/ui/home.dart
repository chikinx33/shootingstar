import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import 'prologue_screen.dart';

import '../art/game_backdrop.dart';
import '../art/raster_assets.dart';
import '../art/game_icons.dart';
import '../art/hangar_art.dart';
import '../art/town_art.dart';
import '../data/profile.dart';
import 'components.dart';
import 'arcade_home_widgets.dart';
import 'fixed_lobby.dart';
import 'cat_pictures.dart';
import 'reward_popup.dart';
import 'battle.dart';
import 'daily_challenge_screen.dart';
import '../data/daily_challenge.dart';
import 'account_screen.dart';
import 'settings_screen.dart';
import 'survival_meta.dart';
import 'cat_tower_screen.dart';
import 'fleet_activity_screen.dart';
import 'content_hub.dart';
import 'campaign_selector.dart';
import '../data/guild_client.dart';
import 'game_theme.dart';
import 'hangar_screen.dart';
import 'nap_sheet.dart';
import 'ship_hangar.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.profile});
  final Profile profile;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;

  /// Tab 6's page, opened from the lobby's board, mailbox and chick (출석 0, 임무 1, 집 2, 순찰 3, 업적 4, 시즌 5).
  int missionPage = 1;
  bool _launching = false;
  Profile get p => widget.profile;
  @override
  void initState() {
    super.initState();
    p.addListener(_refresh);
    p.online?.addListener(_refresh);
    p.commerce?.addListener(_refresh);
    _warmBattleArt();
    // First launch: the guardian cats' story (never inside widget tests,
    // which drive the lobby directly).
    final testing = WidgetsBinding.instance.runtimeType.toString().contains(
      'Test',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _showUpdateNotices());
    if (!p.prologueSeen && !p.developerMode && !testing) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        p.markPrologueSeen();
        await Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const PrologueScreen()));
        // v12.20 F1 (user 2026-12-11: the first five minutes): the story's
        // last page is the scramble order, so a new pilot takes off at once;
        // the lobby waits until after that first flight.
        if (mounted && p.runs == 0) await _launch();
      });
    }
  }

  /// v12.11: what a save change gave back (retired shield devices, drones),
  /// shown once.
  Future<void> _showUpdateNotices() async {
    p.kit; // turns equipment from old letters into parts
    if (!mounted || p.updateNotices.isEmpty) return;
    final lines = [...p.updateNotices];
    p.updateNotices.clear();
    // keep the refund and the retired slots, or the next launch repeats them
    unawaited(p.save());
    await showDialog<void>(
      context: context,
      builder: (dialog) => GameDialog(
        title: '새 소식',
        actions: [
          GameActionButton(
            label: '확인',
            primary: true,
            icon: Icons.check,
            onPressed: () => Navigator.pop(dialog),
          ),
        ],
        // v12.14: one tagged block per change instead of one run-on text.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < lines.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              GameInfoBlock(
                label: '돌려받음',
                tone: GameTone.good,
                children: [
                  const SizedBox(height: 4),
                  Text(tr(lines[i]), textAlign: TextAlign.center),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Decodes the next sortie's pictures while the player is in the lobby,
  /// then the other worlds' grounds; launching then rarely waits.
  Future<void> _warmBattleArt() async {
    try {
      // The lobby's own pictures first: battle art decoding in the
      // background must never leave the first lobby screen blank.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await Future.wait([
        TownArt.load(p.selectedStage, night: p.nightSortie),
        HangarArt.load(),
        for (final asset in [
          CatPictures.portraits[p.selectedShip.clamp(0, 2)],
          CurrencyArt.churu,
          CurrencyArt.stardust,
          CurrencyArt.gearTicket,
        ])
          precacheImage(AssetImage(asset), context),
      ]);
      await RasterAssets.load();
      await BattleScreen.warmArt(p.selectedStage);
    } catch (_) {
      // The battle screen loads (and reports) whatever is still missing.
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    p.removeListener(_refresh);
    p.online?.removeListener(_refresh);
    p.commerce?.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _launch({
    bool training = false,
    bool challenge = false,
    DailyChallengeEntry? dailyEntry,
  }) async {
    if (_launching) return;
    if (p.online?.busy == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('계정 동기화가 끝난 뒤 출격해 주세요.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
      return;
    }
    if (!training && dailyEntry == null && p.livesLeft == 0) {
      await _nap();
      return;
    }
    _launching = true;
    if (p.online != null) p.online!.inBattle = true;
    try {
      // v12.20 F1: the first flight teaches by doing (FlightCoach in the
      // battle screen) instead of the text guide; the lobby's guide button
      // keeps the full rules.
      if (!p.onboarded) p.finishOnboarding();
      if (dailyEntry != null) {
        p.refreshContentClock(DateTime.now());
        final expected = p.dailyChallenge.begin(dailyEntry.tier);
        if (expected == null ||
            expected.day != dailyEntry.day ||
            expected.seed != dailyEntry.seed ||
            expected.variant != dailyEntry.variant) {
          return;
        }
      }
      final beforeFlight = RewardSnapshot(p);
      final toHangar = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => BattleScreen(
            profile: p,
            training: training,
            challenge: challenge,
            dailyEntry: dailyEntry,
          ),
        ),
      );
      if (mounted && toHangar == true) setState(() => tab = 2);
      if (mounted) {
        final earned = beforeFlight.earned(p);
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) RewardFlights.show(context, earned);
      }
      if (p.guildToken.isNotEmpty && p.guildReports.isNotEmpty) {
        try {
          await GuildClient(p).syncReports();
        } catch (_) {
          /* Retained for retry in guild screen. */
        }
      }
    } finally {
      _launching = false;
      if (p.online != null) {
        p.online!.inBattle = false;
        p.online!.sync();
      }
    }
  }

  Future<void> _nap() async {
    await showNap(context, p);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final notch = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: SafeArea(
        // the sky and the cardboard bar run under the notch and gesture bar
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                Expanded(
                  child: tab == 0 || tab == 2
                      ? Stack(
                          children: [
                            Positioned.fill(
                              child: tab == 0 ? _bridge(notch) : _hangar(notch),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              top: 0,
                              child: Column(
                                children: [_header(notch), ..._notices()],
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            _header(notch),
                            ..._notices(),
                            Expanded(
                              child: MediaQuery.removePadding(
                                context: context,
                                removeTop: true,
                                removeBottom: true,
                                child: GameBackdrop(child: _page()),
                              ),
                            ),
                          ],
                        ),
                ),
                FlightNavigation(
                  selected: tab,
                  onSelect: (i) => setState(() => tab = i),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _page() => switch (tab) {
    5 => ContentHub(
      key: const ValueKey('supply'),
      profile: p,
      initialPage: 3,
      showNavigation: false,
    ),
    6 => FleetActivityScreen(
      key: ValueKey('missions-$missionPage'),
      profile: p,
      embedded: true,
      initialPage: missionPage,
    ),
    7 => ContentHub(key: const ValueKey('nest'), profile: p, initialPage: 2),
    3 => CatTowerScreen(
      key: const ValueKey('tower'),
      profile: p,
      onChallenge: _openChallenges,
    ),
    _ => SurvivalMeta(profile: p, section: tab, onChallenge: (_) {}),
  };

  /// The harder flights, behind the cat tower's small key.
  Future<void> _openChallenges() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (page) => ChallengePage(
        profile: p,
        onDailyChallenge: _openDailyChallenge,
        onSeason: () {
          Navigator.pop(page);
          _openSeason();
        },
        onChallenge: (i) {
          Navigator.pop(page);
          p.selectStage(i);
          _launch(challenge: true);
        },
      ),
    ),
  );

  List<Widget> _notices() => [
    if (p.online?.conflict != null)
      MaterialBanner(
        content: Text(
          tr('다른 기기의 진행과 충돌했습니다. 저장할 진행을 선택하세요.'),
          textAlign: TextAlign.center,
        ),
        actions: [
          GameActionButton(
            compact: true,
            label: '진행 선택',
            onPressed: () => _open(AccountScreen(profile: p)),
          ),
        ],
      ),
    if (p.saveError != null)
      ColoredBox(
        color: GameColors.nightGlass,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Center(
            child: Text(
              tr(p.saveError!),
              style: const TextStyle(color: Colors.orange),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
  ];

  /// The three currencies as picture + amount, then settings (the account is
  /// in there). Over the lobby's sky there is no plate behind them.
  Widget _header(double notch) {
    final Color? sky = tab != 0 && tab != 2
        ? null
        : p.nightSortie
        ? Kraft.tape
        : Kraft.ink;
    void go(int to) => setState(() => tab = to);
    final row = Padding(
      padding: EdgeInsets.fromLTRB(8, notch + 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: ResourceCounter(
              key: const Key('lives'),
              image: GameIcons.life,
              label: '목숨',
              value: p.livesLeft,
              sky: sky,
              onTap: _nap,
            ),
          ),
          const SizedBox(width: 6),
          for (final (image, label, value, to) in [
            (CurrencyArt.churu, '츄르', p.credits, 5),
            (CurrencyArt.stardust, '별가루', p.blueprints, 2),
            (CurrencyArt.gearTicket, '상자 열쇠', p.gearKeys, 5),
          ]) ...[
            Expanded(
              child: ResourceCounter(
                image: image,
                label: label,
                value: value,
                sky: sky,
                onTap: () => go(to),
              ),
            ),
            const SizedBox(width: 6),
          ],
          IconButton(
            tooltip: tr('설정'),
            onPressed: audible(() => _settings(context)),
            icon: RasterIcon(
              Icons.settings,
              color: sky ?? GameColors.text,
              size: 30,
            ),
          ),
        ],
      ),
    );
    if (sky != null) return row;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: GameColors.nightGlass,
        border: Border(
          bottom: BorderSide(
            color: GameColors.outline,
            width: GameSticker.line,
          ),
        ),
      ),
      child: row,
    );
  }

  Future<void> _chooseChapter() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => CampaignSelector(profile: p),
  );

  /// Missions, patrol, season and achievements: one tab, several doors.
  void _openActivity(int page) => setState(() {
    missionPage = page;
    tab = 6;
  });

  void _openDailyChallenge() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => DailyChallengeScreen(
        profile: p,
        onLaunch: (entry) => _launch(dailyEntry: entry),
        onExchange: p.exchangeDailyChallenge,
      ),
    ),
  );

  void _openSeason() => _openActivity(5);

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  Widget _bridge(double notch) => FixedLobby(
    profile: p,
    top: notch + 56,
    onMap: _chooseChapter,
    onLaunch: () => _launch(challenge: p.nightSortie),
    onActivity: _openActivity,
    onCat: () => _open(ShipHangar(profile: p)),
    onHangar: () => setState(() => tab = 2),
    onNest: () => setState(() => tab = 7),
  );

  Widget _hangar(double notch) => HangarScreen(
    key: const ValueKey('hangar-tab'),
    profile: p,
    top: notch + 56,
    onShop: () => setState(() => tab = 5),
  );

  Future<void> _settings(BuildContext context) =>
      showFlightSettings(context, p, onTraining: () => _launch(training: true));
}
