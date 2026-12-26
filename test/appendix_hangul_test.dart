import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:k_universe/data/basic_words.dart';
import 'package:k_universe/db/database.dart';
import 'package:k_universe/drama/episode_words.dart';
import 'package:k_universe/drama/lemma_chips.dart';
import 'package:k_universe/features/appendix/appendix_screen.dart';
import 'package:k_universe/features/appendix/keyboard_practice_screen.dart';
import 'package:k_universe/features/hangul/hangul_chart_screen.dart';
import 'package:k_universe/features/hangul/hangul_lessons.dart';
import 'package:k_universe/features/l0/l0_course_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 부록(기초 어휘·키보드 연습)과 새 「한글과 발음」 — vi 체크리스트 2-13·2-14.
/// SHOTS=<폴더> 를 주면 화면을 PNG 로 남긴다(눈으로 확인용).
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

Widget _app(Widget home) => RepaintBoundary(key: const ValueKey('shot'), child: MaterialApp(home: home));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final words = BasicWords.parse(File('assets/seed/vocab.json').readAsStringSync());
  final l0 = L0Data.parse(File('assets/data/sentences/ko_l0_sentences.json').readAsStringSync());

  setUpAll(() async {
    HangulChartScreen.muted = true;
    WordFlashcardScreen.muted = true;
    KeyboardPracticeScreen.muted = true;
    SharedPreferences.setMockInitialValues({});
    await BasicWords.load(); // 진짜 비동기에서 미리 읽어 둔다(화면은 캐시된 결과를 받음)
    final font = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf');
    if (font.existsSync()) {
      final bytes = font.readAsBytesSync();
      for (final fam in ['Roboto', '']) {
        await (FontLoader(fam.isEmpty ? 'sans' : fam)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }
    }
  });

  test('단어장 뜻·읽기 — 다른 낱말 뜻이 붙지 않고, 회화에 없는 낱말도 읽기가 있다', () {
    final en = {for (final w in jsonDecode(File('assets/seed/vocab.json').readAsStringSync()) as List) w['word'] as String: w['gloss_en'] as String};
    for (final (w, g) in [('강', 'river'), ('달', 'moon'), ('배우', 'actor'), ('삶', 'life'), ('시험', 'exam'), ('길', 'road'), ('비', 'rain')]) {
      expect(en[w], startsWith(g), reason: w);
    }
    final rd = (jsonDecode(File('assets/seed/readings.json').readAsStringSync()) as Map).cast<String, String>();
    expect(rd['강'], 'gang');
    expect(rd['못하다'], 'motada');
    expect(rd.keys.every(en.containsKey), isTrue);
    expect(rd.values.every((r) => RegExp(r'^[a-z]+$').hasMatch(r)), isTrue);
  });

  test('기초 어휘 — L0·L1 내용어만(어미·조사·거친 말 없음), 순위 215위 안', () {
    final b = BasicWords.l0l1(words);
    expect(b.length, inInclusiveRange(100, 215));
    expect(b.every((w) => w.rank <= 215 && w.pos != 'grammar' && !w.en.startsWith('(')), isTrue);
    expect(b.any((w) => BasicWords.skip.contains(w.word)), isFalse);
    expect(b.map((w) => w.word), containsAll(['가다', '먹다', '친구']));
  });

  test('욕설은 단어 목록에도, 회화 낱말 칩·새 단어에도 나오지 않는다(12-26)', () async {
    expect(BasicWords.profane, containsAll(['씨발', '지랄']));
    expect(BasicWords.skip, containsAll(BasicWords.profane));
    expect(BasicWords.profane.intersection({'새끼', '꺼지다', '놈'}), isEmpty); // 보통 뜻이 있는 말은 그대로
    expect(words.any((w) => BasicWords.profane.contains(w.word)), isFalse);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.batch((b) => b.insertAll(db.vocab, [
          for (final (i, w) in ['씨발', '지랄', '사랑'].indexed) VocabCompanion.insert(rank: i + 1, word: w, glossEn: const Value('x')),
        ]));
    expect((await lookupLemmas(db, ['씨발', '지랄', '사랑'])).keys, ['사랑']);
    expect((await EpisodeWords.known(db, 104)).exact.keys, ['사랑']);
  });

  test('이름 조각·「자살」은 단어 카드로 내지 않고, 「계」는 회화에서 뜻이 나온다(12-26)', () {
    final out = BasicWords.notCards(jsonDecode(File('assets/data/grammar/grammar_pieces_ko.json').readAsStringSync()) as Map<String, dynamic>);
    expect(out, containsAll(['윤', '희', '태', '계', '민', '으', '홍', '송', '잉', '경', '자살', '옥', '새끼', '씨발']));
    expect(out, isNot(contains('똥'))); // 흔한 생활 낱말 — 그대로 둔다
    final gye = (jsonDecode(File('assets/seed/vocab.json').readAsStringSync()) as List).firstWhere((w) => w['word'] == '계')['gloss_en'];
    expect(gye, 'savings club (gye)');
    for (final f in Directory('assets/data/i18n_content').listSync().whereType<File>().where((f) => f.path.endsWith('.json') && !f.path.endsWith('/en.json'))) {
      expect((jsonDecode(f.readAsStringSync())['s'] as Map)[gye], isNotNull, reason: f.path);
    }
  });

  test('한글 단계 — 모음 21·자음 19·받침 7이 빠짐없이 한 번씩', () {
    final all = [for (final s in hangulSteps) ...s.units];
    expect(all.length, 21 + 19 + 7);
    expect(hangulSteps.map((s) => s.units.length).toList(), [10, 10, 9, 11, 7]);
    for (final j in all) {
      expect(whyOf(j), isNotEmpty, reason: '${j.kind} ${j.ch}');
    }
  });

  test('예시 낱말 — 그 글자가 들어 있고, 소리가 바뀌는 자리는 피한다', () {
    final g = hangulSteps[1].units.first; // ㄱ
    final ex = examplesFor(g, words);
    expect(ex.map((w) => w.word), contains('가다'));
    expect(ex.length, lessThanOrEqualTo(12));
    final fin = hangulSteps[4].units.firstWhere((j) => j.ch == 'ㄱ'); // 받침 ㄱ
    final fx = examplesFor(fin, words).map((w) => w.word);
    expect(fx, contains('먹다'));
    expect(fx, isNot(contains('먹어'))); // 뒤에 ㅇ 이 오면 넘어간다
    // 글자마다 몇 개인지(0 이어도 화면은 상자를 숨긴다)
    final empty = [for (final s in hangulSteps) for (final j in s.units) if (examplesFor(j, words).isEmpty) '${j.kind}:${j.ch}'];
    expect(empty.length, lessThan(8), reason: empty.join(' '));
  });

  test('치는 순서 — 두벌식 자모와 영문 자판', () {
    expect(jamoKeys('안녕하세요.'), 'ㅇㅏㄴㄴㅕㅇㅎㅏㅅㅔㅇㅛ');
    expect(qwertyKeys('안녕하세요'), 'dkssudgktpdy');
    expect(jamoKeys('괜찮아요'), 'ㄱㅗㅐㄴㅊㅏㄴㅎㅇㅏㅇㅛ');
    expect(koSame('네, 좋아요!', '네 좋아요'), isTrue);
    expect(koSame('네', '내'), isFalse);
    final sets = KeyboardData.sets(l0);
    expect(sets.length, (l0.length / 20).ceil());
    expect(sets.first.items.length, 20);
  });

  testWidgets('한글과 발음 — 단계·글자 띠를 고르면 아래가 바뀐다', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(const HangulChartScreen()));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('ㅏ · 아'), findsOneWidget);
    await _shot(t, 'hangul_1_vowel');
    await t.tap(find.byKey(const ValueKey('hangul-step-2')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('hangul-pick-plain-ㄱ')));
    await t.pump();
    expect(find.text('ㄱ · 기역'), findsOneWidget);
    expect(find.textContaining('Neither g nor k'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('hangul-ex-가다')), 200, scrollable: find.byType(Scrollable).last);
    await _shot(t, 'hangul_2_g');
    await t.drag(find.byKey(const ValueKey('hangul-pick-plain-ㄱ')), const Offset(-300, 0));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('hangul-pick-plain-ㅈ')));
    await t.pump();
    await _shot(t, 'hangul_3_j');
    await t.tap(find.byKey(const ValueKey('hangul-pick-plain-ㅁ')));
    await t.pump();
    await _shot(t, 'hangul_3b_m');
    await t.tap(find.byKey(const ValueKey('hangul-step-3')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('hangul-pick-aspirated-ㅍ')));
    await t.pump();
    await _shot(t, 'hangul_3c_p');
    await t.tap(find.byKey(const ValueKey('hangul-step-1')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('hangul-pick-vowel-ㅜ')));
    await t.pump();
    await _shot(t, 'hangul_3d_u');
    await t.tap(find.byKey(const ValueKey('hangul-pick-vowel-ㅣ')));
    await t.pump();
    await _shot(t, 'hangul_3e_i');
    await t.tap(find.byKey(const ValueKey('hangul-step-5')));
    await t.pump();
    expect(find.textContaining('받침 ㄱ'), findsOneWidget);
    await _shot(t, 'hangul_4_batchim');
    await t.tap(find.byKey(const ValueKey('hangul-syllables')));
    await t.pumpAndSettle();
    expect(find.text('가'), findsWidgets);
  });

  testWidgets('부록 — 기초 어휘 묶음 → 카드 → 플래시카드', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(const AppendixScreen()));
    await _shot(t, 'appendix_1');
    await t.tap(find.byKey(const ValueKey('appendix-basic')));
    await t.pump();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50))); // 미리 읽은 낱말 목록의 then 이 진짜 이벤트 루프에서 돈다
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('basic-unit-1')), findsOneWidget);
    await _shot(t, 'appendix_2_units');
    await t.tap(find.byKey(const ValueKey('basic-unit-1')));
    await t.pumpAndSettle();
    await _shot(t, 'appendix_3_cards');
    await t.tap(find.byKey(const ValueKey('basic-flash')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('flash-back')), findsNothing);
    await t.tap(find.byKey(const ValueKey('flash-card')));
    await t.pump();
    expect(find.byKey(const ValueKey('flash-back')), findsOneWidget);
    await _shot(t, 'appendix_4_flash');
    for (var i = 0; i < 20; i++) {
      await t.tap(find.byKey(ValueKey(i == 0 ? 'flash-again' : 'flash-known')));
      await t.pump();
    }
    expect(find.byKey(const ValueKey('flash-retry')), findsOneWidget);
  });

  testWidgets('키보드 연습 — 맞게 치면 다음, 다 치면 묶음 완료', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final set = TypeSet('l0_1', '자주 쓰는 문장 · 1', l0.take(2).toList());
    await t.pumpWidget(_app(TypingScreen(set: set)));
    await t.pump();
    expect(find.byKey(const ValueKey('kbd-hint')), findsOneWidget);
    await _shot(t, 'keyboard_1');
    for (final it in set.items) {
      await t.enterText(find.byKey(const ValueKey('kbd-input')), it.ko);
      await t.pump();
      expect(find.text('다음'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('kbd-next')));
      await t.pumpAndSettle();
    }
    expect((await KeyboardProgress.done()).contains('l0_1'), isTrue);
  });
}
