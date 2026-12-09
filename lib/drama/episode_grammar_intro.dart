import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/platform.dart';
import '../services/script_sync.dart';
import 'drama_audio.dart';
import 'drama_service.dart';
import 'drama_theme.dart';

/// 문법 사항 하나(`assets/data/grammar/points_ko.json`).
class GrammarPoint {
  final String id, title, ko, en;
  final RegExp re;
  final int eps; // 이 사항이 나오는 회화 편 수(tools/grammar_rarity.py) — 적을수록 앞에
  const GrammarPoint(this.id, this.title, this.ko, this.en, this.re, [this.eps = 1 << 20]);

  /// 화면 언어가 한국어면 한국어 설명, 아니면 영어(회화 메모와 같이 영어가 기본 콘텐츠).
  String get explain => AppLangPrefs.isKo ? ko : gl(en);
}

/// 그 편에서 뽑은 문법 사항 하나 + 처음 나온 대사와 그 자리의 말.
class GrammarHit {
  final GrammarPoint point;
  final DramaTurn turn;
  final String match;
  final int count;
  const GrammarHit(this.point, this.turn, this.match, this.count);
}

/// 회화 앞의 「문법 한 장」(베트남어앱 b4a0572 를 옮김 — 「단어 → 문법 설명 한 장 → 회화」).
/// 이 편 대사에 나오는 어미·조사를 문법 표의 정규식으로 찾아 많이 나온 것부터 [max]개 + 「외우지 마세요」 안내.
/// 같은 사항이 편마다 되풀이해 나오는 것이 뜻한 바다. 찾은 것이 없으면 바로 [onDone].
class EpisodeGrammarIntro extends StatefulWidget {
  final DramaEpisode ep;
  final VoidCallback onDone;
  const EpisodeGrammarIntro({super.key, required this.ep, required this.onDone});

  static const max = 5;
  static const asset = 'grammar/points_ko.json';
  static List<GrammarPoint>? _points;

  /// 문법 표 — 서버 원고가 새것이면 그것([ScriptSync]).
  static Future<List<GrammarPoint>> points() async => _points ??= parse(await ScriptSync.instance.load(asset));

  /// 표 JSON → 문법 사항. 정규식의 줄임: `{E}` = 마디 끝, `{ㅆ}`·`{ㄹ}`·`{ㄴ}`·`{ㅂ}` = 그 받침이 있는 한글 한 글자.
  static List<GrammarPoint> parse(String body) {
    final j = jsonDecode(body) as Map<String, dynamic>;
    final out = <GrammarPoint>[];
    for (final p in (j['points'] as List).cast<Map<String, dynamic>>()) {
      try {
        out.add(GrammarPoint(p['id'] as String, p['title'] as String, p['ko'] as String? ?? '', p['en'] as String? ?? '', RegExp(expand(p['re'] as String), unicode: true), (p['eps'] as num?)?.toInt() ?? 1 << 20));
      } catch (_) {} // 깨진 식 하나는 건너뛴다
    }
    return out;
  }

  static const _end = r'(?=[\s\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}]*(?:[.!?…~,;:)"' "'" r'」ㅋㅎㅠㅜ]|$))';
  static const _finals = {'ㄴ': 4, 'ㄹ': 8, 'ㅂ': 17, 'ㅆ': 20};

  static String expand(String re) {
    var s = re.replaceAll('{E}', _end);
    _finals.forEach((k, f) {
      if (s.contains('{$k}')) s = s.replaceAll('{$k}', '[${String.fromCharCodes([for (var i = 0; i < 399; i++) 0xAC00 + i * 28 + f])}]');
    });
    return s;
  }

  /// 찾을 때의 대사 — 변수 자리는 기호 하나로(이름 뒤 씨 같은 것을 맞추려고).
  static String _plain(String ko) => ko.replaceAll(RegExp(r'\{[a-z_]+\}'), '○');

