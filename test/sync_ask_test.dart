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
}

class _RealHttp extends HttpOverrides {}
