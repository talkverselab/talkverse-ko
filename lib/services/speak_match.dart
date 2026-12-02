/// 말하기 판정(한국어) — 아랍어앱은 낱말 단위로 견주지만 한국어 음성 인식은 띄어쓰기가 들쭉날쭉해
/// **띄어쓰기·문장부호를 빼고 글자(음절) 단위**로 견준다. 숫자는 인식기가 「3」/「세」로 달리 내므로 숫자 글자는 뺀다.
/// 목표 글자 중 순서대로 맞힌 비율 ≥ 0.8 이면 통과, 4글자 이하는 전부 맞아야 통과.
class SpeakMatch {
  SpeakMatch._();

  static const double threshold = 0.8;

  static List<String> chars(String s) =>
      s.replaceAll(RegExp(r'[^가-힣A-Za-z]'), '').toLowerCase().split('').where((c) => c.isNotEmpty).toList();

  static double score(String target, String heard) {
    final a = chars(target), b = chars(heard);
    if (a.isEmpty || b.isEmpty) return 0;
    return _lcs(a, b) / a.length;
  }

  static bool pass(String target, String heard) {
    final n = chars(target).length;
    final s = score(target, heard);
    return n <= 4 ? s >= 0.999 : s >= threshold;
  }

  static int _lcs(List<String> a, List<String> b) {
    var prev = List<int>.filled(b.length + 1, 0);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0);
      for (var j = 1; j <= b.length; j++) {
        cur[j] = a[i - 1] == b[j - 1] ? prev[j - 1] + 1 : (prev[j] > cur[j - 1] ? prev[j] : cur[j - 1]);
      }
      prev = cur;
    }
    return prev[b.length];
  }
}
