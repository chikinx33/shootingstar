import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'dot_screen.dart';

/// Plain control signs (arrows, plus, close …) drawn dot by dot, 12 across.
/// They stand in for the smooth Material icon font, which the game never
/// shows; coloured pictures come from [GameIcons] instead.
abstract final class DotGlyphs {
  static const _rows = <String, String>{
    'check': '............ ..........## .........### ........###. .......###.. ##....###... ###..###.... .######..... ..####...... ...##....... ............ ............',
    'plus': '............ .....##..... .....##..... .....##..... .....##..... .##########. .##########. .....##..... .....##..... .....##..... .....##..... ............',
    'minus': '............ ............ ............ ............ ............ .##########. .##########. ............ ............ ............ ............ ............',
    'close': '............ .##......##. .###....###. ..###..###.. ...######... ....####.... ....####.... ...######... ..###..###.. .###....###. .##......##. ............',
    'left': '............ .....##..... ....###..... ...###...... ..###....... .###########  .########### ..###....... ...###...... ....###..... .....##..... ............',
    'chevron': '............ ...##....... ...###...... ....###..... .....###.... ......###... ......###... .....###.... ....###..... ...###...... ...##....... ............',
    'down': '............ ............ ............ .##......##. .###....###. ..###..###.. ...######... ....####.... .....##..... ............ ............ ............',
    'help': '............ ...######... ..##....##.. ..##....##.. ........##.. .......##... ......##.... .....##..... .....##..... ............ .....##..... .....##.....',
    'person': '............ ....####.... ...######... ...######... ...######... ....####.... ............ ..########.. .##########. .##########. .##########. ............',
    'eye': '............ ............ ...######... ..##....##.. .##..##..##. ##..####..## ##..####..## .##..##..##. ..##....##.. ...######... ............ ............',
    'swap': '............ .......##... .......###.. .##########. .##########. .......##... ...##....... .##########. .##########. ..###....... ...##....... ............',
    'undo': '............ ...##....... ..###....... .########... .#########.. ..###....##. ...##....##. .........##. .........##. ........##.. ....#####... ....####....',
    'turn': '............ .......##... .......###.. ...########. ..#########. .##....###.. .##....##... .##......... .##......... ..##........ ...#####.... ....####....',
    'save': '............ .#########.. .##....####. .##....#.##. .##....####. .##########. .##########. .##......##. .##......##. .##......##. .##########. ............',
    'copy': '............ .#######.... .##...##.... .##...##.... .##.######## .##.###..### .##.##....## .#####....## ....##....## ....###..### ....######## ............',
    'folder': '............ ............ .####....... .##########. .##......##. .##########. .##########. .##########. .##########. .##########. ............ ............',
    'zoom': '............ ...####..... ..##..##.... .##....##... .##....##... .##....##... ..##..##.... ...######... .......###.. ........###. .........##. ............',
    'keys': '............ ............ ############ ##.#.##.#.## ############ #.##.##.##.# ############ ###......### ############ ............ ............ ............',
    'pencil': '............ ........##.. .......####. ......##.##. .....##.##.. ....##.##... ...##.##.... ..##.##..... .##.##...... .####....... .###........ ............',
    'sun': '.....##..... .#...##...#. ..#......#.. ....####.... ...######... ##.######.## ##.######.## ...######... ....####.... ..#......#.. .#...##...#. .....##.....',
    'snow': '.....##..... ...#.##.#... ....####.... .#...##...#. .###.##.###. ...######... ...######... .###.##.###. .#...##...#. ....####.... ...#.##.#... .....##.....',
    'fire': '............ .....#...... .....##..... ...#.###.... ...######... ..########.. ..########.. .####..####. .###....###. ..##....##.. ...######... ............',
    'waves': '............ ............ ..##....##.. .####..####. ##..####..## ............ ..##....##.. .####..####. ##..####..## ............ ............ ............',
    'leaf': '............ .......####. .....######. ...########. ..#####.###. ..####.####. .####.#####. .###.#####.. .##.#####... .#.####..... ##.......... ............',
    'dots': '............ .##..##..##. .##..##..##. ............ ............ .##..##..##. .##..##..##. ............ ............ .##..##..##. .##..##..##. ............',
    'focus': '............ .###....###. .#........#. .#........#. .....##..... ....####.... ....####.... .....##..... .#........#. .#........#. .###....###. ............',
  };

