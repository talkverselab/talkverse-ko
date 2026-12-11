// 스토어 스크린숏(첫 심사 12-11): 홈 · 그림 있는 회화 대사 · 단어 카드 · 한글 · 이용권. ui_sweep_test 와 같은 틀.
// 실행: python3 tools/pane_shots.py <UDID> <폴더> integration_test/store_shots_v2_test.dart  (--dart-define=SWEEP_LANG=ko|en)
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:integration_test/integration_test.dart';
import 'package:k_universe/data/purchase.dart';
import 'package:k_universe/embed.dart' show plans;
import 'package:k_universe/app.dart';
import 'package:k_universe/core/embed_env.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/db/database.dart';
import 'package:k_universe/db/seed_loader.dart';
import 'package:k_universe/drama/drama_service.dart';
import 'package:k_universe/drama/episode_screen.dart';
import 'package:k_universe/drama/episode_word_intro.dart';
import 'package:k_universe/features/hangul/hangul_chart_screen.dart';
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

  testWidgets('store shots', timeout: const Timeout(Duration(minutes: 25)), (t) async {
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
    await wait(t, 5000);
    // 심사 스크린숏에 「L4 · 준비 중」 줄이 보이지 않게 — 절벽 단어 줄을 맨 위로 올려 L4 를 화면 위로 넘긴다(uk 12-11)
    final cliff = find.textContaining('L0~L3');
    final wide = t.view.physicalSize.shortestSide / t.view.devicePixelRatio >= 600;
    if (wide) {
      // iPad: 목록이 짧아 L4 줄을 화면 밖으로 못 넘긴다 → 「탐색」 탭에서 절벽 단어를 오른쪽 칸에 연 화면
      await t.tap(find.text(tr('탐색')).first, warnIfMissed: false);
      await wait(t, 1500);
      await t.tap(find.textContaining('L0~L3').first, warnIfMissed: false);
      await wait(t, 2500);
    } else if (cliff.evaluate().isNotEmpty) {
      await Scrollable.ensureVisible(t.element(cliff.first), alignment: 0.0);
      await wait(t, 800);
    }
    await shot(t, '01_home', before: 1500);
    if (wide) {
      await t.tap(find.text(tr('배우기')).first, warnIfMissed: false);
      await wait(t, 1500);
    }
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    Future<void> back() async {
      nav.pop();
      await wait(t, 900);
    }

    final ep = DramaService.instance.byId('r1_survival_s2') ?? DramaService.instance.list('R1').first;
    nav.push(MaterialPageRoute(builder: (_) => EpisodeScreen(ep: ep, unlocked: true)));
    await wait(t, 3000);
    // 새 단어 → 문법 한 장을 넘겨 대사 화면으로
    for (final label in [tr('건너뛰기'), tr('회화 보기')]) {
      final f = find.text(label);
      if (f.evaluate().isNotEmpty) {
        await t.tap(f.first, warnIfMissed: false);
        await wait(t, 1500);
      }
    }
    await shot(t, '02_dialogue', before: 5000);
    await back();
    nav.push(MaterialPageRoute(builder: (_) => Scaffold(body: SafeArea(child: EpisodeWordIntro(ep: ep, onDone: () {})))));
    await shot(t, '03_wordcard', before: 4000);
    await back();
    nav.push(MaterialPageRoute(builder: (_) => const HangulChartScreen()));
    await shot(t, '04_hangul');
    await back();
    // 시뮬레이터는 스토어에 연결되지 않으므로 App Store Connect 에 등록한 값(uk 12-11, KRW)을 넣어 가격이 보이는 시트를 찍는다
    const krw = {'lang_ko_1m': 3900, 'lang_ko_3m': 9000, 'lang_ko_1y': 19900, 'lang_ko_life': 65000, 'all_1y': 79000, 'all_life': 329000};
    String won(int v) => '₩${v.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},')}';
    Purchase.products.value = {
      for (final e in krw.entries) e.key: ProductDetails(id: e.key, title: e.key, description: '', price: won(e.value), rawPrice: e.value.toDouble(), currencyCode: 'KRW', currencySymbol: '₩'),
    };
    Purchase.plans = plans;
    Purchase.loadState.value = 'ok';
    final ctx = t.element(find.byType(Scaffold).first);
    PaywallScreen.show(ctx);
    await shot(t, '05_paywall', before: 4000);
    await back();
    FlutterError.onError = old;
  });
}
