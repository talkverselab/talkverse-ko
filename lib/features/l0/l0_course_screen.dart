import '../../services/script_sync.dart';
import 'dart:convert';
import 'dart:math' as math;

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
import '../speaking/speaking_practice_screen.dart' show SpeakingTestScreen, SpeakLine;
import 'l0_intro.dart';
import 'l0_map.dart';

/// L0 「자주 쓰는 문장」 — 화자가 정말 많이 쓰는 문장 200개(uk 공지 2026-12-02, 본보기 = 베트남어앱 L0 과정).
/// 12-03(사용자 「베트남어 구조로」, vi 502328f·4667a0c): 12문장씩 **상황 묶음**(첫 인사·편의점에서·길 찾기…)으로 나누고
/// 묶음마다 새 단어 → 문법 한 장 → 문장 → 플래시카드 → 문장 말하기 차례로 배운다. 묶음은 동네 지도 핀에 걸린다.
/// 둘째 묶음부터 문장 위에 **누적 복습**(앞 묶음 전부, 플래시카드): 아는 문장만 체크 → 달성률. 꾸짖는 말은 없다.
/// 자료 `assets/data/sentences/ko_l0_sentences.json`(문장) + `ko_l0_bundles.json`(묶음 표) + `assets/data/map_places.json`(장소). 전부 무료.
/// 소리 = 녹음(음성 목록의 l0_ 줄)이 있으면 녹음, 없으면 기기 TTS.
class L0Item {
  final String id, ko, rd, _en;
  const L0Item(this.id, this.ko, this.rd, this._en);
  String get en => gl(_en);
}

/// 묶음의 새 단어(기본형 + 영어 뜻).
class L0Word {
  final String w, _en;
  const L0Word(this.w, this._en);
  String get en => gl(_en);

  /// 문장에서 찾을 앞부분 — 「감사하다」→「감사」, 「먹다」→「먹」.
  String get stem => w.endsWith('하다') && w.length > 2
      ? w.substring(0, w.length - 2)
      : w.endsWith('다') && w.length > 1
          ? w.substring(0, w.length - 1)
          : w;
}

/// 상황 묶음 — 문장 번호 목록 + 동네 지도 장소.
class L0Bundle {
  final String id, title, place;
  final List<String> ids;
  final List<L0Word> words;
  const L0Bundle(this.id, this.title, this.place, this.ids, [this.words = const []]);
}

class L0Data {
  /// 묶음 하나의 기본 크기(묶음 표가 없을 때 이만큼씩 나눈다).
  static const perDay = 12;
  static const asset = 'assets/data/sentences/ko_l0_sentences.json';
  static const bundleAsset = 'sentences/ko_l0_bundles.json';

  /// 지금 쓰는 묶음 차례(load·arrange 가 채운다). n번째 묶음 = bundles[n-1].
  static List<L0Bundle> bundles = const [];
  static List<int> _sizes = const [];

  static Future<List<L0Item>>? _f;
  /// 읽어 둔 것 비우기(시험이 화면마다 새로 읽게) — 지도·문법 표도 함께.
  static void clear() {
    _f = null;
    L0Place.clear();
    L0Grammar.clear();
  }

  // 서버 원고가 있으면 그것(vi 체크리스트 1-3)
  static Future<List<L0Item>> load() => _f ??= () async {
        final all = parse(await ScriptSync.instance.load('sentences/ko_l0_sentences.json'));
        List<L0Bundle> table = const [];
        try {
          table = parseBundles(await ScriptSync.instance.load(bundleAsset));
        } catch (_) {}
        final out = arrange(all, table);
        if (table.isNotEmpty) {
          try {
            await L0Progress.migrate(all, bundles);
          } catch (_) {}
        }
        return out;
      }();

  static List<L0Item> parse(String raw) => [
        for (final s in (jsonDecode(raw) as Map<String, dynamic>)['sets'] as List)
          for (final x in (s as Map<String, dynamic>)['sentences'] as List)
            L0Item(x['id'] as String, x['ko'] as String, x['rd'] as String? ?? '', x['en'] as String? ?? ''),
      ];

  static List<L0Bundle> parseBundles(String raw) => [
        for (final s in ((jsonDecode(raw) as Map<String, dynamic>)['sets'] as List).cast<Map<String, dynamic>>())
          L0Bundle(
            s['id'] as String,
            s['title'] as String,
            s['place'] as String? ?? '',
            (s['ids'] as List).cast<String>(),
            [for (final w in ((s['words'] as List?) ?? const []).cast<Map<String, dynamic>>()) L0Word(w['w'] as String, w['en'] as String? ?? '')],
          ),
      ];

