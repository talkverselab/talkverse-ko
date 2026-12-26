import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/db/database.dart';
import 'package:k_universe/drama/drama_service.dart';
import 'package:k_universe/drama/episode_grammar_intro.dart';
import 'package:k_universe/drama/episode_word_intro.dart';
import 'package:k_universe/drama/episode_words.dart';
import 'package:k_universe/drama/lemma_chips.dart';
import 'package:shared_preferences/shared_preferences.dart';

DramaEpisode _ep(String path) => DramaEpisode.fromJson(jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>);

VocabEntry _v(String w, int rank, String pos, [String gloss = 'x']) => VocabEntry(id: rank, word: w, rank: rank, glossEn: gloss, pos: pos);

void main() {
  test('회화 단계 → 아는 것으로 치는 순위: L1(R0·R1)=L0 104위, L2=215, L3=521', () {
    expect(EpisodeWords.knownMaxRank('R0'), 104);
    expect(EpisodeWords.knownMaxRank('R1'), 104);
    expect(EpisodeWords.knownMaxRank('R2'), 215);
    expect(EpisodeWords.knownMaxRank('R3'), 521);
  });

  test('누적 단어: 조사 붙은 체언·어간+어미는 맞추고, 이름·안에 는 안 맞춘다', () {
    final k = KnownWords([_v('나', 9, 'pronoun'), _v('뭐', 23, 'pronoun'), _v('있다', 14, 'verb'), _v('알다', 47, 'verb'), _v('안', 28, 'adverb'), _v('진짜', 75, 'adverb')]);
    expect(k.match('나는')?.len, 1);
    expect(k.match('뭐야')?.len, 1);
    expect(k.match('있어요')?.len, 3);
    expect(k.match('알아')?.v.word, '알다');
    expect(k.match('진짜야')?.len, 2);
    expect(k.match('안')?.len, 1);
    expect(k.match('안에'), isNull);
    expect(k.match('알렉스'), isNull);
  });

  test('누적 단어: 꼴만 같은 다른 말은 맞추지 않는다(12-26 회화 전체 확인)', () {
    final k = KnownWords([_v('나', 9, 'pronoun'), _v('하나', 60, 'noun'), _v('들다', 90, 'verb'), _v('주', 80, 'noun'), _v('주다', 20, 'verb'), _v('줄', 70, 'noun'), _v('그래', 5, 'adverb'), _v('개', 100, 'noun')]);
    for (final w in ['나이요', '하나요', '들었어요', '들은', '그래도', '개야', '개']) {
      expect(k.match(w), isNull, reason: w);
    }
    expect(k.match('들고')?.v.word, '들다');
    expect(k.match('주는')?.v.word, '주다');
    expect(k.match('줄', before: '화난 ')?.v.word, '줄');
    expect(k.match('줄', before: '할 ')?.v.word, '줄');
    expect(k.match('줄', before: '좀 해 '), isNull);
    expect(KnownWords.endsHangul('이사 왔'), isTrue); // 왔|나 — 낱말 가운데는 맞추지 않는다
  });

  test('낱말 뜻은 번역을 한 번만 찾는다 — 옮긴 글자를 다시 찾으면 다른 뜻이 나온다(fr 손 main → principal)', () {
    // 뜻을 스스로 옮기는 낱말 모음(`String get en => gl(_en)`)이 있는 파일에서는 그 줄 말고 gl( 을 부르지 않는다.
    final getter = RegExp(r'String\?? get \w+ => .*gl\(_\w+\);');
    var n = 0;
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      if (!lines.any(getter.hasMatch)) continue;
      n++;
      expect([for (final l in lines) if (RegExp(r'\bgl\(').hasMatch(l) && !getter.hasMatch(l)) l.trim()], isEmpty, reason: f.path);
    }
    expect(n, greaterThanOrEqualTo(5));
    // 낱말 뜻(glossEn)을 화면 문구 번역(tr)으로 찾는 곳도 없다
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      expect(RegExp(r'\btrf?\([^)\n]*glossEn').hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });

  test('칩의 짧은 뜻: 옮긴 뜻의 첫 뜻만, 괄호로 시작해도 비지 않는다', () {
    expect(shortGloss('働く；こと、用事'), '働く');
    expect(shortGloss('(मेरी) माँ'), 'माँ');
    expect(shortGloss('（〜する）な；おい（方言）'), 'な');
    expect(shortGloss('to use; to write'), 'to use');
    expect(shortGloss('(ending)'), '');
  });

  test('회화 낱말 칩은 모두 그 문장에 있는 말이다', () {
    final bad = <String>[];
    for (final f in Directory('assets/data/dialogues').listSync(recursive: true).whereType<File>().where((f) => RegExp(r'R\d/[^/]+/[^/]+\.json$').hasMatch(f.path))) {
      for (final t in _ep(f.path).turns) {
        bad.addAll([for (final l in t.lemmas) if (!t.ko.contains(l.surface)) '${f.path} ${t.num} ${l.surface}']);
      }
    }
    expect(bad, isEmpty);
  });

  test('문법 표: 식이 모두 살아 있고, 모든 편에서 1~5개를 찾는다', () {
    final raw = File('assets/data/grammar/points_ko.json').readAsStringSync();
    final points = EpisodeGrammarIntro.parse(raw);
    expect(points.length, (jsonDecode(raw)['points'] as List).length);
    final files = Directory('assets/data/dialogues').listSync(recursive: true).whereType<File>().where((f) => RegExp(r'R\d/[^/]+/[^/]+\.json$').hasMatch(f.path));
    var n = 0;
    for (final f in files) {
      final hits = EpisodeGrammarIntro.hitsOf(_ep(f.path), points);
      expect(hits.length, inInclusiveRange(1, EpisodeGrammarIntro.max), reason: f.path);
      n++;
    }
    expect(n, greaterThan(100));
  });

  test('문법 한 장: 소개팅 편에서 드문 사항부터 찾고 예문 자리를 안다', () {
    final points = EpisodeGrammarIntro.parse(File('assets/data/grammar/points_ko.json').readAsStringSync());
    final hits = EpisodeGrammarIntro.hitsOf(_ep('assets/data/dialogues/R1/love/r1_love_a1.json'), points);
    final ids = hits.map((h) => h.point.id).toList();
    expect(ids, isNotEmpty);
    // 드문 사항부터(사용자 12-03) — 회화 전체에서 나오는 편 수가 줄지 않는 차례
    for (var i = 1; i < hits.length; i++) {
      expect(hits[i].point.eps, greaterThanOrEqualTo(hits[i - 1].point.eps));
    }
    for (final h in hits) {
      expect(h.turn.ko, contains(h.match));
    }
  });

  test('꼴이 같은 다른 말은 그 문장의 뜻으로 나온다 — 이 씨·이 회사·저(기요)(12-26)', () {
    final p = _v('이', 5, 'grammar', '(particle)');
    DramaLemma at(String f, int n, String b) => _ep('assets/data/dialogues/$f.json').turns.firstWhere((t) => t.num == n).lemmas.firstWhere((l) => l.base == b);
    expect(at('R1/friends/tv_06', 8, '이').entry(p).glossEn, startsWith('Lee'));
    expect(at('R2/work/r2_work_b1', 12, '이').entry(p).glossEn, startsWith('this'));
    expect(at('R3/travel/r3_travel_b1', 9, '이').entry(p).glossEn, startsWith('this'));
    expect(at('R2/work/r2_work_b1', 12, '저').entry(p), p); // 따로 적지 않은 말은 단어장 뜻 그대로
    final ja = (jsonDecode(File('assets/data/i18n_content/ja.json').readAsStringSync())['s'] as Map);
    for (final f in Directory('assets/data/dialogues').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.json'))) {
      for (final t in (jsonDecode(f.readAsStringSync())['turns'] as List? ?? const [])) {
        for (final l in (t['lemmas'] as List? ?? const [])) {
          if ((l as List).length > 3) expect(ja[l[3]], isNotNull, reason: '${f.path} $l');
        }
      }
    }
  });

  testWidgets('새 단어: 한 칸씩 넘기고, 마지막에서 다음을 누르면 끝', (t) async {
    SharedPreferences.setMockInitialValues({});
    var done = 0;
    final words = [IntroWord(_v('사진', 300, 'noun', 'photo'), 'sajin'), IntroWord(_v('군대', 900, 'noun', 'the army'), 'gundae')];
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: EpisodeWordIntro(ep: _ep('assets/data/dialogues/R1/love/r1_love_a1.json'), onDone: () => done++, words: () async => words)),
    ));
    await t.pumpAndSettle();
    expect(find.text('새 단어 1 / 2'), findsOneWidget);
    expect(find.text('photo'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('word-intro-next')));
    await t.pumpAndSettle();
    expect(find.text('새 단어 2 / 2'), findsOneWidget);
    expect(find.text('the army'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('word-intro-next')));
    await t.pumpAndSettle();
    expect(done, 1);
  });

  testWidgets('새 단어가 없으면 바로 넘어간다', (t) async {
    SharedPreferences.setMockInitialValues({});
    var done = 0;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: EpisodeWordIntro(ep: _ep('assets/data/dialogues/R1/love/r1_love_a1.json'), onDone: () => done++, words: () async => const [])),
    ));
    await t.pump();
    await t.pump();
    expect(done, 1);
  });
}
