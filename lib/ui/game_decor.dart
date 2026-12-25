import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/ui_kit.dart';
import '../l10n/app_language.dart';
import 'game_motion.dart';
import 'skill_cards.dart';
import 'game_theme.dart';
import '../art/raster_assets.dart';

/// v12.8 shared game decoration: ribbon titles, mascots, light rays.
abstract final class Mascot {
  static const victory = '${UiKit.root}cat_victory.webp';
  static const defeat = '${UiKit.root}cat_defeat.webp';
  static const pause = '${UiKit.root}cat_pause.webp';
  static const stats = '${UiKit.root}cat_stats.webp';
  static const supply = '${UiKit.root}cat_supply.webp';
  static const hangar = '${UiKit.root}cat_hangar.webp';
}

/// Big outlined game lettering in two flat bands of colour.
class GameLettering extends StatelessWidget {
  const GameLettering(
    this.text, {
    super.key,
    this.size = 26,
    this.colors = const [GameColors.goldLight, GameColors.goldDeep],
    this.outline = GameColors.goldShadow,
  });
  final String text;
  final double size;
  final List<Color> colors;
  final Color outline;

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final label = tr(text);
    final style = TextStyle(
      fontSize: GameType.step(size),
      height: GameType.line,
    );
    return Stack(
      children: [
        // the outline is a raw RichText: only the fill is a Text widget
        RichText(
          textAlign: TextAlign.center,
          textScaler: MediaQuery.textScalerOf(context),
          text: TextSpan(
            text: label,
            style: DefaultTextStyle.of(context).style.merge(
              style.copyWith(
                color: outline,
                shadows: GameType.rim(size, outline),
              ),
            ),
          ),
        ),
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [colors.first, colors.first, colors.last, colors.last],
            stops: const [0, .55, .55, 1],
          ).createShader(bounds),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: style.copyWith(color: Colors.white),
          ),
        ),
      ],
    );
  }
}

/// A screen title on a cream sticker pill (v13): dark-brown lettering,
/// the band stretches to [width] (or the available width).
class RibbonTitle extends StatelessWidget {
  const RibbonTitle(this.text, {super.key, this.width = 300, this.height = 58});
  final String text;
  final double width, height;

  /// The big letters where the title fits in them, else the small ones.
  double _size(BuildContext context, double room) {
    if (height < 48) return GameType.body;
    final painter = TextPainter(
      text: TextSpan(text: tr(text), style: GameType.style(GameType.title)),
      textDirection: Directionality.of(context),
    )..layout();
    final fits = painter.width <= room;
    painter.dispose();
    return fits ? GameType.title : GameType.body;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = math.min(width, box.maxWidth.isFinite ? box.maxWidth : width);
      return SizedBox(
        width: w,
        height: height,
        child: CustomPaint(
          painter: const _RibbonPainter(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              height * .5,
              0,
              height * .5,
              GameSticker.drop,
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  tr(text),
                  maxLines: 1,
                  style: GameType.style(
                    _size(context, w - height),
                    height: GameType.line,
                  ),

                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter();
  @override
  void paint(Canvas canvas, Size size) =>
      UiKit.paint(canvas, 'ribbon', Offset.zero & size);
  @override
  bool shouldRepaint(_RibbonPainter old) => false;
}

/// A mascot pose that bobs gently.
class MascotImage extends StatelessWidget {
  const MascotImage(this.asset, {super.key, this.size = 120, this.sway = 0});
  final String asset;
  final double size, sway;

  @override
  Widget build(BuildContext context) => Bob(
    height: size * .04,
    sway: sway,
    child: Image.asset(
      asset,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      fit: BoxFit.contain,
    ),
  );
}

/// Flat light rays round a centre, drawn on the dots at any [angle].
class DotRays extends StatelessWidget {
  const DotRays({
    super.key,
    required this.size,
    required this.color,
    this.angle = 0,
    this.opacity = 1,
  });
  final double size, angle, opacity;
  final Color color;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _RaysPainter(color, angle, opacity),
  );
}

class _RaysPainter extends CustomPainter {
  const _RaysPainter(this.color, this.angle, this.opacity);
  final Color color;
  final double angle, opacity;
  static const _count = 12;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    void ring(double reach, double half, double alpha) {
      final path = Path();
      for (var i = 0; i < _count; i++) {
        final a = angle + i * 2 * math.pi / _count;
        final long = reach * (i.isEven ? 1 : .8);
        path
          ..moveTo(c.dx, c.dy)
          ..lineTo(
            c.dx + math.cos(a - half) * long,
            c.dy + math.sin(a - half) * long,
          )
          ..lineTo(
            c.dx + math.cos(a + half) * long,
            c.dy + math.sin(a + half) * long,
          )
          ..close();
      }
      canvas.drawPath(
        path,
        Paint()..color = color.withValues(alpha: alpha * opacity),
      );
    }

    ring(r, .11, .22);
    ring(r * .7, .11, .3);
  }

  @override
  bool shouldRepaint(_RaysPainter old) =>
      old.angle != angle || old.opacity != opacity || old.color != color;
}

/// Slowly turning light rays (victory, rewards), tinted [color].
class GlowRays extends StatefulWidget {
  const GlowRays({
    super.key,
    this.size = 260,
    this.color = GameColors.gold,
    this.opacity = .8,
  });
  final double size, opacity;
  final Color color;

  @override
  State<GlowRays> createState() => _GlowRaysState();
}

class _GlowRaysState extends State<GlowRays>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (liveMotion(context)) {
      if (!_c.isAnimating) _c.repeat(count: 20);
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) => DotRays(
        size: widget.size,
        color: widget.color,
        angle: _c.value * 2 * math.pi,
        opacity: widget.opacity,
      ),
    ),
  );
}