  static final _icons = <IconData, String>{
    Icons.check: 'check',
    Icons.add: 'plus',
    Icons.remove_circle_outline: 'minus',
    Icons.close: 'close',
    Icons.close_rounded: 'close',
    Icons.arrow_back: 'left',
    Icons.arrow_forward: 'right',
    Icons.arrow_forward_rounded: 'right',
    Icons.chevron_right: 'chevron',
    Icons.chevron_left: 'chevronLeft',
    Icons.expand_more: 'down',
    Icons.help_outline: 'help',
    Icons.question_mark: 'help',
    Icons.person: 'person',
    Icons.visibility: 'eye',
    Icons.visibility_outlined: 'eye',
    Icons.swap_horiz: 'swap',
    Icons.undo: 'undo',
    Icons.rotate_right: 'turn',
    Icons.replay: 'turn',
    Icons.restart_alt: 'turn',
    Icons.save: 'save',
    Icons.copy: 'copy',
    Icons.paste: 'copy',
    Icons.folder_open: 'folder',
    Icons.zoom_in: 'zoom',
    Icons.zoom_out: 'zoom',
    Icons.zoom_out_map: 'zoom',
    Icons.keyboard_hide: 'keys',
    Icons.design_services: 'pencil',
    Icons.format_color_fill: 'pencil',
    Icons.wb_sunny: 'sun',
    Icons.ac_unit: 'snow',
    Icons.whatshot: 'fire',
    Icons.local_fire_department: 'fire',
    Icons.waves: 'waves',
    Icons.spa: 'leaf',
    Icons.grain: 'dots',
    Icons.center_focus_strong: 'focus',
    Icons.blur_circular: 'focus',
  };

  static bool has(IconData? icon) => _icons.containsKey(icon);

  /// Every sign with its cells, for the drawing test.
  static Iterable<String> get names => _rows.keys;

  static final _cells = <String, List<(int, int)>>{};
  static List<(int, int)> cells(String name) => _cells[name] ??= () {
    final flip = name == 'right' || name == 'chevronLeft';
    final source = switch (name) {
      'right' => 'left',
      'chevronLeft' => 'chevron',
      _ => name,
    };
    final rows = (_rows[source] ?? _rows['help']!).split(RegExp(r'\s+'));
    return [
      for (final (y, row) in rows.indexed)
        for (var x = 0; x < row.length; x++)
          if (row[x] == '#') (flip ? 11 - x : x, y),
    ];
  }();

  /// Paints [icon] in the middle of [size] with a dark edge.
  static void paint(Canvas c, Size size, IconData? icon, Color color) {
    final cells = DotGlyphs.cells(_icons[icon] ?? 'help');
    final k = math.max(1, (size.shortestSide * 1.15 / (12 * Dots.dot)).floor());
    final dot = Dots.dot * k;
    final left = Dots.snap((size.width - 12 * dot) / 2);
    final top = Dots.snap((size.height - 12 * dot) / 2);
    final edge = Paint()
      ..isAntiAlias = false
      ..color = const Color(0xFF1A1236).withValues(alpha: color.a);
    for (final (x, y) in cells) {
      c.drawRect(
        Rect.fromLTWH(
          left + x * dot,
          top + y * dot,
          dot,
          dot,
        ).inflate(Dots.dot),
        edge,
      );
    }
    final ink = Paint()
      ..isAntiAlias = false
      ..color = color;
    for (final (x, y) in cells) {
      c.drawRect(Rect.fromLTWH(left + x * dot, top + y * dot, dot, dot), ink);
    }
  }
}

class DotGlyph extends StatelessWidget {
  const DotGlyph(this.icon, {super.key, required this.size, this.color});
  final IconData? icon;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(
      icon,
      color ?? IconTheme.of(context).color ?? const Color(0xFFFFF4D6),
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.icon, this.color);
  final IconData? icon;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) =>
      DotGlyphs.paint(canvas, size, icon, color);
  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.icon != icon || old.color != color;
}
