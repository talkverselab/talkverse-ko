import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/embed_env.dart';
import '../../core/l10n.dart';
import '../../core/level_label.dart';
import '../../core/platform.dart';
import '../../drama/drama_audio.dart';
import '../../drama/drama_service.dart';
import '../../drama/drama_theme.dart';
import '../../services/speak_match.dart';
import '../../services/speech_service.dart';
import '../../services/tts_service.dart';

/// 시험용 예시 10문장(2026-12-02 사용자 「예시 10문장으로 일단 만들어봐 내가 시험해보게」) — 짧은 말부터 긴 말까지.
const _samples = [
  SpeakLine(1, '처음 뵙겠습니다, 저는 알렉스라고 합니다.', 'cheoeum boepgetseumnida, jeoneun alleksseurago hamnida.', 'Nice to meet you, my name is Alex.'),
  SpeakLine(2, '죄송하지만 이 근처에 지하철역이 어디 있는지 아세요?', 'joesonghajiman i geuncheoe jihacheollyeogi eodi inneunji aseyo?', 'Excuse me, do you know where the subway station is around here?'),
  SpeakLine(
    3,
    '어제 친구랑 같이 본 영화가 생각보다 훨씬 재미있었어요.',
    'eoje chingurang gachi bon yeonghwaga saenggakboda hwolssin jaemiisseosseoyo.',
    'The movie I watched with my friend yesterday was much more fun than I expected.',
  ),
  SpeakLine(4, '주말에 시간 있으면 같이 맛있는 거 먹으러 갈래요?', 'jumare sigan isseumyeon gachi masinneun geo meogeureo gallaeyo?', 'If you have time on the weekend, do you want to go eat something good together?'),
  SpeakLine(
    5,
    '한국어를 공부한 지 일 년쯤 됐는데 아직 말하기가 어려워요.',
    'hangugeoreul gongbuhan ji il nyeonjjeum dwaenneunde ajik malhagiga eoryeowoyo.',
    'I have been studying Korean for about a year, but speaking is still hard.',
  ),
  SpeakLine(6, '여기서 공항까지 택시로 가면 시간이 얼마나 걸려요?', 'yeogiseo gonghangkkaji taeksiro gamyeon sigani eolmana geollyeoyo?', 'How long does it take to get to the airport from here by taxi?'),
  SpeakLine(7, '오늘은 비가 많이 온다고 하니까 우산을 꼭 챙기세요.', 'oneureun biga mani ondago hanikka usaneul kkok chaenggiseyo.', 'They say it will rain a lot today, so be sure to bring an umbrella.'),
  SpeakLine(8, '이 옷 마음에 드는데 혹시 더 큰 사이즈도 있나요?', 'i ot maeume deuneunde hoksi deo keun saijeudo innayo?', 'I like these clothes, but do you happen to have a bigger size?'),
  SpeakLine(
    9,
    '회의가 늦게 끝나서 약속 시간보다 조금 늦을 것 같아요.',
    'hoeuiga neutge kkeunnaseo yaksok siganboda jogeum neujeul geot gatayo.',
    'The meeting ended late, so I think I will be a little late for our appointment.',
  ),
  SpeakLine(10, '다음에 한국에 오면 제가 맛있는 식당을 소개해 드릴게요.', 'daeume hanguge omyeon jega masinneun sikdangeul sogaehae deurilgeyo.', 'Next time you come to Korea, I will introduce you to a good restaurant.'),
];

/// 단계별 제한 시간(초) — 아랍어앱과 같다.
const _stageSeconds = {1: 10, 2: 5, 3: 3};

/// 메달(사용자 12-02): 단계마다 통과율 80% 이상 🎉 축하 · 100% 🏅 클리어.
/// 세 단계(10·5·3초)를 모두 80% 이상 👍 투썸 · 모두 100% 👑 마스터.
/// 저장 = 세트·단계별 최고 통과율(%) `speak_rate_<세트>_<단계>`.
class SpeakMedals {
  SpeakMedals._();
  static String key(String set, int stage) => pk('speak_rate_${set}_$stage');

  static Future<Map<int, int>> rates(String set) async {
    final p = await SharedPreferences.getInstance();
    return {for (final st in _stageSeconds.keys) st: p.getInt(key(set, st)) ?? -1};
  }

