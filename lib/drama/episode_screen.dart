import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/platform.dart';
import '../services/content_sync.dart';
import '../services/achievement_service.dart';
import '../services/learner_prefs.dart';
import 'card_screen.dart';
import 'drama_audio.dart';
import 'drama_service.dart';
import '../data/entitlement.dart';
import 'drama_theme.dart';
import 'episode_grammar_intro.dart';
import 'episode_word_intro.dart';
import 'episode_words.dart';
import 'learner_setup_dialog.dart';
import 'lemma_chips.dart';
import 'lemma_text.dart';
import 'roman_toggle.dart';
import 'scene_art.dart';
import '../data/usage_pages.dart';
import '../features/speaking/speaking_practice_screen.dart';

/// 드라마 한 회 보기 — Grok UXUI 시안 04(사용자 채택, `data/review/uxui/sian_04.md`).
/// 넓으면(900+) 왼쪽 「대화 스크립트」 · 오른쪽 「회화 장면」(점토 컷 + 아래 자막), 좁으면 장면 위 · 스크립트 아래.
/// 아래 고정 컨트롤 = ▶ · 진행 · 속도 · 자막 칩(한국어/로마자/English). 그림 위에는 말풍선을 얹지 않는다(2026-11-04 사용자 지시 — 그림을 덮음).
/// 대사는 그림 아래 자막 칸 + 내용어 칩(단어장 연결).
/// 끝까지 들으면 「다음 회 예고」.
/// 회화 앞에 「새 단어」(한 칸씩, 소리 자동) → 「문법 한 장」 → 회화(베트남어앱 vi 체크리스트 2-4·2-5). 건너뛰기 가능.
class EpisodeScreen extends StatefulWidget {
  final DramaEpisode ep;
  final bool autoPlay;

  /// 이용권과 상관없이 여는 편(사용자가 만든 원고). 그 밖에는 어느 길로 열든 잠긴 편이면 [EpisodeLock](uk 공지 — 결제 벽은 여는 길과 상관없이).
  final bool unlocked;
  const EpisodeScreen({super.key, required this.ep, this.autoPlay = false, this.unlocked = false});

  static Future<void> open(BuildContext context, DramaEpisode ep, {bool autoPlay = false}) async {
    // R2 이상 편은 이용권(PAYWALL_SPEC §2) — 잠겼으면 결제 화면, 사면 그대로 연다
    if (!await Entitlement.gate(context, Entitlement.canOpenEpisode(ep)) || !context.mounted) return;
    DramaService.instance.markOpened(ep.id);
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => EpisodeScreen(ep: ep, autoPlay: autoPlay)));
  }

  @override
  State<EpisodeScreen> createState() => _EpisodeScreenState();
}

class _EpisodeScreenState extends State<EpisodeScreen> {
  int _i = 0;
  bool _playing = false;
  double _rate = 1.0;
  bool _ko = true, _en = true;
  bool get _rd => LearnerPrefs.roman.value; // 읽기 보조(로마자)는 전역 설정
  int _session = 0;
  bool _done = false;
  int _stage = 0; // 0 새 단어 → 1 문법 한 장 → 2 회화
  late final List<GlobalKey> _keys = List.generate(widget.ep.turns.length, (_) => GlobalKey());

  DramaEpisode get ep => widget.ep;
  bool get _locked => !widget.unlocked && !Entitlement.canOpenEpisode(ep);

