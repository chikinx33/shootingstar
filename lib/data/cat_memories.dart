import 'dart:math' as math;

/// What a paw print on the cat's page does to its pounce.
enum PawPrint {
  quick('덮치기가 더 빨리 찬다'),
  hard('덮치기가 더 아프다'),

  /// The cat's own way of pouncing ([ways]).
  way(''),
  quicker('덮치기가 또 빨라진다'),
  more('덮치기 한 번 더');

  const PawPrint(this.line);
  final String line;

  static const ways = ['던진 적이 한 번 더 튕긴다', '앞발이 더 멀리 간다', '그림자가 더 오래 남는다'];
  String lineOf(int cat) =>
      this == way ? ways[cat.clamp(0, ways.length - 1)] : line;
}

/// Every won flight leaves the cat that flew it a memory; enough of them are
/// a paw print, and its pounce gets better (docs/REBUILD_DESIGN.md, 11.3).
class CatMemories {
  CatMemories();

  static const cats = 3, top = 5, needs = [3, 6, 10, 15, 21];

  /// All five of a cat's.
  static const whole = 55;
  final pieces = List.filled(cats, 0), prints = List.filled(cats, 0);

  int _cat(int cat) => cat.clamp(0, cats - 1);
  int printsOf(int cat) => prints[_cat(cat)];
  int piecesOf(int cat) => pieces[_cat(cat)];

  /// Memories for the next print, 0 when all five are there.
  int need(int cat) => printsOf(cat) >= top ? 0 : needs[printsOf(cat)];
  bool ready(int cat) => need(cat) > 0 && piecesOf(cat) >= need(cat);
  PawPrint? next(int cat) =>
      printsOf(cat) >= top ? null : PawPrint.values[printsOf(cat)];

  void add(int cat, int n) =>
      pieces[_cat(cat)] = math.min(9999, pieces[_cat(cat)] + n);

  bool stamp(int cat) {
    if (!ready(cat)) return false;
    pieces[_cat(cat)] -= need(cat);
    prints[_cat(cat)]++;
    return true;
  }

  Map<String, dynamic> toJson() => {'pieces': pieces, 'prints': prints};

  static CatMemories restore(dynamic raw) {
    final book = CatMemories();
    if (raw is! Map) return book;
    for (final (key, target, most) in [
      ('pieces', book.pieces, 9999),
      ('prints', book.prints, top),
    ]) {
      final saved = raw[key];
      if (saved is! List) continue;
      for (var i = 0; i < cats && i < saved.length; i++) {
        final v = saved[i];
        if (v is int) target[i] = v.clamp(0, most);
      }
    }
    return book;
  }
}