  /// 최고 기록이면 저장. 새로 받은 메달 이름 목록을 돌려준다.
  static Future<List<String>> record(String set, int stage, int pct) async {
    final p = await SharedPreferences.getInstance();
    final before = await rates(set);
    final old = before[stage] ?? -1;
    if (pct <= old) return const [];
    await p.setInt(key(set, stage), pct);
    final after = {...before, stage: pct};
    final got = <String>[];
    if (stageMedal(after[stage]!) != stageMedal(old)) got.add(stageMedal(pct));
    final o1 = overall(before), o2 = overall(after);
    if (o2.isNotEmpty && o2 != o1) got.add(o2);
    return got.where((x) => x.isNotEmpty).toList();
  }

  static String stageMedal(int pct) => pct >= 100 ? tr('🏅 클리어 메달') : (pct >= 80 ? tr('🎉 축하 메달') : '');
  static String stageIcon(int pct) => pct >= 100 ? '🏅' : (pct >= 80 ? '🎉' : (pct >= 0 ? '·' : '–'));

  static String overall(Map<int, int> r) {
    if (r.values.every((v) => v >= 100)) return tr('👑 마스터 메달');
    if (r.values.every((v) => v >= 80)) return tr('👍 투썸 메달');
    return '';
  }

  static bool master(Map<int, int> r) => r.values.every((v) => v >= 100);
}

/// 문장 말하기 — 아랍어앱 `speaking_practice_screen.dart` 를 옮김(2026-12-02 사용자 지시).
/// 영어 뜻을 보고 한국어로 말한다. 회화 목록: 본 편이 있으면 본 편만, 없으면 전체(레벨 순).
class SpeakingPracticeScreen extends StatefulWidget {
  /// 회화를 막 끝내고 들어왔을 때 그 편을 맨 위에 둔다.
  final String? focus;
  const SpeakingPracticeScreen({super.key, this.focus});

  @override
  State<SpeakingPracticeScreen> createState() => _SpeakingPracticeScreenState();
}

class _EpItem {
  final DramaEpisode ep;
  final Map<int, int> rates;
  const _EpItem(this.ep, this.rates);
}

class _SpeakingPracticeScreenState extends State<SpeakingPracticeScreen> {
  static final _kStage = pk('speak_stage');
  int _stage = 1;
  bool _loading = true;
  List<_EpItem> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _stage = prefs.getInt(_kStage) ?? 1;
    final ds = DramaService.instance;
    await ds.ensureLoaded();
    final eps = <DramaEpisode>[for (final r in DramaService.levels) ...ds.list(r)];
    // 학습한 회화 = 끝까지 본 편 + 마지막으로 연 편(사용자 12-02 「이용자가 학습한 다이얼로그로 Set」).
    final watched = eps.where((e) => ds.watched.contains(e.id) || e.id == ds.lastOpened).toList();
    final items = [for (final e in watched) _EpItem(e, await SpeakMedals.rates(e.id))];
    _sort(items);
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  /// 순서: 방금 끝낸 편 → 고른 단계를 아직 클리어 못 한 편 → 클리어한 편 → 마스터(맨 아래). 같은 무리 안에서는 레벨 순.
  void _sort(List<_EpItem> items) {
    int rank(_EpItem e) {
      if (SpeakMedals.master(e.rates)) return 3;
      if ((e.rates[_stage] ?? -1) >= 100) return 2;
      return e.ep.id == widget.focus ? 0 : 1;
    }

    final order = {for (var i = 0; i < items.length; i++) items[i].ep.id: i};
    items.sort((a, b) {
      final c = rank(a).compareTo(rank(b));
      return c != 0 ? c : order[a.ep.id]!.compareTo(order[b.ep.id]!);
    });
  }

