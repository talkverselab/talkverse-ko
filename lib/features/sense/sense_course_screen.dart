import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import '../../core/embed_env.dart';
import '../../core/l10n.dart';
import '../../core/pane.dart';
import '../../core/platform.dart';
import '../../data/entitlement.dart';
import '../../drama/drama_theme.dart';
import '../../drama/roman_toggle.dart';
import '../../services/learner_prefs.dart';
import '../../services/script_sync.dart';
import '../../services/tts_service.dart';
import '../loanwords/loanword_screen.dart';
import '../../data/usage_pages.dart';
import '../../core/level_label.dart';

/// 언어감각 익히기 — 정규과정(일본어앱에서 옮김 2026-11-18, 원래 사용자 지시 2026-11-11). 목표어 `ko` · 로마자 `rd` · 학습자 언어 `en`. L1~L10, 급마다 외울 대화 1회 + 참고(2026-11-17 전면 수정).
/// 회차 = 문법 짧은 설명(points.tip) → 감 익히는 문장(points.sentences). 데이터 `assets/data/grammar/sense_course.json`.
/// 내용은 간단하게 시작해 차차 늘린다 — 회차를 늘리려면 JSON 에 lessons 만 더하면 된다.
String get _kDoneKey => pk('sense_course_done');
const _kAsset = 'assets/data/grammar/sense_course.json';

class SenseCourse {
  static Map<String, dynamic>? _cache;
  static int _cacheRev = -1;
  @visibleForTesting
  static ScriptSync? syncForTest;
  static ScriptSync get _sync => syncForTest ?? ScriptSync.instance;

  /// 스텝(급)·회차·문장은 전부 데이터 — 앱에 묶은 파일이 기본값, 서버 원고(rev 가 크면)가 있으면 그것(사용자 지시 2026-11-23
  /// 「스텝 10 까지 다 미리 만들어놓고 DB업데이트 하면서 업뎃되게」). 서버 판이 바뀌면(rev) 다시 읽는다.
  static Future<Map<String, dynamic>> load() async {
    final sync = _sync;
    await sync.init();
    if (_cache != null && _cacheRev == sync.rev) return _cache!;
    // loadString 은 큰 파일을 다른 isolate 에서 풀어 위젯 테스트가 멈춘다 — 바이트로 읽어 여기서 푼다.
    _cache = json.decode(await sync.load(_kAsset.substring('assets/data/'.length))) as Map<String, dynamic>;
    _cacheRev = sync.rev;
    return _cache!;
  }

  @visibleForTesting
  static void resetCache() {
    _cache = null;
    _cacheRev = -1;
  }

  /// 내용이 있는 회차인가 — 문장·참고 요점·각주·영상·다른 메뉴 버튼 중 하나라도 있으면.
  static bool hasContent(Map<String, dynamic> ls) {
    if (ls['open'] != null) return true;
    for (final k in const ['sentences', 'points', 'footnotes', 'items', 'rules', 'body', 'video']) {
      final v = ls[k];
      if (v is List && v.isNotEmpty) return true;
      if (v is String && v.trim().isNotEmpty) return true;
    }
    return false;
  }

  /// 화면에 보일 스텝 — 내용 있는 회차만 남기고, 회차가 하나도 없는 스텝은 숨긴다(「준비 중」 칸을 보이지 않음).
  static List<Map<String, dynamic>> visibleLevels(Map<String, dynamic> d) => [
        for (final lv in ((d['levels'] as List?) ?? const []).cast<Map<String, dynamic>>())
          if (((lv['lessons'] as List?) ?? const []).cast<Map<String, dynamic>>().where(hasContent).toList() case final ls when ls.isNotEmpty)
            {...lv, 'lessons': ls},
      ];

  static Future<Set<String>> done() async => ((await SharedPreferences.getInstance()).getStringList(_kDoneKey) ?? const []).toSet();

