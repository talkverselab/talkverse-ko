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
  SpeakLine(1, '처음 뵙겠습니다, 저는 미국에서 온 알렉스라고 합니다.', 'cheoeum boepgetseumnida, jeoneun migugeseo on alleksseurago hamnida.', 'Nice to meet you, I am Alex from the United States.'),
  SpeakLine(2, '죄송하지만 이 근처에 지하철역이 어디 있는지 아세요?', 'joesonghajiman i geuncheoe jihacheollyeogi eodi inneunji aseyo?', 'Excuse me, do you know where the subway station is around here?'),
  SpeakLine(3, '어제 친구랑 같이 본 영화가 생각보다 훨씬 재미있었어요.', 'eoje chingurang gachi bon yeonghwaga saenggakboda hwolssin jaemiisseosseoyo.', 'The movie I watched with my friend yesterday was much more fun than I expected.'),
  SpeakLine(4, '주말에 시간 있으면 같이 맛있는 거 먹으러 갈래요?', 'jumare sigan isseumyeon gachi masinneun geo meogeureo gallaeyo?', 'If you have time on the weekend, do you want to go eat something good together?'),
  SpeakLine(5, '한국어를 공부한 지 일 년쯤 됐는데 아직 말하기가 어려워요.', 'hangugeoreul gongbuhan ji il nyeonjjeum dwaenneunde ajik malhagiga eoryeowoyo.', 'I have been studying Korean for about a year, but speaking is still hard.'),
  SpeakLine(6, '여기서 공항까지 택시로 가면 시간이 얼마나 걸려요?', 'yeogiseo gonghangkkaji taeksiro gamyeon sigani eolmana geollyeoyo?', 'How long does it take to get to the airport from here by taxi?'),
  SpeakLine(7, '오늘은 비가 많이 온다고 하니까 우산을 꼭 챙기세요.', 'oneureun biga mani ondago hanikka usaneul kkok chaenggiseyo.', 'They say it will rain a lot today, so be sure to bring an umbrella.'),
  SpeakLine(8, '이 옷 마음에 드는데 혹시 더 큰 사이즈도 있나요?', 'i ot maeume deuneunde hoksi deo keun saijeudo innayo?', 'I like these clothes, but do you happen to have a bigger size?'),
  SpeakLine(9, '회의가 늦게 끝나서 약속 시간보다 조금 늦을 것 같아요.', 'hoeuiga neutge kkeunnaseo yaksok siganboda jogeum neujeul geot gatayo.', 'The meeting ended late, so I think I will be a little late for our appointment.'),
  SpeakLine(10, '다음에 한국에 오면 제가 맛있는 식당을 소개해 드릴게요.', 'daeume hanguge omyeon jega masinneun sikdangeul sogaehae deurilgeyo.', 'Next time you come to Korea, I will introduce you to a good restaurant.'),
];

/// 단계별 제한 시간(초) — 아랍어앱과 같다.
const _stageSeconds = {1: 10, 2: 5, 3: 2};

/// 문장 말하기 — 아랍어앱 `speaking_practice_screen.dart` 를 옮김(2026-12-02 사용자 지시).
/// 영어 뜻을 보고 한국어로 말한다. 회화 목록: 본 편이 있으면 본 편만, 없으면 전체(레벨 순).
class SpeakingPracticeScreen extends StatefulWidget {
  const SpeakingPracticeScreen({super.key});

  @override
  State<SpeakingPracticeScreen> createState() => _SpeakingPracticeScreenState();
}

class _EpItem {
  final DramaEpisode ep;
  final int passed3;
  const _EpItem(this.ep, this.passed3);
}

class _SpeakingPracticeScreenState extends State<SpeakingPracticeScreen> {
  static final _kStage = pk('speak_stage');
  int _stage = 1;
  bool _loading = true;
  bool _onlyWatched = false;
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
    final eps = <DramaEpisode>[
      for (final r in DramaService.levels) ...ds.list(r),
    ];
    final watched = eps.where((e) => ds.watched.contains(e.id)).toList();
    final use = watched.isNotEmpty ? watched : eps;
    final items = [
      for (final e in use)
        _EpItem(e, e.turns.where((t) => (prefs.getInt(pk('speak_best_${e.id}_${t.num}')) ?? 0) >= 3).length),
    ];
    if (!mounted) return;
    setState(() {
      _onlyWatched = watched.isNotEmpty;
      _items = items;
      _loading = false;
    });
  }

  Future<void> _setStage(int s) async {
    (await SharedPreferences.getInstance()).setInt(_kStage, s);
    setState(() => _stage = s);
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
                Text(tr('단계'), style: const TextStyle(fontWeight: FontWeight.w800, color: DramaColors.ink)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final s in _stageSeconds.keys) ...[
                      Expanded(
                        child: _StageChip(
                          label: trf('{0}단계', [s]),
                          sub: trf('{0}초', [_stageSeconds[s]]),
                          selected: _stage == s,
                          onTap: () => _setStage(s),
                        ),
                      ),
                      if (s != 3) const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  color: DramaColors.jadeSoft,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Text('🎙', style: TextStyle(fontSize: 26)),
                    title: Text(tr('예시 10문장'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(tr('한국어 문장을 보고 그대로 읽기 · 시험용'), style: const TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.mic, color: DramaColors.jade),
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => SpeakingTestScreen.lines(title: tr('예시 10문장'), keyId: 'sample', lines: _samples, stage: _stage, koFirst: true)));
                      _load();
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _onlyWatched ? tr('본 회화 — 탭하면 바로 시작합니다') : tr('전체 회화 — 회화를 끝까지 보면 그 회화만 모아 보여 줍니다'),
                  style: const TextStyle(fontSize: 12, color: DramaColors.muted),
                ),
                const SizedBox(height: 8),
                if (_items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(tr('아직 회화가 없습니다.'), textAlign: TextAlign.center, style: const TextStyle(color: DramaColors.muted)),
                  ),
                for (final e in _items)
                  Card(
                    color: Colors.white,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Text(e.ep.emoji, style: const TextStyle(fontSize: 26)),
                      title: Text(e.ep.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(trf('{0} · {1}문장 · 3단계 통과 {2}', [dialogueLevelLabel(e.ep.region), e.ep.turns.length, e.passed3]),
                          style: const TextStyle(fontSize: 12)),
                      trailing: const Icon(Icons.mic, color: DramaColors.jade),
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => SpeakingTestScreen(ep: e.ep, stage: _stage)));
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
            Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: selected ? Colors.white : DramaColors.ink)),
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
  /// true 면 한국어 문장을 크게 보여 주고 그대로 읽게 한다(예시 10문장 — 사용자 「한국어로 10문장해야지」).
  final bool koFirst;
  final int stage;
  SpeakingTestScreen({super.key, required DramaEpisode this.ep, required this.stage})
      : title = ep.title,
        keyId = ep.id,
        fixed = null,
        koFirst = false;
  const SpeakingTestScreen.lines({super.key, required this.title, required this.keyId, required List<SpeakLine> lines, required this.stage, this.koFirst = false})
      : ep = null,
        fixed = lines;

  @override
  State<SpeakingTestScreen> createState() => _SpeakingTestScreenState();
}

