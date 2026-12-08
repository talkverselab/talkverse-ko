import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../drama/drama_theme.dart';
import '../services/content_sync.dart';

/// 시작 로딩 화면 — 그림(장면 컷·단어 그림)을 기기에 내려받는 동안 진행률을 보이고, 끝나면 홈으로.
/// 「나중에」 = 앱을 먼저 열고 뒤에서 계속 받는다(사용자 지시 2026-11-04, 일본어앱과 같음).
class SyncScreen extends StatefulWidget {
  final Widget next;
  const SyncScreen({super.key, required this.next});

  /// 이번 실행에서 이 화면을 지났는지 — 화면 언어를 고르면 앱이 처음부터 다시 그려지는데, 그때 내려받기 화면을 또 띄우지 않으려고.
  static bool passed = false;

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  bool _left = false;

  @override
  void initState() {
    super.initState();
    ContentSync.instance.download().then((_) {
      if (mounted && !_left) _go();
    });
  }

  void _go() {
    if (_left) return;
    _left = true;
    SyncScreen.passed = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      pageBuilder: (_, _, _) => widget.next,
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      transitionDuration: const Duration(milliseconds: 350),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final (n, mb) = ContentSync.instance.estimate;
    return Scaffold(
      backgroundColor: DramaColors.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: ValueListenableBuilder<SyncProgress>(
                valueListenable: ContentSync.instance.progress,
                builder: (context, p, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(tr('그림 준비 중'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: DramaColors.ink)),
                  const SizedBox(height: 8),
                  Text(tr('처음 한 번만 그림을 내려받습니다. 다음부터는 바로 열립니다.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: DramaColors.body, height: 1.5)),
                  const SizedBox(height: 22),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: p.total == 0 ? null : p.ratio, minHeight: 10, backgroundColor: DramaColors.line, color: DramaColors.jade),
                  ),
                  const SizedBox(height: 10),
                  Text('${p.done} / ${p.total}   ·   ${trf('그림 {0}장 · 약 {1}MB', [n, mb])}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: DramaColors.muted)),
                  const SizedBox(height: 28),
                  OutlinedButton(
                    onPressed: _go,
                    style: OutlinedButton.styleFrom(foregroundColor: DramaColors.ink, side: const BorderSide(color: DramaColors.line), shape: const StadiumBorder()),
                    child: Text(tr('나중에 — 앱 먼저 열기(뒤에서 계속 받음)'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
