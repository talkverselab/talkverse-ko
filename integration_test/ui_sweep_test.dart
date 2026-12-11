// 화면 훑기(uk 12-11 「버튼 짤리고 이런거 다 수정해줘」) — 주요 화면을 찍고, 넘침(overflow)·잘림 오류를 OVERFLOW: 줄로 남긴다.
// 실행: python3 tools/pane_shots.py <UDID> <폴더> integration_test/ui_sweep_test.dart   (화면 언어 = --dart-define=SWEEP_LANG=ko|en, 기본 en)
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:k_universe/app.dart';
import 'package:k_universe/core/embed_env.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/db/database.dart';
import 'package:k_universe/db/seed_loader.dart';
import 'package:k_universe/drama/drama_service.dart';
import 'package:k_universe/drama/episode_screen.dart';
import 'package:k_universe/drama/episode_word_intro.dart';
import 'package:k_universe/features/hangul/hangul_chart_screen.dart';
import 'package:k_universe/features/l0/l0_course_screen.dart';
import 'package:k_universe/features/vocabulary/vocabulary_screen.dart';
import 'package:k_universe/review/review_service.dart';
import 'package:k_universe/screens/paywall_screen.dart';
import 'package:k_universe/services/content_sync.dart';
import 'package:k_universe/services/learner_prefs.dart';
import 'package:k_universe/state/app_state.dart';
import 'package:provider/provider.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  const lang = String.fromEnvironment('SWEEP_LANG', defaultValue: 'en');
  const scale = String.fromEnvironment('SWEEP_SCALE'); // 큰 글씨(시뮬레이터 글자 크기 설정이 앱에 안 먹을 때)
  const land = bool.fromEnvironment('SWEEP_LAND'); // 가로 화면(시뮬레이터 앱 없이 돌릴 때)

  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  var where = 'start';
  Future<void> shot(WidgetTester t, String name, {int before = 2500}) async {
    where = name;
    await wait(t, before);
    // ignore: avoid_print
    print('SHOT:$name');
    await wait(t, 2000);
  }

  testWidgets('ui sweep', timeout: const Timeout(Duration(minutes: 25)), (t) async {
    final old = FlutterError.onError;
    FlutterError.onError = (d) {
      final s = d.exceptionAsString();
      // ignore: avoid_print
      if (s.contains('overflow')) {
        print('OVERFLOW:$where ${s.split('\n').first}');
      } else {
        print('ERROR:$where ${s.split('\n').first}');
        old?.call(d);
      }
    };
    // ignore: avoid_print
    print('SWEEP_START');
    if (scale.isNotEmpty) t.platformDispatcher.textScaleFactorTestValue = double.parse(scale);
    if (land) {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft]);
      await wait(t, 2500);
      final sz = t.view.physicalSize;
      if (sz.height > sz.width) t.view.physicalSize = Size(sz.height, sz.width); // 돌지 않으면 크기만 가로로
    }
    final db = AppDatabase();
    await SeedLoader(db).ensureSeeded();
    await AppLangPrefs.set(lang == 'ko' ? AppLang.ko : AppLang.en);
    await LearnerPrefs.load();
    await LearnerPrefs.setName('Alex');
    await ReviewService.instance.load();
    await ContentSync.instance.init(large: true).timeout(const Duration(seconds: 30), onTimeout: () => false);
    await DramaService.instance.ensureLoaded();
    HangulChartScreen.muted = true;
    Embed.onSwitchLanguage = () {}; // 통합 앱처럼 「T」 단추가 보이게
    await t.pumpWidget(MultiProvider(
      providers: [Provider<AppDatabase>.value(value: db), ChangeNotifierProvider(create: (_) => AppState())],
      child: const KUniverseApp(),
    ));
    await shot(t, '01_home', before: 4000);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    Future<void> back() async {
      nav.pop();
      await wait(t, 900);
    }

    Future<void> tab(IconData icon, String name) async {
      final f = find.byIcon(icon);
      if (f.evaluate().isNotEmpty) {
        await t.tap(f.first, warnIfMissed: false);
        await shot(t, name, before: 1500);
      }
    }

    await tab(Icons.style_outlined, '02_review_tab');
    await tab(Icons.explore_outlined, '03_explore_tab');
    await tab(Icons.person_outline, '04_profile_tab');
    await tab(Icons.menu_book_outlined, '05_learn_tab');

    final ep = DramaService.instance.byId('n_l1_05') ?? DramaService.instance.all.first;
    nav.push(MaterialPageRoute(builder: (_) => Scaffold(body: SafeArea(child: EpisodeWordIntro(ep: ep, onDone: () {})))));
    await shot(t, '06_word_intro');
    await back();
    nav.push(MaterialPageRoute(builder: (_) => EpisodeScreen(ep: ep, unlocked: true)));
    await shot(t, '07_episode', before: 3500);
    await back();
    nav.push(MaterialPageRoute(builder: (_) => const L0CourseScreen()));
    await shot(t, '08_l0_course');
    await back();
    nav.push(MaterialPageRoute(builder: (_) => const VocabularyScreen()));
    await shot(t, '09_vocab');
    await back();
    nav.push(MaterialPageRoute(builder: (_) => const HangulChartScreen()));
    await shot(t, '10_hangul');
    await back();
    final ctx = t.element(find.byType(Scaffold).first);
    PaywallScreen.show(ctx);
    await shot(t, '11_paywall');
    await back();
    FlutterError.onError = old;
  });
}
