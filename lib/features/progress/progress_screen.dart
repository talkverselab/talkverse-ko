import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/pane.dart';
import '../../core/platform.dart';
import '../../drama/drama_theme.dart';
import '../../review/review_service.dart';
import '../../services/achievement_service.dart';
import '../../services/achievements.dart';

/// 달성률 탭·배지 — 베트남어앱 `achievement_screen.dart` 를 옮김(vi 체크리스트 2-8).
/// [ProgressPane] = 아래 탭 「달성률」 본문, [ProgressScreen] = 같은 내용을 한 화면으로(요약 띠를 누르면),
/// [AchSummaryStrip] = 배우기 맨 위 요약 띠, [AchRing] = 과정 줄 오른쪽 동그란 달성률(다 하면 🏅).
const _gold = Color(0xFFF5B800);
const _goldSoft = Color(0xFFFFF6D6);

/// 기록이 바뀌면 다시 읽어 그리는 틀. 부모가 다시 그려도(화면에서 돌아왔을 때) 새로 읽는다 — 2초 안이면 같은 계산을 쓴다.
class AchBuilder extends StatelessWidget {
  final Widget Function(BuildContext, AchSnapshot?) builder;
  const AchBuilder({super.key, required this.builder});

  static final Listenable _changes = Listenable.merge([Achieve.tick, AchievementService.instance.changes, ReviewService.instance.changes]);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _changes,
        // 새 Future 를 받아도 FutureBuilder 는 앞 값을 들고 있어 깜박이지 않는다.
        builder: (context, _) => FutureBuilder<AchSnapshot>(future: Achieve.cached(), builder: (context, s) => builder(context, s.data)),
      );
}

/// 동그란 달성률 — 줄 오른쪽에 붙인다. 다 하면 배지(🏅).
class AchRing extends StatelessWidget {
  final AchArea? area;
  final double size;
  const AchRing(this.area, {super.key, this.size = 34});

  /// 갈래 key 로 바로 — `AchRing.of('l0')`.
  static Widget of(String key, {double size = 34}) => AchBuilder(builder: (context, s) => AchRing(s?.area(key), size: size));

  @override
  Widget build(BuildContext context) {
    final a = area;
    if (a == null || a.total <= 0) return SizedBox(width: size, height: size);
    return SizedBox(
      key: ValueKey('ach-ring-${a.key}'),
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox(width: size, height: size, child: CircularProgressIndicator(value: a.rate, strokeWidth: 3.4, backgroundColor: DramaColors.line, color: a.complete ? _gold : DramaColors.jade)),
        a.complete
            ? Text('🏅', style: TextStyle(fontSize: size * 0.42))
            : Text('${a.pct}', style: TextStyle(fontSize: size * 0.3, fontWeight: FontWeight.w800, color: a.done == 0 ? DramaColors.muted : DramaColors.ink)),
      ]),
    );
  }
}

/// 가운데에 %가 있는 큰 동그라미.
Widget _bigRing(int pct, double size, double stroke, double font, {Key? textKey}) => SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox(width: size, height: size, child: CircularProgressIndicator(value: pct / 100, strokeWidth: stroke, backgroundColor: DramaColors.line, color: DramaColors.jade)),
        Text('$pct%', key: textKey, style: TextStyle(fontSize: font, fontWeight: FontWeight.w900, color: DramaColors.ink)),
      ]),
    );

/// 배우기 맨 위의 요약 띠 — 전체 달성률 · 배지 수 · 연속 일수. 누르면 [onTap](없으면 달성률 화면을 연다).
class AchSummaryStrip extends StatelessWidget {
  final VoidCallback? onTap;
  const AchSummaryStrip({super.key, this.onTap});

  @override
  Widget build(BuildContext context) => AchBuilder(builder: (context, s) {
        if (s == null) return const SizedBox(height: 72);
        final got = [for (final b in s.badges) if (b.earned) b.emoji].take(12).join(' ');
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: DramaColors.line)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('ach-summary'),
              onTap: onTap ?? () => openPane(context, (_) => const ProgressScreen()),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  _bigRing(s.overall, 46, 4.5, 12.5),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        '${trf('배지 {0} / {1}', [s.earned, s.badges.length])}${s.streak > 1 ? ' · 🔥 ${trf('{0}일 연속', [s.streak])}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: DramaColors.ink),
                      ),
                      const SizedBox(height: 4),
                      Text(got.isEmpty ? tr('첫 배지를 받아 보세요') : got, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: DramaColors.muted)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: DramaColors.muted),
                ]),
              ),
            ),
          ),
        );
      });
}

