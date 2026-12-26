import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/drama/drama_service.dart';

/// 장면 설명(2026-12-26 사용자 「21개 언어 모두 번역」) — 21개 화면 언어 모두 번역이 있고 화면이 그것을 보인다.
void main() {
  final eps = [
    for (final f in Directory('assets/data/dialogues').listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.json')) DramaEpisode.fromJson(json.decode(f.readAsStringSync()) as Map<String, dynamic>),
  ];
  Map<String, String> bundle(String p) => ((json.decode(File(p).readAsStringSync()) as Map)['s'] as Map).cast<String, String>();

  tearDown(() {
    AppLangPrefs.setGlossForTest(const {});
    AppLangPrefs.lang.value = AppLang.ko;
  });

  test('모든 편의 장면 설명이 21개 언어로 나오고 한글이 남지 않는다', () {
    final files = Directory('assets/data/i18n_content').listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList();
    expect(files.length, 21);
    for (final f in files) {
      AppLangPrefs.setGlossForTest(bundle(f.path));
      final bad = [for (final e in eps) if (e.scene.isNotEmpty && RegExp('[가-힣{}]').hasMatch(e.sceneShown)) e.id];
      expect(bad, isEmpty, reason: f.path);
    }
  });

  test('번역 속 관사 A 는 이름으로 바뀌지 않고, 한국어의 A 만 이름이 된다', () {
    final e = eps.firstWhere((e) => e.id == 'r0_friends_a5');
    AppLangPrefs.setGlossForTest({e.scene: 'A coin karaoke booth. A 100.'});
    expect(e.sceneShown, 'A coin karaoke booth. A 100.');
    AppLangPrefs.setGlossForTest(const {});
    final n = DramaEpisode.learnerName();
    expect(eps.firstWhere((e) => e.id == 'r3_love_b3').sceneShown, contains('$n는 인터넷에서'));
    expect(eps.firstWhere((e) => e.id == 'r3_love_b4').sceneShown, contains('$n 어깨에'));
  });

  test('말하기 예시 10문장의 뜻이 20개 언어에 있다', () {
    final src = File('lib/features/speaking/speaking_practice_screen.dart').readAsStringSync();
    final en = [
      for (final r in (json.decode(File('data/i18n/content_chunks/30.json').readAsStringSync()) as Map).values)
        if (r['hint'] == 'speaking sample') r['en'] as String,
    ];
    expect(en.length, 10);
    for (final x in en) {
      expect(src, contains(x));
    }
    for (final f in Directory('assets/data/i18n_content').listSync().whereType<File>()) {
      if (!f.path.endsWith('.json') || f.path.endsWith('/en.json')) continue;
      final s = bundle(f.path);
      expect([for (final x in en) if (s[x] == null || s[x] == x) x], isEmpty, reason: f.path);
    }
  });
}
