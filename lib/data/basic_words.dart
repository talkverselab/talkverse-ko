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

  /// 12세 이용가 — 거친 말·「죽다」류는 카드·예시에 넣지 않는다(베트남어앱 키보드 연습과 같은 원칙).
  static const skip = {'새끼', '놈', '년', '죽다', '죽이다', '아이씨', '이씨', '아씨', '취하다'}; // 12+ — 비속어 감탄사·「취하다(drunk)」도 뺀다(uk 공통 판정 10)

  static Future<List<BasicWord>>? _f;
  static Future<List<BasicWord>> load() => _f ??= rootBundle.loadString(assetPath('assets/seed/vocab.json')).then(parse);

  /// 내용어만 — 어미·조사(grammar, 뜻이 「(ending)」 같은 괄호)는 뺀다. 한글로만 된 낱말, 순위 순.
  static List<BasicWord> parse(String raw) {
    final seen = <String>{};
    final out = <BasicWord>[];
    for (final m in (jsonDecode(raw) as List).cast<Map<String, dynamic>>()) {
      final w = (m['word'] as String? ?? '').trim();
      final en = (m['gloss_en'] as String? ?? '').trim();
      final pos = m['pos'] as String? ?? '';
      if (pos == 'grammar' || en.isEmpty || en.startsWith('(')) continue;
      if (!RegExp(r'^[가-힣]+$').hasMatch(w) || skip.contains(w) || !seen.add(w)) continue;
      out.add(BasicWord((m['rank'] as num?)?.toInt() ?? 0, w, en, pos));
    }
    out.sort((a, b) => a.rank.compareTo(b.rank));
    return out;
  }

  /// L0·L1 구간(1~215위)의 내용어.
  static List<BasicWord> l0l1(List<BasicWord> all) => [for (final w in all) if (w.rank > 0 && w.rank <= l1End) w];
}
