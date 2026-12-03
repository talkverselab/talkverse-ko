import '../../services/script_sync.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/embed_env.dart';
import '../../core/l10n.dart';
import '../../core/pane.dart';
import '../../core/platform.dart';
import '../../data/usage_pages.dart';
import '../../drama/drama_theme.dart';
import '../../drama/roman_toggle.dart';
import '../../services/learner_prefs.dart';
import '../../drama/drama_audio.dart';

/// L0 「자주 쓰는 문장」 — 화자가 정말 많이 쓰는 문장 200개, 하루 20문장 × 10일(uk 공지 2026-12-02, 본보기 = 베트남어앱 L0 과정).
/// 2일차부터 **맨 위에 누적 복습(필수)**: 뜻을 보고 말해 본 뒤 카드를 뒤집고 아는 문장만 체크한다. 「달성률 보기」로 언제든 끝낸다.
/// 화면에는 달성률과 칭찬만 보인다 — 꾸짖는 말은 없다. 자료 `assets/data/sentences/ko_l0_sentences.json`(만들기 tools/l0/build_l0_ko.py). 무료. 소리 = 녹음(음성 목록의 l0_ 줄)이 있으면 녹음, 없으면 기기 TTS.
class L0Item {
  final String id, ko, rd, en;
  const L0Item(this.id, this.ko, this.rd, this.en);
}

class L0Data {
  static const perDay = 20;
  static const asset = 'assets/data/sentences/ko_l0_sentences.json';
  static Future<List<L0Item>>? _f;
  static Future<List<L0Item>> load() => _f ??= ScriptSync.instance.load('sentences/ko_l0_sentences.json').then(parse); // 서버 원고가 있으면 그것(vi 체크리스트 1-3)

  static List<L0Item> parse(String raw) => [
        for (final s in (jsonDecode(raw) as Map<String, dynamic>)['sets'] as List)
          for (final x in (s as Map<String, dynamic>)['sentences'] as List)
            L0Item(x['id'] as String, x['ko'] as String, x['rd'] as String? ?? '', x['en'] as String? ?? ''),
      ];

  static int dayCount(List<L0Item> all) => (all.length / perDay).ceil();
  static List<L0Item> newOf(List<L0Item> all, int day) => all.skip((day - 1) * perDay).take(perDay).toList();
  static List<L0Item> reviewOf(List<L0Item> all, int day) => all.take((day - 1) * perDay).toList();

  /// 누적 복습 안내(사용자 원문 2026-11-25, 베트남어앱과 같은 문구).
  static String message(int day) {
    if (day >= 10) return tr('놀랍지 않나요? 하루 10~20분이면 2주 만에 200문장을 80% 이상 말할 수 있어요.');
    if (day >= 6) return tr('한 주 더 복습하면 80%가 돼요.');
    if (day >= 5) return tr('5일을 채웠어요. 달성률이 50% 이상 올라갈 거예요.');
    return tr('달성률이 10%가 나와도 괜찮아요. 믿고 5일만 누적 복습해 보세요.');
  }

  static int rate(Set<String> known, List<L0Item> items) => items.isEmpty ? 0 : (items.where((x) => known.contains(x.id)).length * 100 / items.length).round();
}

/// 칭찬 — 얼마 만에 오든, 몇 %든 칭찬한다(사용자 지시 2026-11-25).
class L0Cheer {
  static int step(int pct) => pct ~/ 10 * 10;
  static String? rate(int best, int pct) {
    final s = step(pct);
    if (s <= best || s == 0) return null;
    if (s >= 100) return tr('🏆 달성률 100%! 전부 말했어요. 정말 대단해요!');
    if (s >= 80) return trf('🎉 달성률 {0}% 달성! 목표였던 80%를 넘었어요!', [s]);
    if (s >= 50) return trf('🎉 달성률 {0}% 달성! 절반을 넘었어요. 입에 붙기 시작했어요.', [s]);
    if (s >= 20) return trf('👏 달성률 {0}% 달성! 지난번보다 더 많이 말했어요.', [s]);
    return tr('👏 달성률 10% 달성! 첫 고지를 넘었어요. 이대로만 하면 돼요.');
  }

