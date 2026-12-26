/// What the nine chicks help with (docs/REBUILD_DESIGN.md, chapter 8). None
/// of them shoots and none stands in the way of a shot: each lends the cat a
/// hand it is short of. Listed in the order of their saved numbers.
enum ChickJob {
  deliver('떨어진 살림을 물어 온다', '사료를 끌어온다', '살림은 내가 물어 올게삐약!', '영차!', rest: 12),
  nurse('적을 싹 치우면 하트 반 칸', '한 번 막아 준다', '다치면 내가 호 해 줄게삐약!', '호~!', rest: 25),
  scout('도둑이 올 자리를 짚는다', '도둑을 멈춰 세운다', '도둑이 오면 알려 줄게삐약!', '삑!'),
  grumpy('위험탄을 털실로 바꾼다', '위험탄 세 발을 바꾼다', '위험한 건 털실로 만든다삐약!', '찌릿!', rest: 6),
  sleepy('더 오래 웅크린다', '근처를 느리게 한다', '천천히 해도 된다삐약…', '쿨쿨…'),
  cheer('적이 오면 5초 힘이 난다', '2초 힘이 난다', '내가 응원할게삐약!', '힘내!'),
  tinker('사료를 덜 낸다', '맞은 적이 사료를 흘린다', '값은 내가 깎을게삐약!', '득템!'),
  glow('밤길을 멀리 비춘다', '번쩍! 적이 멈칫한다', '어두운 길은 내가 비출게삐약!', '번쩍!'),
  copycat('덮치기가 빨리 찬다', '뒤따라 덮친다', '나도 고양이처럼 덮칠래삐약!', '나도!');

  const ChickJob(
    this.always,
    this.onPounce,
    this.hello,
    this.cry, {
    this.rest = 0,
  });

  /// What it does by itself, and what it adds to every pounce.
  final String always, onPounce;

  /// Its first words when it is picked up, and its shout while it helps.
  final String hello, cry;

  /// Seconds it rests after a job of its own; 0 means it is always at it.
  final double rest;

  static ChickJob of(int kind) => values[kind.clamp(0, values.length - 1)];
}