  Future<void> _setStage(int s) async {
    (await SharedPreferences.getInstance()).setInt(_kStage, s);
    setState(() {
      _stage = s;
      _sort(_items);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(title: Text(tr('문장 말하기'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + bottomInset(context)),
              children: [
                Text(
                  tr('단계'),
                  style: const TextStyle(fontWeight: FontWeight.w800, color: DramaColors.ink),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final s in _stageSeconds.keys) ...[
                      Expanded(
                        child: _StageChip(label: trf('{0}단계', [s]), sub: trf('{0}초', [_stageSeconds[s]]), selected: _stage == s, onTap: () => _setStage(s)),
                      ),
                      if (s != 3) const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                Text(tr('내가 학습한 회화 세트 — 탭하면 바로 시작합니다'), style: const TextStyle(fontSize: 12, color: DramaColors.muted)),
                const SizedBox(height: 8),
                if (_items.isEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      tr('아직 학습한 회화가 없습니다. 회화를 보면 여기에 그 회화의 세트가 생깁니다.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: DramaColors.muted, height: 1.5),
                    ),
                  ),
                  Card(
                    color: DramaColors.jadeSoft,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Text('🎙', style: TextStyle(fontSize: 26)),
                      title: Text(tr('예시 10문장'), style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(tr('회화를 학습하기 전 미리 해 보기'), style: const TextStyle(fontSize: 12)),
                      trailing: const Icon(Icons.mic, color: DramaColors.jade),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SpeakingTestScreen.lines(title: tr('예시 10문장'), keyId: 'sample', lines: [for (final s in _samples) SpeakLine(s.num, s.ko, s.rd, gl(s.en))], stage: _stage),
                          ),
                        );
                        _load();
                      },
                    ),
                  ),
                ],
                for (final e in _items)
                  Card(
                    color: Colors.white,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Text(e.ep.emoji, style: const TextStyle(fontSize: 26)),
                      title: Text(e.ep.titleShown, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        '${trf('{0} · {1}문장', [dialogueLevelLabel(e.ep.region), e.ep.turns.length])}\n'
                        '${[for (final st in _stageSeconds.keys) '${_stageSeconds[st]}${tr('초')} ${SpeakMedals.stageIcon(e.rates[st]!)}${e.rates[st]! >= 0 ? ' ${e.rates[st]}%' : ''}'].join('  ')}',
                        style: const TextStyle(fontSize: 12, height: 1.4),
                      ),
                      isThreeLine: true,
                      trailing: SpeakMedals.overall(e.rates).isNotEmpty
                          ? Text(SpeakMedals.overall(e.rates).characters.first, style: const TextStyle(fontSize: 26))
                          : const Icon(Icons.mic, color: DramaColors.jade),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SpeakingTestScreen(ep: e.ep, stage: _stage),
                          ),
                        );
                        _load();
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}

class _StageChip extends StatelessWidget {
  final String label, sub;
  final bool selected;
  final VoidCallback onTap;
  const _StageChip({required this.label, required this.sub, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? DramaColors.jade : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? DramaColors.jade : DramaColors.line),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(fontWeight: FontWeight.w800, color: selected ? Colors.white : DramaColors.ink),
            ),
            Text(sub, style: TextStyle(fontSize: 11, color: selected ? Colors.white70 : DramaColors.muted)),
          ],
        ),
      ),
    );
  }
}

// ─── 테스트 ────────────────────────────────────────────────────────────────

class SpeakLine {
  final int num;
  final String ko, rd, en;
  const SpeakLine(this.num, this.ko, this.rd, this.en);
}

class _Result {
  final SpeakLine line;
  final bool pass;
  final String heard;
  const _Result(this.line, this.pass, this.heard);
}

enum _Phase { ready, listening, judged, batchResult, done, error }

class SpeakingTestScreen extends StatefulWidget {
  final DramaEpisode? ep;
  final String title, keyId;
  final List<SpeakLine>? fixed;
  final int stage;
  SpeakingTestScreen({super.key, required DramaEpisode this.ep, required this.stage}) : title = ep.titleShown, keyId = ep.id, fixed = null;
  const SpeakingTestScreen.lines({super.key, required this.title, required this.keyId, required List<SpeakLine> lines, required this.stage}) : ep = null, fixed = lines;

  @override
  State<SpeakingTestScreen> createState() => _SpeakingTestScreenState();
}

class _SpeakingTestScreenState extends State<SpeakingTestScreen> {
  static final _kKo = pk('speak_show_ko');
  static const _batch = 4;

  List<SpeakLine> _lines = [];
  int _i = 0;
  _Phase _phase = _Phase.ready;
  String _heard = '';
  bool _pass = false;
  bool _showKo = true;
  int _left = 0;
  final List<_Result> _results = [];
  Timer? _timer;
  Timer? _delay;
  bool _disposed = false;
  String? _error;