  static String gap(int? gap, int streak) {
    if (gap == null) return tr('🌱 첫 복습을 해냈어요. 시작이 제일 어려운 거예요!');
    if (gap <= 0) return tr('💪 오늘 또 했어요! 한 번 더 한 만큼 입에 더 붙어요.');
    if (gap == 1) return trf('🔥 {0}일째 매일 하고 있어요. 최고예요!', [streak]);
    if (gap <= 3) return tr('👍 3일 안에 돌아왔어요. 잊기 전에 딱 맞춰 왔어요!');
    if (gap <= 7) return tr('😊 일주일 안에 돌아왔어요. 다시 온 게 제일 잘한 거예요!');
    return tr('🤗 다시 돌아왔어요! 돌아온 것만으로 충분히 잘했어요.');
  }

  static String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 복습 한 번을 기록하고 칭찬 줄들을 돌려준다.
  static Future<List<String>> record(int pct, {DateTime? now}) async {
    final p = await SharedPreferences.getInstance();
    final today = now ?? DateTime.now();
    final last = DateTime.tryParse(p.getString(pk('l0_last_v1')) ?? '');
    final g = last == null ? null : DateTime(today.year, today.month, today.day).difference(DateTime(last.year, last.month, last.day)).inDays;
    var streak = p.getInt(pk('l0_streak_v1')) ?? 0;
    streak = g == null ? 1 : g == 0 ? (streak < 1 ? 1 : streak) : g == 1 ? streak + 1 : 1;
    final best = p.getInt(pk('l0_best_v1')) ?? 0;
    final r = rate(best, pct);
    await p.setString(pk('l0_last_v1'), _day(today));
    await p.setInt(pk('l0_streak_v1'), streak);
    if (step(pct) > best) await p.setInt(pk('l0_best_v1'), step(pct));
    return [?r, gap(g, streak)];
  }
}

/// 기록 — 아는 문장(문장 번호), 새 문장을 본 날, 누적 복습을 마친 날.
class L0Progress {
  static String get _known => pk('l0_known_v1');
  static String get _days => pk('l0_days_v1');
  static String get _reviewed => pk('l0_reviewed_v1');
  static Future<Set<String>> _get(String k) async => ((await SharedPreferences.getInstance()).getStringList(k) ?? const []).toSet();
  static Future<Set<String>> known() => _get(_known);
  static Future<Set<String>> days() => _get(_days);
  static Future<Set<String>> reviewed() => _get(_reviewed);
  static Future<void> _add(String k, String v) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(k, ({...?p.getStringList(k), v}).toList());
  }

  static Future<void> markDay(int day) => _add(_days, '$day');
  static Future<void> markReviewed(int day) => _add(_reviewed, '$day');
  static Future<void> setKnown(String id, bool ok) async {
    final p = await SharedPreferences.getInstance();
    final s = (p.getStringList(_known) ?? const []).toSet();
    ok ? s.add(id) : s.remove(id);
    await p.setStringList(_known, s.toList());
  }
}

class L0Meter extends StatelessWidget {
  final int pct;
  const L0Meter(this.pct, {super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        Text(tr('달성률'), style: const TextStyle(fontSize: 12.5, color: DramaColors.muted, fontWeight: FontWeight.w700)),
        const SizedBox(width: 10),
        Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(value: pct / 100, minHeight: 10, backgroundColor: DramaColors.line, color: DramaColors.jade))),
        const SizedBox(width: 10),
        Text('$pct%', key: const ValueKey('l0-rate'), style: const TextStyle(fontSize: 14, color: DramaColors.ink, fontWeight: FontWeight.w800)),
      ]);
}

Widget _box(Widget child, {Color color = Colors.white}) => Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14), border: Border.all(color: DramaColors.line)),
      child: child,
    );

/// 첫 화면 — 날짜 목록.
class L0CourseScreen extends StatefulWidget {
  const L0CourseScreen({super.key});
  @override
  State<L0CourseScreen> createState() => _L0CourseScreenState();
}

