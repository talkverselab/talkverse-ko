import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../drama/drama_theme.dart';

/// 화면 언어 고르기 — 처음 켤 때 한 번, 그 뒤에는 프로필 설정에서(uk 공지 c9ea6be2, vi d0b2495).
/// [onDone] 이 있으면 고른 뒤 그것을 부르고(첫 실행), 없으면 고르는 즉시 앱 전체가 새 언어로 다시 뜬다.
class UiLangSelectScreen extends StatefulWidget {
  final VoidCallback? onDone;
  const UiLangSelectScreen({super.key, this.onDone});

  @override
  State<UiLangSelectScreen> createState() => _UiLangSelectScreenState();
}

class _UiLangSelectScreenState extends State<UiLangSelectScreen> {
  late AppLang _pick = AppLangPrefs.chosen ? AppLangPrefs.lang.value : AppLangPrefs.guess();
  bool _busy = false;

  Future<void> _confirm() async {
    setState(() => _busy = true);
    if (widget.onDone != null) {
      await AppLangPrefs.set(_pick);
      if (mounted) widget.onDone!();
    } else {
      Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
      await AppLangPrefs.set(_pick); // 앱 루트가 듣고 처음부터 다시 그린다
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: widget.onDone == null ? AppBar(title: Text(tr('화면 언어'))) : null,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 20),
            // 아직 언어를 모르므로 두 말로 적는다
            const Text('Choose your language', style: TextStyle(color: DramaColors.ink, fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            const Text('언어를 골라 주세요', style: TextStyle(color: DramaColors.muted, fontSize: 15)),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                key: const ValueKey('ui-lang-list'),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                children: [
                  for (final l in AppLang.all)
                    Card(
                      key: ValueKey('ui-lang-${l.code}'),
                      elevation: 0,
                      color: l == _pick ? DramaColors.ink.withValues(alpha: 0.08) : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: l == _pick ? DramaColors.ink : DramaColors.line, width: l == _pick ? 2 : 1),
                      ),
                      child: ListTile(
                        title: Text(l.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        trailing: l == _pick ? const Icon(Icons.check_circle_rounded, color: DramaColors.ink) : null,
                        onTap: () => setState(() => _pick = l),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: const ValueKey('ui-lang-ok'),
                  onPressed: _busy ? null : _confirm,
                  child: Text(_busy ? '…' : 'OK · ${_pick.label}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
