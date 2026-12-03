import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_universe/db/database.dart';
import 'package:k_universe/drama/drama_service.dart';
import 'package:k_universe/drama/episode_grammar_intro.dart';
import 'package:k_universe/drama/episode_word_intro.dart';
import 'package:k_universe/drama/episode_words.dart';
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
