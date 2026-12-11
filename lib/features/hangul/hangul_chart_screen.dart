import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/platform.dart';
import '../../data/basic_words.dart';
import '../../data/usage_pages.dart';
import '../../drama/drama_theme.dart';
import '../../services/achievements.dart';
import '../../services/tts_service.dart';
import 'hangul_lessons.dart';
import 'hangul_phonetics.dart';
import 'mouth_painter.dart';
import 'vowel_compare_chart.dart';

/// 한글과 발음 — 베트남어앱 「글자와 발음」(2026-12-02 개편) 틀로 새로 씀(vi 체크리스트 2-14).
/// ① 단계 줄(기본 모음 → 기본 자음 → 쌍자음·거센소리 → 복합 모음 → 받침) ② 글자 띠(그 단계 글자를 가르치는 차례대로 한 줄, 고르면 바로 소리)
/// ③ 머리 칸(글자 · 이름 · IPA · 듣기) ④ 세 칸(글자 · 로마자 · 소리 예) ⑤ 「이렇게 읽어요」 카드(왜 다른지 한 줄 + 입 모양 + 영어와 비교)
/// ⑥ 입 단면 그림(소리 나는 곳, 모음은 혀 자리 + 한국어 vs 영어 모음 위치) ⑦ 예시 낱말(L0·L1, 누르면 읽어 줌) ⑧ 맨 아래 고정 한 줄.
/// 음절표는 앱바 버튼. 처음 열면 1초 뒤 첫 글자를 읽어 준다.
class HangulChartScreen extends StatefulWidget {
  const HangulChartScreen({super.key});

  /// 테스트에서 자동 재생을 끈다.
  @visibleForTesting
  static bool muted = false;

  @override
  State<HangulChartScreen> createState() => _HangulChartScreenState();
}

class _HangulChartScreenState extends State<HangulChartScreen> {
  int _step = 0; // hangulSteps 차례
  int _i = 0; // 글자 띠에서 고른 칸
  bool _touched = false;
  Timer? _auto;
  List<BasicWord> _words = const [];
  final _scroll = ScrollController();

