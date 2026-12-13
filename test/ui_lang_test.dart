import 'package:k_universe/drama/drama_service.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/core/l10n.dart';

void main() {
  test('화면 언어 29개 + 한국어는 맨 끝, 묶음마다 자리표·한글 검사', () {
    expect(AppLang.all.length, 30);
    expect(AppLang.all.where((l) => l.rtl).map((l) => l.code).toList(), ['ar', 'fa']);
    expect(AppLang.all.last, AppLang.ko);
    expect(AppLang.all.first, AppLang.en);
    final src = [for (final r in (json.decode(File('data/i18n/ui_src.json').readAsStringSync())['s'] as List)) r['ko'] as String];
    final ph = RegExp(r'\{\d+\}');
    for (final l in AppLang.all.where((l) => l != AppLang.ko)) {
      final f = File('assets/data/i18n/${l.code}.json');
      if (!f.existsSync()) continue;
      final s = (json.decode(f.readAsStringSync())['s'] as Map).cast<String, String>();
      for (final e in s.entries) {
        expect(src, contains(e.key), reason: '${l.code} ${e.key}');
        expect((ph.allMatches(e.value).map((m) => m[0]).toList()..sort()), (ph.allMatches(e.key).map((m) => m[0]).toList()..sort()), reason: '${l.code} ${e.key}');
      }
    }
  });

  test('번역이 없으면 영어, 묶음이 있으면 묶음', () async {
    AppLangPrefs.lang.value = const AppLang('th', 'ไทย');
    AppLangPrefs.setBundleForTest({'배우기': 'เรียน'});
    expect(tr('배우기'), 'เรียน');
    expect(tr('복습'), 'Review');
    expect(trf('{0}초', [3]), '3s');
    AppLangPrefs.setBundleForTest({});
    AppLangPrefs.lang.value = AppLang.ko;
    expect(tr('배우기'), '배우기');
  });
  test('뜻풀이 묶음 — 회화 뜻이 번역으로, 없으면 영어', () {
    final t = DramaTurn.fromJson({'num': 1, 'speaker': 'A', 'ko': '네.', 'en': 'Yes.', 'note': 'x'});
    AppLangPrefs.setGlossForTest({'Yes.': 'はい。'});
    expect(t.en, 'はい。');
    expect(t.note, 'x');
    AppLangPrefs.setGlossForTest(const {});
    expect(t.en, 'Yes.');
  });

}
