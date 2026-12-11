import 'package:flutter/material.dart';
import 'package:k_universe/ui/colors.dart';
import 'package:k_universe/ui/typography.dart';

ThemeData buildLightTheme() {
  final cs = ColorScheme.fromSeed(
    seedColor: KColors.softPink,
    brightness: Brightness.light,
    primary: KColors.softPink,
    onPrimary: Colors.white,
    secondary: KColors.lilac,
    onSecondary: Colors.white,
    tertiary: KColors.buttercream,
    onTertiary: KColors.ink,
    surface: KColors.surface,
    onSurface: KColors.ink,
    surfaceContainerLowest: KColors.surface,
    surfaceContainerLow: KColors.bgCream,
    surfaceContainer: KColors.bgCream,
    surfaceContainerHigh: KColors.surfaceTint,
    surfaceContainerHighest: KColors.surfaceTint,
    primaryContainer: const Color(0xFFEFEEFF),
    onPrimaryContainer: KColors.lilac,
    secondaryContainer: const Color(0xFFEFEEFF),
    onSecondaryContainer: KColors.ink,
    tertiaryContainer: const Color(0xFFFFF4E0),
    onTertiaryContainer: KColors.ink,
    outline: KColors.inkFaint,
    outlineVariant: KColors.line,
  );
  return _baseTheme(cs, KColors.bgCream);
}

ThemeData buildDarkTheme() {
  final cs = ColorScheme.fromSeed(
    seedColor: KColors.softPink,
    brightness: Brightness.dark,
    primary: KColors.softPink,
    onPrimary: Colors.white,
    secondary: KColors.lilac,
    onSecondary: Colors.white,
    tertiary: KColors.buttercream,
    onTertiary: KColors.ink,
    surface: KColors.darkSurface,
    onSurface: Colors.white,
  );
  return _baseTheme(cs, KColors.darkBg);
}

ThemeData _baseTheme(ColorScheme cs, Color scaffoldBg) {
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: scaffoldBg,
    textTheme: const TextTheme(
      headlineLarge: KType.headlineLarge,
      headlineMedium: KType.headlineMedium,
      titleLarge: KType.titleLarge,
      titleMedium: KType.titleMedium,
      bodyLarge: KType.bodyLarge,
      bodyMedium: KType.bodyMedium,
      labelLarge: KType.labelLarge,
    ),
    cardTheme: CardThemeData(
      color: cs.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      shadowColor: const Color(0x4032325D),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cs.outlineVariant, width: 1),
      ),
      margin: EdgeInsets.zero,
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: cs.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      // 사이트 헤더처럼 아래 1px `--line`
      shape: Border(bottom: BorderSide(color: cs.outlineVariant, width: 1)),
      // 제목 글꼴은 따로 주지 않는다 — 주면 색이 비어 흰 바에서 제목이 안 보인다(12-08 화면 캡처에서 확인). 기본값 = titleLarge + 바마다의 foregroundColor
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        // 세로 여백은 작게 — 높이는 minimumSize(56)가 정한다. 18 이면 높이를 50 으로 고정한 단추(새 단어 「다음 단어」 등 18곳)에서
        // 글자 칸이 14pt 만 남아 글자가 바닥으로 밀려 잘렸다(12-11 아이패드 TestFlight).
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
        textStyle: KType.labelLarge.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        elevation: 0,
        minimumSize: const Size(64, 56), // 가로 무한이면 Row 안에서 레이아웃 오류(복습 카드·다음 회 버튼)
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        foregroundColor: cs.primary,
        side: BorderSide(color: cs.outlineVariant),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: const StadiumBorder(),
        foregroundColor: cs.primary,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cs.surface,
      shadowColor: Colors.transparent,
      indicatorColor: cs.primaryContainer,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return KType.labelLarge.copyWith(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? cs.primary : KColors.inkSoft,
          letterSpacing: 0.3,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 26,
          color: selected ? cs.onPrimaryContainer : KColors.inkSoft,
        );
      }),
      height: 72,
      elevation: 0,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      showDragHandle: true,
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: cs.outlineVariant,
      thickness: 1,
      space: 1,
    ),
  );
}