  /// 다른 글자를 고르면 아래 칸을 맨 위(머리 칸)부터 다시 보인다.
  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    Achieve.mark('hangul', Achieve.jamoId(_unit)); // 달성률 — 본 자모 칸
  }

  @override
  void initState() {
    super.initState();
    Achieve.mark('hangul', Achieve.jamoId(_unit));
    UsagePages.view(UsagePages.hangul);
    BasicWords.load().then((w) {
      if (mounted) setState(() => _words = w);
    }).catchError((_) {});
    _auto = Timer(const Duration(seconds: 1), () {
      if (mounted && !_touched) _say(_unit.sample);
    });
  }

  @override
  void dispose() {
    _auto?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Jamo get _unit {
    final us = hangulSteps[_step].units;
    return us[_i.clamp(0, us.length - 1)];
  }

  void _say(String text) {
    if (HangulChartScreen.muted) return;
    TtsService.instance.speak(text);
  }

  void _tap(String text) {
    _touched = true;
    _say(text);
  }

  @override
  Widget build(BuildContext context) {
    final step = hangulSteps[_step];
    final u = _unit;
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(
        backgroundColor: DramaColors.ink,
        foregroundColor: Colors.white,
        title: Text(tr('한글과 발음'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            key: const ValueKey('hangul-syllables'),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            icon: const Icon(Icons.grid_on_rounded, size: 18),
            label: Text(tr('음절표')),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HangulSyllableTableScreen())),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          _stepRow(),
          _letterBar(step.units),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              children: [
                _header(u),
                const SizedBox(height: 12),
                _cells(u),
                const SizedBox(height: 12),
                _usage(u),
                const SizedBox(height: 12),
                _picture(u),
                ..._examples(u),
              ],
            ),
          ),
          _note(step.note),
        ]),
      ),
    );
  }

  Widget _stepRow() => Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: Row(children: [
          for (var s = 0; s < hangulSteps.length; s++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2.5),
                child: InkWell(
                  key: ValueKey('hangul-step-${hangulSteps[s].id}'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    setState(() {
                      _step = s;
                      _i = 0;
                    });
                    _top();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 3),
                    decoration: BoxDecoration(
                      color: _step == s ? DramaColors.jadeSoft : DramaColors.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _step == s ? DramaColors.jade : DramaColors.line, width: _step == s ? 1.6 : 1),
                    ),
                    child: Column(children: [
                      Text(trf('{0}단계', [hangulSteps[s].id]), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: _step == s ? DramaColors.jade : DramaColors.muted)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(tr(hangulSteps[s].label), maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _step == s ? DramaColors.ink : DramaColors.body)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      );

  Widget _letterBar(List<Jamo> units) => Container(
        height: 80,
        color: Colors.white,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          itemCount: units.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final on = i == _i;
            return GestureDetector(
              key: ValueKey('hangul-pick-${units[i].kind}-${units[i].ch}'),
              onTap: () {
                setState(() => _i = i);
                _top();
                _tap(units[i].sample);
              },
              child: Container(
                width: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? DramaColors.jade : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: DramaColors.jade.withValues(alpha: on ? 1 : 0.35), width: on ? 2 : 1.2),
                ),
                child: Text(units[i].ch, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: on ? Colors.white : DramaColors.jade)),
              ),
            );
          },
        ),
      );

  Widget _header(Jamo u) {
    final fin = u.kind == 'batchim';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: DramaColors.jadeSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DramaColors.jade.withValues(alpha: 0.35), width: 1.2),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fin ? trf('받침 {0} · {1}', [u.ch, u.name]) : '${u.ch} · ${u.name}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: DramaColors.ink)),
            const SizedBox(height: 2),
            Text('IPA [${u.ipa}]', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: DramaColors.body)),
          ]),
        ),
        if (!fin && u.name != u.ch)
          TextButton(
            key: const ValueKey('hangul-name'),
            onPressed: () => _tap(u.name),
            child: Text(tr('이름 듣기'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: DramaColors.jade)),
          ),
        IconButton(
          key: const ValueKey('hangul-play'),
          icon: const Icon(Icons.volume_up_rounded),
          color: DramaColors.jade,
          tooltip: tr('발음 듣기'),
          onPressed: () => _tap(u.sample),
        ),
      ]),
    );
  }

  /// 세 칸 — 글자 · 로마자 · 소리 예(누르면 읽어 줌).
  Widget _cells(Jamo u) {
    const h = 100.0;
    return Row(children: [
      Expanded(child: _cell(u.kind == 'batchim' ? tr('받침') : tr('글자'), u.ch, h)),
      const SizedBox(width: 8),
      Expanded(child: _cell(tr('로마자'), u.rr, h, small: true)),
      const SizedBox(width: 8),
      Expanded(child: _cell(tr('소리 예'), u.sample, h, accent: true, onTap: () => _tap(u.sample))),
    ]);
  }

  Widget _cell(String label, String text, double height, {bool accent = false, bool small = false, VoidCallback? onTap}) {
    final c = accent ? DramaColors.jade : DramaColors.muted;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.withValues(alpha: accent ? 0.6 : 0.3), width: accent ? 2 : 1.2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Stack(children: [
            // 칸이 좁으면 제목을 줄여 맞춘다(영어 「Sound examples」 앞이 잘렸다 — 화면 훑기 12-11)
            Positioned(
              top: 6,
              left: 8,
              right: 8,
              child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(label, maxLines: 1, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c))),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
                child: FittedBox(child: Text(text, style: TextStyle(fontSize: small ? 24 : 42, fontWeight: FontWeight.w900, color: DramaColors.ink, height: 1.1))),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _usage(Jamo u) {
    final why = whyOf(u);
    final lines = [if (why.isNotEmpty) why, u.place, u.eng, if (u.kind == 'batchim') batchimLinkNote];
    return _box(Icons.lightbulb_outline, tr('이렇게 읽어요'), [
      for (final l in lines)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('• ', style: TextStyle(fontSize: 13, color: DramaColors.ink)),
            Expanded(child: Text(l, style: TextStyle(fontSize: 13, height: 1.45, color: DramaColors.ink, fontWeight: l == why ? FontWeight.w800 : FontWeight.w400))),
          ]),
        ),
    ]);
  }

  Widget _picture(Jamo u) {
    final st = articOf(u);
    final vowel = st.place == Artic.vowel;
    final target = vowelTarget[u.ch];
    final vc = vowel ? vowelCharts[target ?? u.ch] : null;
    const cap = TextStyle(fontSize: 11.5, color: DramaColors.muted, height: 1.4);
    final notes = [
      vowel ? tr('분홍 = 혀 · 빨간 점 = 혀가 가장 높은 곳') : tr('분홍 = 혀 · 빨간 점 = 소리 나는 곳'),
      if (st.nasal) tr('초록 = 코로 나가는 바람'),
      if (st.puff) tr('초록 = 입 밖으로 터지는 바람'),
      if (target != null) trf('끝 모음 {0}의 입 모양', [target]),
      if (u.ch == 'ㅇ' && u.kind != 'batchim') tr('첫소리 ㅇ은 소리가 없어요 — 그림은 받침 ㅇ(ng)'),
    ];
    return _box(Icons.place_outlined, vowel ? tr('입 모양과 혀의 자리') : trf('소리 나는 곳 · {0}', [MouthSection.placeLabel(st)]), [
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 320), child: MouthSection(state: st))),
      const SizedBox(height: 4),
      for (final n in notes) Center(child: Text(n, textAlign: TextAlign.center, style: cap)),
      if (vc != null) ...[
        const SizedBox(height: 12),
        Text(tr('📍 모음 위치 — 한국어 vs 영어'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: DramaColors.jade)),
        const SizedBox(height: 8),
        Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: VowelCompareChart(data: vc))),
      ],
    ]);
  }

  List<Widget> _examples(Jamo u) {
    final ex = examplesFor(u, _words);
    if (ex.isEmpty) return const [];
    return [
      const SizedBox(height: 12),
      _box(Icons.volume_up_outlined, trf('예시 낱말 {0}개 · 누르면 읽어 줘요', [ex.length]), [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final w in ex)
            InkWell(
              key: ValueKey('hangul-ex-${w.word}'),
              borderRadius: BorderRadius.circular(10),
              onTap: () => _tap(w.word),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: DramaColors.bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: DramaColors.line)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(w.word, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.ink)),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: Text(w.en, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: DramaColors.body)),
                  ),
                ]),
              ),
            ),
        ]),
      ]),
    ];
  }

  Widget _box(IconData icon, String title, List<Widget> children) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: DramaColors.jade.withValues(alpha: 0.25), width: 1.2)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 16, color: DramaColors.jade),
            const SizedBox(width: 6),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: DramaColors.jade))),
          ]),
          const SizedBox(height: 8),
          ...children,
        ]),
      );

  Widget _note(String text) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: const Color(0xFFFFE9C7),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: DramaColors.ink, fontWeight: FontWeight.w600, height: 1.4)),
      );
}