  @override
  void initState() {
    super.initState();
    if (_locked) return; // 잠긴 편 — 열람 기록·그림·이름 묻기 없이 잠금 화면만
    UsagePages.view(UsagePages.episode(ep.id));
    SceneArt.instance.ensureLoaded().then((_) { if (mounted) setState(() {}); });
    LearnerPrefs.roman.addListener(_onRoman);
    EpisodeWords.loadPref();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ensureLearnerName(context, needed: ep.needsName && !DramaAudio.instance.covers(ep));
      if (mounted) setState(() {});
    });
  }

  /// 새 단어·문법 한 장을 지나 회화로. 이어 보기(autoPlay)로 열었으면 그때 재생을 시작한다.
  void _nextStage() {
    if (!mounted) return;
    setState(() => _stage++);
    if (_stage >= 2 && widget.autoPlay) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _play(); });
  }

  void _onRoman() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    LearnerPrefs.roman.removeListener(_onRoman); // 붙이지 않았어도(잠긴 편) 떼기는 안전
    _session++;
    DramaAudio.instance.stop();
    super.dispose();
  }

  Future<void> _play() async {
    final my = ++_session;
    setState(() => _playing = true);
    while (mounted && my == _session && _i < ep.turns.length) {
      _scrollTo(_i);
      await speakTurn(ep, ep.view(ep.turns[_i]), rate: _rate);
      if (!mounted || my != _session) return;
      await Future.delayed(Duration(milliseconds: (600 / _rate).round()));
      if (!mounted || my != _session) return;
      if (_i >= ep.turns.length - 1) {
        await DramaService.instance.markWatched(ep.id);
        await AchievementService.instance.markEpisodeDone(ep.id);
        if (mounted) setState(() { _done = true; _playing = false; });
        return;
      }
      setState(() => _i++);
    }
    if (mounted && my == _session) setState(() => _playing = false);
  }

  void _pause() {
    _session++;
    DramaAudio.instance.stop();
    setState(() => _playing = false);
  }

  void _goto(int n, {bool speak = false}) {
    _session++;
    DramaAudio.instance.stop();
    setState(() { _i = n.clamp(0, ep.turns.length - 1); _playing = false; });
    _scrollTo(_i);
    if (speak) speakTurn(ep, ep.view(ep.turns[_i]));
  }

  void _scrollTo(int i) {
    final ctx = _keys[i].currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.3);
  }

  @override
  Widget build(BuildContext context) {
    if (_locked) return EpisodeLock(title: '${ep.emoji} ${ep.titleShown}');
    if (_stage < 2) {
      return Scaffold(
        backgroundColor: DramaColors.bg,
        appBar: _appBar(),
        body: _stage == 0
            ? EpisodeWordIntro(key: ValueKey('words-${ep.id}'), ep: ep, onDone: _nextStage)
            : EpisodeGrammarIntro(key: ValueKey('grammar-${ep.id}'), ep: ep, onDone: _nextStage),
      );
    }
    final epNo = DramaService.instance.epNumber(ep);
    final script = _Script(ep: ep, current: _i, keys: _keys, ko: _ko, rd: _rd, en: _en, onTap: (i) => _goto(i, speak: true));
    Widget scene({required bool fit, double? artMax}) => _ScenePanel(ep: ep, epNo: epNo, index: _i, ko: _ko, rd: _rd, en: _en, fit: fit, artMax: artMax);
    final controls = _Controls(
      playing: _playing, index: _i, total: ep.turns.length, rate: _rate, ko: _ko, rd: _rd, en: _en,
      onPlay: _playing ? _pause : _play,
      onSeek: (v) => _goto(v),
      onRate: () => setState(() => _rate = _rate >= 1.25 ? 0.75 : _rate + 0.25),
      onKo: () => setState(() => _ko = !_ko), onRd: () => RomanToggleAction.toggle(context), onEn: () => setState(() => _en = !_en),
    );
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: _appBar(),
      body: LayoutBuilder(builder: (context, c) {
        final side = c.maxWidth >= 900;
        final body = Column(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: side
                  ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(flex: 4, child: _card(script)),
                      const SizedBox(width: 12),
                      Expanded(flex: 6, child: _card(scene(fit: false))),
                    ])
                  : LayoutBuilder(builder: (context, b) {
                      // 폰: 그림 3:2 고정, 자막은 자연 높이(길면 자막만 스크롤), 위 칸 최대 62% — 그림이 잘리지 않게(일본어앱 c558734)
                      // 화면이 낮은 폰(높이 667pt 급): 스크립트 칸이 180pt 는 남게 위 칸을 줄이고, 그 안에서 그림 높이에 상한을 둔다(uk 12-08 — 대사 뜻·메모가 안 보이던 것)
                      final wide = c.maxHeight * 0.62, tight = b.maxHeight - 190;
                      final short = tight < wide;
                      final top = short ? tight.clamp(150.0, wide) : wide;
                      return Column(children: [
                        if (c.maxWidth < 600)
                          ConstrainedBox(constraints: BoxConstraints(maxHeight: top), child: _card(scene(fit: true, artMax: short ? (top - 120).clamp(80.0, 400.0) : null)))
                        else
                          SizedBox(height: c.maxHeight * 0.58, child: _card(scene(fit: false))),
                        const SizedBox(height: 10),
                        Expanded(child: _card(script)),
                      ]);
                    }),
            ),
          ),
          controls,
        ]);
        if (!_done) return body;
        return Stack(fit: StackFit.expand, children: [
          body,
          _NextEpisode(
            ep: ep,
            next: DramaService.instance.next(ep),
            onReplay: () => setState(() { _done = false; _i = 0; }),
            onClose: () => setState(() => _done = false),
            onCards: () {
              setState(() => _done = false);
              _cards();
            },
          ),
        ]);
      }),
    );
  }

  PreferredSizeWidget _appBar() => AppBar(
        backgroundColor: DramaColors.ink,
        foregroundColor: Colors.white,
        title: Text('${ep.emoji}  ${ep.titleShown}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        actions: [const RomanToggleAction(), IconButton(tooltip: tr('그림 카드'), icon: const Icon(Icons.style_outlined), onPressed: _cards)],
      );

  void _cards() {
    _pause();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PictureCardScreen.episode(ep)));
  }

  Widget _card(Widget child) => Container(
        decoration: BoxDecoration(color: DramaColors.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: DramaColors.line)),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
}

