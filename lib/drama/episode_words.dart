import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/embed_env.dart';
import '../data/basic_words.dart';
import '../db/database.dart';
import 'drama_service.dart';
import 'lemma_chips.dart' show lookupLemmas;

/// 회화 앞 「새 단어」와 회화 안 「누적 단어 포함」이 함께 쓰는 낱말 기준(베트남어앱 episode_word_intro·b00eb08 을 옮김, 2026-12-03).
///
/// 회화 단계(L1~L4)마다 그 아래 절벽 구간 낱말은 「이미 아는 것으로 치는」 말이다.
/// L1 회화(R0·R1) → L0(빈도 1~104위), L2(R2) → L0·L1(~215위), L3(R3) → ~521위, L4 → ~2000위(구간 표 = about_screen).
/// - 새 단어 = 그 편 레마 가운데 이 기준보다 순위가 뒤인 것(뜻이 있는 것만, 나온 차례).
/// - 누적 단어 = 이 기준 안의 낱말이 레마가 아닌 자리(대명사·의존명사·보조용언 등)에 나올 때 노란 줄.
class EpisodeWords {
  EpisodeWords._();

  /// 절벽 구간 L0·L1·L2·L3 의 끝 순위.
  static const bandEnds = [104, 215, 521, 2000];

  /// 이 회화 단계에서 「아는 것으로 치는」 낱말의 마지막 순위.
  static int knownMaxRank(String region) {
    final m = RegExp(r'^R(\d)$').firstMatch(region);
    final n = m == null ? 1 : int.parse(m.group(1)!).clamp(1, bandEnds.length);
    return bandEnds[n - 1];
  }

  static bool _grammar(String? pos) => pos == 'grammar' || pos == 'copula';

  /// 이 편의 새 낱말 — 나오는 차례, 겹침 없이.
  static Future<List<IntroWord>> newWords(AppDatabase db, DramaEpisode ep) async {
    final max = knownMaxRank(ep.region);
    final seen = <String>{};
    final order = <DramaLemma>[];
    for (final t in ep.turns) {
      for (final l in t.lemmas) {
        if (l.base.isNotEmpty && seen.add(l.base)) order.add(l);
      }
    }
    if (order.isEmpty) return const [];
    final found = await lookupLemmas(db, [for (final l in order) l.base]);
    return [
      for (final l in order)
        if (found[l.base] case final v? when v.rank > max && !_grammar(v.pos) && (v.glossEn ?? '').trim().isNotEmpty) IntroWord(l.entry(v), l.rd),
    ];
  }

  static final Map<int, Future<KnownWords>> _known = {};

  /// 순위 [maxRank] 안의 낱말(문법 형태 빼고).
  static Future<KnownWords> known(AppDatabase db, int maxRank) => _known[maxRank] ??= () async {
        final rows = await (db.select(db.vocab)..where((v) => v.rank.isSmallerOrEqualValue(maxRank))).get();
        return KnownWords([for (final r in rows) if (!_grammar(r.pos) && !BasicWords.profane.contains(r.word)) r]);
      }();

  /// 「누적 단어 포함」 — 켜면 회화 글에서 앞 구간 낱말에도 노란 줄(베트남어앱과 같이 기본은 끔).
  static final ValueNotifier<bool> showCum = ValueNotifier<bool>(false);
  static final _cumKey = pk('show_cum_words');
  static bool _prefLoaded = false;

  static Future<void> loadPref() async {
    if (_prefLoaded) return;
    _prefLoaded = true;
    showCum.value = (await SharedPreferences.getInstance()).getBool(_cumKey) ?? false;
  }

  static Future<void> toggleCum() async {
    showCum.value = !showCum.value;
    (await SharedPreferences.getInstance()).setBool(_cumKey, showCum.value);
  }
}

/// 새 단어 한 칸 — 단어장 항목 + 로마자(회화 레마의 것).
class IntroWord {
  final VocabEntry v;
  final String rd;
  const IntroWord(this.v, this.rd);
  String get word => v.word;
}

