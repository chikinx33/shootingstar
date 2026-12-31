import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_version.dart';
import '../l10n/app_language.dart';
import '../services/ops.dart';
import '../services/update_service.dart';
import 'components.dart';

/// Word from outside, told in the lobby and one thing per launch: a newer
/// version, repairs, or a notice not yet read. Never before a first flight.
class News {
  News({UpdateService? updates}) : updates = updates ?? UpdateService();
  static News instance = News();
  final UpdateService updates;
  bool _told = false;

  static const _updateKey = 'shootingstar.news.update';
  static const _noticeKey = 'shootingstar.news.notice';

  Future<void> tell(BuildContext context) async {
    if (_told || !Ops.instance.enabled) return;
    _told = true;
    final newer = await updates.available();
    await Ops.instance.readLive();
    if (!context.mounted) return;
    // Something else opened meanwhile: next time in the lobby then.
    if (ModalRoute.of(context)?.isCurrent == false) {
      _told = false;
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (!context.mounted) return;
    final live = Ops.instance.live, code = AppLanguage.instance.code;
    final must = newer && live.minBuild > int.parse(AppVersion.build);
    if (newer) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final last = prefs.getInt(_updateKey) ?? 0;
      if (must || (now - last).abs() > const Duration(days: 3).inMilliseconds) {
        await prefs.setInt(_updateKey, now);
        Ops.instance.event('update_seen', value: must ? 1 : 0);
        if (context.mounted) await _update(context, must);
        return;
      }
    }
    if (live.maintenance.isNotEmpty) {
      await _say(context, '수리 중', live.maintenance[code]!);
    } else if (live.notice.isNotEmpty &&
        prefs.getString(_noticeKey) != live.noticeId) {
      await prefs.setString(_noticeKey, live.noticeId);
      if (context.mounted) await _say(context, '새 소식', live.notice[code]!);
    }
  }

  Future<void> _update(BuildContext context, bool must) => showDialog<void>(
    context: context,
    barrierDismissible: !must,
    builder: (dialog) => PopScope(
      canPop: !must,
      child: GameDialog(
        title: '새 기체 도착!',
        closable: !must,
        actions: [
          if (!must)
            GameActionButton(
              label: '나중에',
              onPressed: () => Navigator.pop(dialog),
            ),
          GameActionButton(
            key: const Key('news-update'),
            label: '갈아타기',
            primary: true,
            onPressed: () {
              Ops.instance.event('update_go');
              updates.update();
            },
          ),
        ],
        child: Text(
          tr(must ? '이 기체로는 더 못 난다냥.\n새 기체로 갈아타라냥!' : '더 튼튼한 기체가 왔다냥!'),
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );

  Future<void> _say(BuildContext context, String title, String words) =>
      showDialog<void>(
        context: context,
        builder: (dialog) => GameDialog(
          title: title,
          actions: [
            GameActionButton(
              label: '확인',
              primary: true,
              onPressed: () => Navigator.pop(dialog),
            ),
          ],
          // already in the player's language
          child: Text(words, textAlign: TextAlign.center),
        ),
      );
}