/// 「대화 스크립트」 — 번호 원 · 한국어 · (로마자) · English. 현재 줄은 청자 비취 테두리.
class _Script extends StatelessWidget {
  final DramaEpisode ep;
  final int current;
  final List<GlobalKey> keys;
  final bool ko, rd, en;
  final void Function(int) onTap;
  const _Script({required this.ep, required this.current, required this.keys, required this.ko, required this.rd, required this.en, required this.onTap});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // 화면이 낮은 폰에서 아래 조절 칸이 두 줄이 되면 이 칸이 몇 픽셀만 남는다 — 넘침 줄무늬 대신 제목을 접거나 칸을 비운다(12-08 화면 캡처에서 확인)
        if (box.maxHeight < 48) return const SizedBox.shrink();
        return _body(context, box.maxHeight >= 120);
      });

  Widget _body(BuildContext context, bool header) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (header)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Text(tr('대화 스크립트'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.ink)),
        ),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.fromLTRB(10, 0, 10, 12 + bottomInset(context)),
            itemCount: ep.turns.length,
            itemBuilder: (context, i) {
              final t = ep.view(ep.turns[i]);
              final on = i == current;
              return InkWell(
                key: keys[i],
                borderRadius: BorderRadius.circular(14),
                onTap: () => onTap(i),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                  decoration: BoxDecoration(
                    color: on ? DramaColors.jadeSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: on ? DramaColors.jade : Colors.transparent, width: 1.6),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: on ? DramaColors.jade : DramaColors.jade.withValues(alpha: 0.75),
                      child: Text('${t.num}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(ep.speakerShown(t.speaker), style: const TextStyle(fontSize: 11, color: DramaColors.muted, fontWeight: FontWeight.w700)),
                        if (ko) LemmaText(text: DramaEpisode.fill(t.ko), turn: t, region: ep.region, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: DramaColors.ink, height: 1.35)),
                        if (rd) Text(DramaEpisode.fillLatin(t.rd), style: const TextStyle(fontSize: 12.5, color: DramaColors.jade, height: 1.3)),
                        if (en) Text(DramaEpisode.fillLatin(t.en), style: const TextStyle(fontSize: 13, color: DramaColors.body, height: 1.3)),
                      ]),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
      ]);
}

/// 「회화 장면」 — 현재 A·B 쌍의 점토 컷 + 아래 자막·내용어 칩. 그림이 없으면 이모지 장면 카드.
class _ScenePanel extends StatelessWidget {
  final DramaEpisode ep;
  final int epNo, index;
  final bool ko, rd, en;
  final bool fit; // true = 폰(그림 3:2 + 자막 자연 높이), false = 넓은 화면(그림이 칸을 채움)
  final double? artMax; // 낮은 폰에서 그림 높이 상한(그림은 잘리지 않고 좁아진다)
  const _ScenePanel({required this.ep, required this.epNo, required this.index, required this.ko, required this.rd, required this.en, required this.fit, this.artMax});

