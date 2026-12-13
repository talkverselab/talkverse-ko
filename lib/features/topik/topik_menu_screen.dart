import '../../screens/paywall_screen.dart';
import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../drama/drama_theme.dart';
import 'topik_practice_screen.dart';

/// 「TOPIK 말하기」 메뉴 — 과제 여섯 단계(질문에 답하기 → 사회 문제 토론)별 주제 목록.
/// 첫 주제만 맛보기로 열리고, 나머지는 시험 상품 「프로+TOPIK」(Entitlement.exam)으로 열린다 — 잠긴 주제를 누르면 결제 화면.
class TopikMenuScreen extends StatefulWidget {
  const TopikMenuScreen({super.key});
  @override
  State<TopikMenuScreen> createState() => _TopikMenuScreenState();
}

class _TopikMenuScreenState extends State<TopikMenuScreen> {
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    TopikPractice.load().then((d) {
      if (mounted) setState(() => _data = d);
    });
  }

  Future<void> _open(int index, Map<String, dynamic> topic) async {
    if (TopikPractice.locked(index)) {
      await PaywallScreen.show(context, exam: true); // TOPIK 을 여는 상품만
      if (mounted) setState(() {});
      return;
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => TopikPracticeScreen(topic: topic)));
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final rows = <Widget>[];
    if (d != null) {
      final tasks = {for (final x in (d['tasks'] as List).cast<Map<String, dynamic>>()) x['level'] as int: x};
      final topics = (d['topics'] as List).cast<Map<String, dynamic>>();
      int? level;
      for (var i = 0; i < topics.length; i++) {
        final t = topics[i];
        final lv = t['level'] as int;
        if (lv != level) {
          level = lv;
          final task = tasks[lv];
          final String taskName = task == null ? '' : (AppLangPrefs.isKo ? task['ko'] as String : gl(task['en'] as String));
          rows.add(Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(trf('{0}단계 · {1}', [lv, taskName]),
                  style: const TextStyle(color: DramaColors.ink, fontSize: 14, fontWeight: FontWeight.w800)),
              if (task != null)
                Text(AppLangPrefs.isKo ? task['tip'] as String : gl(task['tip_en'] as String? ?? task['tip'] as String),
                    style: const TextStyle(color: DramaColors.muted, fontSize: 12)),
            ]),
          ));
        }
        final locked = TopikPractice.locked(i);
        rows.add(Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: DramaColors.line)),
            child: ListTile(
              key: ValueKey('topik-topic-${t['id']}'),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              title: Text(t['title'] as String, style: const TextStyle(color: DramaColors.ink, fontSize: 14.5, fontWeight: FontWeight.w800)),
              subtitle: Text(gl(t['title_en'] as String? ?? ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: DramaColors.muted, fontSize: 12.5)),
              trailing: Icon(locked ? Icons.lock_outline : Icons.chevron_right, color: DramaColors.muted),
              onTap: () => _open(i, t),
            ),
          ),
        ));
      }
    }
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(title: Text(tr('TOPIK 말하기'), style: const TextStyle(color: DramaColors.ink, fontSize: 16, fontWeight: FontWeight.w800))),
      body: d == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                child: Text(tr('보기를 골라 내 답안을 만들고, 그 답안을 외워요. 기본 답안은 짧고 쉽게, 업그레이드 답안은 이유와 연결하는 말을 넣어 길게. 첫 주제는 누구나, 나머지는 이용권으로 열려요.'),
                    style: const TextStyle(fontSize: 12.5, color: DramaColors.muted, height: 1.5)),
              ),
              ...rows,
            ]),
    );
  }
}
