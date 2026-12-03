import '../../data/basic_words.dart';
import 'hangul_phonetics.dart';
import 'mouth_painter.dart';

/// 「한글과 발음」 가르치는 차례(베트남어앱 2026-12-02 「글자와 발음」 개편 이식, vi 체크리스트 2-14).
/// 기본 모음 → 기본 자음 → 거센소리·된소리 → 복합 모음 → 받침(끝소리 7). 글자 자료는 hangul_phonetics.dart 그대로 쓰고,
/// 여기서는 차례·「왜 다른지」 한 줄·입 단면 상태·예시 낱말 찾기만 더한다. 설명은 콘텐츠(영어)라 번역하지 않는다.
class HangulStep {
  final int id;
  final String label; // tr 키
  final String note; // 맨 아래 고정 한 줄(콘텐츠 — 영어)
  final List<Jamo> units;
  const HangulStep(this.id, this.label, this.note, this.units);
}

Jamo _c(String ch) => consonants.firstWhere((j) => j.ch == ch);
Jamo _v(String ch) => vowels.firstWhere((j) => j.ch == ch);

final hangulSteps = <HangulStep>[
  HangulStep(1, '기본 모음', 'Say every vowel pure and steady — the mouth does not move at the end.', [for (final c in 'ㅏㅓㅗㅜㅡㅣㅑㅕㅛㅠ'.split('')) _v(c)]),
  HangulStep(2, '기본 자음', 'A syllable always starts with a consonant — ㅇ holds the place when there is no sound.', [for (final c in 'ㄱㄴㄷㄹㅁㅂㅅㅇㅈㅎ'.split('')) _c(c)]),
  HangulStep(3, '쌍자음·거센소리', 'Extra stroke = a strong puff of air (ㅋㅌㅍㅊ). Doubled letter = tense, no air (ㄲㄸㅃㅆㅉ).', [for (final c in 'ㅋㅌㅍㅊㄲㄸㅃㅆㅉ'.split('')) _c(c)]),
  HangulStep(4, '복합 모음', 'Compound vowels are two vowels said as one quick sound.', [for (final c in 'ㅐㅔㅒㅖㅘㅙㅚㅝㅞㅟㅢ'.split('')) _v(c)]),
  HangulStep(5, '받침', '27 letters can sit at the bottom, but they end in only 7 sounds — never released.', batchim),
];

/// 글자마다 「영어와 왜 다른지」 한 줄(머리 굵은 줄).
const hangulWhy = <String, String>{
  // 기본 모음
  'ㅏ': 'One pure "ah" — open mouth, no glide.',
  'ㅓ': 'No English letter for it: an "uh" with the jaw dropped and lips loose.',
  'ㅗ': 'A pure "o" — English "go" slides into "w", Korean does not.',
  'ㅜ': 'A rounded "oo" as in "food", short and steady.',
  'ㅡ': 'Not in English: "oo" with flat, spread lips.',
  'ㅣ': 'A short "ee" — never the "i" of "sit".',
  'ㅑ': 'One more short stroke = a y in front: ㅏ → ㅑ (ya).',
  'ㅕ': 'y + ㅓ — "yuh", not "yo".',
  'ㅛ': 'y + ㅗ — a pure "yo" with no glide at the end.',
  'ㅠ': 'y + ㅜ — like "you".',
  // 기본 자음
  'ㄱ': 'Neither g nor k: a plain k with no puff of air.',
  'ㄴ': 'An easy one: n as in "no".',
  'ㄷ': 'A t with no puff — it sounds like d between vowels.',
  'ㄹ': 'One letter, two sounds: a quick tap before a vowel, an l at the end.',
  'ㅁ': 'An easy one: m as in "me".',
  'ㅂ': 'A p with no puff — it sounds like b between vowels.',
  'ㅅ': 'A soft s; before ㅣ it turns into "sh" (시 = shi).',
  'ㅇ': 'Silent at the start of a syllable, "ng" at the end.',
  'ㅈ': 'Between "j" and "ch", with no puff of air.',
  'ㅎ': 'An h from the throat; between vowels it often fades.',
  // 거센소리·된소리
  'ㅋ': 'ㄱ + one stroke = ㄱ + a strong puff: k as in "kite".',
  'ㅌ': 'ㄷ + a strong puff: t as in "top".',
  'ㅍ': 'ㅂ + a strong puff: p as in "pin".',
  'ㅊ': 'ㅈ + a strong puff: ch as in "cheese".',
  'ㄲ': 'A doubled letter is tense: tight throat, no air.',
  'ㄸ': 'A tense t — the t of "stay", said sharply.',
  'ㅃ': 'A tense p — the p of "spy", said sharply.',
  'ㅆ': 'A tense s — hard and hissing.',
  'ㅉ': 'A tense ㅈ — tight, with no puff.',
  // 복합 모음
  'ㅐ': 'ㅐ and ㅔ sound the same in Seoul today: "e" as in "bed".',
  'ㅔ': 'The same sound as ㅐ — learn which one from the spelling.',
  'ㅒ': 'y + ㅐ — "ye" as in "yes".',
  'ㅖ': 'y + ㅔ — "ye"; after a consonant usually just ㅔ (시계 = sige).',
  'ㅘ': 'ㅗ + ㅏ said fast = "wa".',
  'ㅙ': 'ㅗ + ㅐ = "we" as in "wet".',
  'ㅚ': 'Written ㅗ + ㅣ but said "we" — the same as ㅙ and ㅞ.',
  'ㅝ': 'ㅜ + ㅓ said fast = "wuh".',
  'ㅞ': 'ㅜ + ㅔ = "we" as in "wet".',
  'ㅟ': 'ㅜ + ㅣ = "wee".',
  'ㅢ': 'ㅡ sliding into ㅣ; after a consonant just ㅣ, and 의 meaning "of" is said ㅔ.',
};