  /// 문장을 묶음 차례로 다시 늘어놓고 [bundles] 를 정한다. 표에 없는 문장은 맨 뒤 묶음에 붙인다.
  /// 표가 없으면 파일 차례대로 [perDay] 개씩 「n묶음」.
  static List<L0Item> arrange(List<L0Item> all, List<L0Bundle> table) {
    final by = {for (final x in all) x.id: x};
    final out = <L0Item>[], sizes = <int>[], kept = <L0Bundle>[];
    for (final t in table) {
      final part = [for (final id in t.ids) ?by.remove(id)];
      if (part.isEmpty) continue;
      out.addAll(part);
      sizes.add(part.length);
      kept.add(L0Bundle(t.id, t.title, t.place, [for (final x in part) x.id], t.words));
    }
    if (by.isNotEmpty && kept.isNotEmpty) {
      final last = kept.removeLast();
      kept.add(L0Bundle(last.id, last.title, last.place, [...last.ids, ...by.keys], last.words));
      out.addAll(by.values);
      sizes[sizes.length - 1] += by.length;
    }
    if (kept.isEmpty) {
      final n = (all.length / perDay).ceil();
      bundles = [
        for (var d = 1; d <= n; d++) L0Bundle('part$d', '', '', [for (final x in all.skip((d - 1) * perDay).take(perDay)) x.id]),
      ];
      _sizes = [for (final b in bundles) b.ids.length];
      return all;
    }
    bundles = kept;
    _sizes = sizes;
    return out;
  }

  static int _start(int n) => _sizes.take(n - 1).fold<int>(0, (a, b) => a + b);

  /// 묶음 수(n = 1…dayCount). 이름은 옛 「일차」 때 그대로 둔다(달성률 화면이 쓴다).
  static int dayCount(List<L0Item> all) => _sizes.fold<int>(0, (a, b) => a + b) == all.length ? _sizes.length : (all.length / perDay).ceil();
  static L0Bundle? bundleOf(int n) => n >= 1 && n <= bundles.length ? bundles[n - 1] : null;

  /// 묶음 이름(상황). 표가 없으면 「n묶음」.
  static String titleOf(int n) {
    final t = bundleOf(n)?.title ?? '';
    return t.isEmpty ? trf('{0}묶음', [n]) : tr(t);
  }

  static List<L0Item> newOf(List<L0Item> all, int n) => n < 1 || n > _sizes.length ? const [] : all.skip(_start(n)).take(_sizes[n - 1]).toList();
  static List<L0Item> reviewOf(List<L0Item> all, int n) => all.take(_start(n.clamp(1, _sizes.length + 1))).toList();

