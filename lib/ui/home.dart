import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import 'news.dart';
import 'prologue_screen.dart';
import '../services/ops.dart';

import '../art/game_backdrop.dart';
import '../art/raster_assets.dart';
import '../art/game_icons.dart';
import '../art/hangar_art.dart';
import '../art/town_art.dart';
import '../data/profile.dart';
import '../game/engine.dart' show Sortie;
import 'components.dart';
import 'arcade_home_widgets.dart';
import 'fixed_lobby.dart';
import 'cat_pictures.dart';
import 'reward_popup.dart';
import 'round_screen.dart';
import 'battle.dart';
import 'account_screen.dart';
import 'settings_screen.dart';
import 'cat_tower_screen.dart';
import 'chick_room.dart';
import 'campaign_selector.dart';
import 'game_theme.dart';
import 'hangar_screen.dart';
import 'favor_board.dart';
import 'nap_sheet.dart';
import 'ship_hangar.dart';
import 'snack_truck.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.profile});
  final Profile profile;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;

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
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _showUpdateNotices();
      // The first minutes belong to the first flight.
      if (mounted && p.runs > 0) await News.instance.tell(context);
    });
    if (!p.prologueSeen && !p.developerMode && !testing) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        p.markPrologueSeen();
        await Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const PrologueScreen()));
        Ops.instance.event('story_done');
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
                // A broken save says so; everything else is a refund.
                label: lines[i] == Profile.recoveredNotice
                    ? '안전하게 되돌림'
                    : '돌려받음',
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
    bool challenge = false,
    Sortie sortie = Sortie.house,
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
    if (sortie == Sortie.house && p.livesLeft == 0) {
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
      final beforeFlight = RewardSnapshot(p);
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              BattleScreen(profile: p, challenge: challenge, sortie: sortie),
        ),
      );
      if (mounted) {
        final earned = beforeFlight.earned(p);
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) RewardFlights.show(context, earned);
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
                  child: tab != 1
                      ? Stack(
                          children: [
                            Positioned.fill(child: _scene(notch)),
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
                                child: GameBackdrop(
                                  child: CatTowerScreen(
                                    key: const ValueKey('tower'),
                                    profile: p,
                                  ),
                                ),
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

  /// A place with its own sky, which runs up under the currencies.
  Widget _scene(double notch) => switch (tab) {
    0 => _bridge(notch),
    5 => SnackTruck(key: const ValueKey('supply'), profile: p),
    7 => ChickRoom(
      key: const ValueKey('nest'),
      profile: p,
      onFly: () => setState(() => tab = 0),
    ),
    _ => _hangar(notch),
  };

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
    final Color? sky = tab == 1
        ? null
        : p.nightSortie || tab == 5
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

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  Widget _bridge(double notch) => FixedLobby(
    profile: p,
    top: notch + 56,
    onMap: _chooseChapter,
    onLaunch: () => _launch(challenge: p.nightSortie),
    onBoard: () => showFavors(
      context,
      p,
      onFly: () => _launch(challenge: p.nightSortie),
      onHangar: () => setState(() => tab = 2),
    ),
    onMail: () => showMailbox(context, p),
    onCat: () => _open(ShipHangar(profile: p)),
    onHangar: () => setState(() => tab = 2),
    onNest: () => setState(() => tab = 7),
    onHours: !p.hoursOpen
        ? null
        : () => _open(
            RoundScreen(
              profile: p,
              onFly: () => _launch(challenge: true, sortie: Sortie.hours),
            ),
          ),
    onGiant: !p.giantOpen(DateTime.now())
        ? null
        : () => _open(
            RoundScreen(
              profile: p,
              giant: true,
              onFly: () => _launch(sortie: Sortie.giant),
            ),
          ),
  );

  Widget _hangar(double notch) => HangarScreen(
    key: const ValueKey('hangar-tab'),
    profile: p,
    top: notch + 56,
    onShop: () => setState(() => tab = 5),
  );

  Future<void> _settings(BuildContext context) =>
      showFlightSettings(context, p, guide: true);
}
