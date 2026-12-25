import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../drama/drama_theme.dart';
import '../services/content_sync.dart';
import '../services/learner_prefs.dart';

/// 그림·소리 내려받기 화면 — 먼저 개수·크기를 보여 주고 묻는다. 「지금 받기」를 누르기 전에는 받지 않는다(사용자 12-25).
/// 「나중에」·「그만 받기」 = 정말 멈춘다. 이어 받기는 프로필 → 설정.
/// [next] 가 있으면 켤 때 화면(끝나면 next 로), 없으면 설정에서 연 화면(끝나면 닫는다).
class SyncScreen extends StatefulWidget {
  final Widget? next;
  @visibleForTesting
  final bool startAsking; // 시험용 — 설정 화면이 목록 확인을 건너뛴다
  const SyncScreen({super.key, this.next, this.startAsking = false});

  /// 이번 실행에서 이 화면을 지났는지 — 화면 언어를 고르면 앱이 처음부터 다시 그려지는데, 그때 이 화면을 또 띄우지 않으려고.
  static bool passed = false;

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

enum _Step { checking, offline, ask, loading, failed, done }

class _SyncScreenState extends State<SyncScreen> {
  bool _left = false;
  late _Step _step = _fromSettings && !widget.startAsking ? _Step.checking : _Step.ask;
  bool get _fromSettings => widget.next == null;

  @override
  void initState() {
    super.initState();
    if (_step == _Step.checking) _check();
  }

  @override
  void dispose() {
    if (_step == _Step.loading) ContentSync.instance.cancel(); // 뒤로 가기로 나가도 뒤에서 몰래 받지 않는다
    super.dispose();
  }

  Future<void> _check() async {
    setState(() => _step = _Step.checking);
    final ok = await ContentSync.instance.check(female: LearnerPrefs.isFemale);
    if (!mounted) return;
    final r = ContentSync.instance.remaining;
    setState(() => _step = !ok ? _Step.offline : r.pics + r.sounds == 0 ? _Step.done : _Step.ask);
  }

  int _run = 0; // 몇 번째 받기인지 — 멈춘 앞 받기가 늦게 끝나며 지금 화면을 바꾸지 않게

  Future<void> _start() async {
    final run = ++_run;
    setState(() => _step = _Step.loading);
    await ContentSync.instance.download();
    if (!mounted || _left || run != _run || _step != _Step.loading) return;
    final r = ContentSync.instance.remaining;
    if (r.pics + r.sounds > 0) {
      setState(() => _step = _Step.failed);
    } else if (_fromSettings) {
      setState(() => _step = _Step.done);
    } else {
      _go();
    }
  }

  void _later() {
    ContentSync.instance.later();
    _go();
  }

  void _go() {
    if (_left) return;
    final next = widget.next;
    if (next == null) {
      // 넓은 화면의 오른쪽 칸에서는 닫을 곳이 없다 → 묻는 화면으로 돌아간다
      Navigator.of(context).canPop() ? Navigator.of(context).pop() : setState(() => _step = _Step.ask);
      return;
    }
    _left = true;
    SyncScreen.passed = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      pageBuilder: (_, _, _) => next,
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      transitionDuration: const Duration(milliseconds: 350),
    ));
  }

  Widget _text(String s, {double size = 13, FontWeight? w, Color color = DramaColors.body}) =>
      Text(s, textAlign: TextAlign.center, style: TextStyle(fontSize: size, fontWeight: w, color: color, height: 1.5));

  Widget _main(String label, VoidCallback onTap) => FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(backgroundColor: DramaColors.jade, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
        child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
      );

  Widget _sub(String label, VoidCallback onTap) => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(foregroundColor: DramaColors.ink, side: const BorderSide(color: DramaColors.line), minimumSize: const Size.fromHeight(46), shape: const StadiumBorder()),
        child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
      );

  List<Widget> _body() {
    final r = ContentSync.instance.remaining;
    final size = _text(trf('그림 {0}장 · 소리 {1}개 · 약 {2}MB', [r.pics, r.sounds, r.mb]), size: 15, w: FontWeight.w800, color: DramaColors.ink);
    const gap = SizedBox(height: 10), wide = SizedBox(height: 22);
    return switch (_step) {
      _Step.checking => const [Center(child: CircularProgressIndicator(color: DramaColors.jade))],
      _Step.offline => [
          _text(tr('목록을 불러오지 못했어요. 인터넷 연결을 확인해 주세요.')),
          wide,
          _main(tr('다시 시도'), _check),
        ],
      _Step.done => [
          _text(tr('그림과 소리를 모두 받았어요.')),
          if (Navigator.of(context).canPop()) ...[wide, _main(tr('닫기'), _go)],
        ],
      _Step.ask => [
          _text(tr('미리 받아 두면 그림과 소리가 기다림 없이 바로 나와요.')),
          const SizedBox(height: 14),
          size,
          const SizedBox(height: 6),
          _text(tr('와이파이에서 받기를 권해요.')),
          if (!_fromSettings) _text(tr('「나중에」를 고르면 받지 않고 앱을 엽니다. 프로필의 설정에서 언제든 받을 수 있어요.'), size: 12.5),
          wide,
          _main(tr('지금 받기'), _start),
          gap,
          _sub(tr('나중에'), _later),
        ],
      _Step.loading => [
          ValueListenableBuilder<SyncProgress>(
            valueListenable: ContentSync.instance.progress,
            builder: (_, p, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: p.total == 0 ? null : p.ratio, minHeight: 10, backgroundColor: DramaColors.line, color: DramaColors.jade),
              ),
              gap,
              _text('${p.done} / ${p.total}', size: 12, color: DramaColors.muted),
            ]),
          ),
          wide,
          _sub(_fromSettings ? tr('그만 받기') : tr('그만 받고 앱 열기'), _later),
        ],
      _Step.failed => [
          _text(trf('{0}개를 받지 못했어요.', [r.pics + r.sounds]), w: FontWeight.w700),
          wide,
          _main(tr('다시 받기'), _start),
          gap,
          _sub(_fromSettings ? tr('닫기') : tr('앱 열기'), _later),
        ],
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: DramaColors.bg,
        appBar: _fromSettings ? AppBar(backgroundColor: DramaColors.bg) : null,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _text(_step == _Step.loading ? tr('그림과 소리를 받는 중') : tr('그림과 소리 내려받기'), size: 20, w: FontWeight.w900, color: DramaColors.ink),
                  const SizedBox(height: 12),
                  ..._body(),
                ]),
              ),
            ),
          ),
        ),
      );
}