  /// 누적 복습 안내(사용자 원문 2026-11-25, 베트남어앱과 같은 문구). 묶음이 12문장이 되어 고비를 묶음 수로 옮김: 8묶음 ≈ 100문장, 17묶음 ≈ 200문장.
  static String message(int n) {
    if (n >= 17) return tr('놀랍지 않나요? 하루 10~20분이면 200문장을 80% 이상 말할 수 있어요.');
    if (n >= 9) return tr('계속 복습하면 80%가 돼요.');
    if (n >= 8) return tr('여덟 묶음을 채웠어요. 달성률이 50% 이상 올라갈 거예요.');
    return tr('달성률이 10%가 나와도 괜찮아요. 믿고 묶음마다 누적 복습해 보세요.');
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

/// 기록 — 아는 문장(문장 번호, 옛 판과 같은 키), 문장을 본 묶음, 누적 복습을 마친 묶음(묶음 id).
/// 옛 「하루 20문장」 기록(`l0_days_v1`·`l0_reviewed_v1`, 일차 번호)은 지우지 않고, 처음 한 번 [migrate] 가 묶음 기록으로 옮긴다.
class L0Progress {
  static String get _known => pk('l0_known_v1');
  static String get _seen => pk('l0_bundle_seen_v1');
  static String get _reviewed => pk('l0_bundle_rev_v1');
  static String get _oldDays => pk('l0_days_v1');
  static String get _oldReviewed => pk('l0_reviewed_v1');
  static String get _migrated => pk('l0_bundle_mig_v1');
  static Future<Set<String>> _get(String k) async => ((await SharedPreferences.getInstance()).getStringList(k) ?? const []).toSet();
  static Future<Set<String>> known() => _get(_known);

  /// 문장을 본 묶음(묶음 id). 개수는 달성률 화면의 L0 칸이 쓴다.
  static Future<Set<String>> days() => _get(_seen);
  static Future<Set<String>> reviewed() => _get(_reviewed);
  static Future<void> _add(String k, String v) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(k, ({...?p.getStringList(k), v}).toList());
  }

  static Future<void> markSeen(String bundle) => _add(_seen, bundle);
  static Future<void> markReviewed(String bundle) => _add(_reviewed, bundle);
  static Future<void> setKnown(String id, bool ok) async {
    final p = await SharedPreferences.getInstance();
    final s = (p.getStringList(_known) ?? const []).toSet();
    ok ? s.add(id) : s.remove(id);
    await p.setStringList(_known, s.toList());
  }

  /// 옛 일차 기록 → 묶음 기록(한 번만). [fileOrder] = 문장 파일 차례(옛 N일차 = 20개씩 N번째).
  /// 묶음의 문장이 모두 옛날에 본 일차 안에 있으면 「본 묶음」, 앞 묶음 문장이 모두 옛 누적 복습 범위 안이면 「복습한 묶음」.
  static Future<void> migrate(List<L0Item> fileOrder, List<L0Bundle> table, {int oldPerDay = 20}) async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_migrated) ?? false) return;
    final oldDays = (p.getStringList(_oldDays) ?? const []).map(int.tryParse).whereType<int>().toSet();
    final oldRev = (p.getStringList(_oldReviewed) ?? const []).map(int.tryParse).whereType<int>();
    if (oldDays.isNotEmpty || oldRev.isNotEmpty) {
      final idx = {for (final (i, x) in fileOrder.indexed) x.id: i};
      final revEnd = (oldRev.isEmpty ? 1 : oldRev.reduce(math.max)) - 1; // 옛 d일차 복습 = 앞 (d-1)일치
      bool seenAt(String id) => idx[id] != null && oldDays.contains(idx[id]! ~/ oldPerDay + 1);
      bool revAt(String id) => idx[id] != null && idx[id]! < revEnd * oldPerDay;
      final seen = {...?p.getStringList(_seen)}, rev = {...?p.getStringList(_reviewed)};
      final before = <String>[];
      for (final b in table) {
        if (b.ids.isNotEmpty && b.ids.every(seenAt)) seen.add(b.id);
        if (before.isNotEmpty && before.every(revAt)) rev.add(b.id);
        before.addAll(b.ids);
      }
      await p.setStringList(_seen, seen.toList());
      await p.setStringList(_reviewed, rev.toList());
    }
    await p.setBool(_migrated, true);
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

Widget _box(Widget child, {Color color = Colors.white, Key? key}) => Container(
      key: key,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14), border: Border.all(color: DramaColors.line)),
      child: child,
    );

/// 첫 화면 — 안내·달성률, 동네 지도(장소 핀 = 상황 묶음), 묶음 목록(위에서부터 차례로).
class L0CourseScreen extends StatefulWidget {
  const L0CourseScreen({super.key});
  @override
  State<L0CourseScreen> createState() => _L0CourseScreenState();
}