/// 달성률 화면 — 요약 띠를 눌러 열 때(앱 바 있음).
class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: DramaColors.bg,
        appBar: AppBar(title: Text(tr('달성률'))),
        body: const ProgressPane(),
      );
}

/// 달성률 탭 본문 — 전체 요약 · 갈래별 막대 · 배지 30개. 당기면 다시 읽는다.
class ProgressPane extends StatelessWidget {
  const ProgressPane({super.key});

  @override
  Widget build(BuildContext context) => AchBuilder(builder: (context, s) {
        if (s == null) return const Center(child: CircularProgressIndicator());
        return RefreshIndicator(
          color: DramaColors.jade,
          onRefresh: () async {
            Achieve.refresh();
            await Achieve.cached();
          },
          child: ListView(
            key: const ValueKey('ach-pane'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottomInset(context)),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: DramaColors.line)),
                child: Row(children: [
                  _bigRing(s.overall, 84, 8, 21, textKey: const ValueKey('ach-overall')),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('전체 달성률'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: DramaColors.muted)),
                      const SizedBox(height: 6),
                      _stat('🏅', tr('배지'), '${s.earned} / ${s.badges.length}'),
                      _stat('🔥', tr('연속'), trf('{0}일', [s.streak])),
                      _stat('📅', tr('공부한 날'), trf('{0}일', [s.studyDays])),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 18),
              _head(tr('갈래별 달성률')),
              for (final a in s.areas) _bar(a),
              const SizedBox(height: 18),
              _head(trf('배지 {0} / {1}', [s.earned, s.badges.length])),
              LayoutBuilder(
                builder: (context, c) => GridView.count(
                  crossAxisCount: c.maxWidth > 560 ? 6 : (c.maxWidth > 400 ? 5 : 4),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.82,
                  children: [for (final b in s.badges) _badge(context, b)],
                ),
              ),
            ],
          ),
        );
      });

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: DramaColors.muted)),
      );

  Widget _stat(String e, String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Row(children: [
          Text(e, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 6),
          Expanded(child: Text(k, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: DramaColors.body))),
          Text(v, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: DramaColors.ink)),
        ]),
      );

  Widget _bar(AchArea a) => Container(
        key: ValueKey('ach-area-${a.key}'),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: DramaColors.line)),
        child: Column(children: [
          Row(children: [
            Text(a.emoji, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 8),
            Expanded(child: Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: DramaColors.ink))),
            Text('${a.done} / ${a.total} ${a.unit}', style: const TextStyle(fontSize: 12, color: DramaColors.muted)),
            const SizedBox(width: 8),
            SizedBox(
              width: 44,
              child: Text(a.complete ? '🏅' : '${a.pct}%',
                  textAlign: TextAlign.right, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: a.done == 0 ? DramaColors.muted : DramaColors.jade)),
            ),
          ]),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: a.rate, minHeight: 7, backgroundColor: DramaColors.line, color: a.complete ? _gold : DramaColors.jade),
          ),
        ]),
      );

  Widget _badge(BuildContext context, AchBadge b) => InkWell(
        key: ValueKey('ach-badge-${b.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(duration: const Duration(seconds: 2), content: Text('${b.emoji} ${b.title} — ${b.how}${b.earned ? ' (${tr('받음')})' : ''}'))),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            color: b.earned ? _goldSoft : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: b.earned ? _gold : DramaColors.line),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Opacity(opacity: b.earned ? 1 : 0.25, child: Text(b.emoji, style: const TextStyle(fontSize: 26))),
            const SizedBox(height: 4),
            Text(b.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, height: 1.2, fontWeight: FontWeight.w700, color: b.earned ? DramaColors.ink : DramaColors.muted)),
          ]),
        ),
      );
}