  int get _seconds => _stageSeconds[widget.stage] ?? 10;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _delay?.cancel();
    SpeechService.instance.cancel();
    DramaAudio.instance.stop();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _showKo = prefs.getBool(_kKo) ?? true;
    final e = widget.ep;
    _lines =
        widget.fixed ??
        [
          for (final t in e!.turns)
            if (t.ko.trim().isNotEmpty)
              () {
                final v = e.view(t);
                return SpeakLine(t.num, DramaEpisode.fill(v.ko), DramaEpisode.fillLatin(v.rd), DramaEpisode.fillLatin(t.en));
              }(),
        ];
    if (!mounted) return;
    setState(() {});
    if (_lines.isEmpty) return;
    final ok = await SpeechService.instance.init();
    if (!ok) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.error;
        _error = tr('음성 인식을 쓸 수 없습니다. 마이크 권한과 Google 음성 인식 설치를 확인해 주세요.');
      });
      return;
    }
    _startTurn();
  }

  void _startTurn() {
    if (_disposed) return;
    setState(() {
      _phase = _Phase.ready;
      _heard = '';
      _pass = false;
      _left = _seconds;
    });
    _delay = Timer(const Duration(milliseconds: 1200), _listen);
  }

  Future<void> _listen() async {
    if (_disposed) return;
    final target = _lines[_i].ko;
    final started = await SpeechService.instance.listen(
      maxFor: Duration(seconds: _seconds + 2),
      onResult: (words, isFinal) {
        if (_disposed || _phase != _Phase.listening) return;
        setState(() => _heard = words);
        if (SpeakMatch.pass(target, words)) _judge(true);
      },
    );
    if (!started) {
      if (_disposed) return;
      setState(() {
        _phase = _Phase.error;
        _error = SpeechService.instance.lastError ?? tr('녹음을 시작하지 못했습니다.');
      });
      return;
    }
    if (_disposed) return;
    setState(() => _phase = _Phase.listening);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (_disposed || _phase != _Phase.listening) return t.cancel();
      setState(() => _left--);
      if (_left <= 0) {
        t.cancel();
        await SpeechService.instance.stop();
        // 최종 결과가 늦게 올 수 있어 잠깐 기다린다.
        await Future.delayed(const Duration(milliseconds: 1200));
        if (_phase == _Phase.listening) _judge(SpeakMatch.pass(target, _heard));
      }
    });
  }

  Future<void> _judge(bool pass) async {
    if (_phase != _Phase.listening) return;
    _timer?.cancel();
    await SpeechService.instance.cancel();
    final line = _lines[_i];
    if (pass) {
      final prefs = await SharedPreferences.getInstance();
      final key = pk('speak_best_${widget.keyId}_${line.num}');
      if ((prefs.getInt(key) ?? 0) < widget.stage) await prefs.setInt(key, widget.stage);
    }
    _results.add(_Result(line, pass, _heard));
    if (_disposed) return;
    setState(() {
      _pass = pass;
      _phase = _Phase.judged;
    });
    _delay = Timer(const Duration(milliseconds: 900), _next);
  }

  /// 건너뛰기 — 이 문장은 틀린 것으로 적고 바로 다음 문장으로(vi b9280d8).
  Future<void> _skip() async {
    if (_phase != _Phase.listening && _phase != _Phase.ready) return;
    _timer?.cancel();
    _delay?.cancel();
    final heard = _heard;
    setState(() => _phase = _Phase.judged); // 늦게 오는 인식 결과를 막는다
    await SpeechService.instance.cancel();
    _results.add(_Result(_lines[_i], false, heard));
    if (_disposed) return;
    _next();
  }

  void _next() {
    if (_disposed) return;
    if (_i >= _lines.length - 1) {
      _finish();
    } else if ((_i + 1) % _batch == 0) {
      setState(() => _phase = _Phase.batchResult);
    } else {
      _i++;
      _startTurn();
    }
  }

  int _pct = 0;
  List<String> _medals = const [];
  Map<int, int> _rates = const {};

  Future<void> _finish() async {
    final passed = _results.where((r) => r.pass).length;
    _pct = _results.isEmpty ? 0 : (passed * 100 / _results.length).floor();
    _medals = await SpeakMedals.record(widget.keyId, widget.stage, _pct);
    _rates = await SpeakMedals.rates(widget.keyId);
    if (_disposed) return;
    setState(() => _phase = _Phase.done);
  }

  void _continue() {
    _i++;
    _startTurn();
  }

  void _restart() {
    _results.clear();
    _medals = const [];
    _i = 0;
    _startTurn();
  }

  Future<void> _toggleKo() async {
    setState(() => _showKo = !_showKo);
    (await SharedPreferences.getInstance()).setBool(_kKo, _showKo);
  }

  /// 녹음 음성이 있으면 그것, 없으면 기기 음성.
  Future<void> _say(SpeakLine l) async {
    final e = widget.ep;
    final ok = e != null && await DramaAudio.instance.play(e.id, l.num, t: e.turns.firstWhere((x) => x.num == l.num));
    if (!ok) await TtsService.instance.speak(l.ko);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(
        title: Text(trf('{0} · {1}단계', [widget.title, widget.stage])),
        actions: [IconButton(tooltip: _showKo ? tr('한국어 숨기기') : tr('한국어 보기'), icon: Icon(_showKo ? Icons.visibility : Icons.visibility_off), onPressed: _toggleKo)],
      ),
      body: _lines.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : switch (_phase) {
              _Phase.error => _message(_error ?? tr('오류')),
              _Phase.batchResult => _resultView(_results.sublist(_results.length - _batch.clamp(0, _results.length)), button: tr('계속'), onTap: _continue),
              _Phase.done => _resultView(_results, button: tr('목록으로'), onTap: () => Navigator.pop(context), summary: true),
              _ => _testView(),
            },
    );
  }

  Widget _message(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(text, textAlign: TextAlign.center, style: const TextStyle(height: 1.6)),
    ),
  );

  Widget _testView() {
    final l = _lines[_i];
    final judged = _phase == _Phase.judged;
    final color = judged ? (_pass ? DramaColors.jade : Colors.redAccent) : DramaColors.ink;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${_i + 1} / ${_lines.length}',
            style: const TextStyle(fontWeight: FontWeight.w800, color: DramaColors.muted),
          ),
          const SizedBox(height: 24),
          // 영어(학습자 언어) 크게 위, 한국어(학습 언어) 작게 아래 — 한국어는 켜고 끌 수 있고, 판정 뒤에는 늘 보인다.
          Text(
            l.en,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, height: 1.4, fontWeight: FontWeight.w800, color: DramaColors.ink),
          ),
          const SizedBox(height: 14),
          if (_showKo || judged) ...[
            Text(
              l.ko,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, height: 1.4, color: DramaColors.jade, fontWeight: FontWeight.w700),
            ),
            if (l.rd.isNotEmpty)
              Text(
                l.rd,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: DramaColors.muted),
              ),
          ],
          const Spacer(),
          Icon(judged ? (_pass ? Icons.check_circle : Icons.cancel) : Icons.mic, size: 72, color: _phase == _Phase.listening ? Colors.redAccent : color),
          const SizedBox(height: 8),
          Text(
            switch (_phase) {
              _Phase.ready => tr('곧 녹음합니다…'),
              _Phase.listening => trf('말해 보세요 · {0}초', [_left]),
              _Phase.judged => _pass ? tr('잘했어요! 👏') : tr('아쉬워요, 다시 해 봐요'),
              _ => '',
            },
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color),
          ),
          const SizedBox(height: 10),
          Text(
            _heard.isEmpty ? ' ' : '「$_heard」',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: DramaColors.muted),
          ),
          const SizedBox(height: 6),
          Center(
            child: Visibility(
              visible: !judged,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: OutlinedButton.icon(key: const ValueKey('speak-skip'), onPressed: _skip, icon: const Icon(Icons.skip_next, size: 18), label: Text(tr('건너뛰기'))),
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _resultView(List<_Result> list, {required String button, required VoidCallback onTap, bool summary = false}) {
    final passed = list.where((r) => r.pass).length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                summary ? trf('전체 결과 · {0} / {1} ({2}%)', [passed, list.length, _pct]) : trf('결과 · {0} / {1}', [passed, list.length]),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.ink),
              ),
              if (summary) ...[
                const SizedBox(height: 8),
                for (final m in _medals.isNotEmpty ? _medals : [SpeakMedals.stageMedal(_pct)].where((x) => x.isNotEmpty))
                  Text(
                    m,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: DramaColors.jade),
                  ),
                if (_pct < 80) Text(tr('80% 이상이면 축하 메달, 100%면 클리어 메달'), style: const TextStyle(fontSize: 12, color: DramaColors.muted)),
                const SizedBox(height: 6),
                Text(
                  [for (final st in _stageSeconds.keys) '${_stageSeconds[st]}${tr('초')} ${SpeakMedals.stageIcon(_rates[st] ?? -1)}'].join('   '),
                  style: const TextStyle(fontSize: 13, color: DramaColors.muted),
                ),
                if (SpeakMedals.overall(_rates).isNotEmpty)
                  Text(
                    SpeakMedals.overall(_rates),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: DramaColors.ink),
                  ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final r in list)
                Card(
                  color: Colors.white,
                  child: ListTile(
                    leading: Icon(r.pass ? Icons.check_circle : Icons.cancel, color: r.pass ? DramaColors.jade : Colors.redAccent),
                    title: Text(r.line.ko, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(trf('{0}\n인식: {1}', [r.line.en, r.heard.isEmpty ? tr('(없음)') : r.heard]), style: const TextStyle(fontSize: 12, height: 1.4)),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.volume_up, color: DramaColors.jade),
                      onPressed: () => _say(r.line),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 20 + bottomInset(context)),
          child: Row(
            children: [
              if (summary) ...[
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      onPressed: _restart,
                      child: Text(tr('다시 하기'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: DramaColors.jade),
                    onPressed: onTap,
                    child: Text(button, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
