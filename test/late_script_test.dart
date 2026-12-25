import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/drama/drama_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _L extends StatefulWidget {
  const _L();
  @override
  State<_L> createState() => _LState();
}

class _LState extends State<_L> with DramaRefresh {
  int n = 0;
  @override
  Widget build(BuildContext context) => Text('${++n}', textDirection: TextDirection.ltr);
}

/// 서버 원고가 뒤늦게 왔을 때(12-25): 열린 목록이 다시 그려지고, 번역은 비었다 채워지지 않는다.
void main() {
  testWidgets('원고 판이 바뀌면 목록을 다시 그린다', (t) async {
    await t.pumpWidget(const _L());
    expect(find.text('1'), findsOneWidget);
    DramaService.instance.revision.value++;
    await t.pump();
    expect(find.text('2'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    DramaService.instance.revision.value++; // 닫힌 뒤에는 듣지 않는다
  });

  testWidgets('번역 묶음을 다시 읽는 동안 옛 번역이 그대로 보인다', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() => AppLangPrefs.set(AppLang.of('ja')));
    addTearDown(() => t.runAsync(() => AppLangPrefs.set(AppLang.ko)));
    final before = tr('회화');
    expect(before, isNot('회화'));
    await t.runAsync(() async {
      final f = AppLangPrefs.reload();
      expect(tr('회화'), before);
      await f;
    });
    expect(tr('회화'), before);
  });
}