  @override
  Widget build(BuildContext context) {
    final t = ep.view(ep.turns[index]);
    final url = SceneArt.instance.cut(ep.id, t.num, total: ep.turns.length);
    final art = AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: url == null
          ? _SceneCard(key: ValueKey('card${ep.id}'), ep: ep)
          : Image(image: artProvider(url), key: ValueKey(url), fit: BoxFit.cover, width: double.infinity, errorBuilder: (_, _, _) => _SceneCard(ep: ep)),
    );
    final caption = Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: DramaColors.line))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.volume_up_rounded, color: DramaColors.jade, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (ko) LemmaText(text: DramaEpisode.fill(t.ko), turn: t, region: ep.region, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: DramaColors.ink)),
            if (rd) Text(DramaEpisode.fillLatin(t.rd), style: const TextStyle(fontSize: 13, color: DramaColors.jade)),
            if (en) Text(DramaEpisode.fillLatin(t.en), style: const TextStyle(fontSize: 14, color: DramaColors.body)),
            if (t.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(t.note, style: const TextStyle(fontSize: 12, color: DramaColors.muted))),
            if (t.lemmas.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: LemmaChips(turn: t, compact: true)),
          ]),
        ),
      ]),
    );
    return Column(mainAxisSize: fit ? MainAxisSize.min : MainAxisSize.max, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(16, fit ? 10 : 14, 16, 8),
        child: Row(children: [
          if (!fit) ...[
            Text(tr('회화 장면'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: DramaColors.ink)),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: DramaColors.line)),
              child: Text('EP.$epNo · ${ep.titleShown}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: DramaColors.ink)),
            ),
          ),
          if (ep.cliche) ...[const SizedBox(width: 6), const Text('🎬', style: TextStyle(fontSize: 14))],
        ]),
      ),
      if (fit && artMax != null)
        ConstrainedBox(constraints: BoxConstraints(maxHeight: artMax!), child: Center(child: AspectRatio(aspectRatio: 1168 / 784, child: ClipRRect(borderRadius: BorderRadius.circular(10), child: art))))
      else if (fit)
        AspectRatio(aspectRatio: 1168 / 784, child: art)
      else
        Expanded(child: art),
      if (fit) Flexible(child: SingleChildScrollView(child: caption)) else caption,
    ]);
  }
}

class _SceneCard extends StatelessWidget {
  final DramaEpisode ep;
  const _SceneCard({super.key, required this.ep});
  @override
  Widget build(BuildContext context) => Container(
        color: DramaColors.jadeSoft,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(ep.emoji, style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 10),
            Text(ep.sceneShown, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: DramaColors.body, height: 1.4)),
          ]),
        ),
      );
}

