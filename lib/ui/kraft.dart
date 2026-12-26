import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/dot_screen.dart';
import '../art/raster_assets.dart';
import '../l10n/app_language.dart';
import 'game_motion.dart';
import 'game_theme.dart';

/// A sheet of cardboard behind [child]: notched corners, the corrugated cut
/// along the top and, only when it can be pressed, a thick [lip] below.
class KraftBox extends StatelessWidget {
  const KraftBox({
    super.key,
    required this.child,
    this.face = Kraft.face,
    this.shade = Kraft.shade,
    this.edge = Kraft.lip,
    this.lip = 0,
    this.ribs = true,
    this.holes = false,
    this.tape = false,
    this.stamp = false,
    this.padding = EdgeInsets.zero,
  });
  final Widget child;
  final Color face, shade, edge;

  /// Picture dots below the face.
  final int lip;
  final bool ribs, holes, tape, stamp;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _KraftPainter(this),
    child: Padding(
      padding: padding + EdgeInsets.only(bottom: lip * Dots.cell),
      child: child,
    ),
  );
}

class _KraftPainter extends CustomPainter {
  _KraftPainter(this.box);
  final KraftBox box;

  @override
  void paint(Canvas c, Size size) {
    final w = (size.width / Dots.cell).roundToDouble();
    final h = (size.height / Dots.cell).roundToDouble() - box.lip;
    final lip = box.lip.toDouble(), paint = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    c.save();
    c.scale(Dots.cell);
    cell(1, 0, w - 2, h + lip, Kraft.dark);
    cell(0, 1, w, h + lip - 2, Kraft.dark);
    cell(1, 1, w - 2, h + lip - 2, box.edge);
    cell(1, 1, w - 2, h - (lip > 0 ? 1 : 2), box.face);
    cell(1, h - 3, w - 2, 2, box.shade);
    if (box.ribs) {
      cell(1, 1, w - 2, 3, Kraft.rib);
      for (var x = 2.0; x < w - 3; x += 4) {
        cell(x, 2, 2, 1, Kraft.tape);
      }
    } else {
      cell(2, 1, w - 4, 1, Color.lerp(box.face, Kraft.white, .45)!);
    }
    if (box.holes) {
      // cheese: holes with a dark upper rim
      for (final (x, y, r) in [
        (7.0, 6.0, 3.0),
        (15.0, h - 8, 2.0),
        (w - 11, h - 9, 3.0),
        (w - 20, 5.0, 2.0),
      ]) {
        for (var j = -r; j <= r; j++) {
          final half = math.sqrt((r + .4) * (r + .4) - j * j).floorToDouble();
          cell(
            x - half,
            y + j,
            half * 2 + 1,
            1,
            j < -r + .5 ? box.edge : box.shade,
          );
        }
      }
    }
    if (box.tape) {
      final x = (w / 2 - 13).roundToDouble();
      cell(x, -2, 26, 6, Kraft.tape);
      for (var j = -2.0; j < 4; j += 2) {
        cell(x - 1, j, 1, 1, Kraft.tape);
        cell(x + 26, j, 1, 1, Kraft.tape);
      }
      if (box.stamp) {
        for (final (px, py, pw, ph) in const [
          (10.0, -1.0, 1.0, 1.0),
          (12.0, -2.0, 2.0, 1.0),
          (15.0, -1.0, 1.0, 1.0),
          (11.0, 0.0, 4.0, 3.0),
          (10.0, 1.0, 6.0, 1.0),
        ]) {
          cell(x + px, py, pw, ph, Kraft.tomato);
        }
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_KraftPainter old) =>
      old.box.face != box.face ||
      old.box.lip != box.lip ||
      old.box.stamp != box.stamp ||
      old.box.shade != box.shade;
}

/// Tells [builder] whether a finger is on it, so that what sticks out goes in.
class KraftPress extends StatefulWidget {
  const KraftPress({super.key, required this.builder});
  final Widget Function(bool pressed) builder;

  @override
  State<KraftPress> createState() => _KraftPressState();
}

class _KraftPressState extends State<KraftPress> {
  bool _down = false;
  void _set(bool v) {
    if (mounted && v != _down) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: widget.builder(_down),
  );
}

/// The slab of cheese the lobby's one big action is cut from.
class CheeseSlab extends StatelessWidget {
  const CheeseSlab({super.key, required this.child, this.off = false});
  final Widget child;

  /// Nothing to press: an old, flat piece.
  final bool off;

  @override
  Widget build(BuildContext context) => KraftPress(
    builder: (down) => Padding(
      padding: EdgeInsets.only(top: down || off ? Dots.cell * 3 : 0),
      child: KraftBox(
        face: off ? Kraft.face : Kraft.cheese,
        shade: off ? Kraft.shade : Kraft.cheeseDim,
        edge: off ? Kraft.lip : Kraft.cheeseLip,
        lip: down || off ? 1 : 4,
        ribs: false,
        holes: true,
        child: child,
      ),
    ),
  );
}

/// The big cheese button with its price beside the word.
class CheeseButton extends StatelessWidget {
  const CheeseButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.price = const [],
  });
  final String label;
  final VoidCallback? onPressed;

