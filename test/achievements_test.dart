import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/core/embed_env.dart';
import 'package:k_universe/features/hangul/hangul_phonetics.dart';
import 'package:k_universe/features/progress/progress_screen.dart';
import 'package:k_universe/services/achievements.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 달성률·배지(vi 체크리스트 2-8) — 갈래별 전체 수, 배지 30개, 기록하면 오름, 연속 일수, 탭 화면.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('달성률: 갈래별 전체 수가 잡히고 배지는 30개, 기록하면 오른다', () async {
    SharedPreferences.setMockInitialValues({});
    Achieve.resetCache();
    final s0 = await Achieve.snapshot();
    expect(s0.badges.length, 30);
    expect(s0.badges.map((b) => b.id).toSet().length, 30);
    expect(s0.earned, 0);
    expect(s0.overall, 0);
    for (final a in s0.areas) {
      expect(a.total, greaterThan(0), reason: a.key);
    }
    expect(s0.areas.map((a) => a.key), containsAll(['hangul', 'sense', 'l0', 'dlg_L1', 'speak', 'cliff']));
    expect(s0.areas.map((a) => a.title).where((t) => t.contains('L0A') || t.contains('L0B')), isEmpty);
    expect(s0.area('hangul')!.total, 19 + 21 + 7);
    expect(s0.area('speak')!.total, 3); // 아직 본 편이 없으면 예시 10문장 한 세트 × 3단계

    for (final j in consonants) {
      await Achieve.mark('hangul', Achieve.jamoId(j));
    }
    await Achieve.mark('hangul', Achieve.jamoId(batchim.first)); // 받침 ㄱ 은 자음 ㄱ 과 따로 센다
    final p = await SharedPreferences.getInstance();
    await p.setInt(pk('speak_rate_sample_1'), 85);
    final s1 = await Achieve.snapshot();
    expect(s1.area('hangul')!.done, 20);
    expect(s1.badges.firstWhere((b) => b.id == 'hangulC').earned, isTrue);
    expect(s1.badges.firstWhere((b) => b.id == 'hangulV').earned, isFalse);
    expect(s1.badges.firstWhere((b) => b.id == 'speak1').earned, isTrue);
    expect(s1.area('speak')!.done, 1);
    expect(s1.streak, 1);
    expect(s1.overall, greaterThan(0));
  });

  test('연속 일수: 오늘 아직 안 했어도 어제까지 이어지면 센다', () {
    expect(Achieve.streakOf({'2026-12-01', '2026-12-02', '2026-12-03'}, DateTime(2026, 12, 3)), 3);
    expect(Achieve.streakOf({'2026-12-01', '2026-12-02'}, DateTime(2026, 12, 3)), 2);
    expect(Achieve.streakOf({'2026-12-01'}, DateTime(2026, 12, 3)), 0);
  });

  testWidgets('달성률 탭: 전체 %·갈래 막대·배지 30칸, 요약 띠', (t) async {
    SharedPreferences.setMockInitialValues({});
    Achieve.resetCache();
    t.view.physicalSize = const Size(390, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Column(children: [AchSummaryStrip(), Expanded(child: ProgressPane())]))));
    for (var i = 0; i < 40 && find.byKey(const ValueKey('ach-overall')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump();
    }
    expect(find.byKey(const ValueKey('ach-overall')), findsOneWidget);
    expect(find.byKey(const ValueKey('ach-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('ach-area-l0')), findsOneWidget);
    expect(find.byKey(const ValueKey('ach-badge-all'), skipOffstage: false), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
