import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../db/database.dart';
import 'drama_service.dart';
import 'drama_theme.dart';
import 'episode_words.dart';
import 'lemma_chips.dart';

/// 회화 문장을 레마(내용어) 단위로 쪼갠 글 — 단어장에 있는 레마는 밑줄, **탭하면 단어창**(일본어앱 `selectable_ja_text` 와 같은 뜻, 2026-11-07).
/// 표면형을 문장에서 차례로 찾아 구간을 잡는다. 못 찾으면 보통 글자로 둔다.
/// [region](회화 편의 단계)을 주면 「누적 단어 포함」([EpisodeWords.showCum])이 켜졌을 때 레마가 아닌 자리의
/// 앞 구간 낱말(나·뭐·거·있어요…)에도 노란 줄을 긋고, 누르면 단어창(베트남어앱 b00eb08).
class LemmaText extends StatefulWidget {
  final String text; // 변수가 채워진 문장
  final DramaTurn turn;
  final TextStyle style;
  final String? region;
  const LemmaText({super.key, required this.text, required this.turn, required this.style, this.region});

  static const cumColor = Color(0xFFF5B800);
  @override
  State<LemmaText> createState() => _LemmaTextState();
}

class _LemmaTextState extends State<LemmaText> {
  final List<TapGestureRecognizer> _recs = [];
  Map<String, VocabEntry> _found = const {};
  KnownWords? _known;

  @override
  void initState() {
    super.initState();
    _lookup();
    EpisodeWords.showCum.addListener(_onCum);
    if (EpisodeWords.showCum.value) _onCum();
  }

  void _onCum() {
    final r = widget.region;
    if (r == null) return;
    if (!EpisodeWords.showCum.value) {
      if (mounted) setState(() {});
      return;
    }
    EpisodeWords.known(context.read<AppDatabase>(), EpisodeWords.knownMaxRank(r)).then((k) {
      if (mounted) setState(() => _known = k);
    });
  }

  @override
  void didUpdateWidget(LemmaText old) {
    super.didUpdateWidget(old);
    if (old.turn != widget.turn) _lookup();
  }

  Future<void> _lookup() async {
    final bases = {for (final l in widget.turn.lemmas) l.base}.toList();
    if (bases.isEmpty) return;
    final f = await lookupLemmas(context.read<AppDatabase>(), bases);
    if (mounted) setState(() => _found = f);
  }

  @override
  void dispose() {
    EpisodeWords.showCum.removeListener(_onCum);
    for (final r in _recs) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recs) {
      r.dispose();
    }
    _recs.clear();
    final text = widget.text;
    final spans = <InlineSpan>[];
    final known = widget.region != null && EpisodeWords.showCum.value ? _known : null;
    var pos = 0;
    for (final l in widget.turn.lemmas) {
      if (l.surface.isEmpty) continue;
      final i = text.indexOf(l.surface, pos);
      if (i < 0) continue;
      if (i > pos) _gap(text.substring(pos, i), spans, known, before: text.substring(0, pos), after: text.substring(i));
      final v = _found[l.base];
      if (v == null) {
        spans.add(TextSpan(text: l.surface));
      } else {
        final rec = TapGestureRecognizer()..onTap = () => showWordSheet(context, l.entry(v), l.rd);
        _recs.add(rec);
        spans.add(TextSpan(
          text: l.surface,
          recognizer: rec,
          style: const TextStyle(decoration: TextDecoration.underline, decorationColor: DramaColors.jade, decorationThickness: 1.5),
        ));
      }
      pos = i + l.surface.length;
    }
    if (pos < text.length) _gap(text.substring(pos), spans, known, before: text.substring(0, pos));
    return Text.rich(TextSpan(children: spans, style: widget.style));
  }

  static final _word = RegExp(r'[가-힣]+');

  /// 레마가 아닌 자리 — 「누적 단어 포함」이 켜져 있으면 앞 구간 낱말에 노란 줄 + 누르면 단어창.
  /// [before]·[after] = 이 자리 바로 앞·뒤 글자들. 낱말 가운데서 잘린 조각(왔**나**·먹**자**)은 다른 말이라 맞추지 않는다.
  void _gap(String part, List<InlineSpan> spans, KnownWords? known, {String before = '', String after = ''}) {
    if (known == null) {
      spans.add(TextSpan(text: part));
      return;
    }
    var at = 0;
    for (final m in _word.allMatches(part)) {
      final prev = before + part.substring(0, m.start), next = part.substring(m.end) + after;
      if (KnownWords.endsHangul(prev) || KnownWords.startsHangul(next)) continue;
      final hit = known.match(m.group(0)!, before: prev);
      if (hit == null) continue;
      if (m.start > at) spans.add(TextSpan(text: part.substring(at, m.start)));
      final v = hit.v;
      final rec = TapGestureRecognizer()..onTap = () => showWordSheet(context, v, DramaService.instance.romanOf[v.word] ?? '');
      _recs.add(rec);
      spans.add(TextSpan(
        text: part.substring(m.start, m.start + hit.len),
        recognizer: rec,
        style: const TextStyle(decoration: TextDecoration.underline, decorationColor: LemmaText.cumColor, decorationThickness: 2.4),
      ));
      at = m.start + hit.len;
    }
    if (at < part.length) spans.add(TextSpan(text: part.substring(at)));
  }
}
