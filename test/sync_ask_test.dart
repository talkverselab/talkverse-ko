import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/core/embed_env.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/screens/sync_screen.dart';
import 'package:k_universe/services/content_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 그림·소리는 묻고 나서만 받고, 「나중에」·그만 받기는 정말 멈춘다(12-25).
void main() {
  final sync = ContentSync.instance;
  late Directory dir;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('ko_sync_test');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('누르기 전에는 받지 않고, 「나중에」는 받지 않은 채 앱을 연다', (t) async {
    AppLangPrefs.lang.value = AppLang.ko;
    sync.setForTest(dir: dir, base: 'http://127.0.0.1:1', wanted: {'scene/a.webp': '1', 'ko/512/b.webp': '1', 'audio/c.mp4': '1'}, version: 'v9');
    await t.pumpWidget(const MaterialApp(home: SyncScreen(next: Text('홈'))));
    await t.pump(const Duration(seconds: 5));
    expect(sync.progress.value.running, isFalse);
    expect(find.text('그림 2장 · 소리 1개 · 약 1MB'), findsOneWidget);
    expect(find.text('지금 받기'), findsOneWidget);
    await t.tap(find.text('나중에'));
    await t.pumpAndSettle();
    expect(find.text('홈'), findsOneWidget);
    expect(sync.progress.value.running, isFalse);
    expect((await SharedPreferences.getInstance()).getString(pk('art_later_v1')), 'v9');
  });

  testWidgets('설정에서 열면 받지 않고 목록부터 확인하고, 못 불러오면 알린다', (t) async {
    AppLangPrefs.lang.value = AppLang.ko;
    sync.setForTest(dir: dir, base: 'http://127.0.0.1:1', wanted: {'scene/a.webp': '1'});
    await t.pumpWidget(const MaterialApp(home: SyncScreen()));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('다시 시도'), findsOneWidget); // 시험 환경의 서버는 늘 실패
    expect(sync.progress.value.running, isFalse);
  });

  test('받는 중에 멈추면 곧바로 멈추고, 다시 누르면 남은 것만 이어 받는다', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final gate = Completer<void>();
      final hits = <String>[];
      final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      srv.listen((q) async {
        hits.add(q.uri.path);
        if (hits.length > 6) await gate.future; // 처음 여섯 개 뒤로는 답을 미룬다
        try {
          q.response.write('x');
          await q.response.close();
        } catch (_) {}
      });
      sync.setForTest(dir: dir, base: 'http://127.0.0.1:${srv.port}', wanted: {for (var i = 0; i < 40; i++) 'ko/512/$i.webp': '1'});
      final run = sync.download();
      while (hits.length < 12) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      sync.cancel();
      await run.timeout(const Duration(seconds: 5));
      expect(hits.length, 12);
      expect(sync.progress.value.running, isFalse);
      expect(sync.remaining.pics, 34);
      gate.complete();
      await sync.download().timeout(const Duration(seconds: 10));
      expect(sync.remaining.pics, 0);
      expect(hits.length, 12 + 34);
      await srv.close(force: true);
    }, _RealHttp());
  });

  test('받기·멈춤을 빨리 번갈아 눌러도 마지막이 멈춤이면 받지 않는다', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      var hits = 0;
      final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      srv.listen((_) => hits++); // 답하지 않는다
      sync.setForTest(dir: dir, base: 'http://127.0.0.1:${srv.port}', wanted: {for (var i = 0; i < 40; i++) 'ko/512/$i.webp': '1'});
      final a = sync.download();
      while (hits < 6) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      sync.cancel();
      final b = sync.download();
      sync.cancel();
      await Future.wait([a, b]).timeout(const Duration(seconds: 5));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(hits, 6);
      expect(sync.progress.value.running, isFalse);
      await srv.close(force: true);
    }, _RealHttp());
  });

  testWidgets('멈춘 직후 다시 받으면 「받지 못했어요」가 뜨지 않는다', (t) async {
    // 넓은 화면의 오른쪽 칸처럼 닫을 곳이 없는 설정 화면
    AppLangPrefs.lang.value = AppLang.ko;
    await HttpOverrides.runWithHttpOverrides(() async {
      late HttpServer srv;
      await t.runAsync(() async {
        srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        srv.listen((_) {}); // 답하지 않는다
      });
      Future<void> real() async {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await t.pump();
      }

      sync.setForTest(dir: dir, base: 'http://127.0.0.1:${srv.port}', wanted: {for (var i = 0; i < 40; i++) 'ko/512/$i.webp': '1'});
      await t.pumpWidget(const MaterialApp(home: SyncScreen(startAsking: true)));
      await t.runAsync(() async => t.tap(find.text('지금 받기')));
      await real();
      expect(find.text('그만 받기'), findsOneWidget);
      await t.runAsync(() async {
        await t.tap(find.text('그만 받기'));
        await t.pump();
        await t.tap(find.text('지금 받기'));
      });
      await real();
      await real();
      expect(find.text('다시 받기'), findsNothing);
      expect(find.text('그만 받기'), findsOneWidget);
      await t.runAsync(() async => t.tap(find.text('그만 받기')));
      await real();
      expect(sync.progress.value.running, isFalse);
      await t.runAsync(() => srv.close(force: true));
    }, _RealHttp());
  });

  test('「나」의 성별을 바꿔도 버전이 같아 다시 묻지 않는다', () {
    const m = '{"items":[{"episode":"a","turn":1,"voice":"m","key":"audio/a_m.mp4?v=1"},{"episode":"a","turn":1,"voice":"f","key":"audio/a_f.mp4?v=1"},{"episode":"a","turn":2,"voice":"f","key":"audio/b_f.mp4?v=1"}]}';
    final (v1, n1) = sync.versionForTest(m, female: false);
    final (v2, n2) = sync.versionForTest(m, female: true);
    expect((n1, n2), (1, 2)); // 받는 것은 고른 성별만
    expect(v1, v2);
    expect(sync.versionForTest(m.replaceFirst('v=1', 'v=2'), female: true).$1, isNot(v1));
  });
}

class _RealHttp extends HttpOverrides {}