class _L0CourseScreenState extends State<L0CourseScreen> {
  List<L0Item>? _all;
  Set<String> _known = {}, _seen = {}, _rev = {};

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
        _seen = d;
        _rev = r;
      });
    }
  }

  bool _done(int n) {
    final b = L0Data.bundleOf(n);
    return b != null && _seen.contains(b.id) && (n == 1 || _rev.contains(b.id));
  }

  Future<void> _open(int n, {VoidCallback? before}) async {
    before?.call();
    await openFull(context, (_) => L0BundleScreen(day: n));
    _load();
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
                Text(trf('{0}문장 · 상황 {1}묶음', [all.length, L0Data.dayCount(all)]), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DramaColors.ink)),
                const SizedBox(height: 4),
                Text(
                  tr('한국 사람이 정말 많이 쓰는 문장입니다. 한 묶음 12문장 — 새 단어 → 문법 한 장 → 문장 → 플래시카드 → 문장 말하기 차례로 배워요. 둘째 묶음부터는 앞 묶음 문장을 먼저 누적 복습합니다.'),
                  style: const TextStyle(fontSize: 13, color: DramaColors.body, height: 1.5),
                ),
                const SizedBox(height: 12),
                L0Meter(L0Data.rate(_known, all)),
                const SizedBox(height: 10),
                Builder(builder: (context) {
                  final seen = [
                    for (var n = 1; n <= L0Data.dayCount(all); n++)
                      if (_seen.contains(L0Data.bundleOf(n)?.id)) ...L0Data.newOf(all, n),
                  ];
                  return SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const ValueKey('l0-review-all'),
                      onPressed: seen.isEmpty
                          ? null
                          : () async {
                              await openFull(context, (_) => L0ReviewScreen(items: seen, title: tr('복습')));
                              _load();
                            },
                      icon: const Icon(Icons.style_outlined, size: 18),
                      label: Text(seen.isEmpty ? tr('복습 — 첫 묶음을 먼저 열어 보세요') : trf('복습 · 플래시카드 {0}문장', [seen.length])),
                    ),
                  );
                }),
              ])),
              if (L0Data.bundles.any((b) => b.place.isNotEmpty)) ...[
                const SizedBox(height: 14),
                _map(all),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(tr('장소를 누르면 그곳의 상황이 펼쳐져요'), style: const TextStyle(fontSize: 12, color: DramaColors.muted)),
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                child: Text(tr('상황 목록 · 위에서부터 차례로'), style: const TextStyle(color: DramaColors.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
              for (var n = 1; n <= L0Data.dayCount(all); n++) _row(all, n),
            ]),
    );
  }

  /// 동네 지도 — 장소 핀 = 그곳의 상황 묶음들. 핀 위 숫자 = 끝낸 묶음 / 묶음 수.
  Widget _map(List<L0Item> all) => FutureBuilder<List<L0Place>>(
        future: L0Place.load(),
        builder: (context, snap) {
          final at = <String, List<int>>{};
          for (var n = 1; n <= L0Data.bundles.length; n++) {
            (at[L0Data.bundles[n - 1].place] ??= []).add(n);
          }
          final places = [for (final p in snap.data ?? const <L0Place>[]) if (at.containsKey(p.id)) p];
          return L0PlaceMap(
            key: const ValueKey('l0-map'),
            places: places,
            total: {for (final p in places) p.id: at[p.id]!.length},
            done: {for (final p in places) p.id: at[p.id]!.where(_done).length},
            onTap: (p) => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              backgroundColor: DramaColors.bg,
              builder: (sheet) => SafeArea(
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      Text(p.emoji, style: const TextStyle(fontSize: 26)),
                      const SizedBox(width: 10),
                      Text(trf('{0} · 상황 {1}개', [tr(p.name), at[p.id]!.length]), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.ink)),
                    ]),
                  ),
                  for (final n in at[p.id]!) _row(all, n, before: () => Navigator.pop(sheet)),
                ]),
              ),
            ),
          );
        },
      );

  Widget _row(List<L0Item> all, int n, {VoidCallback? before}) {
    final done = _done(n);
    final nw = L0Data.newOf(all, n);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: DramaColors.line)),
        child: ListTile(
          key: before == null ? ValueKey('l0-day-$n') : ValueKey('l0-map-day-$n'),
          leading: CircleAvatar(
            backgroundColor: done ? DramaColors.jade : DramaColors.jadeSoft,
            child: done ? const Icon(Icons.check, color: Colors.white) : Text('$n', style: const TextStyle(fontWeight: FontWeight.w800, color: DramaColors.jade)),
          ),
          title: Text(L0Data.titleOf(n), style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(
            n == 1 ? trf('새 문장 {0}개', [nw.length]) : trf('누적 복습 {0}문장 → 새 문장 {1}개', [L0Data.reviewOf(all, n).length, nw.length]),
            style: const TextStyle(fontSize: 12),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(n, before: before),
        ),
      ),
    );
  }
}

/// 묶음 하나 — 새 단어 → 문법 한 장 → 문장(둘째 묶음부터 위에 누적 복습) → 플래시카드 → 문장 말하기.
class L0BundleScreen extends StatefulWidget {
  final int day; // 묶음 차례(1부터) — 열람 기록 page id l0/day<N>
  final int stage;
  const L0BundleScreen({super.key, required this.day, this.stage = 0});
  @override
  State<L0BundleScreen> createState() => _L0BundleScreenState();
}

class _L0BundleScreenState extends State<L0BundleScreen> {
  List<L0Item>? _all;
  Set<String> _known = {}, _rev = {};
  late int _stage = widget.stage; // 0 새 단어 → 1 문법 한 장 → 2 문장 (3 플래시카드·4 말하기는 새 화면)

  static List<String> get _steps => [tr('새 단어'), tr('문법 한 장'), tr('문장'), tr('플래시카드'), tr('문장 말하기')];

