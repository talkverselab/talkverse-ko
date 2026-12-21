import 'package:flutter/material.dart';
import 'package:k_universe/features/main_shell.dart';
import 'package:k_universe/ui/theme.dart';
import 'core/l10n.dart';
import 'core/platform.dart';
import 'review/review_ui.dart';
import 'screens/sync_screen.dart';
import 'screens/ui_lang_select_screen.dart';

class KUniverseApp extends StatelessWidget {
  final bool syncFirst;
  const KUniverseApp({super.key, this.syncFirst = false});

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
        final Widget first = (syncFirst && !SyncScreen.passed) ? SyncScreen(next: afterSync) : afterSync;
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
            // 아랍어·페르시아어 화면은 오른쪽에서 왼쪽으로(12-13) — 대화상자·메뉴도 이 아래라 함께 바뀐다
            child: Directionality(
              textDirection: lang.rtl ? TextDirection.rtl : TextDirection.ltr,
              child: Builder(builder: (c) => avoidDisplayFeatures(c, child ?? const SizedBox.shrink())), // 듀오 경첩·가림 비키기(core/platform.dart)
            ),
          );
        },
      );
      },
    );
  }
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