  static Future<void> markDone(String id) async {
    final p = await SharedPreferences.getInstance();
    final s = (p.getStringList(_kDoneKey) ?? <String>[]).toSet()..add(id);
    await p.setStringList(_kDoneKey, s.toList());
  }

  /// 모든 회차를 순서대로 (레벨, 회차) 쌍으로.
  static List<(Map<String, dynamic>, Map<String, dynamic>)> flat(Map<String, dynamic> d) => [
        for (final lv in visibleLevels(d))
          for (final ls in (lv['lessons'] as List).cast<Map<String, dynamic>>()) (lv, ls),
      ];
}

class SenseCourseScreen extends StatefulWidget {
  const SenseCourseScreen({super.key});

  @override
  State<SenseCourseScreen> createState() => _SenseCourseScreenState();
}

class _SenseCourseScreenState extends State<SenseCourseScreen> {
  Map<String, dynamic>? _data;
  Set<String> _done = {};

  @override
  void initState() {
    super.initState();
    _load(); // 서버 원고 확인은 앱 시작 때(DramaService.ensureLoaded → ScriptSync.refresh) — 받은 판(rev)이 바뀌면 load() 가 다시 읽는다
  }

  Future<void> _load() async {
    final d = await SenseCourse.load();
    final done = await SenseCourse.done();
    if (!mounted) return;
    setState(() {
      _data = d;
      _done = done;
    });
  }

  /// 이 회차의 급이 무료 범위인가(PAYWALL_SPEC §2 — 언어감각 freeSenseLevels 급까지 무료).
  bool _levelOpen(Map<String, dynamic> lv) => Entitlement.canOpenSenseLevel(SenseCourse.visibleLevels(_data!).indexWhere((x) => x['id'] == lv['id']));

  Future<void> _open(int index) async {
    final item = SenseCourse.flat(_data!)[index];
    if (!await Entitlement.gate(context, _levelOpen(item.$1)) || !mounted) return;
    final ls = item.$2;
    if (ls['open'] == 'loanwords') {
      UsagePages.view(UsagePages.sense(ls['id'] as String));
      await openPane(context, (_) => const LoanwordScreen(rulesFirst: true)); // 참고 = 외국어 발음 규칙 화면
      return;
    }
    await openFull(context, (_) => SenseLessonScreen(index: index));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(title: Text(tr('언어감각 익히기'))),
      body: d == null ? const Center(child: CircularProgressIndicator()) : _body(d),
    );
  }

  Widget _body(Map<String, dynamic> d) {
    final all = SenseCourse.flat(d);
    bool isRef(Map<String, dynamic> l) => l['kind'] == 'ref';
    final next = all.indexWhere((e) => !isRef(e.$2) && !_done.contains(e.$2['id']));
    final real = all.where((e) => !isRef(e.$2)).toList();
    final children = <Widget>[
      Text(tr('영상을 보고, 대화를 통째로 외워요. 규칙은 참고에만 있어요.'),
          style: const TextStyle(fontSize: 13, color: DramaColors.muted)),
      const SizedBox(height: 4),
      Text(trf('{0}/{1}회 마침', [real.where((e) => _done.contains(e.$2['id'])).length, real.length]),
          style: const TextStyle(fontSize: 12, color: DramaColors.muted)),
    ];
    var i = 0;
    for (final lv in SenseCourse.visibleLevels(d)) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
        child: Text('${senseLabel(lv['id'] as String)}  ${gl(lv['title'] as String)}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: DramaColors.ink)),
      ));
      var n = 1;
      for (final ls in (lv['lessons'] as List).cast<Map<String, dynamic>>()) {
        final idx = i;
        final isDone = _done.contains(ls['id']);
        final isNext = idx == next;
        if (ls['open'] != null) {
          // 다른 메뉴로 가는 버튼(회차 아님)
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              key: ValueKey('sense-${ls['id']}'),
              style: OutlinedButton.styleFrom(
                  foregroundColor: DramaColors.jade, side: const BorderSide(color: DramaColors.jade), minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () => _open(idx),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(gl(ls['title'] as String), style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ));
          i++;
          continue;
        }
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: isNext ? DramaColors.jadeSoft : DramaColors.bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: isNext ? DramaColors.jade : DramaColors.line, width: isNext ? 1.4 : 1),
            ),
            child: InkWell(
              key: ValueKey('sense-${ls['id']}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => _open(idx),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(children: [
                  // 영어 「Lesson 1」「Reference」가 글자 중간에서 꺾이지 않게 — 한 줄, 최소 44
                  Container(
                    constraints: const BoxConstraints(minWidth: 44),
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(isRef(ls) ? tr('참고') : trf('{0}회', [n]),
                        maxLines: 1, softWrap: false,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: DramaColors.jade)),
                  ),
                  Expanded(
                    child: Text(gl(ls['title'] as String),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: DramaColors.ink)),
                  ),
                  if (!_levelOpen(lv))
                    const Icon(Icons.lock_outline, color: DramaColors.muted, size: 20)
                  else if (isDone)
                    const Icon(Icons.check_circle, color: DramaColors.jade, size: 20)
                  else if (isNext)
                    Text(tr('다음'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: DramaColors.jade)),
                ]),
              ),
            ),
          ),
        ));
        i++;
        if (!isRef(ls)) n++;
      }
    }
    return ListView(padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset(context)), children: children);
  }
}

