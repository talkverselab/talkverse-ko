import 'dart:convert';

import 'package:http/http.dart' as http;

import '../services/achievements.dart';
import '../usage_log.dart';
import 'account.dart';

/// 화면 열람 기록의 화면 ID와 환불 기준(uk, 2026-11-28 · ~/talkverse/_shared/talkverse_usage/USAGE_LOG.md).
/// ID = 내용에 붙은 고정 이름. 목록 tool/usage_catalog.json(tools/usage_catalog.py)과 글자까지 같아야 센다.
/// 학습 한 단위를 열 때만 기록 — 목록·메뉴·설정은 기록하지 않는다. 무료 화면도 기록한다.
class UsagePages {
  UsagePages._();

  static String episode(String id) => 'ep/$id'; // 회화 한 편(R0·R1 무료, R2~ 이용권)
  static String sense(String lessonId) => 'sense/$lessonId'; // 언어감각 회차(freeSenseLevels 급까지 무료)
  static String scenario(String id) => 'scn/$id'; // 기본 회화 장면(무료)
  static String l0Day(int day) => 'l0/day$day'; // L0 자주 쓰는 문장 하루치(무료)
  static String topik(String id) => 'topik/$id'; // TOPIK 말하기 실전연습 주제(첫 주제 무료, 그 밖 이용권)
  static const vocab = 'vocab', particles = 'particles', loanwords = 'loanwords', loanwordQuiz = 'loanwords/quiz', hanja = 'hanja', hangul = 'hangul';

  static void view(String page) {
    UsageLog.view(page);
    Achieve.touch(); // 달성률 — 공부한 날(연속 일수)
  }
}

/// 환불 기준 숫자의 기본값(서버 rule.none_from 을 받으면 그 값)은 여기 한 곳(사용자가 바꿀 수 있음 — 서버 REFUND_RULE·talkverse.uk/refund/ 와 함께 고칠 것).
class RefundRule {
  RefundRule._();
  static const noRefundPct = 30;
  static const url = 'https://talkverse.uk/refund/';

  /// 내 정보 쪽 안내 문구(tr 키) — 앱 안 결제는 스토어가 환불을 정하므로 스토어 정책 안내(외부 리뷰 12-13, 30% 문구 뺌).
  static const profileText = '환불은 구입한 스토어(App Store · Google Play)의 정책에 따릅니다.';

  /// 결제 화면 안내 문구 — 앱 안 결제는 스토어가 환불을 정하므로 30% 문구 대신 이 한 줄(사용자 확정 2026-11-28, USAGE_LOG.md 7). 바꾸면 l10n 사전 세 곳도.
  static const paywallText = '환불 심사 때 이용 기록이 스토어에 제공될 수 있습니다.';
}

/// 「내 정보」 열람률 — GET /v1/usage/summary?lang=ko. 로그인 전·실패면 null.
class UsageSummary {
  final int viewed, total, cut; // cut = 환불 불가 기준 %(서버 rule.none_from, 없으면 RefundRule)
  const UsageSummary(this.viewed, this.total, [this.cut = RefundRule.noRefundPct]);
  int get pct => total == 0 ? 0 : (viewed * 100 / total).floor();

  static Future<UsageSummary?> fetch({String lang = 'ko'}) async {
    try {
      final tok = await Account.accessToken();
      if (tok == null || tok.isEmpty) return null;
      final r = await http.get(Uri.parse('https://auth.talkverse.uk/v1/usage/summary?lang=$lang'),
          headers: {'Authorization': 'Bearer $tok'}).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      var v = 0, t = 0;
      for (final x in (j['tiers'] as List? ?? const [])) {
        final m = x as Map<String, dynamic>;
        if (m['tier'] == 'free') continue; // 유료 화면만(pro·exam — exam = TOPIK 말하기)
        v += (m['viewed'] as num?)?.toInt() ?? 0;
        t += (m['total'] as num?)?.toInt() ?? 0;
      }
      final rule = j['rule'];
      final c = rule is Map ? rule['none_from'] : null; // 비율(0~1)
      return t == 0 ? null : UsageSummary(v, t, c is num && c > 0 && c <= 1 ? (c * 100).round() : RefundRule.noRefundPct);
    } catch (_) {
      return null;
    }
  }
}
