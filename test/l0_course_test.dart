import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/features/l0/l0_course_screen.dart';
import 'package:k_universe/features/l0/l0_intro.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L0 「자주 쓰는 문장」 — 자료 형식, 상황 묶음·누적 복습 범위·옛 기록 옮기기, 칭찬(꾸짖는 말 없음), 화면 목록과 화면 ID 일치.
void main() {
  final raw = File('assets/data/sentences/ko_l0_sentences.json').readAsStringSync();
  final all = L0Data.parse(raw);

  test('문장 200개 안팎 · 번호가 겹치지 않고 독음·뜻이 있다', () {
    expect(all.length, inInclusiveRange(180, 240));
    expect(all.map((x) => x.id).toSet().length, all.length);
    expect(all.every((x) => x.ko.isNotEmpty && x.rd.isNotEmpty && x.en.isNotEmpty), isTrue);
  });

  final table = L0Data.parseBundles(File('assets/data/sentences/ko_l0_bundles.json').readAsStringSync());

  test('상황 묶음 — 문장이 빠짐·겹침 없이 묶음에 한 번씩, 묶음은 12문장 안팎, 장소는 지도에 있다', () {
    final ids = [for (final b in table) ...b.ids];
    expect(ids.toSet().length, ids.length);
    expect(ids.toSet(), all.map((x) => x.id).toSet());
    expect(table.every((b) => b.ids.length >= 6 && b.ids.length <= 14), isTrue);
    final places = {for (final p in (jsonDecode(File('assets/data/map_places.json').readAsStringSync())['places'] as List)) p['id']};
    expect(table.every((b) => places.contains(b.place)), isTrue);
    final words = [for (final b in table) ...b.words.map((w) => w.w)];
    expect(words.toSet().length, words.length, reason: '새 단어는 한 묶음에만');
  });

  test('묶음 차례 · N묶음 누적 복습 = 앞 묶음 전부', () {
    final arr = L0Data.arrange(all, table);
    expect(arr.length, all.length);
    expect(L0Data.dayCount(arr), table.length);
    expect(L0Data.newOf(arr, 1).map((x) => x.id), table[0].ids);
    expect(L0Data.reviewOf(arr, 1), isEmpty);
    expect(L0Data.reviewOf(arr, 3).length, table[0].ids.length + table[1].ids.length);
    expect(L0Data.titleOf(1), table[0].title);
    expect(L0Data.rate({arr[0].id}, L0Data.newOf(arr, 1)), (100 / table[0].ids.length).round());
    // 표가 없으면 12개씩
    final plain = L0Data.arrange(all, const []);
    expect(L0Data.newOf(plain, 1).length, 12);
    expect(L0Data.dayCount(plain), (all.length / 12).ceil());
    L0Data.arrange(all, table);
  });

  test('옛 하루 20문장 기록이 묶음 기록으로 옮겨진다(옛 키는 그대로)', () async {
    SharedPreferences.setMockInitialValues({'ko_l0_days_v1': ['1', '2'], 'ko_l0_reviewed_v1': ['2'], 'ko_l0_known_v1': ['s001']});
    await L0Progress.migrate(all, table);
    final seen = await L0Progress.days();
    // 1·2일차 = s001~s040 — 문장이 모두 그 안에 있는 묶음만 「본 묶음」
    for (final b in table) {
      final inside = b.ids.every((id) => all.indexWhere((x) => x.id == id) < 40);
      expect(seen.contains(b.id), inside, reason: b.id);
    }
    expect(await L0Progress.known(), {'s001'});
    final p = await SharedPreferences.getInstance();
    expect(p.getStringList('ko_l0_days_v1'), ['1', '2']);
    // 두 번째는 다시 하지 않는다
    await L0Progress.markSeen('x');
    await L0Progress.migrate(all, table);
    expect((await L0Progress.days()).contains('x'), isTrue);
  });

  test('옛 기록 10일 전부 → 묶음 전부 본 것, 복습도 옮겨진다', () async {
    SharedPreferences.setMockInitialValues({'ko_l0_days_v1': [for (var d = 1; d <= 10; d++) '$d'], 'ko_l0_reviewed_v1': ['10', '11']});
    await L0Progress.migrate(all, table);
    expect((await L0Progress.days()).length, table.length);
    expect((await L0Progress.reviewed()).length, greaterThan(table.length ~/ 2));
  });

  test('문법 한 장 — 문법 사항 표가 있으면 묶음 문장에서 사항을 찾는다', () {
    final f = File('assets/data/grammar/points_ko.json');
    if (!f.existsSync()) return;
    final points = L0Grammar.parse(f.readAsStringSync());
    expect(points, isNotEmpty);
    final arr = L0Data.arrange(all, table);
    var hit = 0;
    for (var n = 1; n <= table.length; n++) {
      if (L0Grammar.pick(points, L0Data.newOf(arr, n)).isNotEmpty) hit++;
    }
    expect(hit, greaterThan(table.length - 3));
  });

  test('칭찬 — 처음·매일·오랜만 모두 칭찬, 고지는 한 번만', () async {
    SharedPreferences.setMockInitialValues({});
    final d = DateTime(2026, 12, 2);
    expect((await L0Cheer.record(12, now: d)).length, 2); // 10% 고지 + 첫 복습
    expect((await L0Cheer.record(15, now: d)).length, 1); // 같은 고지는 다시 안 함
    expect((await L0Cheer.record(15, now: d.add(const Duration(days: 1)))).single, contains('2'));
    expect((await L0Cheer.record(0, now: d.add(const Duration(days: 30)))).single, isNotEmpty);
  });

  test('화면 목록에 l0/day1~N(묶음 차례)이 무료로 있다', () {
    final cat = {for (final p in (jsonDecode(File('tool/usage_catalog.json').readAsStringSync())['pages'] as List)) p['page']: p['tier']};
    for (var d = 1; d <= table.length; d++) {
      expect(cat['l0/day$d'], 'free');
    }
  });

  testWidgets('누적 복습 카드 — 뒤집고 체크하면 달성률과 칭찬이 나온다', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(MaterialApp(home: L0ReviewScreen(items: all.take(2).toList(), bundle: 'answer')));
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
    expect((await L0Progress.reviewed()).contains('answer'), isTrue);
    expect(find.byKey(const ValueKey('l0-review-speak')), findsOneWidget);
  });
}
