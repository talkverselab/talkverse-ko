import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/app.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/screens/ui_lang_select_screen.dart';

/// 켤 때 할 일(서버 확인·낱말 채우기)이 끝나지 않아도 첫 화면은 바로 그려지고, 끝나면 다음 화면으로 넘어간다(12-25).
void main() {
  testWidgets('시작 일이 끝나기 전에는 시작 화면, 끝나면 다음 화면', (t) async {
    AppLangPrefs.chosen = false; // 첫 실행
    addTearDown(() => AppLangPrefs.chosen = true);
    final st = ValueNotifier<bool?>(null);
    await t.pumpWidget(KUniverseApp(startup: st));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(UiLangSelectScreen), findsNothing);
    st.value = false;
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(UiLangSelectScreen), findsOneWidget);
  });
}
