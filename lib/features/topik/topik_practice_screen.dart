import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/embed_env.dart';
import '../../core/l10n.dart';
import '../../data/entitlement.dart';
import '../../data/usage_pages.dart';
import '../../drama/drama_theme.dart';
import '../../services/script_sync.dart';
import '../../services/tts_service.dart';
import 'topik_chart.dart';

/// TOPIK 말하기 실전연습(베트남어앱 OPI 실전연습을 옮김, 사용자 결정 2026-12-03 — 한국어앱의 시험 메뉴는 TOPIK 말하기).
/// 주제마다: 기본/업그레이드 고르기 → 질문마다 보기 고르기 → 내 답안(한국어 + 영어) → 외우기(고른 말 가리기·전부 가리기).
/// 자료 `topik/practice_ko.json`(tools/build_topik_practice_ko.py) = {tasks:[{level,ko,en,tip,tip_en}], topics:[{id,level,title,title_en,q,info?,charts?,images?,slots,basic,upgraded}]}.
/// charts(5단계) = 앱이 그리는 그래프(topik_chart.dart) · images(3단계) = 네 컷 그림 경로(비면 info 의 장면 설명을 보여 줌).
/// 서버 원고(ScriptSync)로 바뀌므로 빌드 없이 주제를 늘릴 수 있다.
class TopikPractice {
  TopikPractice._();
  static Future<Map<String, dynamic>>? _f;
  static Future<Map<String, dynamic>> load() =>
      _f ??= ScriptSync.instance.load('topik/practice_ko.json').then((raw) => jsonDecode(raw) as Map<String, dynamic>);
  static void clear() => _f = null;

  /// 이용권 없이 열리는 주제 수 — 첫 주제만 맛보기(베트남어앱과 같게).
  /// 나머지는 시험 상품 「프로+TOPIK」(Entitlement.exam)이 연다 — 프로 이용권만으로는 안 열림(uk 12-03).
  static const freeTopics = 1;
  static bool locked(int index) => !Entitlement.exam && index >= freeTopics;

  static final _ref = RegExp(r'\{(\w+)(?::(\w+))?\}(?:\[([^\]]+)\])?');

  /// 받침 — 한글은 종성 번호(없으면 0), 숫자는 읽는 소리로, 그 밖(로마자 등)은 없는 것으로 본다.
  static int batchim(String w) {
    final t = w.replaceAll(RegExp(r'[)\s]+$'), '');
    if (t.isEmpty) return 0;
    final c = t.codeUnitAt(t.length - 1);
    if (c >= 0xAC00 && c <= 0xD7A3) return (c - 0xAC00) % 28;
    return '013678'.contains(t[t.length - 1]) ? 1 : 0;
  }

  /// "받침 있을 때/없을 때" 조사 고르기. 으로/로 는 ㄹ 받침(8)도 로.
  static String josa(String word, String pair) {
    final p = pair.split('/'), b = batchim(word);
    return (b == 0 || (pair == '으로/로' && b == 8)) ? p[1] : p[0];
  }

  /// 이 답(ans)에서 고를 수 있는 보기 — when 조건이 맞는 것만. when 값은 ko 하나 또는 [ko, …](그중 하나면 보임).
  static List<Map<String, dynamic>> options(Map<String, dynamic> slot, Map<String, String> ans) => [
        for (final o in (slot['options'] as List).cast<Map<String, dynamic>>())
          if (((o['when'] as Map?) ?? const {}).entries.every((e) => e.value is List ? (e.value as List).contains(ans[e.key]) : ans[e.key] == e.value)) o,
      ];

  static Map<String, dynamic>? option(Map<String, dynamic>? slot, String? key) {
    if (slot == null || key == null) return null;
    return (slot['options'] as List).cast<Map<String, dynamic>>().where((o) => o['ko'] == key).firstOrNull;
  }