/// 받침 7 — 머리 줄.
const batchimWhy = <String, String>{
  'ㄱ': 'ㄱ ㅋ ㄲ at the bottom all end as one stopped k.',
  'ㄴ': 'An n at the end, the same as English.',
  'ㄷ': 'Seven letters (ㄷ ㅌ ㅅ ㅆ ㅈ ㅊ ㅎ) all end as one stopped t.',
  'ㄹ': 'At the end ㄹ is a clear l — the tongue tip stays up.',
  'ㅁ': 'An m at the end; the lips stay closed.',
  'ㅂ': 'ㅂ ㅍ end as a p with the lips shut — no release.',
  'ㅇ': '"ng" as in "sing" — never a hard g.',
};

String whyOf(Jamo j) => (j.kind == 'batchim' ? batchimWhy[j.ch] : hangulWhy[j.ch]) ?? '';

/// 받침이 뒤 음절로 넘어가는 규칙 — 받침 칸의 「이렇게 읽어요」 끝 줄.
const batchimLinkNote = 'When the next syllable starts with ㅇ, the final moves over and is said: 먹어 = 머거.';

// ── 입 단면 상태 ──

/// 모음 좌표(0 = 앞/높음, 1 = 뒤/낮음) — vowelCharts 와 같은 자리.
const _vowelPos = <String, (double, double, bool)>{
  'ㅏ': (0.5, 1.0, false),
  'ㅓ': (0.85, 0.62, false),
  'ㅗ': (1.0, 0.35, true),
  'ㅜ': (1.0, 0.02, true),
  'ㅡ': (0.85, 0.05, false),
  'ㅣ': (0.02, 0.02, false),
  'ㅐ': (0.1, 0.5, false),
  'ㅔ': (0.08, 0.42, false),
};

/// 겹모음·y 모음은 끝 모음의 입 모양으로 그린다(그림 아래 「끝 모음 기준」).
const vowelTarget = <String, String>{
  'ㅑ': 'ㅏ', 'ㅕ': 'ㅓ', 'ㅛ': 'ㅗ', 'ㅠ': 'ㅜ', 'ㅒ': 'ㅐ', 'ㅖ': 'ㅔ',
  'ㅘ': 'ㅏ', 'ㅙ': 'ㅐ', 'ㅚ': 'ㅔ', 'ㅝ': 'ㅓ', 'ㅞ': 'ㅔ', 'ㅟ': 'ㅣ', 'ㅢ': 'ㅣ',
};

/// 글자 → 입 단면 그림 상태.
ArticState articOf(Jamo j) {
  if (j.kind == 'vowel' || j.kind == 'compound') {
    final t = vowelTarget[j.ch] ?? j.ch;
    final p = _vowelPos[t] ?? (0.5, 0.5, false);
    return ArticState.vowel(p.$1, p.$2, round: p.$3);
  }
  final ch = j.ch;
  final fin = j.kind == 'batchim';
  final st = switch (ch) {
    'ㄱ' || 'ㅋ' || 'ㄲ' => const ArticState(Artic.velar),
    'ㅇ' => const ArticState(Artic.velar, nasal: true),
    'ㄴ' => const ArticState(Artic.alveolar, nasal: true),
    'ㄷ' || 'ㅌ' || 'ㄸ' => const ArticState(Artic.alveolar),
    'ㄹ' => ArticState(Artic.alveolar, lateral: fin),
    'ㅅ' || 'ㅆ' => const ArticState(Artic.alveolar, fricative: true),
    'ㅁ' => const ArticState(Artic.lips, nasal: true),
    'ㅂ' || 'ㅍ' || 'ㅃ' => const ArticState(Artic.lips),
    'ㅈ' || 'ㅊ' || 'ㅉ' => const ArticState(Artic.palatal),
    _ => const ArticState(Artic.glottal), // ㅎ
  };
  return j.kind == 'aspirated' ? st.withPuff() : st;
}