/// 음절표: 기본 자음 14 × 기본 모음 10 — 누르면 읽어 준다(옛 「한글과 발음」의 음절표 칸).
class HangulSyllableTableScreen extends StatefulWidget {
  const HangulSyllableTableScreen({super.key});
  @override
  State<HangulSyllableTableScreen> createState() => _HangulSyllableTableScreenState();
}

class _HangulSyllableTableScreenState extends State<HangulSyllableTableScreen> {
  bool _rr = true;

  @override
  Widget build(BuildContext context) {
    final cons = consonants.where((j) => j.kind != 'tense').toList();
    final vs = vowels.where((j) => j.kind == 'vowel').toList();
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(
        backgroundColor: DramaColors.ink,
        foregroundColor: Colors.white,
        title: Text(tr('음절표'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: tr('로마자'),
            icon: Text('Aa', style: TextStyle(fontWeight: FontWeight.w900, color: _rr ? Colors.white : Colors.white38, decoration: _rr ? null : TextDecoration.lineThrough)),
            onPressed: () => setState(() => _rr = !_rr),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(8, 8, 8, 24 + bottomInset(context)),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: const FixedColumnWidth(54),
            border: TableBorder.all(color: DramaColors.line),
            children: [
              TableRow(decoration: const BoxDecoration(color: DramaColors.jadeSoft), children: [
                const SizedBox(height: 40),
                for (final v in vs) Center(child: Padding(padding: const EdgeInsets.all(6), child: Text(v.ch, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.jade)))),
              ]),
              for (final c in cons)
                TableRow(children: [
                  Container(color: DramaColors.jadeSoft, height: 52, alignment: Alignment.center, child: Text(c.ch, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.jade))),
                  for (final v in vs)
                    InkWell(
                      onTap: () {
                        if (!HangulChartScreen.muted) TtsService.instance.speak(compose(c.ch, v.ch));
                      },
                      child: SizedBox(
                        height: 52,
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(compose(c.ch, v.ch), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: DramaColors.ink)),
                          if (_rr) Text('${romanPlainSyllable[c.ch]}${romanVowel[v.ch]}', style: const TextStyle(fontSize: 9.5, color: DramaColors.muted)),
                        ]),
                      ),
                    ),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}