  /// 틀 채우기 → 조각들(slot = 고른 말인가). en 이면 영어 틀.
  static List<(String, bool)> segs(String tpl, Map<String, Map<String, dynamic>> slots, Map<String, String> ans, {bool en = false}) {
    final out = <(String, bool)>[];
    var at = 0;
    for (final m in _ref.allMatches(tpl)) {
      if (m.start > at) out.add((tpl.substring(at, m.start), false));
      final o = option(slots[m.group(1)], ans[m.group(1)]);
      final form = m.group(2);
      String w;
      if (o == null) {
        w = ans[m.group(1)] ?? '';
      } else if (en) {
        w = (form == null ? null : (o['fe'] as Map?)?[form] as String?) ?? o['en'] as String;
      } else {
        w = (form == null ? null : (o['f'] as Map?)?[form] as String?) ?? o['ko'] as String;
      }
      out.add((w, true));
      if (m.group(3) != null && !en) out.add((josa(w, m.group(3)!), false));
      at = m.end;
    }
    if (at < tpl.length) out.add((tpl.substring(at), false));
    return out;
  }

  static String fill(String tpl, Map<String, Map<String, dynamic>> slots, Map<String, String> ans, {bool en = false}) =>
      segs(tpl, slots, ans, en: en).map((s) => s.$1).join();
}

class TopikPracticeScreen extends StatefulWidget {
  final Map<String, dynamic> topic;
  const TopikPracticeScreen({super.key, required this.topic});
  @override
  State<TopikPracticeScreen> createState() => _TopikPracticeScreenState();
}

class _TopikPracticeScreenState extends State<TopikPracticeScreen> {
  String? _level; // basic | upgraded
  int _step = 0; // 몇 번째 질문
  final Map<String, String> _ans = {};
  bool _loaded = false;
  int _hide = 0; // 외우기: 0 전체 보기 · 1 고른 말 가리기 · 2 전부 가리기
  final Set<int> _shown = {}; // 가린 상태에서 탭해 드러낸 줄
  bool _playing = false;

  Map<String, dynamic> get t => widget.topic;
  List<Map<String, dynamic>> get _slots => (t['slots'] as List).cast<Map<String, dynamic>>();
  Map<String, Map<String, dynamic>> get _slotMap => {for (final s in _slots) s['id'] as String: s};
  String get _key => 'topik_practice_${t['id']}';
  List<Map<String, dynamic>> get _lines => (t[_level] as List).cast<Map<String, dynamic>>();

  /// 이 단계 답안에 쓰이는 칸만 묻는다(기본은 질문이 더 적다).
  List<Map<String, dynamic>> get _asked {
    final used = <String>{};
    for (final l in _lines) {
      for (final m in RegExp(r'\{(\w+)').allMatches('${l['ko']} ${l['en']}')) {
        used.add(m.group(1)!);
      }
    }
    return [for (final s in _slots) if (used.contains(s['id'])) s];
  }

  /// 처음으로 답이 비었거나(또는 when 이 안 맞게 된) 질문 차례.
  int get _firstOpen {
    final a = _asked;
    for (var i = 0; i < a.length; i++) {
      final v = _ans[a[i]['id']];
      if (v == null || !TopikPractice.options(a[i], _ans).any((o) => o['ko'] == v)) return i;
    }
    return a.length;
  }

  @override
  void initState() {
    super.initState();
    UsagePages.view(UsagePages.topik(t['id'] as String));
    SharedPreferences.getInstance().then((p) {
      final raw = p.getString(_key);
      if (raw != null) {
        try {
          final j = jsonDecode(raw) as Map<String, dynamic>;
          _level = j['level'] as String?;
          _ans.addAll((j['ans'] as Map).cast<String, String>());
          if (_level != null) _step = _firstOpen; // 만든 답안이 있으면 바로 답안으로
        } catch (_) {}
      }
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _playing = false;
    TtsService.instance.stop();
    super.dispose();
  }

  Future<void> _save() async => (await SharedPreferences.getInstance()).setString(_key, jsonEncode({'level': _level, 'ans': _ans}));

  void _answer(String id, String v) {
    setState(() {
      _ans[id] = v;
      _step = _firstOpen;
    });
    _save();
  }

  void _pickLevel(String lv) => setState(() {
        _level = lv;
        _step = _firstOpen;
        _save();
      });

  void _restart() => setState(() {
        _level = null;
        _step = 0;
        _ans.clear();
        _hide = 0;
        _shown.clear();
      });

  Future<void> _playAll(List<String> ko) async {
    if (_playing) {
      setState(() => _playing = false);
      await TtsService.instance.stop();
      return;
    }
    setState(() => _playing = true);
    for (final s in ko) {
      if (!_playing || !mounted) break;
      await TtsService.instance.speakAndWait(s);
    }
    if (mounted) setState(() => _playing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(
        title: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t['title'] as String, style: const TextStyle(color: DramaColors.ink, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(gl(t['title_en'] as String? ?? ''), style: const TextStyle(color: DramaColors.muted, fontSize: 10, letterSpacing: 0.5)),
        ]),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
              _question(),
              const SizedBox(height: 14),
              if (_level == null) ..._levelPick() else if (_step < _asked.length) ..._ask(_step) else ..._result(),
            ]),
    );
  }