/// One burst of sparkles that plays when it first appears.
class SparkleBurst extends StatelessWidget {
  const SparkleBurst({
    super.key,
    this.size = 220,
    this.count = 10,
    this.delay = 0,
    this.color = Colors.white,
  });
  final double size;
  final int count, delay;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (!liveMotion(context)) return SizedBox.square(dimension: size);
    final total = delay + 900;
    return IgnorePointer(
      child: SizedBox.square(
        dimension: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: total),
          builder: (context, t, _) {
            final f = ((t * total - delay) / 900).clamp(0.0, 1.0);
            if (f <= 0 || f >= 1) return const SizedBox.shrink();
            final ease = Curves.easeOutCubic.transform(f);
            return Stack(
              children: [
                for (var k = 0; k < count; k++)
                  Positioned(
                    left:
                        size / 2 +
                        math.cos(k * 2 * math.pi / count) * size * .45 * ease -
                        12,
                    top:
                        size / 2 +
                        math.sin(k * 2 * math.pi / count) * size * .45 * ease -
                        12,
                    child: Opacity(
                      opacity: 1 - f,
                      child: Image.asset(
                        SkillCardArt.fx('sparkle'),
                        width: 24,
                        height: 24,
                        color: color,
                        colorBlendMode: BlendMode.modulate,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// v12.9 game title bar (user 2026-10-25: old plain app bars). Transparent
/// over the screen background: round kit buttons left and right, the title
/// in outlined gold game lettering. Still an [AppBar], so back navigation,
/// tooltips and semantics are unchanged.
class GameAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GameAppBar({
    super.key,
    this.title,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.bottom,
  });
  final Widget? title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final PreferredSizeWidget? bottom;

  static const height = 60.0;

  @override
  Size get preferredSize =>
      Size.fromHeight(height + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final back =
        leading ??
        (automaticallyImplyLeading && (route?.impliesAppBarDismissal ?? false)
            ? const BackButton()
            : null);
    final heading = title;
    return AppBar(
      toolbarHeight: height,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
      leadingWidth: 60,
      leading: back == null ? null : Center(child: KitRound(child: back)),
      // v12.21: the same ribbon as the lobby tab headers (one title look)
      title: heading is Text && heading.data != null
          ? RibbonTitle(heading.data!, width: 280, height: 48)
          : heading,
      actions: [
        for (final action in actions ?? const <Widget>[])
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Center(child: KitRound(child: action)),
          ),
      ],
      bottom: bottom,
    );
  }
}

/// Every close control (v12.12, user 2026-10-26): the same gold-rimmed
/// cream sticker as the title bar's back button, with a brown X.
class KitCloseButton extends StatelessWidget {
  const KitCloseButton({
    super.key,
    required this.onPressed,
    this.tooltip = '닫기',
  });
  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) => KitRound(
    child: IconButton(
      tooltip: tr(tooltip),
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      onPressed: onPressed,
      icon: const RasterIcon(
        Icons.close_rounded,
        size: 28,
        color: GameColors.text,
      ),
    ),
  );
}

/// A round cream sticker behind a 48px icon control.
class KitRound extends StatelessWidget {
  const KitRound({super.key, required this.child, this.size = 46});
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _RoundPlatePainter(),
    child: SizedBox.square(
      dimension: math.max(size, 48),
      child: Center(child: child),
    ),
  );
}

class _RoundPlatePainter extends CustomPainter {
  const _RoundPlatePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final d = math.min(size.width, size.height) - 2;
    UiKit.paint(
      canvas,
      'plate',
      Rect.fromCenter(center: size.center(Offset.zero), width: d, height: d),
    );
  }

  @override
  bool shouldRepaint(_RoundPlatePainter old) => false;
}

/// A sticker progress track filled with a butter pill up to [value] (0..1),
/// growing in when it first appears.
class KitGauge extends StatelessWidget {
  const KitGauge(this.value, {super.key, this.height = 16});
  final double value, height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: Duration(milliseconds: liveMotion(context) ? 500 : 0),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) =>
          CustomPaint(size: Size.infinite, painter: _GaugePainter(t)),
    ),
  );
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.value);
  final double value;
  @override
  void paint(Canvas canvas, Size size) {
    UiKit.sticker(canvas, Offset.zero & size, GameColors.night, drop: false);
    if (value <= 0) return;
    final inner = size.height - 6;
    UiKit.sticker(
      canvas,
      Rect.fromLTWH(3, 3, math.max(inner, (size.width - 6) * value), inner),
      GameColors.butter,
      drop: false,
      line: GameColors.outline.withValues(alpha: 0),
    );
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.value != value;
}