class _L0CourseScreenState extends State<L0CourseScreen> {
  List<L0Item>? _all;
  Set<String> _known = {}, _days = {}, _rev = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await L0Data.load();
    final k = await L0Progress.known(), d = await L0Progress.days(), r = await L0Progress.reviewed();
    if (mounted) {
      setState(() {
        _all = all;
        _known = k;
        _days = d;
        _rev = r;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(title: Text(tr('L0 자주 쓰는 문장'))),
      body: all == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset(context)), children: [
              _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(trf('하루 20문장, {0}일에 {1}문장', [L0Data.dayCount(all), all.length]), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DramaColors.ink)),
                const SizedBox(height: 4),
                Text(tr('한국 사람이 정말 많이 쓰는 문장입니다. 둘째 날부터는 그날 새 문장 앞에 전날까지의 문장을 먼저 복습합니다.'), style: const TextStyle(fontSize: 13, color: DramaColors.body, height: 1.5)),
                const SizedBox(height: 12),
                L0Meter(L0Data.rate(_known, all)),
              ])),
              const SizedBox(height: 12),
              for (var d = 1; d <= L0Data.dayCount(all); d++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: DramaColors.line)),
                    child: ListTile(
                      key: ValueKey('l0-day-$d'),
                      leading: CircleAvatar(
                        backgroundColor: _days.contains('$d') ? DramaColors.jade : DramaColors.jadeSoft,
                        child: Text('$d', style: TextStyle(fontWeight: FontWeight.w800, color: _days.contains('$d') ? Colors.white : DramaColors.jade)),
                      ),
                      title: Text(trf('{0}일차', [d]), style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                        [
                          trf('새 문장 {0}개', [L0Data.newOf(all, d).length]),
                          if (d > 1) trf('누적 복습 {0}문장', [L0Data.reviewOf(all, d).length]) + (_rev.contains('$d') ? ' ✓' : ''),
                        ].join(' · '),
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await openFull(context, (_) => L0DayScreen(all: all, day: d));
                        _load();
                      },
                    ),
                  ),
                ),
            ]),
    );
  }
}

/// 하루치 — (2일차부터) 누적 복습이 먼저, 마치면 새 문장 20개.
class L0DayScreen extends StatefulWidget {
  final List<L0Item> all;
  final int day;
  const L0DayScreen({super.key, required this.all, required this.day});
  @override
  State<L0DayScreen> createState() => _L0DayScreenState();
}

class _L0DayScreenState extends State<L0DayScreen> {
  bool? _reviewed; // null = 읽는 중
  Set<String> _known = {};

  @override
  void initState() {
    super.initState();
    UsagePages.view(UsagePages.l0Day(widget.day));
    _load();
  }

  Future<void> _load() async {
    final r = await L0Progress.reviewed(), k = await L0Progress.known();
    final ok = widget.day == 1 || r.contains('${widget.day}');
    if (ok) await L0Progress.markDay(widget.day);
    if (mounted) {
      setState(() {
        _reviewed = ok;
        _known = k;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final news = L0Data.newOf(widget.all, widget.day), rev = L0Data.reviewOf(widget.all, widget.day);
    final ok = _reviewed;
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(title: Text(trf('{0}일차', [widget.day])), actions: const [RomanToggleAction()]),
      body: ok == null
          ? const Center(child: CircularProgressIndicator())
          : ValueListenableBuilder<bool>(
              valueListenable: LearnerPrefs.roman,
              builder: (context, roman, _) => ListView(padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset(context)), children: [
                if (widget.day > 1)
                  _box(
                    color: DramaColors.jadeSoft,
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(trf('누적 복습 {0}문장', [rev.length]) + (ok ? ' ✓' : ' · ${tr('먼저 하기')}'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: DramaColors.ink)),
                      const SizedBox(height: 4),
                      Text(L0Data.message(widget.day), style: const TextStyle(fontSize: 13, color: DramaColors.body, height: 1.5)),
                      const SizedBox(height: 10),
                      L0Meter(L0Data.rate(_known, rev)),
                      const SizedBox(height: 10),
                      FilledButton(
                        key: const ValueKey('l0-review'),
                        style: FilledButton.styleFrom(backgroundColor: DramaColors.jade, minimumSize: const Size.fromHeight(46), shape: const StadiumBorder()),
                        onPressed: () async {
                          await openFull(context, (_) => L0ReviewScreen(items: rev, day: widget.day));
                          _load();
                        },
                        child: Text(ok ? tr('한 번 더 복습') : tr('누적 복습 시작'), style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ]),
                  ),
                if (widget.day > 1) const SizedBox(height: 12),
                if (!ok)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(trf('누적 복습을 마치면 오늘의 새 문장 {0}개가 열립니다.', [news.length]), textAlign: TextAlign.center, style: const TextStyle(color: DramaColors.muted)),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text(trf('오늘의 새 문장 {0}개 · 누르면 들립니다', [news.length]), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: DramaColors.muted)),
                  ),
                  for (final x in news)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: DramaColors.line)),
                        child: InkWell(
                          key: ValueKey('l0-${x.id}'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => speakL0(x.ko),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                            child: Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(x.ko, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: DramaColors.ink, height: 1.35)),
                                  if (roman && x.rd.isNotEmpty) Text(x.rd, style: const TextStyle(fontSize: 12.5, color: DramaColors.muted)),
                                  const SizedBox(height: 2),
                                  Text(x.en, style: const TextStyle(fontSize: 13.5, color: DramaColors.body)),
                                ]),
                              ),
                              const Icon(Icons.volume_up_outlined, color: DramaColors.jade),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ],
              ]),
            ),
    );
  }
}