  Widget _question() {
    final q = t['q'] as Map;
    final info = (t['info'] as List?)?.cast<Map>() ?? const [];
    final charts = (t['charts'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    final images = (t['images'] as List?)?.cast<String>() ?? const [];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: DramaColors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: DramaColors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('시험관의 질문'), style: const TextStyle(color: DramaColors.muted, fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(q['ko'] as String, style: const TextStyle(color: DramaColors.ink, fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.4))),
          IconButton(
            key: const ValueKey('topik-q-speak'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.volume_up, color: DramaColors.jade),
            onPressed: () => TtsService.instance.speak(q['ko'] as String),
          ),
        ]),
        Text(gl(q['en'] as String), style: const TextStyle(color: DramaColors.body, fontSize: 13.5, height: 1.4)),
        for (final c in charts) TopikChart(chart: c),
        if (images.isNotEmpty) _pictures(images, info) else if (info.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: DramaColors.jadeSoft, borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final l in info)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l['ko'] as String, style: const TextStyle(color: DramaColors.ink, fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.4)),
                    Text(gl(l['en'] as String), style: const TextStyle(color: DramaColors.muted, fontSize: 12, height: 1.35)),
                  ]),
                ),
            ]),
          ),
        ],
      ]),
    );
  }

  /// 3단계 네 컷 그림 — 2×2, 그림 밑에 장면 설명(info 같은 차례). 그림을 못 읽으면 설명만.
  Widget _pictures(List<String> images, List<Map> info) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: GridView.count(
          key: const ValueKey('topik-pictures'),
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.82,
          children: [
            for (var i = 0; i < images.length; i++)
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: double.infinity,
                      color: DramaColors.jadeSoft,
                      child: images[i].startsWith('http')
                          ? Image.network(images[i], fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox())
                          : Image.asset(assetPath(images[i]), fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
                    ),
                  ),
                ),
                if (i < info.length)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(info[i]['ko'] as String,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DramaColors.body, fontSize: 11.5, height: 1.3)),
                  ),
              ]),
          ],
        ),
      );

  List<Widget> _levelPick() => [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
          child: Text(tr('어떤 답안으로 연습할까요?'), style: const TextStyle(color: DramaColors.ink, fontSize: 15, fontWeight: FontWeight.w800)),
        ),
        _choice('topik-level-basic', tr('기본 답안'), tr('짧고 쉬운 문장으로 빠짐없이 답하기'), () => _pickLevel('basic')),
        _choice('topik-level-upgraded', tr('업그레이드 답안'), tr('이유와 연결하는 말을 넣어 길게 답하기'), () => _pickLevel('upgraded')),
      ];

  List<Widget> _ask(int i) {
    final s = _asked[i];
    final opts = TopikPractice.options(s, _ans);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
        child: Text(trf('질문 {0}/{1}', [i + 1, _asked.length]), style: const TextStyle(color: DramaColors.muted, fontSize: 12, fontWeight: FontWeight.w700)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s['ask'] as String, style: const TextStyle(color: DramaColors.ink, fontSize: 16, fontWeight: FontWeight.w800)),
          Text(gl(s['ask_en'] as String? ?? ''), style: const TextStyle(color: DramaColors.muted, fontSize: 12.5)),
        ]),
      ),
      for (final o in opts)
        _choice('topik-opt-${s['id']}-${o['ko']}', o['ko'] as String, gl(o['en'] as String), () => _answer(s['id'] as String, o['ko'] as String),
            selected: _ans[s['id']] == o['ko']),
      if (i > 0) TextButton(onPressed: () => setState(() => _step = i - 1), child: Text(tr('앞 질문으로'))),
    ];
  }

  List<Widget> _result() {
    final sm = _slotMap;
    final lines = [
      for (final l in _lines) (TopikPractice.segs(l['ko'] as String, sm, _ans), TopikPractice.fill(l['en'] as String, sm, _ans, en: true)),
    ];
    final ko = [for (final l in lines) l.$1.map((s) => s.$1).join()];
    final other = _level == 'basic' ? 'upgraded' : 'basic';
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Row(children: [
          Expanded(
            child: Text(trf('내 답안 · {0}', [_level == 'basic' ? tr('기본 답안') : tr('업그레이드 답안')]),
                style: const TextStyle(color: DramaColors.ink, fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          TextButton.icon(
            key: const ValueKey('topik-play-all'),
            onPressed: () => _playAll(ko),
            icon: Icon(_playing ? Icons.stop : Icons.play_arrow, size: 18, color: DramaColors.jade),
            label: Text(_playing ? tr('멈추기') : tr('전체 듣기'), style: const TextStyle(color: DramaColors.jade, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
      // 외우기 — 가리는 정도
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Wrap(spacing: 8, children: [
          for (final (i, label) in [(0, tr('전체 보기')), (1, tr('고른 말 가리기')), (2, tr('전부 가리기'))])
            ChoiceChip(
              key: ValueKey('topik-hide-$i'),
              label: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _hide == i ? Colors.white : DramaColors.jade)),
              selected: _hide == i,
              selectedColor: DramaColors.jade,
              backgroundColor: DramaColors.card,
              showCheckmark: false,
              side: const BorderSide(color: DramaColors.jade, width: 0.8),
              onSelected: (_) => setState(() {
                _hide = i;
                _shown.clear();
              }),
            ),
        ]),
      ),
      if (_hide > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(tr('영어를 보고 한국어로 말해 본 뒤, 줄을 탭하면 보여요.'), style: const TextStyle(color: DramaColors.muted, fontSize: 12)),
        ),
      for (var i = 0; i < lines.length; i++) _line(i, lines[i].$1, lines[i].$2, ko[i]),
      const SizedBox(height: 10),
      OutlinedButton(
        key: const ValueKey('topik-switch-level'),
        onPressed: () => _pickLevel(other),
        child: Text(other == 'upgraded' ? tr('업그레이드 답안으로 바꾸기') : tr('기본 답안으로 바꾸기')),
      ),
      const SizedBox(height: 6),
      TextButton(key: const ValueKey('topik-restart'), onPressed: _restart, child: Text(tr('처음부터 다시 만들기'))),
    ];
  }

  Widget _line(int i, List<(String, bool)> segs, String en, String ko) {
    final open = _hide == 0 || _shown.contains(i);
    final hidden = !open && _hide == 2;
    const base = TextStyle(color: DramaColors.ink, fontSize: 16, fontWeight: FontWeight.w800, height: 1.45);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: DramaColors.line)),
        child: InkWell(
          key: ValueKey('topik-line-$i'),
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (!open) {
              setState(() => _shown.add(i));
            }
            TtsService.instance.speak(ko);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (hidden)
                    Text(tr('탭하면 보여요'), style: const TextStyle(color: DramaColors.muted, fontSize: 14, fontWeight: FontWeight.w700, height: 1.45))
                  else
                    Text.rich(TextSpan(style: base, children: [
                      for (final (s, slot) in segs)
                        if (slot && !open)
                          TextSpan(text: '＿' * s.characters.length.clamp(2, 8), style: const TextStyle(color: DramaColors.jade))
                        else if (slot)
                          TextSpan(text: s, style: const TextStyle(color: DramaColors.jade))
                        else
                          TextSpan(text: s),
                    ])),
                  const SizedBox(height: 3),
                  Text(en, style: const TextStyle(color: DramaColors.body, fontSize: 13.5, height: 1.45)),
                ]),
              ),
              const Padding(padding: EdgeInsets.only(left: 6, top: 2), child: Icon(Icons.volume_up, size: 18, color: DramaColors.muted)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _choice(String key, String title, String sub, VoidCallback onTap, {bool selected = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: selected ? DramaColors.jadeSoft : Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14), side: BorderSide(color: selected ? DramaColors.jade : DramaColors.line)),
          child: ListTile(
            key: ValueKey(key),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Text(title, style: const TextStyle(color: DramaColors.ink, fontSize: 15, fontWeight: FontWeight.w800)),
            subtitle: Text(sub, style: const TextStyle(color: DramaColors.muted, fontSize: 12.5)),
            trailing: const Icon(Icons.chevron_right, color: DramaColors.muted),
            onTap: onTap,
          ),
        ),
      );
}
