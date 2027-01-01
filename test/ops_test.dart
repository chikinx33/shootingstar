import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shootingstar/app_version.dart';
import 'package:shootingstar/data/online_api.dart';
import 'package:shootingstar/data/shop_ledger.dart';
import 'package:shootingstar/services/ops.dart';
import 'package:shootingstar/services/update_service.dart';
import 'package:shootingstar/ui/news.dart';

class _Updates extends UpdateService {
  _Updates(this.newer);
  final bool newer;
  int pressed = 0;
  @override
  Future<bool> available() async => newer;
  @override
  Future<void> update() async => pressed++;
}

void main() {
  final calls = <(String, Map<String, dynamic>)>[];
  var status = 200;
  Map<String, dynamic> live = {};

  Ops ops() => Ops(
    enabled: true,
    api: OnlineApi(
      client: MockClient((r) async {
        final path = r.url.path.split('/api/').last;
        calls.add((path, jsonDecode(r.body) as Map<String, dynamic>));
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(path == 'ops/live' ? live : {'ok': true, 'error': 'no'}),
          ),
          status,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    ),
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    status = 200;
    live = {};
  });
  tearDown(() => Ops.instance = Ops(enabled: false));

  testWidgets('events wait for the server and then leave once', (t) async {
    final o = ops();
    await o.start();
    status = 500;
    o.event('open', value: 3);
    await o.send();
    status = 200;
    await o.send();
    await o.send();
    final sent = calls.where((c) => c.$1 == 'ops/events').toList();
    expect(sent.length, 2, reason: 'one failed, one arrived, nothing left');
    expect(sent.last.$2['install'], matches(RegExp(r'^[a-f0-9]{32}$')));
    expect((sent.last.$2['events'] as List).single['name'], 'open');
    o.dispose();
  });

  testWidgets('the same error is told once', (t) async {
    final o = ops();
    await o.start();
    o.error(StateError('x'), StackTrace.current);
    o.error(StateError('x'), StackTrace.current);
    await t.pump();
    expect(calls.where((c) => c.$1 == 'ops/error').length, 1);
    o.dispose();
  });

  test('switched off, nothing is ever sent', () async {
    final o = Ops(enabled: false);
    await o.start();
    o.event('open');
    o.error('x', null);
    await o.send();
    expect(calls, isEmpty);
  });

  testWidgets('the live document moves a limit, nonsense does not', (t) async {
    final o = Ops.instance = ops();
    expect(ShopLedger.limit(AdOffer.life), adOfferLimits[AdOffer.life]);
    live = {
      'ads': {'life': 1, 'runBonus': 'many'},
      'notice': {'id': 'a', 'ko': '안녕'},
    };
    await o.readLive();
    expect(ShopLedger.limit(AdOffer.life), 1);
    expect(ShopLedger.limit(AdOffer.runBonus), adOfferLimits[AdOffer.runBonus]);
    expect(o.live.notice, isEmpty);
  });

  test('the app knows itself by the version in pubspec.yaml', () {
    final line = RegExp(
      r'^version:\s*(\S+)\s*$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())![1];
    expect('${AppVersion.name}+${AppVersion.build}', line);
  });

  test('versions compare by number', () {
    expect(UpdateService.newerVersion('15.10.0', '15.9.9'), isTrue);
    expect(UpdateService.newerVersion('15.9.9', '15.10.0'), isFalse);
    expect(UpdateService.newerVersion('15.9.9', '15.9.9'), isFalse);
    // every place counts, however many there are
    expect(UpdateService.newerVersion('15.20.3', '15.20.2'), isTrue);
    expect(UpdateService.newerVersion('15.20.2.1', '15.20.2'), isTrue);
    expect(UpdateService.newerVersion('15.20.2.10', '15.20.2.9'), isTrue);
    expect(UpdateService.newerVersion('15.20.2.9', '15.20.2.10'), isFalse);
    expect(UpdateService.newerVersion('15.20.2', '15.20.2.1'), isFalse);
    expect(UpdateService.newerVersion('15.20.2', '15.20.2.0'), isFalse);
    expect(UpdateService.newerVersion('1.0.0.0.2', '1.0.0.0.1'), isTrue);
    expect(UpdateService.newerVersion('v15.20.3', '15.20.2'), isTrue);
    expect(UpdateService.newerVersion('15.20.2+181', '15.20.2'), isFalse);
    expect(UpdateService.newerBuild(AppVersion.build), isFalse);
    expect(
      UpdateService.newerBuild('${int.parse(AppVersion.build) + 1}'),
      isTrue,
    );
    expect(UpdateService.newerBuild(null), isFalse);
  });

  Future<News> lobby(WidgetTester t, bool newer) async {
    t.view.physicalSize = const Size(360, 639);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Ops.instance = ops();
    final news = News(updates: _Updates(newer));
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => news.tell(context),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    return news;
  }

  testWidgets('a forced update has no way around it', (t) async {
    live = {'minBuild': 99999};
    final news = await lobby(t, true);
    expect(find.byKey(const Key('news-update')), findsOneWidget);
    expect(find.byTooltip('닫기'), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('news-update')), findsOneWidget);
    await t.tap(find.byKey(const Key('news-update')));
    expect((news.updates as _Updates).pressed, 1);
  });

  testWidgets('without a newer version nobody is locked out', (t) async {
    live = {'minBuild': 99999};
    await lobby(t, false);
    expect(find.byKey(const Key('news-update')), findsNothing);
  });

  testWidgets('a notice is read once', (t) async {
    live = {
      'notice': {'id': 'n1', 'ko': '새해 복 많이 받으라냥', 'en': 'Happy new year'},
    };
    await lobby(t, false);
    expect(find.text('새해 복 많이 받으라냥'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await lobby(t, false);
    expect(find.text('새해 복 많이 받으라냥'), findsNothing);
  });
}
