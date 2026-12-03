import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/platform.dart';
import '../../drama/drama_audio.dart';
import '../../drama/drama_theme.dart';
import '../../services/content_sync.dart';
import '../../services/script_sync.dart';
import '../../services/tts_service.dart';
import 'l0_course_screen.dart';

/// L0 묶음 앞의 두 장 — 「새 단어」와 「문법 한 장」(베트남어앱 502328f 와 같은 차례).
/// 회화 편 앞의 같은 이름 화면과는 따로 둔 작은 판: 낱말은 묶음 표(ko_l0_bundles.json 의 words)에서, 문법은 문법 사항 표에서 찾는다.

/// 문법 사항 하나 — `assets/data/grammar/points_ko.json`(re = 문장에서 찾는 정규식).
class L0Point {
  final String id, title, ko, en;
  final RegExp re;
  final int eps; // 회화 전체에서 나오는 편 수 — 적을수록 앞에(사용자 12-03 「드문 것 먼저」)
  const L0Point(this.id, this.title, this.ko, this.en, this.re, [this.eps = 1 << 20]);
}

class L0Grammar {
  static const asset = 'grammar/points_ko.json';

  /// 받침이 [jong] 인 한글 음절 전부(문자 집합 안에 넣을 글자들).
  static String _withJong(int jong) => String.fromCharCodes([for (var i = 0; i < 19 * 21; i++) 0xAC00 + i * 28 + jong]);

  /// 표의 자리표시 풀기 — {E} = 마디 끝, {ㅆ}{ㄹ}{ㄴ} = 그 받침이 있는 글자 하나.
  static String expand(String re) => re
      .replaceAll('{E}', r'''(?=[\s.,!?…~"'”’)]|$)''')
      .replaceAll('{ㅆ}', '[${_withJong(20)}]')
      .replaceAll('{ㄹ}', '[${_withJong(8)}]')
      .replaceAll('{ㄴ}', '[${_withJong(4)}]');

  static List<L0Point> parse(String raw) {
    final out = <L0Point>[];
    for (final p in ((jsonDecode(raw) as Map<String, dynamic>)['points'] as List).cast<Map<String, dynamic>>()) {
      try {
        out.add(L0Point(p['id'] as String, p['title'] as String, p['ko'] as String? ?? '', p['en'] as String? ?? '', RegExp(expand(p['re'] as String)), (p['eps'] as num?)?.toInt() ?? 1 << 20));
      } catch (_) {} // 정규식이 이 엔진에서 안 되면 그 사항만 뺀다
    }
    return out;
  }

  static Future<List<L0Point>>? _f;
  static void clear() => _f = null;
  static Future<List<L0Point>> load() => _f ??= ScriptSync.instance.load(asset).then(parse).catchError((Object _) => const <L0Point>[]);

  /// 드문 사항부터 [max]개(같으면 묶음 문장에 많이 나온 것) — 사항마다 보기 문장을 함께.
  static List<(L0Point, List<L0Item>)> pick(List<L0Point> points, List<L0Item> items, {int max = 4}) {
    final hits = <(L0Point, List<L0Item>)>[
      for (final p in points)
        if (items.where((x) => p.re.hasMatch(x.ko)).toList() case final ex when ex.isNotEmpty) (p, ex),
    ];
    hits.sort((a, b) => a.$1.eps != b.$1.eps ? a.$1.eps.compareTo(b.$1.eps) : b.$2.length.compareTo(a.$2.length));
    return hits.take(max).toList();
  }
}

Widget _next(String label, VoidCallback onTap, {Key? key}) => FilledButton(
      key: key,
      style: FilledButton.styleFrom(backgroundColor: DramaColors.jade, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
      onPressed: onTap,
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
    );

/// 새 단어 — 이 묶음에서 처음 나오는 낱말. 누르면 들린다. 그림이 있으면 그림도.
class L0WordsPage extends StatelessWidget {
  final List<L0Word> words;
  final List<L0Item> items;
  final VoidCallback onDone;
  const L0WordsPage({super.key, required this.words, required this.items, required this.onDone});

  @override
  Widget build(BuildContext context) => ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset(context)),
        children: [
          Text(
            words.isEmpty ? tr('이 묶음에는 새 단어가 없어요. 바로 문법으로 가요.') : trf('이 묶음의 새 단어 {0}개 · 누르면 들려요', [words.length]),
            style: const TextStyle(fontSize: 13, color: DramaColors.muted, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          for (final w in words) _wordRow(w),
          const SizedBox(height: 12),
          _next(tr('다음: 문법 한 장'), onDone, key: const ValueKey('l0-words-next')),
        ],
      );

  Widget _wordRow(L0Word w) {
    final url = ContentSync.instance.wordArt(w.w);
    final ex = items.where((x) => x.ko.contains(w.stem)).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: DramaColors.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => TtsService.instance.speak(w.w),
          child: Row(children: [
            SizedBox(
              width: 64,
              height: 64,
              child: url == null
                  ? Container(color: DramaColors.jadeSoft, alignment: Alignment.center, child: Text(w.w.characters.first, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: DramaColors.jade)))
                  : Image(image: artProvider(url), fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: DramaColors.jadeSoft)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(w.w, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.ink)),
                  Text(w.en, style: const TextStyle(fontSize: 13, color: DramaColors.body)),
                  if (ex != null) Text(ex.ko, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: DramaColors.muted)),
                ]),
              ),
            ),
            const Padding(padding: EdgeInsets.only(right: 12), child: Icon(Icons.volume_up_outlined, color: DramaColors.jade)),
          ]),
        ),
      ),
    );
  }
}

/// 문법 한 장 — 이 묶음 문장에 많이 나온 문법 사항 몇 개와 보기 문장.
class L0GrammarPage extends StatelessWidget {
  final List<L0Item> items;
  final VoidCallback onDone;
  const L0GrammarPage({super.key, required this.items, required this.onDone});

  @override
  Widget build(BuildContext context) => FutureBuilder<List<L0Point>>(
        future: L0Grammar.load(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final picks = L0Grammar.pick(snap.data!, items);
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset(context)),
            children: [
              Text(
                picks.isEmpty ? tr('이 묶음은 짧은 말이라 따로 볼 문법이 없어요. 문장으로 가요.') : tr('이 묶음 문장에 자주 나오는 것만 한 장에'),
                style: const TextStyle(fontSize: 13, color: DramaColors.muted, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              for (final (p, ex) in picks)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: DramaColors.line)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: DramaColors.jade)),
                    const SizedBox(height: 4),
                    Text(AppLangPrefs.isKo || p.en.isEmpty ? p.ko : p.en, style: const TextStyle(fontSize: 13.5, color: DramaColors.body, height: 1.5)),
                    const SizedBox(height: 8),
                    for (final x in ex.take(2))
                      InkWell(
                        onTap: () => speakL0(x.ko),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            const Icon(Icons.volume_up_outlined, size: 16, color: DramaColors.muted),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text.rich(TextSpan(children: [
                                TextSpan(text: x.ko, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: DramaColors.ink)),
                                TextSpan(text: '  ${x.en}', style: const TextStyle(fontSize: 12.5, color: DramaColors.muted)),
                              ])),
                            ),
                          ]),
                        ),
                      ),
                  ]),
                ),
              const SizedBox(height: 6),
              _next(tr('다음: 문장'), onDone, key: const ValueKey('l0-grammar-next')),
            ],
          );
        },
      );
}