  /// 이 편의 문법 사항 — 드문 것부터(사용자 12-03: 회화 전체에서 나오는 편 수가 적은 것 먼저), 같으면 이 편에 많이 나온 것, 그다음 표의 차례.
  static List<GrammarHit> hitsOf(DramaEpisode ep, List<GrammarPoint> points, {DramaTurn Function(DramaTurn)? view}) {
    final turns = [for (final t in ep.turns) view == null ? t : view(t)];
    final hits = <GrammarHit>[];
    for (final p in points) {
      DramaTurn? first;
      var match = '';
      var n = 0;
      for (final t in turns) {
        final ms = p.re.allMatches(_plain(t.ko)).toList();
        if (ms.isEmpty) continue;
        n += ms.length;
        if (first == null) {
          first = t;
          match = ms.first.group(0)!.trim();
        }
      }
      if (first != null) hits.add(GrammarHit(p, first, match, n));
    }
    final order = {for (var i = 0; i < points.length; i++) points[i].id: i};
    hits.sort((a, b) => a.point.eps != b.point.eps
        ? a.point.eps.compareTo(b.point.eps)
        : a.count != b.count
            ? b.count.compareTo(a.count)
            : order[a.point.id]!.compareTo(order[b.point.id]!));
    return hits.take(max).toList();
  }

  @override
  State<EpisodeGrammarIntro> createState() => _EpisodeGrammarIntroState();
}

class _EpisodeGrammarIntroState extends State<EpisodeGrammarIntro> {
  List<GrammarHit>? _hits;

  @override
  void initState() {
    super.initState();
    EpisodeGrammarIntro.points().then((p) {
      if (!mounted) return;
      final h = EpisodeGrammarIntro.hitsOf(widget.ep, p, view: widget.ep.view);
      if (h.isEmpty) return widget.onDone();
      setState(() => _hits = h);
    }).catchError((_) {
      if (mounted) widget.onDone();
    });
  }

  @override
  Widget build(BuildContext context) {
    final hits = _hits;
    if (hits == null) return const Center(child: CircularProgressIndicator(color: DramaColors.jade));
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), children: [
          Text(tr('이 회화의 문법'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.ink)),
          const SizedBox(height: 10),
          for (final h in hits)
            Container(
              key: ValueKey('grammar-${h.point.id}'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: DramaColors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: DramaColors.line)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(h.point.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: DramaColors.jade)),
                const SizedBox(height: 4),
                Text(h.point.explain, style: const TextStyle(fontSize: 13.5, height: 1.5, color: DramaColors.body)),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => speakTurn(widget.ep, h.turn),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(color: DramaColors.bg, borderRadius: BorderRadius.circular(10)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Padding(padding: EdgeInsets.only(top: 2, right: 6), child: Icon(Icons.volume_up, size: 16, color: DramaColors.jade)),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _marked(DramaEpisode.fill(h.turn.ko), h.match),
                          if (h.turn.en.isNotEmpty) Text(DramaEpisode.fillLatin(h.turn.en), style: const TextStyle(fontSize: 12.5, color: DramaColors.muted)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          Container(
            key: const ValueKey('grammar-note'),
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFFF3C4), borderRadius: BorderRadius.circular(12)),
            child: Text(tr('외우지 마세요. 문법은 읽고 넘어가세요. 계속 반복해서 나올 거예요. 그러다 보면 외워질 거예요.'),
                style: const TextStyle(fontSize: 13.5, height: 1.55, fontWeight: FontWeight.w700, color: DramaColors.ink)),
          ),
        ]),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(16, 6, 16, 12 + bottomInset(context)),
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton(
            key: const ValueKey('grammar-next'),
            style: FilledButton.styleFrom(backgroundColor: DramaColors.jade),
            onPressed: widget.onDone,
            child: Text(tr('회화 보기'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    ]);
  }

  /// 예문에서 그 말만 굵게·색으로.
  Widget _marked(String ko, String match) {
    const base = TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: DramaColors.ink, height: 1.4);
    final i = match.isEmpty ? -1 : ko.indexOf(match);
    if (i < 0) return Text(ko, style: base);
    return Text.rich(TextSpan(style: base, children: [
      TextSpan(text: ko.substring(0, i)),
      TextSpan(text: ko.substring(i, i + match.length), style: const TextStyle(color: DramaColors.jade, fontWeight: FontWeight.w900, backgroundColor: Color(0x223D8B7A))),
      TextSpan(text: ko.substring(i + match.length)),
    ]));
  }
}
