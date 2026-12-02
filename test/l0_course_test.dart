import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/features/l0/l0_course_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L0 「자주 쓰는 문장」 — 자료 형식, 하루 20문장·누적 복습 범위, 칭찬(꾸짖는 말 없음), 화면 목록과 화면 ID 일치.
void main() {
  final raw = File('assets/data/sentences/ko_l0_sentences.json').readAsStringSync();
  final all = L0Data.parse(raw);

  test('문장 200개 안팎 · 번호가 겹치지 않고 독음·뜻이 있다', () {
    expect(all.length, inInclusiveRange(180, 240));
    expect(all.map((x) => x.id).toSet().length, all.length);
    expect(all.every((x) => x.ko.isNotEmpty && x.rd.isNotEmpty && x.en.isNotEmpty), isTrue);
  });

  test('하루 20문장 · N일차 누적 복습 = 전날까지 전부', () {
    expect(L0Data.dayCount(all), (all.length / 20).ceil());
    expect(L0Data.newOf(all, 1).length, 20);
    expect(L0Data.reviewOf(all, 1), isEmpty);
    expect(L0Data.reviewOf(all, 3).length, 40);
    expect(L0Data.rate({all[0].id}, L0Data.reviewOf(all, 2)), 5);
  });

  test('칭찬 — 처음·매일·오랜만 모두 칭찬, 고지는 한 번만', () async {
    SharedPreferences.setMockInitialValues({});
    final d = DateTime(2026, 12, 2);
    expect((await L0Cheer.record(12, now: d)).length, 2); // 10% 고지 + 첫 복습
    expect((await L0Cheer.record(15, now: d)).length, 1); // 같은 고지는 다시 안 함
    expect((await L0Cheer.record(15, now: d.add(const Duration(days: 1)))).single, contains('2'));
    expect((await L0Cheer.record(0, now: d.add(const Duration(days: 30)))).single, isNotEmpty);
  });

  test('화면 목록에 l0/day1~N 이 무료로 있다', () {
    final cat = {for (final p in (jsonDecode(File('tool/usage_catalog.json').readAsStringSync())['pages'] as List)) p['page']: p['tier']};
    for (var d = 1; d <= L0Data.dayCount(all); d++) {
      expect(cat['l0/day$d'], 'free');
    }
  });

  testWidgets('누적 복습 카드 — 뒤집고 체크하면 달성률과 칭찬이 나온다', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(MaterialApp(home: L0ReviewScreen(items: all.take(2).toList(), day: 2)));
    expect(find.text(all[0].en), findsOneWidget);
    expect(find.text(all[0].ko), findsNothing);
    await t.tap(find.byKey(const ValueKey('l0-card')));
    await t.pump();
    expect(find.text(all[0].ko), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('l0-know')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('l0-not-yet')));
    await t.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
    expect(find.byKey(const ValueKey('l0-done')), findsOneWidget);
    expect((await L0Progress.reviewed()).contains('2'), isTrue);
  });
}