class _Controls extends StatelessWidget {
  final bool playing, ko, rd, en;
  final int index, total;
  final double rate;
  final VoidCallback onPlay, onRate, onKo, onRd, onEn;
  final void Function(int) onSeek;
  const _Controls({required this.playing, required this.index, required this.total, required this.rate, required this.ko, required this.rd, required this.en, required this.onPlay, required this.onSeek, required this.onRate, required this.onKo, required this.onRd, required this.onEn});

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, bool on, VoidCallback tap) => Padding(
          padding: const EdgeInsets.only(left: 6),
          child: ChoiceChip(
            label: Text(label),
            selected: on,
            onSelected: (_) => tap(),
            showCheckmark: false,
            selectedColor: DramaColors.jade,
            labelStyle: TextStyle(color: on ? Colors.white : DramaColors.ink, fontWeight: FontWeight.w700, fontSize: 13),
            side: const BorderSide(color: DramaColors.line),
            shape: const StadiumBorder(),
          ),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: EdgeInsets.fromLTRB(10, 6, 10, 6 + bottomInset(context)),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: DramaColors.line)),
      child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, alignment: WrapAlignment.spaceBetween, runSpacing: 4, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: DramaColors.jade),
            onPressed: onPlay,
            icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
          ),
          SizedBox(
            width: 170,
            child: Slider(
              value: index.toDouble(),
              min: 0,
              max: (total - 1).toDouble().clamp(1, 999),
              divisions: total > 1 ? total - 1 : 1,
              activeColor: DramaColors.jade,
              onChanged: (v) => onSeek(v.round()),
            ),
          ),
          Text('${index + 1}/$total', style: const TextStyle(fontSize: 12, color: DramaColors.muted)),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: onRate, child: Text('${rate}x')),
        ]),
        // 칩이 넷이라 좁은 폰에서는 줄을 바꾼다
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 4, children: [
          chip('한국어', ko, onKo),
          chip(tr('로마자'), rd, onRd),
          chip(AppLangPrefs.isKo ? 'English' : AppLangPrefs.lang.value.label, en, onEn), // 뜻 줄은 화면 언어로 나온다 — 단추 이름도 그 언어 이름
          // 「누적 단어 포함」 — 켜면 앞 구간 낱말에도 노란 줄(베트남어앱 b00eb08, 자주 쓰는 문장을 건너뛴 사람용)
          ValueListenableBuilder<bool>(
            valueListenable: EpisodeWords.showCum,
            builder: (context, on, _) => Padding(
              padding: const EdgeInsets.only(left: 6),
              child: ChoiceChip(
                key: const ValueKey('cum-words'),
                label: Text(tr('누적 단어 포함')),
                selected: on,
                onSelected: (_) => EpisodeWords.toggleCum(),
                showCheckmark: false,
                selectedColor: const Color(0xFFFFF3C4),
                labelStyle: TextStyle(color: on ? DramaColors.ink : DramaColors.muted, fontWeight: FontWeight.w700, fontSize: 13),
                side: BorderSide(color: on ? LemmaText.cumColor : DramaColors.line, width: on ? 1.6 : 1),
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// 편 끝 — 「다음 회 예고」(시안: 엔딩 크레딧 + 예고 한 컷).
class _NextEpisode extends StatelessWidget {
  final DramaEpisode ep;
  final DramaEpisode? next;
  final VoidCallback onReplay, onClose, onCards;
  const _NextEpisode({required this.ep, required this.next, required this.onReplay, required this.onClose, required this.onCards});
  @override
  Widget build(BuildContext context) {
    final url = next == null ? null : SceneArt.instance.cut(next!.id, 1, total: next!.turns.length);
    return Container(
      color: const Color(0xCC0A2540),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
          clipBehavior: Clip.antiAlias,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
              child: Text(trf('{0} — 끝', [ep.titleShown]), style: const TextStyle(fontSize: 13, color: DramaColors.muted, fontWeight: FontWeight.w700)),
            ),
            if (next != null) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(tr('다음 회 예고'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: DramaColors.ink)),
              ),
              AspectRatio(
                aspectRatio: 1168 / 784,
                child: url == null ? _SceneCard(ep: next!) : Image(image: artProvider(url), fit: BoxFit.cover, errorBuilder: (_, _, _) => _SceneCard(ep: next!)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Text('${next!.emoji}  ${next!.titleShown}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: DramaColors.ink)),
              ),
            ],
            // 회화를 끝내면 「문장 말하기」로 바로 — 이 편이 목록 맨 위(사용자 12-02).
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SizedBox(
                height: 48,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: DramaColors.ink),
                  icon: const Icon(Icons.mic),
                  label: Text(tr('문장 말하기로 복습'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  onPressed: () {
                    onClose();
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SpeakingPracticeScreen(focus: ep.id)));
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(children: [
                TextButton(onPressed: onReplay, child: Text(tr('다시 보기'))),
                TextButton(onPressed: onCards, child: Text(tr('그림 카드'))),
                const Spacer(),
                if (next != null)
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: DramaColors.jade),
                    onPressed: () {
                      onClose();
                      if (!Entitlement.canOpenEpisode(next!)) {
                        Entitlement.showPaywall(context); // 다음 편이 잠긴 단계면 결제 화면
                        return;
                      }
                      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => EpisodeScreen(ep: next!, autoPlay: true)));
                      DramaService.instance.markOpened(next!.id);
                    },
                    child: Text(tr('다음 회 보기')),
                  )
                else
                  FilledButton(style: FilledButton.styleFrom(backgroundColor: DramaColors.jade), onPressed: onClose, child: Text(tr('닫기'))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