// ── 예시 낱말 ──

const _cho = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
const _jung = 'ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ';
const _jong = ['', 'ㄱ', 'ㄲ', 'ㄳ', 'ㄴ', 'ㄵ', 'ㄶ', 'ㄷ', 'ㄹ', 'ㄺ', 'ㄻ', 'ㄼ', 'ㄽ', 'ㄾ', 'ㄿ', 'ㅀ', 'ㅁ', 'ㅂ', 'ㅄ', 'ㅅ', 'ㅆ', 'ㅇ', 'ㅈ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ'];

/// 음절 → (초성, 중성, 종성). 한글 음절이 아니면 null.
(String, String, String)? splitSyllable(String s) {
  final c = s.codeUnitAt(0) - 0xAC00;
  if (c < 0 || c > 11171) return null;
  return (_cho[c ~/ 588], _jung[(c % 588) ~/ 28], _jong[c % 28]);
}

/// 받침 7대표음 — 겹받침은 읽는 법이 갈려 예시에서 뺀다. ㅎ 받침도 뺀다(좋다 = 조타).
const _finalGroup = <String, Set<String>>{
  'ㄱ': {'ㄱ', 'ㅋ', 'ㄲ'},
  'ㄴ': {'ㄴ'},
  'ㄷ': {'ㄷ', 'ㅌ', 'ㅅ', 'ㅆ', 'ㅈ', 'ㅊ'},
  'ㄹ': {'ㄹ'},
  'ㅁ': {'ㅁ'},
  'ㅂ': {'ㅂ', 'ㅍ'},
  'ㅇ': {'ㅇ'},
};

/// 0 = 그 글자를 첫 음절에서 그대로 들을 수 있음, 1 = 가운데·끝 음절에서, null = 소리가 바뀌어 예시로 맞지 않음.
int? _fit(Jamo j, String word) {
  final syl = [for (final ch in word.split('')) splitSyllable(ch)];
  if (syl.any((s) => s == null)) return null;
  int? best;
  for (var i = 0; i < syl.length; i++) {
    final (cho, jung, jong) = syl[i]!;
    final prevJong = i == 0 ? '' : syl[i - 1]!.$3;
    final nextCho = i + 1 < syl.length ? syl[i + 1]!.$1 : null;
    bool ok;
    switch (j.kind) {
      case 'vowel' || 'compound':
        ok = jung == j.ch && (j.ch != 'ㅢ' || (i == 0 && cho == 'ㅇ'));
      case 'batchim':
        final g = _finalGroup[j.ch]!;
        // 뒤에 ㅇ·ㅎ 이 오면 받침이 넘어가고, ㄴ·ㅁ·ㄹ 이 오면 콧소리로 바뀐다
        ok = g.contains(jong) && (nextCho == null || !{'ㅇ', 'ㅎ', 'ㄴ', 'ㅁ', 'ㄹ'}.contains(nextCho));
      default:
        // 앞 음절 받침이 터지는 소리면 된소리가 되므로, 앞이 열려 있거나 울림 받침일 때만
        // (ㄹ 은 ㄴ·ㅁ·ㅇ 뒤에서 ㄴ 으로 바뀌고, ㅎ 은 가운데서 약해진다)
        final okPrev = switch (j.ch) { 'ㄹ' => const {'', 'ㄹ'}, 'ㅎ' => const <String>{}, _ => const {'', 'ㄴ', 'ㅁ', 'ㅇ'} };
        ok = cho == j.ch && (i == 0 || okPrev.contains(prevJong));
    }
    if (ok) {
      final s = i == 0 ? 0 : 1;
      if (best == null || s < best) best = s;
    }
  }
  return best;
}

/// 그 글자가 든 L0·L1 낱말(첫 음절에 든 것 먼저, 순위 순) 최대 [max]개. 3개가 안 되면 L2 낱말로 채운다.
List<BasicWord> examplesFor(Jamo j, List<BasicWord> all, {int max = 12}) {
  List<BasicWord> pick(int from, int to) {
    final hits = <(int, BasicWord)>[];
    for (final w in all) {
      if (w.rank <= from || w.rank > to) continue;
      final f = _fit(j, w.word);
      if (f != null) hits.add((f, w));
    }
    hits.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.rank.compareTo(b.$2.rank));
    return [for (final h in hits) h.$2];
  }

  final out = pick(0, BasicWords.l1End).take(max).toList();
  if (out.length < 3) out.addAll(pick(BasicWords.l1End, BasicWords.l2End).take(3 - out.length));
  return out;
}
