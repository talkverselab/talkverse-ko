import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:k_universe/features/main_shell.dart';
import 'package:k_universe/ui/theme.dart';
import 'core/l10n.dart';
import 'core/platform.dart';
import 'drama/drama_theme.dart';
import 'review/review_ui.dart';
import 'screens/sync_screen.dart';
import 'screens/ui_lang_select_screen.dart';

class KUniverseApp extends StatelessWidget {
  final bool syncFirst;

  /// 켤 때 할 일의 결과(null = 하는 중 → 시작 화면). 없으면 [syncFirst] 를 그대로 쓴다.
  final ValueListenable<bool?>? startup;
  const KUniverseApp({super.key, this.syncFirst = false, this.startup});

  @override
  Widget build(BuildContext context) {
    // 표시 언어가 바뀌면 key 가 바뀌어 앱 전체가 새로 그려진다 (홈으로 돌아감).
    return ValueListenableBuilder<AppLang>(
      valueListenable: AppLangPrefs.lang,
      builder: (context, lang, _) {
        ReviewText.en = lang != AppLang.ko;
        // 첫 실행 차례 = 내려받기 → 화면 언어 → 홈(전 언어 통일, uk 12-08). 언어를 고르면 이 앱이 다시 그려지므로 내려받기는 한 번 지났으면 건너뛴다.
        const Widget shell = MainShell();
        final Widget afterSync = AppLangPrefs.chosen ? shell : const _FirstLang(next: shell);
        Widget open(bool sync) => (sync && !SyncScreen.passed) ? SyncScreen(next: afterSync) : afterSync;
        final st = startup;
        final Widget first = st == null
            ? open(syncFirst)
            : ValueListenableBuilder<bool?>(valueListenable: st, builder: (_, sync, _) => sync == null ? const _Starting() : open(sync));
        return MaterialApp(
        key: ValueKey(lang),
        title: 'Korean-Universe',
        debugShowCheckedModeBanner: false,
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        home: first,
        // 아이폰 Dynamic Type·갤럭시 글자 크기 설정이 커도 타일이 깨지지 않게 1.2배까지만
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: mq.textScaler.clamp(maxScaleFactor: 1.2),
            ),
            child: Builder(builder: (c) => avoidDisplayFeatures(c, child ?? const SizedBox.shrink())), // 듀오 경첩·가림 비키기(core/platform.dart)
          );
        },
      );
      },
    );
  }
}

/// 켤 때 할 일을 하는 동안 바로 보이는 시작 화면.
class _Starting extends StatelessWidget {
  const _Starting();
  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: DramaColors.bg,
        body: Center(child: CircularProgressIndicator(color: DramaColors.jade)),
      );
}

/// 첫 실행의 화면 언어 고르기 — 고르면 원래 첫 화면으로 바꾼다.
class _FirstLang extends StatelessWidget {
  final Widget next;
  const _FirstLang({required this.next});
  @override
  Widget build(BuildContext context) => UiLangSelectScreen(
        onDone: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => next)),
      );
}