/// 「아는 것으로 치는」 낱말 — 글 속 한 마디(한글 낱말)에서 찾는다.
class KnownWords {
  /// 낱말 그대로 맞추는 것(명사·대명사·부사·관형사·감탄사).
  final Map<String, VocabEntry> exact = {};

  /// 동사·형용사 어간(있다 → 있) — 어간 + 어미 꼴(있어요·없어·싶어서)을 맞춘다.
  final Map<String, VocabEntry> stems = {};

  KnownWords(Iterable<VocabEntry> rows) {
    for (final r in rows) {
      if ((r.pos == 'verb' || r.pos == 'adjective') && r.word.length >= 2 && r.word.endsWith('다')) {
        stems[r.word.substring(0, r.word.length - 1)] = r;
      } else {
        exact[r.word] = r;
      }
    }
  }

  /// 체언 뒤에 붙는 조사·이다 꼴(긴 것부터).
  static const _josa = ['이에요', '에서', '한테', '에게', '까지', '부터', '처럼', '이랑', '예요', '이야', '이요', '으로', '은', '는', '이', '가', '을', '를', '도', '만', '야', '랑', '에', '의', '로', '요', '지', '죠'];

  /// 어간 뒤에 올 수 있는 어미의 첫 글자 — 이름 같은 말(알렉스 → 알다)을 잘못 맞추지 않게.
  static const _endStart = {'아', '어', '았', '었', '고', '지', '는', '은', '을', '게', '네', '니', '다', '요', '면', '서', '세', '시', '셨', '던', '겠', '자', '죠', '냐', '거', '잖', '기', '음', '나', '대', '래', '든'};

  static bool endsHangul(String s) => RegExp(r'[가-힣]$').hasMatch(s);
  static bool startsHangul(String s) => RegExp(r'^[가-힣]').hasMatch(s);

  /// 글자는 맞아도 다른 말인 꼴(2026-12-26 회화 전체 확인): 나이요 = 나이, 하나요 = 하다, 내죠 = 내다, 지은 = 짓다, 나아요 = 낫다, 그래도·그러면 = 접속 부사,
  /// 들은·들었어 = 듣다(들다와 꼴이 같다), 없어지다, 묻은 = 묻다(얼룩), 개 = 세는 말.
  static final _notIt = RegExp(r'^(나이요|하나요|내죠|지은|나아요|그래도|그러면|그러네요|그런가|묻은|개|개야|없어[지져].*|들[은을어었].*)$');

  /// 한 마디 [w] 의 앞에서 맞는 낱말과 줄을 그을 글자 수. 없으면 null. [before] = 문장에서 그 앞 글자들.
  ({int len, VocabEntry v})? match(String w, {String before = ''}) {
    if (_notIt.hasMatch(w)) return exact[w] == null || w == '개' ? null : (len: w.length, v: exact[w]!);
    if (w == '주는' && stems['주'] != null) return (len: w.length, v: stems['주']!); // 주(week)+는 이 아니라 주다
    if (w == '줄') {
      // 「-ㄴ/-ㄹ 줄 (알다)」만 줄(방법)이고, 「해 줄·있어 줄」은 주다다.
      final p = before.trimRight();
      final f = p.isEmpty ? 0 : (p.codeUnitAt(p.length - 1) - 0xAC00) % 28;
      if (!endsHangul(p) || (f != 4 && f != 8)) return null;
    }
    final e = exact[w];
    if (e != null) return (len: w.length, v: e);
    for (final j in _josa) {
      if (w.length <= j.length || !w.endsWith(j)) continue;
      final s = w.substring(0, w.length - j.length);
      final n = exact[s];
      // 한 글자 부사·감탄사(안·더·좀·네)는 조사가 붙은 꼴로 맞추지 않는다(안에 = 속에).
      if (n != null && (s.length > 1 || n.pos == 'noun' || n.pos == 'pronoun' || n.pos == 'determiner')) return (len: s.length, v: n);
    }
    for (var k = w.length - 1; k >= 1; k--) {
      final s = stems[w.substring(0, k)];
      if (s != null && _endStart.any(w.substring(k).startsWith)) return (len: w.length, v: s);
    }
    return null;
  }
}