/// 한 회차 — 문법 설명 → 문장. 아래 「마침 · 다음 회」 버튼.
class SenseLessonScreen extends StatefulWidget {
  final int index;
  const SenseLessonScreen({super.key, required this.index});

  @override
  State<SenseLessonScreen> createState() => _SenseLessonScreenState();
}

class _SenseLessonScreenState extends State<SenseLessonScreen> {
  List<(Map<String, dynamic>, Map<String, dynamic>)>? _all;

  @override
  void initState() {
    super.initState();
    SenseCourse.load().then((d) {
      if (!mounted) return;
      final all = SenseCourse.flat(d);
      if (widget.index < all.length) UsagePages.view(UsagePages.sense(all[widget.index].$2['id'] as String));
      setState(() => _all = all);
    });
  }

  Future<void> _finish() async {
    final all = _all!;
    if (all[widget.index].$2['kind'] == 'ref') {
      Navigator.of(context).pop(); // 참고는 기록하지 않는다
      return;
    }
    await SenseCourse.markDone(all[widget.index].$2['id'] as String);
    if (!mounted) return;
    var nextIdx = widget.index + 1;
    while (nextIdx < all.length && all[nextIdx].$2['kind'] == 'ref') {
      nextIdx++;
    }
    if (nextIdx < all.length) {
      // 다음 회차가 잠긴 급이면 결제 화면(목록의 _open 과 같은 기준) — 이어 가기로 잠금을 건너뛰지 않게
      final lvIdx = SenseCourse.visibleLevels(await SenseCourse.load()).indexWhere((x) => x['id'] == all[nextIdx].$1['id']);
      if (!mounted) return;
      if (!await Entitlement.gate(context, Entitlement.canOpenSenseLevel(lvIdx))) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => SenseLessonScreen(index: nextIdx)));
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    if (all == null) {
      return const Scaffold(backgroundColor: DramaColors.bg, body: Center(child: CircularProgressIndicator()));
    }
    final (lv, ls) = all[widget.index];
    final lessons = (lv['lessons'] as List);
    final isRef = ls['kind'] == 'ref';
    final n = lessons.take(lessons.indexOf(ls) + 1).where((l) => (l as Map)['kind'] != 'ref').length;
    final points = ((ls['points'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final memorize = ls['kind'] == 'memorize';
    final last = !all.skip(widget.index + 1).any((e) => e.$2['kind'] != 'ref');
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(
        title: Text('${senseLabel(lv['id'] as String)} · ${isRef ? tr('참고') : trf('{0}회', [n])}  ${gl(ls['title'] as String)}', overflow: TextOverflow.ellipsis),
        actions: const [RomanToggleAction()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: memorize ? [_Memorize(lesson: ls)] : [for (final p in points) _Point(point: p)],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + bottomInset(context)),
        child: FilledButton(
          key: const ValueKey('sense-finish'),
          style: FilledButton.styleFrom(backgroundColor: DramaColors.jade, minimumSize: const Size.fromHeight(48)),
          onPressed: _finish,
          child: Text(isRef ? tr('닫기') : (last ? tr('마침') : tr('마침 · 다음 회'))),
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  final Map<String, dynamic> point;
  const _Point({required this.point});

  @override
  Widget build(BuildContext context) {
    final sentences = (point['sentences'] as List).cast<Map<String, dynamic>>();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: DramaColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DramaColors.line),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(gl(point['head'] as String),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.jade)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: DramaColors.jadeSoft, borderRadius: BorderRadius.circular(8)),
          child: Text('💡 ${gl('${point['tip']}')}', style: const TextStyle(fontSize: 13, color: DramaColors.ink, height: 1.45)),
        ),
        const SizedBox(height: 6),
        for (final s in sentences)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['ko'] as String,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: DramaColors.ink, height: 1.35)),
                  if (s['rd'] != null) _Roman(s['rd'] as String),
                  Text(gl(s['en'] as String),
                      style: const TextStyle(fontSize: 13, color: DramaColors.jade, fontWeight: FontWeight.w600)),
                ]),
              ),
              IconButton(
                tooltip: tr('듣기'),
                icon: const Icon(Icons.volume_up, color: DramaColors.jade, size: 22),
                onPressed: () => TtsService.instance.speak(s['ko'] as String),
              ),
            ]),
          ),
      ]),
    );
  }
}

