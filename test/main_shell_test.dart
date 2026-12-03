// 폰·아이패드 크기에서 메인 탭과 학습 화면을 그려 넘침·예외가 없는지 본다(시뮬레이터 없이). SHOTS=<폴더> 를 주면 PNG 도 남긴다.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/app.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/db/database.dart';
import 'package:k_universe/db/seed_loader.dart';
import 'package:k_universe/drama/card_screen.dart';
import 'package:k_universe/features/hangul/hangul_chart_screen.dart';
import 'package:k_universe/drama/drama_service.dart';
import 'package:k_universe/drama/episode_screen.dart';
import 'package:k_universe/features/l0/l0_course_screen.dart';
import 'package:k_universe/review/review_service.dart';
import 'package:k_universe/screens/about_screen.dart';
import 'package:k_universe/state/app_state.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

NavigatorState nav0(WidgetTester t) => t.state<NavigatorState>(find.byType(Navigator).first);

const _sizes = {'phone': Size(390, 844), 'fold': Size(740, 900), 'ipad': Size(1180, 820)};

Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['SHOTS'];
  if (dir == null) return;
  await t.runAsync(() async {
    final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final img = await b.toImage(pixelRatio: 1.5);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('kotest');
    const pp = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(pp, (_) async => dir.path);
    SharedPreferences.setMockInitialValues({});
    final font = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf');
    if (font.existsSync()) {
      final bytes = font.readAsBytesSync();
      for (final fam in ['Roboto', 'Pretendard', 'NotoSansKR', '']) {
        await (FontLoader(fam.isEmpty ? 'sans' : fam)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }
    }
  });

  for (final e in _sizes.entries) {
    testWidgets('화면 ${e.key}', (t) async {
      t.view.physicalSize = e.value;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await AppLangPrefs.set(AppLang.ko);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() => t.runAsync(db.close));
      await t.runAsync(() async {
        await SeedLoader(db).ensureSeeded();
        await ReviewService.instance.load();
        await DramaService.instance.ensureLoaded();
      });
      await t.pumpWidget(RepaintBoundary(
        key: const ValueKey('shot'),
        child: MultiProvider(
          providers: [Provider<AppDatabase>.value(value: db), ChangeNotifierProvider(create: (_) => AppState())],
          child: const KUniverseApp(),
        ),
      ));
      await _settle(t, 25);
      await _shot(t, '${e.key}_1_learn');

      Future<void> tap(String s) async {
        await t.tap(find.text(s).last);
        await _settle(t);
      }

      // 아래 탭(폰 NavigationBar · 넓은 화면 NavigationRail) — 달성률 탭 안에도 같은 글자가 있어 탭 막대 안에서만 찾는다
      Future<void> tab(String s) async {
        await t.tap(find.descendant(of: find.byWidgetPredicate((w) => w is NavigationBar || w is NavigationRail), matching: find.text(s)).first);
        await _settle(t);
      }

      await tab('복습');
      expect(find.textContaining('오늘 할 카드'), findsOneWidget);
      await _shot(t, '${e.key}_2_review');
      await tap('시작');
      expect(find.text('정답 보기'), findsOneWidget);
      await _shot(t, '${e.key}_3_session');
      await tap('정답 보기');
      await _shot(t, '${e.key}_4_answer');
      await tap('맞음');
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _settle(t);

      await tab('탐색');
      await _shot(t, '${e.key}_5_explore');
      await tab('프로필');
      await _settle(t, 15);
      await _shot(t, '${e.key}_6_me');
      await tab('탐색');
      await tap('절벽 단어 L0~L3');
      var tries = 0;
      while (find.textContaining('1단원', skipOffstage: false).evaluate().isEmpty && tries++ < 30) {
        await _settle(t, 2);
      }
      expect(find.textContaining('1단원', skipOffstage: false), findsWidgets);
      await _shot(t, '${e.key}_6b_vocab');
      // 회화 단어 목록(에셋)은 두 번째 시험부터 flutter_test 가 돌려주지 않는다 — 있을 때만 「회화」 구간을 확인
      final convBtn = find.textContaining(RegExp(r'^회화 단어 포함 \(\+\d+\)$'));
      final hasConv = !find.text('회화 단어 포함 (+0)').evaluate().isNotEmpty;
      await t.tap(convBtn);
      await _settle(t);
      if (hasConv) {
        await t.drag(find.widgetWithText(ChoiceChip, 'L1'), const Offset(-300, 0));
        await _settle(t, 4);
        await t.tap(find.widgetWithText(ChoiceChip, '회화'));
        await _settle(t, 10);
        expect(find.textContaining('회화 · 1-20', skipOffstage: false), findsOneWidget);
      }
      await _shot(t, '${e.key}_6c_vocab_conv');
      t.state<NavigatorState>(find.byType(Navigator).first).maybePop();
      await _settle(t);
      nav0(t).push(MaterialPageRoute(builder: (_) => const AboutScreen()));
      await _settle(t, 10);
      await _shot(t, '${e.key}_6d_about');
      nav0(t).pop();
      await _settle(t);
      await tab('배우기');
      // 정규과정 차례(12-03): 언어감각 → L0 → L1~L4 → 절벽 단어, 과정 밖 메뉴는 그 아래
      for (final k in ['home-sense', 'home-l0', 'home-L1', 'home-L2', 'home-L3', 'home-L4', 'home-cliff-words']) {
        expect(find.byKey(ValueKey(k), skipOffstage: false), findsOneWidget, reason: k);
      }
      expect(t.getTopLeft(find.byKey(const ValueKey('home-sense'))).dy, lessThan(t.getTopLeft(find.byKey(const ValueKey('home-l0'))).dy));
      expect(t.getTopLeft(find.byKey(const ValueKey('home-L4'))).dy, lessThan(t.getTopLeft(find.byKey(const ValueKey('home-cliff-words'))).dy));
      await _shot(t, '${e.key}_1b_course');
      // L0 — 지도 + 상황 목록 → 첫 묶음: 새 단어 → 문법 한 장 → 문장
      L0Data.clear(); // 앞 시험의 가짜 시계에서 만든 Future 는 이 시험에서 끝나지 않는다
      await t.tap(find.byKey(const ValueKey('home-l0')));
      await _settle(t, 15);
      expect(find.byKey(const ValueKey('l0-map')), findsOneWidget);
      await _shot(t, '${e.key}_l0_1_map');
      await t.scrollUntilVisible(find.byKey(const ValueKey('l0-day-1')), 200, scrollable: find.byType(Scrollable).last);
      await t.tap(find.byKey(const ValueKey('l0-day-1')));
      await _settle(t, 15);
      expect(find.byKey(const ValueKey('l0-words')), findsOneWidget);
      await _shot(t, '${e.key}_l0_2_words');
      await t.tap(find.byKey(const ValueKey('l0-step-1')));
      await _settle(t, 15);
      expect(find.byKey(const ValueKey('l0-grammar')), findsOneWidget);
      await _shot(t, '${e.key}_l0_3_grammar');
      await t.tap(find.byKey(const ValueKey('l0-step-2')));
      await _settle(t, 10);
      expect(find.text('네.'), findsOneWidget);
      await _shot(t, '${e.key}_l0_4_sentences');
      // 묶음 화면(전체 화면)을 닫고, 폰이면 L0 첫 화면도 닫는다(넓은 화면은 오른쪽 칸에 남음)
      for (var i = 0; i < 3 && find.byKey(const ValueKey('learn-list')).hitTestable().evaluate().isEmpty; i++) { // 배우기 목록이 보이면 그만(뒤로 가기가 탭을 바꾸지 않게)
        await nav0(t).maybePop();
        await _settle(t);
      }
      // 달성률 탭(IndexedStack)에도 「한글과 발음」 글자가 있어 키로 찾는다
      await t.scrollUntilVisible(find.byKey(const ValueKey('home-hangul')), 200, scrollable: find.descendant(of: find.byKey(const ValueKey('learn-list')), matching: find.byType(Scrollable)).first);
      await t.ensureVisible(find.byKey(const ValueKey('home-hangul'))); // 맨 위로 — 아래 탭 막대 밑에 걸리면 탭이 「탐색」에 눌린다
      await _settle(t, 2);
      await t.tap(find.byKey(const ValueKey('home-hangul')));
      await _settle(t);
      await _settle(t, 8);
      await _shot(t, '${e.key}_h1_hangul');
      // 한글과 발음 개편(vi 2-14): 단계 줄 → 글자 띠 → 아래 칸. 음절표는 앱바 버튼.
      await t.tap(find.byKey(const ValueKey('hangul-step-2')));
      await _settle(t);
      await t.tap(find.byKey(const ValueKey('hangul-pick-plain-ㄱ')));
      await _settle(t, 8);
      expect(find.text('ㄱ · 기역'), findsOneWidget);
      await _shot(t, '${e.key}_h2_letter');
      await t.tap(find.byKey(const ValueKey('hangul-step-1')));
      await _settle(t);
      await t.tap(find.byKey(const ValueKey('hangul-pick-vowel-ㅡ')));
      await _settle(t, 8);
      await _shot(t, '${e.key}_h3_vowel');
      await t.tap(find.byKey(const ValueKey('hangul-syllables')));
      await _settle(t, 8);
      await _shot(t, '${e.key}_h4_syll');
      t.state<NavigatorState>(find.ancestor(of: find.byType(HangulSyllableTableScreen), matching: find.byType(Navigator)).first).maybePop();
      await _settle(t);
      t.state<NavigatorState>(find.ancestor(of: find.byType(HangulChartScreen), matching: find.byType(Navigator)).first).maybePop();
      await _settle(t);

      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      final ep = DramaService.instance.list('R1').first;
      nav.push(MaterialPageRoute(builder: (_) => PictureCardScreen.episode(ep)));
      await _settle(t);
      await _shot(t, '${e.key}_7_card');
      await t.tap(find.text('탭해서 확인'));
      await _settle(t);
      await _shot(t, '${e.key}_8_card_back');
      for (var i = 0; i < ep.turns.length; i++) {
        await t.tap(find.text('맞았어요'));
        await _settle(t, 3);
      }
      expect(find.textContaining('끝! 맞음'), findsOneWidget);
      nav.pop();
      await _settle(t);

      nav.push(MaterialPageRoute(builder: (_) => EpisodeScreen(ep: ep)));
      await _settle(t);
      if (find.text('나중에').evaluate().isNotEmpty) await tap('나중에');
      await _shot(t, '${e.key}_9_episode');
      nav.pop();
      await _settle(t);
    });
  }
}
