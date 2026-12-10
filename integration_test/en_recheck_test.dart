// 영어 화면 네 곳 확인(uk 12-10 READY/EN_SCREEN_CHECK.md) — 언어감각·한자/조사·커리큘럼·한글.
// 실행: python3 tools/pane_shots.py <UDID> <폴더> integration_test/en_check_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:k_universe/app.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/db/database.dart';
import 'package:k_universe/db/seed_loader.dart';
import 'package:k_universe/drama/drama_service.dart';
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

  testWidgets('en recheck', timeout: const Timeout(Duration(minutes: 20)), (t) async {
    final db = AppDatabase();
    await SeedLoader(db).ensureSeeded();
    await AppLangPrefs.set(AppLang.en);
    await LearnerPrefs.load();
    await LearnerPrefs.setName('Alex');
    await ReviewService.instance.load();
    await ContentSync.instance.init(large: true).timeout(const Duration(seconds: 30), onTimeout: () => false);
    await DramaService.instance.ensureLoaded();
    await t.pumpWidget(MultiProvider(
      providers: [Provider<AppDatabase>.value(value: db), ChangeNotifierProvider(create: (_) => AppState())],
      child: const KUniverseApp(),
    ));
    await wait(t, 3000);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    Future<void> back() async {
      nav.pop();
      await wait(t, 900);
    }

    // 다시 찍기: 목록 라벨(Lesson 1·Reference 한 줄) · 말하는 사람 이름(S2 이야기)
    nav.push(MaterialPageRoute(builder: (_) => const SenseCourseScreen()));
    await shot(t, '16_sense_list_fixed');
    await back();
    nav.push(MaterialPageRoute(builder: (_) => const SenseLessonScreen(index: 2)));
    await shot(t, '17_sense_talk_names');
    await back();
    await AppLangPrefs.set(AppLang.ko);
  });
}
