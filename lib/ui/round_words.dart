import '../data/round_book.dart';
import '../l10n/app_language.dart';

/// What the two rounds everybody flies call things: 새벽 세 시 counts waves,
/// 거대 보스 소동 how hard its washing machine was told off.
class RoundWords {
  const RoundWords(this.kind);
  RoundWords.of(RoundBook book) : kind = book.kind;
  final String kind;
  bool get giant => kind == 'giant';

  /// 12,345
  static String number(int v) {
    final s = '$v', out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return '$out';
  }

  String score(int v) => giant ? number(v) : message('파도 {0}', [v]);
  String get title => giant ? '거대 보스 소동' : '새벽 세 시';
  String get hail => giant ? '대왕 세탁기다냥!' : '새벽 세 시다냥!';
  String get table => giant ? '이번 주말 제일 혼낸 고양이' : '이번 주 오래 버틴 고양이';
  String get go => giant ? '혼내 주러 가기' : '버티러 가기';
  String get fresh => giant ? '이번 주말 최고 기록이다냥!' : '이번 주 최고 기록이다냥!';

  String record(int v) => giant
      ? message('제일 세게 혼낸 날은 {0}', [number(v)])
      : message('제일 오래 버틴 날은 파도 {0}', [v]);
  String best(int v) => giant
      ? message('이번 주말 최고는 {0}', [number(v)])
      : message('이번 주 최고는 파도 {0}', [v]);
  String until(int goal) => giant
      ? message('{0}만큼 혼내면', [number(goal)])
      : message('파도 {0}까지 버티면', [goal]);
  String promise(int goal) => giant
      ? message('{0}만큼 혼내면 선물이다냥!', [number(goal)])
      : message('파도 {0}까지 가면 선물이다냥!', [goal]);
}
