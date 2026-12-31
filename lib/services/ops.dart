import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_version.dart';
import '../data/online_api.dart';
import '../l10n/app_language.dart';

/// What the game reports home and reads from there (docs/SERVICE_PROFILE.md):
/// anonymous play events, errors, letters to the developer, and the small
/// live document. The server keeps them (server/src/ops.mjs); nothing here
/// ever delays or breaks play, and nothing carries a name or an ad id.
class Ops with WidgetsBindingObserver {
  Ops({OnlineApi? api, bool? enabled})
    : _api = api,
      enabled = enabled ?? (kReleaseMode && !_localTrial);

  static Ops instance = Ops();

  /// The PC trial (127.0.0.1) has no server behind it.
  static bool get _localTrial =>
      kIsWeb && const {'127.0.0.1', 'localhost'}.contains(Uri.base.host);

  final bool enabled;
  OnlineApi? _api;
  OnlineApi get api => _api ??= OnlineApi();
  SharedPreferences? _prefs;
  String _install = '';
  final _queue = <Map<String, dynamic>>[];
  final _told = <String>{};
  bool _sending = false;
  Timer? _timer;

  static const _installKey = 'shootingstar.ops.install';
  static const _queueKey = 'shootingstar.ops.queue';
  static const _most = 100;

  LiveNews live = const LiveNews();
  Future<void>? _asking;

  static String get platform => kIsWeb ? 'web' : defaultTargetPlatform.name;

  Map<String, dynamic> get _about => {
    'install': _install,
    'version': AppVersion.name,
    'platform': platform,
    'lang': AppLanguage.instance.code,
  };

  /// Call before anything else can fail.
  void catchErrors() {
    if (!enabled) return;
    final before = FlutterError.onError;
    FlutterError.onError = (details) {
      before?.call(details);
      error(details.exception, details.stack);
    };
    PlatformDispatcher.instance.onError = (e, stack) {
      error(e, stack);
      return false;
    };
  }

  Future<void> start() async {
    if (!enabled) return;
    try {
      _prefs = await SharedPreferences.getInstance();
      _install = _prefs!.getString(_installKey) ?? '';
      if (_install.length != 32) {
        final r = math.Random.secure();
        _install = List.generate(
          32,
          (_) => r.nextInt(16).toRadixString(16),
        ).join();
        await _prefs!.setString(_installKey, _install);
      }
      final left = _prefs!.getString(_queueKey);
      if (left != null) {
        _queue.insertAll(
          0,
          (jsonDecode(left) as List).cast<Map<String, dynamic>>(),
        );
        await _prefs!.remove(_queueKey);
      }
    } catch (_) {}
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => send());
    unawaited(readLive());
  }

  void event(String name, {int value = 0, String label = ''}) {
    if (!enabled) return;
    _queue.add({
      'name': name,
      'value': value,
      'label': label,
      'at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
    });
    if (_queue.length > _most) _queue.removeRange(0, _queue.length - _most);
    if (_queue.length >= 15) unawaited(send());
  }

  /// Each kind of error once per launch, twenty kinds at most.
  void error(Object e, StackTrace? stack) {
    final message = '$e';
    if (!enabled || _told.length >= 20 || !_told.add(message)) return;
    unawaited(
      api
          .post('ops/error', {
            ..._about,
            'message': message,
            'stack': '${stack ?? ''}',
          })
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  Future<void> send() async {
    if (!enabled || _sending || _queue.isEmpty || _install.isEmpty) return;
    _sending = true;
    final part = _queue.take(50).toList();
    try {
      await api.post('ops/events', {..._about, 'events': part});
      _queue.removeWhere(part.contains);
    } on OnlineError catch (e) {
      // Refused for good: asking again would not help.
      if (e.status == 400) _queue.removeWhere(part.contains);
    } catch (_) {
      // Offline; the next minute tries again.
    } finally {
      _sending = false;
    }
  }

  /// Null when it arrived, else what to tell the writer.
  Future<String?> letter(String message, {required String screen}) async {
    try {
      await api.post('ops/feedback', {
        ..._about,
        'message': message.trim(),
        'screen': screen,
      });
      return null;
    } on OnlineError catch (e) {
      return e.status == 429
          ? '편지가 많다냥! 조금 있다가 또 보내라냥.'
          : '편지를 못 부쳤다냥. 다시 보내라냥.';
    } catch (_) {
      return '편지를 못 부쳤다냥. 인터넷을 살펴봐라냥.';
    }
  }

  Future<void> readLive() => _asking ??= () async {
    if (!enabled) return;
    try {
      live = LiveNews.of(
        await api.post('ops/live', _about).timeout(const Duration(seconds: 6)),
      );
    } catch (_) {
      // Nothing heard: the built-in numbers stay, and nobody is locked out.
    }
  }();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused) return;
    if (_queue.isNotEmpty) {
      final left = jsonEncode(_queue);
      unawaited(_prefs?.setString(_queueKey, left));
    }
    unawaited(
      send().then((_) async {
        if (_queue.isEmpty) await _prefs?.remove(_queueKey);
      }),
    );
  }

  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}

/// The live document as the server cleaned it.
class LiveNews {
  const LiveNews({
    this.minBuild = 0,
    this.noticeId = '',
    this.notice = const {},
    this.maintenance = const {},
    this.ads = const {},
  });

  /// Builds below this one must update, once the store really has a newer one.
  final int minBuild;
  final String noticeId;

  /// Words by language code; empty when there is nothing to say.
  final Map<String, String> notice, maintenance;

  /// Rewarded ads a day, by offer name.
  final Map<String, int> ads;

  static LiveNews of(Map<String, dynamic> raw) {
    Map<String, String> words(Object? v) =>
        v is Map && v['ko'] is String && v['en'] is String
        ? {'ko': v['ko'] as String, 'en': v['en'] as String}
        : const {};
    final notice = raw['notice'], ads = raw['ads'];
    return LiveNews(
      minBuild: raw['minBuild'] is int ? raw['minBuild'] as int : 0,
      noticeId: notice is Map && notice['id'] is String
          ? notice['id'] as String
          : '',
      notice: words(notice),
      maintenance: words(raw['maintenance']),
      ads: {
        if (ads is Map)
          for (final e in ads.entries)
            if (e.value is int) '${e.key}': (e.value as int).clamp(0, 10),
      },
    );
  }
}
