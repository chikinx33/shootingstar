import 'package:audioplayers/audioplayers.dart';

/// Sounds of the trial: a few players per sound, never piled up.
class Noise {
  final _pools = <String, List<AudioPlayer>>{};
  final _turn = <String, int>{}, _last = <String, DateTime>{};
  late final _music = AudioPlayer();
  String _playing = '';
  bool awake = false;

  void play(String name, {double volume = .5, int gapMs = 60}) {
    if (!awake) return;
    final now = DateTime.now(), last = _last[name];
    if (last != null && now.difference(last).inMilliseconds < gapMs) return;
    _last[name] = now;
    final pool = _pools.putIfAbsent(
      name,
      () => [AudioPlayer(), AudioPlayer(), AudioPlayer()],
    );
    final i = _turn[name] = ((_turn[name] ?? 0) + 1) % pool.length;
    _quiet(() => pool[i].play(AssetSource('audio/$name.ogg'), volume: volume));
  }

  void music(String name) {
    if (!awake || _playing == name) return;
    _playing = name;
    _quiet(() async {
      await _music.setReleaseMode(ReleaseMode.loop);
      await _music.play(AssetSource('audio/$name.ogg'), volume: .32);
    });
  }

  void hush(bool still) {
    if (_playing.isEmpty) return;
    _quiet(() => still ? _music.pause() : _music.resume());
  }

  /// A missing sound must never stop the game.
  Future<void> _quiet(Future<void> Function() go) async {
    try {
      await go();
    } catch (_) {}
  }

  void dispose() {
    if (_playing.isNotEmpty) _music.dispose();
    for (final p in _pools.values) {
      for (final q in p) {
        q.dispose();
      }
    }
  }
}
