// 영어 화면 네 곳 확인(uk 12-10 READY/EN_SCREEN_CHECK.md) — 언어감각·한자/조사·커리큘럼·한글.
// 실행: python3 tools/pane_shots.py <UDID> <폴더> integration_test/en_check_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:k_universe/app.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/curriculum/curriculum_screen.dart';
import 'package:k_universe/db/database.dart';
import 'package:k_universe/db/seed_loader.dart';
import 'package:k_universe/drama/drama_service.dart';
import 'package:k_universe/features/hangul/hangul_chart_screen.dart';
import 'package:k_universe/features/hangul/hangul_phonetics.dart';
import 'package:k_universe/features/hangul/hangul_sound_sheet.dart';
import 'package:k_universe/features/hanja/hanja_practice_screen.dart';
import 'package:k_universe/features/loanwords/loanword_screen.dart';
import 'package:k_universe/features/particles/particles_screen.dart';
import 'package:k_universe/features/sense/sense_course_screen.dart';
import 'package:k_universe/review/review_service.dart';
import 'package:k_universe/services/content_sync.dart';
import 'package:k_universe/services/learner_prefs.dart';
import 'package:k_universe/state/app_state.dart';
import 'package:provider/provider.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name, {int before = 2500}) async {
    await wait(t, before);
    // ignore: avoid_print
    print('SHOT:$name');
    await wait(t, 2000);
  }

  testWidgets('en check', timeout: const Timeout(Duration(minutes: 20)), (t) async {
    final db = AppDatabase();
    await SeedLoader(db).ensureSeeded();
    await AppLangPrefs.set(AppLang.en);
    await LearnerPrefs.load();
    await LearnerPrefs.setName('Alex');
    await ReviewService.instance.load();
    await ContentSync.instance.init(large: true).timeout(const Duration(seconds: 30), onTimeout: () => false);
    await DramaService.instance.ensureLoaded();
    HangulChartScreen.muted = true;
    await t.pumpWidget(MultiProvider(
      providers: [Provider<AppDatabase>.value(value: db), ChangeNotifierProvider(create: (_) => AppState())],
      child: const KUniverseApp(),
    ));
    await wait(t, 3000);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    BuildContext ctx() => t.element(find.byType(Scaffold).last);
    Future<void> scroll(String name, {double dy = -500}) async {
      final sc = find.byType(Scrollable);
      if (sc.evaluate().isEmpty) return;
      await t.drag(sc.last, Offset(0, dy), warnIfMissed: false);
      await shot(t, name, before: 1200);
    }

    Future<void> back() async {
      nav.pop();
      await wait(t, 900);
    }

    // ── 1. 언어감각: 목록 · 이야기 회차(말하는 사람·각주) · 설명 회차(머리·💡)
    nav.push(MaterialPageRoute(builder: (_) => const SenseCourseScreen()));
    await shot(t, '01_sense_list');
    await scroll('02_sense_list_more', dy: -900);
    await back();
    nav.push(MaterialPageRoute(builder: (_) => const SenseLessonScreen(index: 0)));
    await shot(t, '03_sense_talk');
    await scroll('04_sense_talk_more', dy: -1600);
    await back();
    nav.push(MaterialPageRoute(builder: (_) => const SenseLessonScreen(index: 1)));
    await shot(t, '05_sense_points');
    await back();

    // ── 2. 한자(어근)·조사·어미(활용)·외래어
    nav.push(MaterialPageRoute(builder: (_) => const HanjaPracticeScreen()));
    await shot(t, '06_hanja_list');
    await back();
    final days = await HanjaPractice.days();
    nav.push(MaterialPageRoute(builder: (_) => HanjaPracticeDayScreen(day: 1, families: days.first)));
    await shot(t, '07_hanja_day');
    await back();
    nav.push(MaterialPageRoute(builder: (_) => const ParticlesScreen()));
    await shot(t, '08_particles');
    await back();
    nav.push(MaterialPageRoute(builder: (_) => const LoanwordScreen(rulesFirst: true)));
    await shot(t, '09_loanword_rules');
    await back();

    // ── 3. 커리큘럼: 단계 고르기(단계 이름·설명·「N편」)
    nav.push(MaterialPageRoute(builder: (_) => const CurriculumScreen()));
    await shot(t, '10_curriculum', before: 3500);
    await scroll('11_curriculum_more', dy: -700);
    await back();

    // ── 4. 한글: 글자 시트·발음 설명·음절표
    nav.push(MaterialPageRoute(builder: (_) => const HangulChartScreen()));
    await shot(t, '12_hangul');
    await scroll('13_hangul_more', dy: -600);
    showHangulSoundSheet(ctx(), vowels.firstWhere((j) => j.ch == 'ㅡ'));
    await shot(t, '14_hangul_sound');
    nav.pop();
    await wait(t, 800);
    await back();
    nav.push(MaterialPageRoute(builder: (_) => const HangulSyllableTableScreen()));
    await shot(t, '15_syllables');
    await back();
    await AppLangPrefs.set(AppLang.ko);
  });
}
