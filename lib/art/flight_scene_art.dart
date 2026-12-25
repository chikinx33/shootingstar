import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dot_screen.dart';
import 'pixel_stage.dart';

/// The pictures behind everything: the cats' living room (lobby), their
/// attic hangar (every other screen) and the ground of a battle, which
/// [PixelStage] draws dot by dot.
abstract final class FlightSceneArt {
  /// The cats' living room at dusk, loaded first at boot.
  static ui.Image? lobbyHome;

  /// Bumped once a backdrop is decoded so the screens repaint.
  static final lobbyRevision = ValueNotifier<int>(0);

  /// The cats' attic hangar.
  static ui.Image? menuBackdrop;

  static Future<void> loadLobbyHome() async {
    if (lobbyHome != null) return;
    try {
      lobbyHome = await _decodeAsset('assets/art/lobby_v11/home.webp');
      lobbyRevision.value++;
    } catch (_) {
      // keep the plain lobby colour
    }
    try {
      menuBackdrop = await _decodeAsset('assets/art/ui_v13/menu_bg.webp');
      lobbyRevision.value++;
    } catch (_) {
      // keep the plain background colour
    }
  }

  /// The living-room picture's size and the spot on the box where the cat
  /// stands, in picture dots (tools/pixel_art/scenes.py).
  static const lobbyArtSize = Size(135, 330);
  static const lobbyCushion = Offset(67, 212);

  /// Screen pixels one picture dot covers when [art] fills [size]: a whole
  /// number of screen dots, so every dot of the picture stays one size.
  static double coverScale(Size size, Size art) {
    final fit = math.max(size.width / art.width, size.height / art.height);
    final dot = size.width / Dots.columns;
    return math.max(1, (fit / dot - .02).ceil()) * dot;
  }

  /// Where [point] of a [art]-sized picture lands when painted by
  /// [paintCover] into [size].
  static Offset coverPoint(Size size, Size art, Offset point) {
    final scale = coverScale(size, art);
    return _coverOrigin(size, art, scale) + point * scale;
  }

  static Offset _coverOrigin(Size size, Size art, double scale) {
    final dot = size.width / Dots.columns;
    double snap(double v) => (v / dot).roundToDouble() * dot;
    return Offset(
      snap((size.width - art.width * scale) / 2),
      snap((size.height - art.height * scale) / 2),
    );
  }

  /// Paints [art] to cover [size], keeping its centre in view.
  static void paintCover(Canvas c, Size size, ui.Image art) {
    final source = Size(art.width.toDouble(), art.height.toDouble());
    final scale = coverScale(size, source);
    c.drawImageRect(
      art,
      Offset.zero & source,
      _coverOrigin(size, source, scale) & source * scale,
      Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
  }

  static Future<ui.Image> _decodeAsset(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  /// Everything the battle at [stageIndex] draws: sprites, street, house.
  static Future<void> ensureHouse(int stageIndex) =>
      Future.wait([PixelStage.load(), PixelStage.loadHouse(stageIndex)]);

  /// Paints the ground of a battle; false while its art is still loading.
  /// The street loops while the formations fly; the owner's house is a
  /// separate boss map that a cloud veil ([PixelStage.cloudVeil]) swaps in.
  static bool paintHouse(
    Canvas c,
    Size size, {
    double scroll = 0,
    bool houseMap = false,
    double time = 0,
  }) =>
      PixelStage.active &&
      PixelStage.ground(
        c,
        0,
        size.height,
        scroll: scroll,
        houseMap: houseMap,
        time: time,
      );
}