class _SpeakingTestScreenState extends State<SpeakingTestScreen> {
  static final _kHint = pk('speak_show_hint');
  static const _batch = 4;

  List<SpeakLine> _lines = [];
  int _i = 0;
  _Phase _phase = _Phase.ready;
  String _heard = '';
  bool _pass = false;
  bool _showHint = false;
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
    _showHint = prefs.getBool(_kHint) ?? false;
    final e = widget.ep;
    _lines = widget.fixed ?? [
      for (final t in e!.turns)
        if (t.ko.trim().isNotEmpty)
          () {
            final v = e.view(t);
            return SpeakLine(t.num, DramaEpisode.fill(v.ko), v.rd, t.en);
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

  void _next() {
    if (_disposed) return;
    if (_i >= _lines.length - 1) {
      setState(() => _phase = _Phase.done);
    } else if ((_i + 1) % _batch == 0) {
      setState(() => _phase = _Phase.batchResult);
    } else {
      _i++;
      _startTurn();
    }
  }

  void _continue() {
    _i++;
    _startTurn();
  }

  void _restart() {
    _results.clear();
    _i = 0;
    _startTurn();
  }

  Future<void> _toggleHint() async {
    setState(() => _showHint = !_showHint);
    (await SharedPreferences.getInstance()).setBool(_kHint, _showHint);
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
        actions: [
          IconButton(
            tooltip: tr('힌트'),
            icon: Icon(_showHint ? Icons.lightbulb : Icons.lightbulb_outline),
            onPressed: _toggleHint,
          ),
        ],
      ),
      body: _lines.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : switch (_phase) {
              _Phase.error => _message(_error ?? tr('오류')),
              _Phase.batchResult => _resultView(_results.sublist(_results.length - _batch.clamp(0, _results.length)),
                  button: tr('계속'), onTap: _continue),
              _Phase.done => _resultView(_results, button: tr('처음부터 다시'), onTap: _restart, summary: true),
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
          Text('${_i + 1} / ${_lines.length}', style: const TextStyle(fontWeight: FontWeight.w800, color: DramaColors.muted)),
          const SizedBox(height: 24),
          if (widget.koFirst) ...[
            Text(l.ko,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 26, height: 1.4, fontWeight: FontWeight.w800, color: DramaColors.ink)),
            const SizedBox(height: 10),
            Text(l.en, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: DramaColors.muted)),
          ] else ...[
            Text(l.en,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, height: 1.4, fontWeight: FontWeight.w800, color: DramaColors.ink)),
            const SizedBox(height: 14),
          ],
          if (!widget.koFirst && (_showHint || judged)) ...[
            Text(l.ko, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, color: DramaColors.jade, fontWeight: FontWeight.w700)),
            if (l.rd.isNotEmpty) Text(l.rd, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: DramaColors.muted)),
          ],
          const Spacer(),
          Icon(judged ? (_pass ? Icons.check_circle : Icons.cancel) : Icons.mic,
              size: 72, color: _phase == _Phase.listening ? Colors.redAccent : color),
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
          Text(_heard.isEmpty ? ' ' : '「$_heard」', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: DramaColors.muted)),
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
          child: Text(
            summary ? trf('전체 결과 · {0} / {1}', [passed, list.length]) : trf('결과 · {0} / {1}', [passed, list.length]),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.ink),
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
                    subtitle: Text(trf('{0}\n인식: {1}', [r.line.en, r.heard.isEmpty ? tr('(없음)') : r.heard]),
                        style: const TextStyle(fontSize: 12, height: 1.4)),
                    isThreeLine: true,
                    trailing: IconButton(icon: const Icon(Icons.volume_up, color: DramaColors.jade), onPressed: () => _say(r.line)),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 20 + bottomInset(context)),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: DramaColors.jade),
              onPressed: onTap,
              child: Text(button, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
          ),
        ),
      ],
    );
  }
}
