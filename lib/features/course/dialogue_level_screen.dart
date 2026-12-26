import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/platform.dart';
import '../../data/entitlement.dart';
import '../../drama/drama_service.dart';
import '../../drama/drama_theme.dart';
import '../../drama/episode_screen.dart';
import '../../drama/scene_art.dart';
import '../../services/content_sync.dart';

/// 정규과정의 회화 단계 — 화면 이름 L1~L4(내부 키 R0~R4, lib/core/level_label.dart).
/// L1 = 왕초보(R0) + 초보(R1), L2 = R2, L3 = R3, L4 = R4. 본보기 = 베트남어앱 홈 정규과정의 L1~L4 줄(af2e4ad).
class DialogueLevel {
  final String code, title, sub, emoji;
  final List<String> regions;
  const DialogueLevel(this.code, this.title, this.sub, this.emoji, this.regions);

  static const all = [
    DialogueLevel('L1', 'L1 · 첫 회화', '왕초보·초보 · 짧은 장면', '🌱', ['R0', 'R1']),
    DialogueLevel('L2', 'L2 · 친구와 긴 대화', '중급 · 주제별 회화', '💬', ['R2']),
    DialogueLevel('L3', 'L3 · 일상 회화', '고급 · 가게·길·회사의 장면', '☕', ['R3']),
    DialogueLevel('L4', 'L4 · 원하는 분야의 이야기', '최상급 · 주제별 회화', '🧭', ['R4']),
  ];

  int get count => regions.fold(0, (a, r) => a + DramaService.instance.count(r));
  List<DramaEpisode> list({String? island}) => [for (final r in regions) ...DramaService.instance.list(r, island: island)];
  List<String> get islands {
    final has = {for (final r in regions) ...DramaService.instance.islandsOf(r)};
    return DramaService.islands.where(has.contains).toList();
  }
}

/// 단계 하나의 편 — 주제(시리즈)별 가로 줄.
class DialogueLevelScreen extends StatefulWidget {
  final DialogueLevel level;
  const DialogueLevelScreen({super.key, required this.level});
  @override
  State<DialogueLevelScreen> createState() => _DialogueLevelScreenState();
}

class _DialogueLevelScreenState extends State<DialogueLevelScreen> with DramaRefresh {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    Future.wait([DramaService.instance.ensureLoaded(), SceneArt.instance.ensureLoaded()]).then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lv = widget.level;
    return Scaffold(
      backgroundColor: DramaColors.bg,
      appBar: AppBar(title: Text(tr(lv.title))),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : lv.count == 0
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(tr('이 단계의 회화는 준비 중이에요.'), style: const TextStyle(color: DramaColors.muted))))
              : ListView(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + bottomInset(context)),
                  children: [_series(context, null), for (final isl in lv.islands) _series(context, isl)],
                ),
    );
  }

  /// 주제 한 줄. [isl] 이 없으면 맨 위 「토크버스 필수 회화」 줄(주제 줄에서는 그 편을 뺀다).
  Widget _series(BuildContext context, String? isl) {
    final eps = isl == null ? DramaService.instance.essentials(widget.level.regions) : widget.level.list(island: isl).where((e) => !e.essential).toList();
    if (eps.isEmpty) return const SizedBox.shrink();
    final watched = eps.where((e) => DramaService.instance.watched.contains(e.id)).length;
    final head = isl == null ? '⭐  ${tr('토크버스 필수 회화')}' : '${DramaService.islandEmoji[isl]}  ${tr(DramaService.islandKo[isl]!)}';
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$head  ·  ${trf('{0}/{1}회', [watched, eps.length])}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: DramaColors.ink)),
        const SizedBox(height: 8),
        SizedBox(
          height: isl == null ? 170 : 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: eps.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) => _card(context, eps[i]),
          ),
        ),
      ]),
    );
  }

  Widget _card(BuildContext context, DramaEpisode ep) {
    final url = SceneArt.instance.cut(ep.id, 1, total: ep.turns.length, small: true);
    final seen = DramaService.instance.watched.contains(ep.id);
    return SizedBox(
      width: 172,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => EpisodeScreen.open(context, ep).then((_) {
            if (mounted) setState(() {});
          }),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              AspectRatio(
                aspectRatio: 1168 / 784,
                child: url == null
                    ? Container(color: DramaColors.jadeSoft, alignment: Alignment.center, child: Text(ep.emoji, style: const TextStyle(fontSize: 32)))
                    : Image(image: artProvider(url), fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: DramaColors.jadeSoft)),
              ),
              if (ep.essential)
                Positioned(
                  left: 6, top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFC44536), borderRadius: BorderRadius.circular(10)),
                    child: Text('★ ${tr('필수')}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ),
              if (!Entitlement.canOpenEpisode(ep))
                const Positioned(right: 6, top: 6, child: Icon(Icons.lock, color: Colors.white, size: 18))
              else if (seen)
                const Positioned(right: 6, top: 6, child: Icon(Icons.check_circle, color: DramaColors.jade, size: 18)),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: Text(ep.titleShown, maxLines: ep.essential ? 2 : 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.25, fontWeight: FontWeight.w800, color: DramaColors.ink)),
            ),
          ]),
        ),
      ),
    );
  }
}
