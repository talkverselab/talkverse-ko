import 'package:flutter/material.dart';

import '../core/l10n.dart';
import 'account.dart';
import 'purchase.dart';
import '../curriculum/curriculum_service.dart';
import '../drama/drama_service.dart';
import '../screens/paywall_screen.dart';

/// 이용권 — Talkverse 계정 이용권(lang 'ko') OR 이 기기에서 산·복원한 스토어 구매(lang_ko_* · all_*).
/// 무료/유료 범위 = ~/talkverse/PAYWALL_SPEC.md §2(uk, 2026-11-23): 무료 = 커리큘럼 1단계·회화는 편별 free(L1 절반·L2~L4 다섯 편씩, 12-03 vi 와 같게)·글자/발음/단어 기본·언어감각 S1~S5(전 언어 통일 2026-11-29).
/// 잠긴 곳은 숨기지 않고 자물쇠 → 결제 화면. 무료 한도는 서버 단계표(free·freeSenseLevels)가 정한다.
class Entitlement {
  Entitlement._();
  static const lang = 'ko';
  @visibleForTesting
  static bool? premiumForTest;
  static bool get premium => premiumForTest ?? (Account.has(lang) || Purchase.owns(lang));

  /// TOPIK 말하기(시험) 권한 — 프로+TOPIK·언어 평생·종합. 프로만으로는 첫 주제만(uk 12-03).
  @visibleForTesting
  static bool? examForTest;
  static bool get exam => examForTest ?? (Account.hasExam(lang) || Purchase.ownsExam(lang));

  static Future<void> showPaywall(BuildContext context) => PaywallScreen.show(context);

  /// 회화 편: 편 파일의 free 표시가 있는 편만 무료(L1 절반·L2~L4 다섯 편씩, 사용자 12-03 「vi와 같게」). 나머지는 이용권.
  static bool canOpenEpisode(DramaEpisode e) => premium || e.free;

  /// 커리큘럼 단계.
  static bool canOpenStage(CurStage s) => premium || s.free;

  /// 언어감각 급(0부터) — freeSenseLevels 개까지 무료.
  static bool canOpenSenseLevel(int index) => premium || index < CurriculumService.instance.freeSenseLevels;

  /// 열 수 있으면 true, 잠겼으면 결제 화면을 띄우고 false.
  static Future<bool> gate(BuildContext context, bool open) async {
    if (open) return true;
    await showPaywall(context);
    return premium;
  }
}

/// 잠긴 편을 화면에서 열었을 때 — 본문 대신 자물쇠 안내 + 「이용권 보기」(vi episode_screen Locks.episode, uk 4753e41f).
/// 목록이 아니라 편을 여는 화면에서 막아야 정규과정·이어 보기 등 어느 길로 와도 본문이 안 보인다. 열람 기록도 남기지 않는다.
class EpisodeLock extends StatelessWidget {
  final String title;
  const EpisodeLock({super.key, required this.title});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 12),
              Text(tr('이용권이 있어야 볼 수 있는 회화예요.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Entitlement.showPaywall(context), child: Text(tr('이용권 보기'))),
            ]),
          ),
        ),
      );
}
