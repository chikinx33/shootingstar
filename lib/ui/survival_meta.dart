import '../l10n/app_language.dart';

import 'audio_feedback.dart';

import 'package:flutter/material.dart';

import 'fleet_activity_screen.dart' show QuestRow;
import 'game_slots.dart';
import 'info_dialog.dart';
import '../data/fleet_journal.dart';

import 'reward_popup.dart';

import '../data/content.dart';
import '../data/profile.dart';
import '../art/game_backdrop.dart';
import '../art/game_icons.dart';
import 'evolution_codex.dart';
import 'components.dart';
import 'content_hub.dart';
import 'game_motion.dart';
import 'game_decor.dart';
import 'guild_screen.dart';
import '../data/houses.dart';
import 'game_layout.dart';
import 'game_theme.dart';

/// The challenges, opened from the cat tower.
class ChallengePage extends StatelessWidget {
  const ChallengePage({
    super.key,
    required this.profile,
    required this.onChallenge,
    this.onDailyChallenge,
    this.onSeason,
  });
  final Profile profile;
  final VoidCallback? onDailyChallenge, onSeason;
  final void Function(int) onChallenge;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Scaffold(
      appBar: GameAppBar(
        title: Text(tr('도전'), textAlign: TextAlign.center),
        actions: [
          IconButton(
            tooltip: tr('도전 규칙'),
            onPressed: audible(
              () => showInfoDialog(
                context,
                title: '도전 규칙',
                children: const [
                  InfoText('지킨 집에서 군집 돌파 도전이 열립니다.'),
                  gap8,
                  InfoText('적 무리가 더 많이 몰려오고 보스 체력이 40% 늘어납니다.'),
                  gap8,
                  InfoText('집마다 첫 승리에서 별가루 5를 받습니다.'),
                ],
              ),
            ),
            icon: const RasterIcon(Icons.help, size: 28),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: GameBackdrop(
          child: AnimatedBuilder(
            animation: profile,
            builder: (_, _) => SurvivalMeta(
              profile: profile,
              section: 3,
              onDailyChallenge: onDailyChallenge,
              onSeason: onSeason,
              onChallenge: onChallenge,
            ),
          ),
        ),
      ),
    );
  }
}

class SurvivalMeta extends StatelessWidget {
  const SurvivalMeta({
    super.key,
    required this.profile,
    required this.section,
    required this.onChallenge,
    this.onDailyChallenge,
    this.onSeason,
  });
  final Profile profile;
  final int section;
  final VoidCallback? onDailyChallenge;