  @override
  void initState() {
    super.initState();
    UsagePages.view(UsagePages.l0Day(widget.day));
    _load();
  }

  Future<void> _load() async {
    final all = await L0Data.load();
    final k = await L0Progress.known(), r = await L0Progress.reviewed();
    if (mounted) {
      setState(() {
        _all = all;
        _known = k;
        _rev = r;
      });
    }
    if (_stage >= 2) _markSeen();
  }

  void _markSeen() {
    final b = L0Data.bundleOf(widget.day);
    if (b != null) L0Progress.markSeen(b.id);
  }

  Future<void> _go(int s) async {
    final all = _all;
    if (all == null) return;
    final nw = L0Data.newOf(all, widget.day);
    if (s <= 2) {
      setState(() => _stage = s);
      if (s == 2) _markSeen();
      return;
    }
    _markSeen();
    if (s == 3) {
      await openFull(context, (_) => L0ReviewScreen(items: nw, title: L0Data.titleOf(widget.day), speakKey: 'l0_${L0Data.bundleOf(widget.day)?.id ?? widget.day}'));
    } else {
      await openFull(context, (_) => l0Speaking(L0Data.titleOf(widget.day), 'l0_${L0Data.bundleOf(widget.day)?.id ?? widget.day}', nw));
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final all = _all, n = widget.day;
    if (all == null) return const Scaffold(backgroundColor: DramaColors.bg, body: Center(child: CircularProgressIndicator()));
    final nw = L0Data.newOf(all, n), prev = L0Data.reviewOf(all, n);
    final b = L0Data.bundleOf(n);
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(title: Text(L0Data.titleOf(n)), actions: const [RomanToggleAction()]),
      body: Column(children: [
        // 차례 띠 — 누르면 그 단계로
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(children: [
            for (final (i, s) in _steps.indexed)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  key: ValueKey('l0-step-$i'),
                  label: Text('${i + 1}. $s'),
                  selected: _stage == i,
                  showCheckmark: false,
                  selectedColor: DramaColors.jade,
                  labelStyle: TextStyle(color: _stage == i ? Colors.white : DramaColors.ink, fontWeight: FontWeight.w700, fontSize: 12.5),
                  onSelected: (_) => _go(i),
                ),
              ),
          ]),
        ),
        Expanded(
          child: switch (_stage) {
            0 => L0WordsPage(key: const ValueKey('l0-words'), words: b?.words ?? const [], items: nw, onDone: () => _go(1)),
            1 => L0GrammarPage(key: const ValueKey('l0-grammar'), items: nw, onDone: () => _go(2)),
            _ => _sentences(nw, prev),
          },
        ),
      ]),
    );
  }

  Widget _sentences(List<L0Item> nw, List<L0Item> prev) => ValueListenableBuilder<bool>(
        valueListenable: LearnerPrefs.roman,
        builder: (context, roman, _) => ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset(context)), children: [
          if (prev.isNotEmpty) ...[
            _box(
              key: const ValueKey('l0-review-box'),
              color: DramaColors.jadeSoft,
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(trf('누적 복습 {0}문장', [prev.length]), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: DramaColors.ink)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                    decoration: BoxDecoration(color: DramaColors.jade, borderRadius: BorderRadius.circular(99)),
                    child: Text(tr('필수'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                  const Spacer(),
                  if (_rev.contains(L0Data.bundleOf(widget.day)?.id)) const Icon(Icons.check_circle, color: DramaColors.jade, size: 20),
                ]),
                const SizedBox(height: 4),
                Text(L0Data.message(widget.day), style: const TextStyle(fontSize: 13, color: DramaColors.body, height: 1.5)),
                const SizedBox(height: 10),
                L0Meter(L0Data.rate(_known, prev)),
                const SizedBox(height: 10),
                FilledButton(
                  key: const ValueKey('l0-review'),
                  style: FilledButton.styleFrom(backgroundColor: DramaColors.jade, minimumSize: const Size.fromHeight(46), shape: const StadiumBorder()),
                  onPressed: () async {
                    await openFull(context, (_) => L0ReviewScreen(items: prev, bundle: L0Data.bundleOf(widget.day)?.id, title: tr('누적 복습')));
                    _load();
                  },
                  child: Text(trf('지금까지 배운 {0}문장 다시 말해 보기', [prev.length]), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
            const SizedBox(height: 12),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(trf('새 문장 {0}개 · 누르면 들립니다', [nw.length]), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: DramaColors.muted)),
          ),
          for (final (i, x) in nw.indexed) L0Card(x, n: prev.length + i + 1, roman: roman),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const ValueKey('l0-to-cards'),
            style: FilledButton.styleFrom(backgroundColor: DramaColors.jade, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
            icon: const Icon(Icons.style_outlined, size: 18),
            onPressed: () => _go(3),
            label: Text(tr('다음: 플래시카드'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('l0-to-speak'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), shape: const StadiumBorder(), side: const BorderSide(color: DramaColors.line)),
            icon: const Icon(Icons.mic_none, size: 18, color: DramaColors.ink),
            onPressed: () => _go(4),
            label: Text(tr('문장 말하기'), style: const TextStyle(color: DramaColors.ink, fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}

/// 문장 말하기(영어 보고 한국어로, 10초) — 묶음 문장으로.
Widget l0Speaking(String title, String keyId, List<L0Item> items) => SpeakingTestScreen.lines(
      title: title,
      keyId: keyId,
      lines: [for (final (i, x) in items.indexed) SpeakLine(i + 1, x.ko, x.rd, x.en)],
      stage: 1,
    );

/// 문장 카드 — 누르면 들린다.
class L0Card extends StatelessWidget {
  final L0Item item;
  final int n;
  final bool roman;
  const L0Card(this.item, {super.key, required this.n, this.roman = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: DramaColors.line)),
          child: InkWell(
            key: ValueKey('l0-${item.id}'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => speakL0(item.ko),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.ko, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: DramaColors.ink, height: 1.35)),
                    if (roman && item.rd.isNotEmpty) Text(item.rd, style: const TextStyle(fontSize: 12.5, color: DramaColors.muted)),
                    const SizedBox(height: 2),
                    Text(item.en, style: const TextStyle(fontSize: 13.5, color: DramaColors.body)),
                  ]),
                ),
                Column(children: [
                  const Icon(Icons.volume_up_outlined, color: DramaColors.jade),
                  Text('$n', style: TextStyle(fontSize: 10, color: DramaColors.muted.withValues(alpha: 0.7))),
                ]),
              ]),
            ),
          ),
        ),
      );
}

