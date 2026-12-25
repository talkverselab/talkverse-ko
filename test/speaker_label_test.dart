import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/core/l10n.dart';
import 'package:k_universe/drama/drama_service.dart';

/// 이름표(사용자 지시 2026-12-25): 회화 화자 이름은 21개 화면 언어 묶음에 모두 있고 한글로 남지 않는다.
void main() {
  final eps = [
    for (final f in Directory('assets/data/dialogues').listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.json')) DramaEpisode.fromJson(json.decode(f.readAsStringSync()) as Map<String, dynamic>),
  ];

  test('모든 화자 이름이 21개 화면 언어 묶음에 있다', () {
    final names = {for (final e in eps) ...e.speakers.values.where((v) => !v.contains('{name}'))};
    final files = Directory('assets/data/i18n_content').listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList();
    expect(files.length, 21);
    for (final f in files) {
      final s = (json.decode(f.readAsStringSync()) as Map)['s'] as Map;
      final bad = [for (final n in names) if (s[n] is! String || RegExp('[가-힣]').hasMatch(s[n] as String)) n];
      expect(bad, isEmpty, reason: f.path);
    }
  });

  test('영어 화면은 영어 글자로, 한국어 화면은 한글 그대로', () {
    final e = eps.firstWhere((e) => e.id == 'tv_04');
    final s = ((json.decode(File('assets/data/i18n_content/en.json').readAsStringSync()) as Map)['s'] as Map).cast<String, String>();
    AppLangPrefs.setGlossForTest(s);
    AppLangPrefs.lang.value = AppLang.en;
    expect(e.speakerShown('B'), 'Kim Yeongsuk');
    expect(e.speakerShown('A'), anyOf('Alex', 'Stella'));
    AppLangPrefs.lang.value = AppLang.ko;
    expect(e.speakerShown('B'), '김영숙');
  });
}
