import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:k_universe/data/entitlement.dart';
import 'package:k_universe/data/usage_pages.dart';
import 'package:k_universe/features/topik/topik_practice_screen.dart';

/// TOPIK 말하기 실전연습 — 자료(assets/data/topik/practice_ko.json)·틀 채우기·잠금·열람 목록.
void main() {
  final d = jsonDecode(File('assets/data/topik/practice_ko.json').readAsStringSync()) as Map<String, dynamic>;
  final topics = (d['topics'] as List).cast<Map<String, dynamic>>();
  Map<String, Map<String, dynamic>> slotsOf(Map<String, dynamic> t) => {for (final s in (t['slots'] as List).cast<Map<String, dynamic>>()) s['id'] as String: s};

  test('여섯 단계에 주제가 있고, 어떤 보기를 골라도 빈칸·괄호가 남지 않는다', () {
    expect({for (final t in topics) t['level']}, {1, 2, 3, 4, 5, 6});
    for (final t in topics) {
      final slots = slotsOf(t);
      for (var k = 0; k < 6; k++) {
        // 칸 차례대로 고른다 — when 은 앞 칸 답에 따라 걸러진 보기에서
        final ans = <String, String>{};
        for (final s in slots.values) {
          final opts = TopikPractice.options(s, ans);
          expect(opts, isNotEmpty, reason: '${t['id']}/${s['id']}');
          ans[s['id'] as String] = opts[k % opts.length]['ko'] as String;
        }
        for (final lv in ['basic', 'upgraded']) {
          for (final l in (t[lv] as List).cast<Map<String, dynamic>>()) {
            final ko = TopikPractice.fill(l['ko'] as String, slots, ans), en = TopikPractice.fill(l['en'] as String, slots, ans, en: true);
            expect(RegExp(r'[{}\[\]]').hasMatch('$ko $en'), false, reason: '$ko | $en');
            expect(ko.trim().isNotEmpty && en.trim().isNotEmpty, true);
          }
        }
      }
    }
  });

  test('조사가 받침에 맞는다', () {
    final food = topics.firstWhere((t) => t['id'] == 'food');
    final line = (food['basic'] as List).first['ko'] as String;
    expect(TopikPractice.fill(line, slotsOf(food), {'food': '비빔밥'}), '제가 제일 좋아하는 한국 음식은 비빔밥이에요.');
    expect(TopikPractice.fill(line, slotsOf(food), {'food': '김치찌개'}), '제가 제일 좋아하는 한국 음식은 김치찌개예요.');
    expect(TopikPractice.josa('서울숲', '으로/로'), '으로');
    expect(TopikPractice.josa('한강 공원', '으로/로'), '으로');
    expect(TopikPractice.josa('바닷가', '으로/로'), '로');
    expect(TopikPractice.josa('서울', '으로/로'), '로');
    expect(TopikPractice.josa('일곱 시 반', '이/가'), '이');
  });

  test('의견 문제는 고른 쪽에 맞는 이유만 보인다', () {
    final t = topics.firstWhere((t) => t['id'] == 'online_class');
    final r1 = slotsOf(t)['r1']!;
    final on = TopikPractice.options(r1, {'side': '온라인 수업'}), off = TopikPractice.options(r1, {'side': '교실 수업'});
    expect(on.map((o) => o['ko']).toSet().intersection(off.map((o) => o['ko']).toSet()), isEmpty);
    expect(on.length + off.length, (r1['options'] as List).length);
  });

  test('어긋나는 조합은 고를 수 없다 — 작은 옷에 「한 사이즈 작은 걸로」, 삼계탕에 「매콤해서」, 배탈에 「비를 맞아서」', () {
    List<String> ko(String topic, String slot, Map<String, String> ans) =>
        [for (final o in TopikPractice.options(slotsOf(topics.firstWhere((t) => t['id'] == topic))[slot]!, ans)) o['ko'] as String];
    final small = ko('exchange', 'want', {'problem': '사이즈가 좀 작아서'});
    expect(small, contains('한 사이즈 큰 걸로'));
    expect(small, isNot(contains('한 사이즈 작은 걸로')));
    expect(ko('exchange', 'want', {'problem': '사이즈가 좀 커서'}), isNot(contains('한 사이즈 큰 걸로')));
    expect(ko('food', 'reason', {'food': '삼계탕'}), isNot(contains('매콤해서')));
    expect(ko('food', 'reason', {'food': '떡볶이'}), contains('매콤해서')); // when 이 목록일 때
    expect(ko('clinic', 'cause', {'symptom': '배탈'}), isNot(contains('비를 맞아서')));
  });

  test('5단계는 그래프 자료(막대·선), 3단계는 그림 칸(비면 장면 설명 네 줄)', () {
    for (final t in topics) {
      if (t['level'] == 5) {
        final charts = (t['charts'] as List).cast<Map<String, dynamic>>();
        expect(charts, isNotEmpty, reason: t['id'] as String);
        for (final c in charts) {
          expect(['bar', 'line'], contains(c['type']));
          expect((c['labels'] as List).length, (c['values'] as List).length);
          expect(c['note'], '연습용 가상 자료');
        }
      }
      if (t['level'] == 3) {
        expect(t['images'], isA<List>(), reason: t['id'] as String);
        expect((t['info'] as List).length, 4, reason: t['id'] as String);
      }
    }
  });

  test('화자는 외국인 학습자(알렉스·스텔라) — 한국인이라고 하지 않는다', () {
    final all = jsonEncode(d);
    expect(all.contains('한국 사람이에요') || all.contains('한국인이에요') || all.contains("I'm Korean"), false);
  });

  test('잠금·열람 목록 — 첫 주제만 free, 나머지 프로+TOPIK(exam)', () {
    final cat = {
      for (final p in (jsonDecode(File('tool/usage_catalog.json').readAsStringSync())['pages'] as List).cast<Map<String, dynamic>>()) p['page'] as String: p['tier'] as String,
    };
    Entitlement.examForTest = false;
    Entitlement.premiumForTest = true; // 프로 이용권만으로는 안 열린다
    addTearDown(() {
      Entitlement.examForTest = null;
      Entitlement.premiumForTest = null;
    });
    for (var i = 0; i < topics.length; i++) {
      expect(cat[UsagePages.topik(topics[i]['id'] as String)], TopikPractice.locked(i) ? 'exam' : 'free', reason: topics[i]['id'] as String);
    }
    expect(TopikPractice.locked(0), false);
    expect(TopikPractice.locked(5), true);
    Entitlement.examForTest = true;
    expect(TopikPractice.locked(5), false);
  });

  testWidgets('화면: 기본 고르기 → 보기 고르기 → 내 답안 → 고른 말 가리기', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final t = topics.firstWhere((t) => t['id'] == 'intro');
    await tester.pumpWidget(MaterialApp(home: TopikPracticeScreen(topic: t)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('topik-level-basic')));
    await tester.pumpAndSettle();
    for (final pick in ['스텔라', '캐나다', '여행하러', '요리']) {
      await tester.tap(find.text(pick));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('저는 스텔라예요.', findRichText: true), findsOneWidget);
    expect(find.text('My hobby is cooking.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('topik-hide-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('스텔라', findRichText: true), findsNothing);
  });

  testWidgets('화면: 자료 설명하기 주제는 그래프를 그린다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final t = topics.firstWhere((t) => t['id'] == 'tourists');
    await tester.pumpWidget(MaterialApp(home: TopikPracticeScreen(topic: t)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('topik-chart-한국을 찾은 외국인 관광객 수')), findsOneWidget);
    expect(find.byKey(const ValueKey('topik-chart-방문 목적')), findsOneWidget);
    expect(find.text('35%'), findsOneWidget);
  });

  testWidgets('화면: 그림 칸이 비면 장면 설명, 있으면 네 컷', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final t = topics.firstWhere((t) => t['id'] == 'lost_phone');
    await tester.pumpWidget(MaterialApp(home: TopikPracticeScreen(topic: t)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('topik-pictures')), findsNothing);
    expect(find.textContaining('그림 1:'), findsOneWidget);
    final withPics = {...t, 'images': ['a.png', 'b.png', 'c.png', 'd.png']};
    await tester.pumpWidget(MaterialApp(home: TopikPracticeScreen(key: const ValueKey('p2'), topic: withPics)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('topik-pictures')), findsOneWidget);
  });

  test('자료 파일이 작다(150KB 미만)', () {
    expect(File('assets/data/topik/practice_ko.json').lengthSync(), lessThan(150 * 1024));
  });
}