/// 플래시카드 — 뜻을 보고 말해 본 뒤 뒤집고, 아는 문장만 체크한다. 끝나면 달성률·칭찬 → 「다음: 문장 말하기」.
/// [bundle] 이 있으면(누적 복습) 그 묶음의 복습을 마친 것으로 적는다.
class L0ReviewScreen extends StatefulWidget {
  final List<L0Item> items;
  final String? bundle;
  final String title;
  final String? speakKey; // 있으면 결과 화면의 「다음: 문장 말하기」가 이 이름으로 메달을 적는다
  const L0ReviewScreen({super.key, required this.items, this.bundle, this.title = '', this.speakKey});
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
    if (widget.bundle != null) await L0Progress.markReviewed(widget.bundle!);
    final c = await L0Cheer.record(_pct);
    if (mounted) setState(() => _cheer = c);
  }

  @override
  Widget build(BuildContext context) {
    final cheer = _cheer;
    final title = widget.title.isEmpty ? tr('플래시카드') : widget.title;
    if (cheer != null) {
      return Scaffold(
        backgroundColor: DramaColors.bg,
        appBar: AppBar(title: Text(title)),
        body: ListView(padding: EdgeInsets.fromLTRB(16, 24, 16, 24 + bottomInset(context)), children: [
          _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            L0Meter(_pct),
            const SizedBox(height: 14),
            for (final c in cheer) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(c, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: DramaColors.ink, height: 1.45))),
          ])),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const ValueKey('l0-review-speak'),
            style: FilledButton.styleFrom(backgroundColor: DramaColors.jade, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
            icon: const Icon(Icons.mic, size: 18),
            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
              builder: (_) => l0Speaking(title, widget.speakKey ?? 'l0_${widget.bundle ?? 'all'}_${widget.items.length}', widget.items),
            )),
            label: Text(tr('다음: 문장 말하기'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const ValueKey('l0-done'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), shape: const StadiumBorder(), side: const BorderSide(color: DramaColors.line)),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(widget.bundle != null ? tr('새 문장 보러 가기') : tr('닫기'), style: const TextStyle(color: DramaColors.ink, fontWeight: FontWeight.w700)),
          ),
        ]),
      );
    }
    final x = widget.items[_i];
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(
        title: Text('$title ${_i + 1} / ${widget.items.length}'),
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
