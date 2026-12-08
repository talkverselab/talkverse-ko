// uk 리뷰용 화면별 캡처(12-08 공지). 실행: python3 tools/pane_shots.py <UDID> <폴더> integration_test/review_shots_test.dart
// 한국어 화면으로 한 바퀴, 영어 화면으로 ①④⑤⑥⑫ 를 한 번 더. 파일 이름 = NN_<화면>_<ko|en>.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:k_universe/app.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/db/database.dart';
import 'package:k_universe/db/seed_loader.dart';
import 'package:k_universe/drama/drama_service.dart';
import 'package:k_universe/drama/episode_screen.dart';
import 'package:k_universe/features/appendix/appendix_screen.dart';
import 'package:k_universe/features/course/dialogue_level_screen.dart';
import 'package:k_universe/features/hangul/hangul_chart_screen.dart';
import 'package:k_universe/features/hanja/hanja_practice_screen.dart';
import 'package:k_universe/features/l0/l0_course_screen.dart';
import 'package:k_universe/features/loanwords/loanword_screen.dart';
import 'package:k_universe/features/particles/particles_screen.dart';
import 'package:k_universe/features/sense/sense_course_screen.dart';
import 'package:k_universe/features/topik/topik_menu_screen.dart';
import 'package:k_universe/features/vocabulary/vocabulary_screen.dart';
import 'package:k_universe/drama/card_screen.dart';
import 'package:k_universe/review/review_service.dart';
import 'package:k_universe/screens/login_screen.dart';
import 'package:k_universe/screens/paywall_screen.dart';
import 'package:k_universe/screens/ui_lang_select_screen.dart';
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

  Future<void> shot(WidgetTester t, String name) async {
    await wait(t, 2000);
    // ignore: avoid_print
    print('SHOT:$name');
    await wait(t, 2000);
  }

  testWidgets('review shots', timeout: const Timeout(Duration(minutes: 25)), (t) async {
    final db = AppDatabase();
    await SeedLoader(db).ensureSeeded();
    await AppLangPrefs.set(AppLang.ko);
    await LearnerPrefs.load();
    await LearnerPrefs.setName('Alex');
    await ReviewService.instance.load();
    await ContentSync.instance.init(large: true).timeout(const Duration(seconds: 30), onTimeout: () => false);
    await DramaService.instance.ensureLoaded();

    Future<NavigatorState> start(String lang) async {
      await t.pumpWidget(MultiProvider(
        key: ValueKey(lang),
        providers: [Provider<AppDatabase>.value(value: db), ChangeNotifierProvider(create: (_) => AppState())],
        child: const KUniverseApp(),
      ));
      await wait(t, 3000);
      return t.state<NavigatorState>(find.byType(Navigator).first);
    }

    Future<void> page(WidgetTester t, NavigatorState nav, Widget w, String name, {int ms = 2500}) async {
      nav.push(MaterialPageRoute(builder: (_) => w));
      await wait(t, ms);
      await shot(t, name);
      nav.pop();
      await wait(t, 800);
    }

    Future<void> tab(String label, String name) async {
      final f = find.text(tr(label));
      if (f.evaluate().isEmpty) return;
      await t.tap(f.last, warnIfMissed: false);
      await wait(t, 1500);
      await shot(t, name);
    }

    final old = DramaService.instance.byId('r1_love_a1') ?? DramaService.instance.list('R1').first;
    final fresh = DramaService.instance.byId('n_l1_01') ?? DramaService.instance.list('R1').firstWhere((e) => e.id.startsWith('n_'));

    // ── 한국어 화면
    var nav = await start('ko');
    await shot(t, '01_home_ko');
    await tab('복습', '02_tab_review_ko');
    await tab('탐색', '03_tab_explore_ko');
    await tab('달성률', '04_tab_progress_ko');
    await tab('프로필', '05_tab_profile_ko');
    await tab('배우기', '06_tab_learn_ko');
    await page(t, nav, const L0CourseScreen(), '07_l0_sentences_ko', ms: 3500);
    await page(t, nav, DialogueLevelScreen(level: DialogueLevel.all.first), '08_dialogue_list_ko', ms: 3000);
    await page(t, nav, EpisodeScreen(ep: old), '09_dialogue_old_ko', ms: 6000);
    await page(t, nav, EpisodeScreen(ep: fresh), '10_dialogue_new_ko', ms: 5000);
    await page(t, nav, const VocabularyScreen(), '11_words_ko', ms: 3000);
    await page(t, nav, PictureCardScreen.episode(old), '12_word_card_ko', ms: 3000);
    await page(t, nav, const HangulChartScreen(), '13_hangul_ko');
    await page(t, nav, const SenseCourseScreen(), '14_sense_ko', ms: 3000);
    await page(t, nav, const ParticlesScreen(), '15_grammar_particles_ko');
    await page(t, nav, const HanjaPracticeScreen(), '16_hanja_ko', ms: 3000);
    await page(t, nav, const LoanwordScreen(), '17_loanwords_ko', ms: 3000);
    await page(t, nav, const TopikMenuScreen(), '18_topik_ko', ms: 3000);
    await page(t, nav, const AppendixScreen(), '19_appendix_ko');
    await page(t, nav, const UiLangSelectScreen(), '20_ui_lang_ko');
    await page(t, nav, const PaywallScreen(), '21_paywall_ko', ms: 3000);
    await page(t, nav, const LoginScreen(), '22_login_ko');

    // ── 영어 화면: ①④⑤⑥⑫
    await AppLangPrefs.set(AppLang.en);
    nav = await start('en');
    await shot(t, '23_home_en');
    await page(t, nav, DialogueLevelScreen(level: DialogueLevel.all.first), '24_dialogue_list_en', ms: 3000);
    await page(t, nav, EpisodeScreen(ep: old), '25_dialogue_old_en', ms: 6000);
    await page(t, nav, EpisodeScreen(ep: fresh), '26_dialogue_new_en', ms: 5000);
    await page(t, nav, const VocabularyScreen(), '27_words_en', ms: 3000);
    await page(t, nav, const PaywallScreen(), '28_paywall_en', ms: 3000);

    // ── 일본어 화면: 뜻풀이 번역 확인용 회화 한 편
    await AppLangPrefs.set(AppLang.all.firstWhere((l) => l.code == 'ja'));
    nav = await start('ja');
    await page(t, nav, EpisodeScreen(ep: old), '29_dialogue_old_ja', ms: 6000);
    await AppLangPrefs.set(AppLang.ko);
  });
}