  /// Picture, name, amount, and whether there is enough of it.
  final List<(String, String, int, bool)> price;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onPressed != null,
    label: [
      tr(label),
      for (final (_, name, amount, _) in price) '${tr(name)} $amount',
    ].join(' · '),
    excludeSemantics: true,
    onTap: onPressed,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: CheeseSlab(
        off: onPressed == null,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr(label),
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                  style: GameType.style(GameType.title, color: Kraft.ink),
                ),
                for (final (image, _, amount, enough) in price) ...[
                  const SizedBox(width: 10),
                  Image.asset(
                    image,
                    width: 26,
                    height: 26,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '$amount',
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: GameType.style(
                      GameType.body,
                      color: enough ? Kraft.ink : Kraft.lack,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A cardboard key: one word, pressed down under the finger.
class KraftButton extends StatelessWidget {
  const KraftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.face = Kraft.face,
    this.ink = Kraft.ink,
    this.height = 48,
    this.semanticLabel,
  });
  final String label;
  final VoidCallback? onPressed;
  final Color face, ink;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onPressed != null,
    label: tr(semanticLabel ?? label),
    excludeSemantics: true,
    onTap: onPressed,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: KraftPress(
        builder: (down) {
          final flat = down || onPressed == null;
          return SizedBox(
            height: height,
            child: Padding(
              padding: EdgeInsets.only(top: flat ? Dots.cell * 2 : 0),
              child: KraftBox(
                face: onPressed == null ? Kraft.shade : face,
                shade: Color.lerp(face, Kraft.lip, .4)!,
                lip: flat ? 1 : 3,
                ribs: false,
                child: Center(
                  child: Text(
                    tr(label),
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: GameType.style(
                      GameType.body,
                      color: onPressed == null ? Kraft.soft : ink,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// A cardboard key with a price on it.
class KraftPriceButton extends StatelessWidget {
  const KraftPriceButton({
    super.key,
    required this.label,
    required this.image,
    required this.price,
    required this.onPressed,
  });
  final String label, image;
  final int price;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final off = onPressed == null;
    Widget word(String text, Color color) => Text(
      text,
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      style: GameType.style(GameType.body, color: color),
    );
    return Semantics(
      button: true,
      enabled: !off,
      label: [tr(label), price == 0 ? tr('공짜') : '$price'].join(' '),
      excludeSemantics: true,
      onTap: onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: KraftPress(
          builder: (down) {
            final flat = down || off;
            return Padding(
              padding: EdgeInsets.only(top: flat ? Dots.cell * 2 : 0),
              child: KraftBox(
                face: off ? Kraft.shade : Kraft.face,
                lip: flat ? 1 : 3,
                ribs: false,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        word(tr(label), off ? Kraft.soft : Kraft.ink),
                        const SizedBox(width: 8),
                        if (price == 0)
                          word(tr('공짜'), Kraft.cheeseLip)
                        else ...[
                          Image.asset(
                            image,
                            width: 36,
                            height: 28,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.none,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                          const SizedBox(width: 8),
                          word('$price', off ? Kraft.lack : Kraft.ink),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Something held up in front of the screen, without a frame of its own.
class KraftHeld extends StatelessWidget {
  const KraftHeld({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => PopIn(
    child: Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(),
      insetPadding: const EdgeInsets.all(16),
      constraints: const BoxConstraints(maxWidth: 440),
      child: child,
    ),
  );
}

/// A sheet of cardboard held up in front of the screen; tapping beside it or
/// its cross puts it away.
class KraftSheet extends StatelessWidget {
  const KraftSheet({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return PopIn(
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        constraints: const BoxConstraints(maxWidth: 440),
        child: KraftBox(
          tape: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SizedBox(width: 48),
                  Expanded(
                    child: Text(
                      tr(title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: GameType.style(GameType.body, color: Kraft.ink),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('닫기'),
                    onPressed: () => Navigator.pop(context),
                    icon: const RasterIcon(
                      Icons.close,
                      size: 26,
                      color: Kraft.ink,
                    ),
                  ),
                ],
              ),
              Flexible(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// How far something has got: a cheese bar in a dark cut of the board, with
/// a notch for every single one while they can be told apart. [height] is in
/// dots.
class KraftGauge extends StatelessWidget {
  const KraftGauge(this.have, this.need, {super.key, this.height = 9});
  final int have, need;
  final int height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height * Dots.cell,
    child: CustomPaint(size: Size.infinite, painter: _GaugePainter(have, need)),
  );
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.have, this.need);
  final int have, need;

  @override
  void paint(Canvas c, Size size) {
    final w = size.width / Dots.cell, h = size.height / Dots.cell;
    final paint = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    c.save();
    c.scale(Dots.cell);
    cell(1, 0, w - 2, h, Kraft.dark);
    cell(0, 1, w, h - 2, Kraft.dark);
    cell(1, 1, w - 2, h - 2, Kraft.rib);
    final full = ((w - 2) * have / need).floorToDouble();
    if (full > 0) {
      cell(1, 1, full, h - 2, Kraft.cheese);
      cell(1, 2, full, 1, Kraft.cheeseLit);
      cell(1, h - 2, full, 1, Kraft.cheeseDim);
    }
    // one notch for every memory while they can be told apart
    if (need <= 12) {
      for (var i = 1; i < need; i++) {
        cell(1 + ((w - 2) * i / need).floorToDouble(), 1, 1, h - 2, Kraft.lip);
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.have != have || old.need != need;
}
