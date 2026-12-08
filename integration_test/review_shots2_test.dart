// 화면 리뷰 2차(uk 12-08 REVIEW.md 6번) — 1차에서 빠진 컷만: 첫 실행 3컷 · 영어 홈 · 대화 본문(ko·en·ja) · 이용권 시트(잠긴 편에서 / 프로필에서, 위·아래) · 고친 화면 확인.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:k_universe/app.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/db/database.dart';
import 'package:k_universe/db/seed_loader.dart';
import 'package:k_universe/drama/drama_service.dart';
import 'package:k_universe/drama/episode_screen.dart';
import 'package:k_universe/features/course/dialogue_level_screen.dart';
import 'package:k_universe/features/sense/sense_course_screen.dart';
import 'package:k_universe/features/topik/topik_menu_screen.dart';
import 'package:k_universe/features/vocabulary/vocabulary_screen.dart';
import 'package:k_universe/review/review_service.dart';
import 'package:k_universe/screens/sync_screen.dart';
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

  Future<void> shot(WidgetTester t, String name, {int before = 2000}) async {
    await wait(t, before);
    // ignore: avoid_print
    print('SHOT:$name');
    await wait(t, 2000);
  }

  testWidgets('review shots 2', timeout: const Timeout(Duration(minutes: 25)), (t) async {
    final db = AppDatabase();
    await SeedLoader(db).ensureSeeded();
    await LearnerPrefs.load();
    await LearnerPrefs.setName('Alex');
    await ReviewService.instance.load();
    await ContentSync.instance.init(large: true).timeout(const Duration(seconds: 30), onTimeout: () => false);
    await DramaService.instance.ensureLoaded();

    Future<NavigatorState> start(String lang, {bool sync = false}) async {
      await t.pumpWidget(const SizedBox.shrink());
      await wait(t, 500);
      await t.pumpWidget(MultiProvider(
        key: ValueKey(lang),
        providers: [Provider<AppDatabase>.value(value: db), ChangeNotifierProvider(create: (_) => AppState())],
        child: KUniverseApp(syncFirst: sync),
      ));
      await wait(t, sync ? 300 : 3000);
      return t.state<NavigatorState>(find.byType(Navigator).first);
    }

    Future<void> tapIf(Finder f, {int ms = 1500}) async {
      if (f.evaluate().isEmpty) return;
      await t.tap(f.first, warnIfMissed: false);
      await wait(t, ms);
    }

    // 시트 위·아래: 시트 안의 스크롤을 끝까지 내려 한 장 더
    Future<void> sheet(String name) async {
      await shot(t, '${name}_top', before: 3500);
      await shot(t, '${name}_failed', before: 20000); // 시뮬레이터에는 스토어가 없다 — 연결 실패 화면(다시 시도·닫기)
      final sc = find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable));
      if (sc.evaluate().isNotEmpty) {
        await t.drag(sc.first, const Offset(0, -1400), warnIfMissed: false);
        await wait(t, 800);
        await shot(t, '${name}_bottom', before: 500);
      }
    }

    Future<void> body(NavigatorState nav, DramaEpisode ep, String name) async {
      nav.push(MaterialPageRoute(builder: (_) => EpisodeScreen(ep: ep)));
      await wait(t, 5000);
      await tapIf(find.byKey(const ValueKey('word-intro-skip')), ms: 2500);
      await shot(t, '${name}_grammar', before: 1500);
      await tapIf(find.byKey(const ValueKey('grammar-next')), ms: 2500);
      await shot(t, name, before: 6000);
      nav.pop();
      await wait(t, 800);
    }

    final old = DramaService.instance.byId('r1_love_a1') ?? DramaService.instance.list('R1').first;
    final fresh = DramaService.instance.byId('n_l1_01') ?? DramaService.instance.list('R1').firstWhere((e) => e.id.startsWith('n_'));

    // ── 첫 실행: 내려받기 → 화면 언어 고르기 → 홈
    AppLangPrefs.chosen = false;
    SyncScreen.passed = false;
    var nav = await start('first', sync: true);
    await shot(t, '30_first_download', before: 0);
    // 그림 내려받기는 몇 분 걸린다 — 「나중에」(앱 먼저 열기)로 넘어간다
    await tapIf(find.textContaining(tr('나중에 — 앱 먼저 열기(뒤에서 계속 받음)')), ms: 1500);
    for (var i = 0; i < 20 && find.byType(UiLangSelectScreen).evaluate().isEmpty; i++) {
      await wait(t, 1000);
    }
    await shot(t, '31_first_lang', before: 1000);
    await tapIf(find.byType(FilledButton), ms: 300);
    await shot(t, '32_first_home', before: 5000);
    AppLangPrefs.chosen = true;

    // ── 한국어: 대화 본문, 잠긴 편 → 이용권 시트, 프로필 → 이용권 시트, 고친 화면
    await AppLangPrefs.set(AppLang.ko);
    nav = await start('ko');
    await body(nav, old, '33_dialogue_body_ko');
    nav.push(MaterialPageRoute(builder: (_) => EpisodeScreen(ep: fresh)));
    await wait(t, 3000);
    await shot(t, '34_lock_title_ko', before: 500);
    await tapIf(find.text(tr('이용권 보기')), ms: 500);
    await sheet('35_paywall_from_lock_ko');
    nav.popUntil((r) => r.isFirst);
    await wait(t, 1000);
    await tapIf(find.text(tr('프로필')).last);
    final pass = find.text(tr('이용권'));
    if (pass.evaluate().isEmpty) {
      await t.scrollUntilVisible(pass, 300, scrollable: find.byType(Scrollable).first, maxScrolls: 30).catchError((_) {});
      await wait(t, 500);
    }
    await tapIf(pass, ms: 500);
    await sheet('36_paywall_from_profile_ko');
    nav.popUntil((r) => r.isFirst);
    await wait(t, 800);
    nav.push(MaterialPageRoute(builder: (_) => const VocabularyScreen()));
    await shot(t, '37_words_ko', before: 3500);
    nav.pop();
    await wait(t, 800);

    // ── 영어: 홈, 회화 목록(episodes), 대화 본문, 이용권 시트, 언어감각·TOPIK 제목
    await AppLangPrefs.set(AppLang.en);
    nav = await start('en');
    await shot(t, '38_home_en');
    nav.push(MaterialPageRoute(builder: (_) => DialogueLevelScreen(level: DialogueLevel.all.first)));
    await shot(t, '39_dialogue_list_en', before: 3500);
    nav.pop();
    await wait(t, 800);
    // 공통 수정 확인 컷(1번): 영어 화면에서 「나」와 요일 낱말
    nav.push(MaterialPageRoute(builder: (_) => const VocabularyScreen()));
    await wait(t, 3000);
    await tapIf(find.textContaining(tr('회화 단어 포함 (+{0})').split('(').first.trim()), ms: 1200);
    await t.enterText(find.byType(TextField).first, '나');
    await shot(t, '46_word_na_en', before: 1500);
    await t.enterText(find.byType(TextField).first, '요일');
    await shot(t, '47_word_weekday_en', before: 1500);
    nav.pop();
    await wait(t, 800);
    await body(nav, old, '40_dialogue_body_en');
    nav.push(MaterialPageRoute(builder: (_) => EpisodeScreen(ep: fresh)));
    await wait(t, 3000);
    await tapIf(find.text(tr('이용권 보기')), ms: 500);
    await sheet('41_paywall_from_lock_en');
    nav.popUntil((r) => r.isFirst);
    await wait(t, 800);

    // ── 일본어: 새 단어 카드(뜻 번역), 대화 본문, 언어감각·TOPIK 제목
    await AppLangPrefs.set(AppLang.all.firstWhere((l) => l.code == 'ja'));
    nav = await start('ja');
    nav.push(MaterialPageRoute(builder: (_) => EpisodeScreen(ep: old)));
    await shot(t, '42_word_intro_ja', before: 6000);
    nav.pop();
    await wait(t, 800);
    await body(nav, old, '43_dialogue_body_ja');
    nav.push(MaterialPageRoute(builder: (_) => const SenseCourseScreen()));
    await shot(t, '44_sense_ja', before: 3500);
    nav.pop();
    await wait(t, 800);
    nav.push(MaterialPageRoute(builder: (_) => const TopikMenuScreen()));
    await shot(t, '45_topik_ja', before: 3500);
    nav.pop();
    await AppLangPrefs.set(AppLang.ko);
  });
}