/// 「5문장을 암기하세요」 회차 — 영상 → 안내 한 줄 → 문장만(조사 설명 없음).
/// 문장 표시 `{글자|번호}` = 조사·て형 자리. 같은 번호는 일본어·한국어에서 같은 색 — 두 말의 조사를 견줘 보게(사용자 지시 2026-11-11).
const _kMarkColors = [
  Color(0xFFD83A3A), Color(0xFF2F6FDB), Color(0xFF1E9E5A), Color(0xFFE08A00), Color(0xFF8E44AD),
  Color(0xFF00897B), Color(0xFFC2185B), Color(0xFF5D4037), Color(0xFF3949AB), Color(0xFF7CB342),
];

final _kMark = RegExp(r'\{([^|}]+)\|(\d+)\}');

/// 표시 없앤 본문(듣기용).
String plainMarked(String s) => s.replaceAllMapped(_kMark, (m) => m.group(1)!);

List<InlineSpan> markedSpans(String s, TextStyle base) {
  final out = <InlineSpan>[];
  var i = 0;
  for (final m in _kMark.allMatches(s)) {
    if (m.start > i) out.add(TextSpan(text: s.substring(i, m.start)));
    final c = _kMarkColors[(int.parse(m.group(2)!) - 1) % _kMarkColors.length];
    out.add(TextSpan(
        text: m.group(1),
        style: TextStyle(color: c, fontWeight: FontWeight.w900, decoration: TextDecoration.underline, decorationColor: c.withValues(alpha: 0.5), decorationThickness: 2)));
    i = m.end;
  }
  if (i < s.length) out.add(TextSpan(text: s.substring(i)));
  return out;
}

/// 말하는 사람 — 한국어 화면은 원문, 다른 화면은 로마자 이름·번역(「Me」).
String _who(String w) {
  if (AppLangPrefs.isKo) return w;
  const names = {'유진': 'Yujin', '민준': 'Minjun', '지호 선배': 'Jiho'};
  return names[w] ?? gl(w);
}