/// 누적 복습 — 플래시카드. 뜻을 보고 말해 본 뒤 뒤집고, 아는 문장만 체크한다.
class L0ReviewScreen extends StatefulWidget {
  final List<L0Item> items;
  final int day;
  const L0ReviewScreen({super.key, required this.items, required this.day});
  @override
  State<L0ReviewScreen> createState() => _L0ReviewScreenState();
}

class _L0ReviewScreenState extends State<L0ReviewScreen> {
  int _i = 0;
  bool _open = false;
  final Set<String> _ok = {};
  List<String>? _cheer; // 결과 화면이면 칭찬 줄

  Future<void> _answer(bool known) async {
    final x = widget.items[_i];
    known ? _ok.add(x.id) : _ok.remove(x.id);
    await L0Progress.setKnown(x.id, known);
    if (!mounted) return;
    if (_i + 1 >= widget.items.length) return _finish();
    setState(() {
      _i++;
      _open = false;
    });
  }

  int get _pct => widget.items.isEmpty ? 0 : (_ok.length * 100 / widget.items.length).round();

  Future<void> _finish() async {
    await L0Progress.markReviewed(widget.day);
    final c = await L0Cheer.record(_pct);
    if (mounted) setState(() => _cheer = c);
  }

  @override
  Widget build(BuildContext context) {
    final cheer = _cheer;
    if (cheer != null) {
      return Scaffold(
        backgroundColor: DramaColors.bg,
        appBar: AppBar(title: Text(tr('누적 복습'))),
        body: ListView(padding: EdgeInsets.fromLTRB(16, 24, 16, 24 + bottomInset(context)), children: [
          _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            L0Meter(_pct),
            const SizedBox(height: 14),
            for (final c in cheer) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(c, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: DramaColors.ink, height: 1.45))),
          ])),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('l0-done'),
            style: FilledButton.styleFrom(backgroundColor: DramaColors.jade, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(tr('오늘의 새 문장 보기'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ]),
      );
    }
    final x = widget.items[_i];
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(
        title: Text('${_i + 1} / ${widget.items.length}'),
        actions: [TextButton(key: const ValueKey('l0-show-rate'), onPressed: _finish, child: Text(tr('달성률 보기'), style: const TextStyle(fontWeight: FontWeight.w800)))],
      ),
      body: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset(context)),
        child: Column(children: [
          Expanded(
            child: GestureDetector(
              key: const ValueKey('l0-card'),
              onTap: () {
                setState(() => _open = !_open);
                if (_open) speakL0(x.ko);
              },
              child: _box(Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(x.en, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: DramaColors.body, height: 1.4)),
                  const SizedBox(height: 18),
                  if (_open) ...[
                    Text(x.ko, textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: DramaColors.ink, height: 1.35)),
                    if (LearnerPrefs.roman.value && x.rd.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(x.rd, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: DramaColors.muted))),
                  ] else
                    Text(tr('한국어로 말해 본 뒤 눌러서 확인하세요'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: DramaColors.muted)),
                ]),
              )),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('l0-not-yet'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), shape: const StadiumBorder(), side: const BorderSide(color: DramaColors.line)),
                onPressed: () => _answer(false),
                child: Text(tr('다음'), style: const TextStyle(color: DramaColors.ink, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                key: const ValueKey('l0-know'),
                style: FilledButton.styleFrom(backgroundColor: DramaColors.jade, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
                onPressed: () => _answer(true),
                child: Text(tr('아는 문장 ✓'), style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
