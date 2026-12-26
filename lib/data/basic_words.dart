import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../core/embed_env.dart';
import '../core/l10n.dart';

/// 낱말 한 줄(빈도 순위 · 낱말 · 영어 뜻 · 품사).
class BasicWord {
  final int rank;
  final String word, _en, pos;
  const BasicWord(this.rank, this.word, this._en, this.pos);
  String get en => gl(_en);
}

/// 이 앱 자체 빈도 목록(assets/seed/vocab.json)에서 뽑는 기초 낱말 — 부록 「기초 어휘」와 「한글과 발음」 예시 낱말이 같이 쓴다.
/// 절벽 구간: 1~104위 = L0, 105~215위 = L1, 216~521위 = L2(AchievementService.cliffs 와 같은 경계).
class BasicWords {
  BasicWords._();
  static const l1End = 215, l2End = 521;

  /// 욕설·비하어 — 단어 목록·복습 카드·회화의 새 단어와 낱말 칩 어디에도 내지 않는다(사용자 결정 12-26, 12세 이용가).
  /// 보통 뜻이 있는 말(놈·꺼지다·새끼·뒤지다…)은 넣지 않는다. 배운 기록은 지우지 않는다.
  static const profane = {
    '씨발', '지랄', '개새끼', '좆', '존나', '병신', '이년', '미친년', '미친놈', '또라이', '뒈지다', '처먹다', '계집', '양아치', '아이씨', '이씨', '아씨',
    '변태', '대가리', '계집애', '싸가지', '네놈', '닥치다', '임마', '인마', '쪽팔리다',
  };

  /// 12세 이용가 — 거친 말·「죽다」류는 카드·예시에 넣지 않는다(베트남어앱 키보드 연습과 같은 원칙).
  static const skip = {'새끼', '놈', '년', '죽다', '죽이다', '취하다', ...profane}; // 12+ — 비속어 감탄사·「취하다(drunk)」도 뺀다(uk 공통 판정 10)

  /// 단어 카드로 내지 않는 말 — `grammar/grammar_pieces_ko.json` 의 moved(언어감각으로 옮긴 의존명사)·hide(이름·분석 조각·거친 말·「자살」 같은 말).
  /// 서버에서 바뀔 수 있다. 회화에서 눌렀을 때 뜻은 그대로 나온다.
  static Set<String> notCards(Map<String, dynamic> pieces) => {...skip, ...?(pieces['moved'] as List?)?.cast<String>(), ...?(pieces['hide'] as List?)?.cast<String>()};

  static Future<List<BasicWord>>? _f;
  static Future<List<BasicWord>> load() => _f ??= () async {
        final raw = await rootBundle.loadString(assetPath('assets/seed/vocab.json'));
        var drop = const <String>{};
        try { // 단어 목록과 같게 — 언어감각 「G 문법 조각」으로 옮긴 의존명사(씨·수·데·줄·때문·터…)와 숨김 낱말은 뺀다(12-11 그림 빈칸 정리)
          final g = jsonDecode(await rootBundle.loadString(assetPath('assets/data/grammar/grammar_pieces_ko.json'))) as Map<String, dynamic>;
          drop = {...(g['moved'] as List? ?? const []).cast<String>(), ...(g['hide'] as List? ?? const []).cast<String>()};
        } catch (_) {}
        return parse(raw, drop: drop);
      }();

  /// 내용어만 — 어미·조사(grammar, 뜻이 「(ending)」 같은 괄호)는 뺀다. 한글로만 된 낱말, 순위 순.
  static List<BasicWord> parse(String raw, {Set<String> drop = const {}}) {
    final seen = <String>{};
    final out = <BasicWord>[];
    for (final m in (jsonDecode(raw) as List).cast<Map<String, dynamic>>()) {
      final w = (m['word'] as String? ?? '').trim();
      final en = (m['gloss_en'] as String? ?? '').trim();
      final pos = m['pos'] as String? ?? '';
      if (pos == 'grammar' || en.isEmpty || en.startsWith('(')) continue;
      if (!RegExp(r'^[가-힣]+$').hasMatch(w) || skip.contains(w) || drop.contains(w) || !seen.add(w)) continue;
      out.add(BasicWord((m['rank'] as num?)?.toInt() ?? 0, w, en, pos));
    }
    out.sort((a, b) => a.rank.compareTo(b.rank));
    return out;
  }

  /// L0·L1 구간(1~215위)의 내용어.
  static List<BasicWord> l0l1(List<BasicWord> all) => [for (final w in all) if (w.rank > 0 && w.rank <= l1End) w];
}