class _Memorize extends StatelessWidget {
  final Map<String, dynamic> lesson;
  const _Memorize({required this.lesson});

  @override
  Widget build(BuildContext context) {
    final sentences = (lesson['sentences'] as List).cast<Map<String, dynamic>>();
    final video = (lesson['video'] as String?) ?? '';
    const jaStyle = TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: DramaColors.ink, height: 1.45);
    const koStyle = TextStyle(fontSize: 14, color: DramaColors.ink, height: 1.45);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 영상이 없는 회차는 칸 자체를 숨김(심사 빌드에 「영상 준비 중」 자리표시가 보이지 않게, 2026-11-22)
      _ServerLessonVideo(key: ValueKey('sense-video-${lesson['id']}-$video'), lessonId: (lesson['id'] as String?) ?? '', video: video),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: DramaColors.jadeSoft, borderRadius: BorderRadius.circular(10)),
        child: Text('💡 ${gl('${lesson['note'] ?? ''}')}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: DramaColors.ink, height: 1.45)),
      ),
      const SizedBox(height: 6),
      for (var i = 0; i < sentences.length; i++)
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          decoration: BoxDecoration(color: DramaColors.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: DramaColors.line)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${i + 1}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: DramaColors.jade)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (sentences[i]['who'] != null) Text(_who(sentences[i]['who'] as String), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: DramaColors.muted)),
                Text.rich(TextSpan(style: jaStyle, children: markedSpans(sentences[i]['ko'] as String, jaStyle))),
                if (sentences[i]['rd'] != null) _Roman(sentences[i]['rd'] as String),
                const SizedBox(height: 4),
                Text.rich(TextSpan(style: koStyle, children: markedSpans(gl(sentences[i]['en'] as String), koStyle))),
              ]),
            ),
            IconButton(
              tooltip: tr('듣기'),
              icon: const Icon(Icons.volume_up, color: DramaColors.jade, size: 22),
              onPressed: () => TtsService.instance.speak(plainMarked(sentences[i]['ko'] as String)),
            ),
          ]),
        ),
      if ((lesson['footnotes'] as List?)?.isNotEmpty ?? false) ...[
        const SizedBox(height: 16),
        Text(tr('영어와 다른 곳만 잠깐'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: DramaColors.muted)),
        const SizedBox(height: 4),
        for (final f in (lesson['footnotes'] as List).cast<String>())
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text('· $f', style: const TextStyle(fontSize: 11.5, color: DramaColors.muted, height: 1.45)),
          ),
      ],
      if (lesson['link'] == 'loanwords') ...[
        const SizedBox(height: 16),
        OutlinedButton.icon(
          key: const ValueKey('memorize-link'),
          style: OutlinedButton.styleFrom(
              foregroundColor: DramaColors.jade, side: const BorderSide(color: DramaColors.jade), minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: () => openPane(context, (_) => const LoanwordScreen(rulesFirst: true)),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: Text(tr('외래어 익히기 메뉴 열기'), style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    ]);
  }
}

/// 서버의 정해진 자리(`art/video/ko/sense_L<n>.mp4`)에 영상이 있으면 보여 주고, 없으면 아무것도 안 그린다(vi 6c38c67·c6d3623).
/// 영상을 서버에 올리기만 하면 새 빌드 없이 나온다.
class _ServerLessonVideo extends StatefulWidget {
  final String lessonId; // 'L3-talk'
  final String video; // 원고의 video — 서버 파일 이름 또는 전체 주소(비면 id 에서)
  const _ServerLessonVideo({super.key, required this.lessonId, this.video = ''});

  static const _root = 'https://auth.talkverse.uk/art/video/ko/';