  /// v13: the season lives in 임무; the lobby opens that page instead.
  final VoidCallback? onSeason;
  final void Function(int) onChallenge;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return section == 4
        ? const EvolutionCodex()
        // v12.21 lobby template: header row, then the scrolling list
        : Column(
            children: [
              if (section != 3)
                LobbyPageHeader(
                  title: ['', '', '장비 공방', '', '진화 도감'][section],
                  mascot: Mascot.victory,
                ),
              Expanded(
                child: GameItemList(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (section == 3) ...[
                        Row(
                          key: const Key('challenge-shortcuts'),
                          children: [
                            if (onDailyChallenge != null)
                              _ChallengeShortcut(
                                id: 'daily',
                                label: '일일',
                                description: '일일 순환 도전 · 교환소',
                                icon: Icons.emoji_events,
                                onTap: onDailyChallenge!,
                              ),
                            _ChallengeShortcut(
                              id: 'season',
                              label: '시즌',
                              description: '시즌 · 일일 임무 · 순찰',
                              icon: Icons.card_giftcard,
                              onTap:
                                  onSeason ??
                                  () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => Scaffold(
                                        appBar: GameAppBar(
                                          title: Text(
                                            tr('시즌 원정'),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                        body: ContentHub(
                                          profile: profile,
                                          initialPage: 4,
                                          showNavigation: false,
                                        ),
                                      ),
                                    ),
                                  ),
                            ),
                            _ChallengeShortcut(
                              id: 'guild',
                              label: '길드',
                              description: '길드 토벌',
                              icon: Icons.groups,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => GuildScreen(profile: profile),
                                ),
                              ),
                            ),
                          ],
                        ),
                        gap(14),
                      ],
                      gap(8),
                      if (section == 3) ...[
                        for (int i = 0; i < stages.length; i++)
                          StaggerIn(
                            index: i,
                            child: _ChallengeRow(
                              stage: i,
                              cleared: profile.clearedChallenges.contains(i),
                              open:
                                  profile.clearedStages.contains(i) &&
                                  profile.canStage(i),
                              onChallenge: () => onChallenge(i),
                            ),
                          ),
                        gap(),
                        const GameTag('성장 임무', tone: GameTone.good),
                        gap(8),
                        // v12.15: growth missions as quest rows
                        for (int i = 0; i < 4; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: QuestRow(
                              key: ValueKey('growth-mission-$i'),
                              icon: const [
                                GameIcons.crosshair,
                                GameIcons.launch,
                                'assets/art/menu_v13/trophy_stages.webp',
                                'assets/art/menu_v13/growth.webp',
                              ][i],
                              name: Profile.missionNames[i],
                              progress: profile.missionProgress(i),
                              target: Profile.missionTargets[i],
                              rewards: GameReward.of(
                                const FleetReward(credits: 100, plans: 3),
                              ),
                              claimed: profile.claimedMissions.contains(i),
                              claimLabel: '성장 임무 ${i + 1} 보상 받기',
                              onClaim: () => claimWithRewardPopup(
                                context,
                                profile,
                                () => profile.claimMission(i),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
  }
}

/// Fixed navigation: short captions, full accessible destination names.
class _ChallengeShortcut extends StatelessWidget {
  const _ChallengeShortcut({
    required this.id,
    required this.label,
    required this.description,
    required this.icon,
    required this.onTap,
  });
  final String id, label, description;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final action = audible(onTap);
    return Expanded(
      child: Semantics(
        key: ValueKey('challenge-shortcut-$id'),
        button: true,
        label: tr(description),
        excludeSemantics: true,
        onTap: action,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: action,
          // v13 L7: each way into a challenge is its own pastel sticker
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: StickerBox(
              radius: 18,
              color: switch (id) {
                'daily' => GameColors.butter,
                'season' => GameColors.lavender,
                _ => GameColors.mint,
              },
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LobbyIcon(icon, size: 52),
                  const SizedBox(height: 6),
                  Text(
                    tr(label),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Mulmaru',
                      fontSize: GameUi.navigationLabel,
                      height: GameType.line,
                      color: GameColors.text,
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
}

/// One challenge: the house it is fought over, its state and the action
/// (v12.8 — every house shows its own picture; locked ones are greyed).
class _ChallengeRow extends StatelessWidget {
  const _ChallengeRow({
    required this.stage,
    required this.cleared,
    required this.open,
    required this.onChallenge,
  });
  final int stage;
  final bool cleared, open;
  final VoidCallback onChallenge;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    const grey = ColorFilter.matrix([
      .3, .5, .1, 0, 0, //
      .3, .5, .1, 0, 0,
      .3, .5, .1, 0, 0,
      0, 0, 0, 1, 0,
    ]);
    final picture = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.asset(
        houseMap(stage),
        width: 76,
        height: 76,
        fit: BoxFit.cover,
        cacheWidth: 200,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Surface(
        active: open && !cleared,
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                open
                    ? picture
                    : ColorFiltered(colorFilter: grey, child: picture),
                if (cleared)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Image.asset(
                      'assets/art/menu_v13/achievement.webp',
                      width: 30,
                      height: 30,
                      fit: BoxFit.contain,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  Text(
                    tr(stages[stage].name),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: GameType.body),
                  ),
                  const SizedBox(height: 4),
                  // the first win's stardust, checked once earned
                  GameRewardSlot(
                    const GameReward(GameIcons.stardust, 5, '첫 승리 별가루'),
                    size: 40,
                    state: cleared
                        ? SlotState.claimed
                        : open
                        ? SlotState.open
                        : SlotState.locked,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 76,
              child: open
                  ? GameActionButton(
                      compact: true,
                      primary: true,
                      label: '도전',
                      onPressed: onChallenge,
                    )
                  : const Center(
                      child: GameIconImage(GameIcons.lock, size: 40),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