  static String? urlFor(String lessonId, [String video = '']) {
    if (video.startsWith('http')) return video;
    if (video.isNotEmpty) return '$_root${video.endsWith('.mp4') ? video : '$video.mp4'}';
    final m = RegExp(r'^L(\d+)-talk$').firstMatch(lessonId);
    if (m == null) return null;
    return '${_root}sense_L${m.group(1)}.mp4';
  }

  @override
  State<_ServerLessonVideo> createState() => _ServerLessonVideoState();
}

class _ServerLessonVideoState extends State<_ServerLessonVideo> {
  String? _url;

  @override
  void initState() {
    super.initState();
    final u = _ServerLessonVideo.urlFor(widget.lessonId, widget.video);
    if (u == null) return;
    () async {
      try {
        // 서버가 영상을 1년 캐시로 내려 주므로, 물어볼 때는 시각을 붙여 캐시를 피하고
        // 재생 주소에는 파일의 지문(etag)을 붙인다 — 영상을 바꿔 올리면 주소가 달라져 새 영상이 나온다.
        final r = await http.head(Uri.parse('$u?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}')).timeout(const Duration(seconds: 6));
        if (r.statusCode == 200) {
          final tag = (r.headers['etag'] ?? r.headers['content-length'] ?? '').replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
          if (mounted) setState(() => _url = tag.isEmpty ? u : '$u?v=${tag.length > 12 ? tag.substring(0, 12) : tag}');
        }
      } catch (_) {}
    }();
  }

  @override
  Widget build(BuildContext context) {
    final url = _url;
    if (url == null) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: LessonVideo(url: url));
  }
}

/// 회차 영상 — 주소가 비었으면 「영상 준비 중」 칸, 있으면 서버에서 바로 틀기(앱에 넣지 않는다). 탭 = 재생/멈춤.
class LessonVideo extends StatefulWidget {
  final String url;
  const LessonVideo({super.key, required this.url});
  @override
  State<LessonVideo> createState() => _LessonVideoState();
}

class _LessonVideoState extends State<LessonVideo> {
  VideoPlayerController? _c;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.url.isEmpty) return;
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _c = c;
    c.initialize().then((_) {
      if (mounted) setState(() {});
    }).catchError((Object e) {
      debugPrint('LessonVideo: $e');
      if (mounted) setState(() => _failed = true);
    });
    c.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  Widget _box(Widget child) => Container(
        key: const ValueKey('memorize-video'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: DramaColors.jadeSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: DramaColors.line)),
        alignment: Alignment.center,
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null || _failed) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: _box(Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🎬', style: TextStyle(fontSize: 36)),
          const SizedBox(height: 6),
          Text(_failed ? tr('영상을 불러오지 못했어요') : tr('영상 준비 중'), style: const TextStyle(fontSize: 12, color: DramaColors.muted)),
        ])),
      );
    }
    final v = c.value;
    if (!v.isInitialized) return AspectRatio(aspectRatio: 16 / 9, child: _box(const CircularProgressIndicator()));
    return AspectRatio(
      aspectRatio: v.aspectRatio,
      child: GestureDetector(
        onTap: () {
          if (v.position >= v.duration) c.seekTo(Duration.zero);
          v.isPlaying ? c.pause() : c.play();
        },
        child: _box(Stack(fit: StackFit.expand, children: [
          VideoPlayer(c),
          if (!v.isPlaying) const Center(child: Icon(Icons.play_circle_fill, size: 64, color: Colors.white70)),
          Align(alignment: Alignment.bottomCenter, child: VideoProgressIndicator(c, allowScrubbing: true)),
        ])),
      ),
    );
  }
}

/// 로마자 한 줄 — 앱바 토글(LearnerPrefs.roman)이 켜졌을 때만.
class _Roman extends StatelessWidget {
  final String text;
  const _Roman(this.text);
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: LearnerPrefs.roman,
        builder: (_, on, _) => on ? Text(text, style: const TextStyle(fontSize: 11.5, color: DramaColors.muted)) : const SizedBox.shrink(),
      );
}
