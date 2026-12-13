import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/platform.dart';
import '../data/account.dart';
import '../data/purchase.dart';
import '../drama/drama_theme.dart';
import '../widgets/legal_links.dart';
import '../widgets/usage_notice.dart';
import 'login_screen.dart';
import '../curriculum/custom_script_screen.dart' show kCustomScriptLive;

/// 이용권 시트 — 상품 고르기 + 인앱 결제(가격표 ~/talkverse/PRICING.md, 2026-11-09 확정; 일본어앱 paywall 구조).
/// 스토어 규정: 가격·기간·자동 갱신·해지 방법을 구매 버튼 가까이, 평생은 「서비스 운영 기간 동안」, 구매 복원, 미리 선택된 상품 없음,
/// 약관·개인정보처리방침 링크. 앱 안에서 사이트 가격을 안내·유도하지 않는다.
class PaywallScreen extends StatefulWidget {
  /// true = TOPIK 자물쇠에서 열었다 — TOPIK 말하기를 여는 상품(프로+TOPIK·평생·종합)만 보인다.
  final bool exam;
  const PaywallScreen({super.key, this.exam = false});

  static Future<void> show(BuildContext context, {bool exam = false}) {
    Purchase.status.value = null;
    if (Purchase.loadState.value != 'ok') Purchase.loadProducts(); // 창을 열 때마다 다시 받아 본다 — 「연결하는 중」에 머물지 않게
    return showModalBottomSheet(context: context, isScrollControlled: true, showDragHandle: true, backgroundColor: Colors.white, constraints: const BoxConstraints(maxWidth: 640), builder: (_) => PaywallScreen(exam: exam));
  }

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  String? _sel; // 미리 고르지 않는다

  /// 보여 줄 상품 — 스토어 가격을 받은 것만, TOPIK 에서 열었으면 TOPIK 을 여는 것만(Purchase.ownsExam 과 같은 기준).
  Iterable<Plan> _shown(bool bundle) => Purchase.plans.where((x) =>
      x.bundle == bundle && Purchase.price(x.id) != null && (!widget.exam || x.exam || x.lifetime || x.bundle));

  String _title(Plan p) => p.exam ? trf('프로+TOPIK {0} · TOPIK 말하기 포함', [_span(p)]) : _span(p);

  String _span(Plan p) => switch ((p.bundle, p.months)) {
    (false, 1) => tr('1개월'),
    (false, 3) => tr('3개월'),
    (false, 12) => tr('1년'),
    (false, _) => tr('평생 이용권(서비스 운영 기간 동안)'),
    (true, 12) => tr('종합 패키지 1년 — 모든 언어'),
    (true, _) => tr('종합 패키지 평생 — 모든 언어(서비스 운영 기간 동안)'),
  };

  String _terms(Plan p) => p.lifetime
      ? tr('한 번 결제 · 자동 갱신 없음')
      : trf('{0}마다 자동 갱신 · 언제든 해지', [
          p.months == 12 ? tr('1년') : p.months == 1 ? tr('1개월') : p.months == 3 ? tr('3개월') : trf('{0}개월', [p.months]), // 영어 「1 months」 막음(uk 12-08 23:50)
        ]);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: Purchase.status,
    builder: (c, st, _) {
      if (st == 'done' || st == 'restored') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (Navigator.canPop(c)) Navigator.pop(c);
        });
      }
      final busy = st == 'pending';
      return ValueListenableBuilder(
        valueListenable: Purchase.loadState,
        builder: (c, ls, _) => ValueListenableBuilder(
          valueListenable: Purchase.products,
          builder: (c, _, _) {
            final sel = _sel == null ? null : Purchase.plan(_sel!);
            final selPrice = sel == null ? null : Purchase.price(sel.id);
            final langPlans = _shown(false).toList(), bundlePlans = _shown(true).toList();
            final anyPlan = langPlans.isNotEmpty || bundlePlans.isNotEmpty;
            return SafeArea(
              top: false,
              child: Stack(children: [
              SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset(context)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(padding: const EdgeInsets.only(right: 40), child: Text(
                      'Talkverse',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: DramaColors.jade),
                    )),
                    Text(
                      tr('이용권 선택'),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: DramaColors.ink),
                    ),
                    const SizedBox(height: 10),
                    _row(Icons.check_circle, tr('토크버스 커리큘럼 2단계 이상')),
                    _row(Icons.check_circle, tr('회화 2단계 이상 편(L2~)과 앞으로 추가되는 편')),
                    _row(Icons.check_circle, tr('언어감각 익히기 S6 이상')),
                    if (kCustomScriptLive) _row(Icons.check_circle, tr('맞춤 회화 만들기')),
                    _row(Icons.check_circle, isIOS ? tr('로그인하면 아이폰·아이패드 어디서나') : tr('로그인하면 휴대폰·태블릿 어디서나')),
                    const SizedBox(height: 10),
                    // 상품을 아직 못 받았거나 실패해도 아래 해지 경로·복원·결제 안내·약관은 항상 보인다(uk 12-08, vi 와 같게)
                    if (ls != 'ok')
                      _notReady(c, ls)
                    else if (!anyPlan)
                      _notReady(c, 'failed')
                    else ...[
                      // 상품이 없는 묶음은 제목도 그리지 않는다(빈 제목 숨김)
                      if (langPlans.isNotEmpty) ...[
                        Text(
                          tr('한국어'),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: DramaColors.muted),
                        ),
                        const SizedBox(height: 6),
                        for (final p in langPlans) _planTile(p, busy),
                        const SizedBox(height: 8),
                      ],
                      if (bundlePlans.isNotEmpty) ...[
                        Text(
                          tr('종합 패키지 — Talkverse 모든 언어 앱'),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: DramaColors.muted),
                        ),
                        const SizedBox(height: 6),
                        for (final p in bundlePlans) _planTile(p, busy),
                      ],
                    ],
                    const SizedBox(height: 10),
                    if (st == 'error')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          tr('결제를 마치지 못했습니다. 다시 시도해 주세요.'),
                          style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700),
                        ),
                      ),
                    if (st == 'nothing')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          tr('복원할 구매가 없습니다.'),
                          style: const TextStyle(color: DramaColors.muted, fontWeight: FontWeight.w700),
                        ),
                      ),
                    if (sel != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          sel.lifetime ? trf('{0} · {1} · 한 번 결제, 자동 갱신 없음', [_title(sel), selPrice ?? '']) : trf('{0} · {1} · 기간이 끝나면 같은 가격으로 자동 갱신됩니다. 갱신 24시간 전까지 해지하면 다음 결제가 되지 않습니다.', [_title(sel), selPrice ?? '']),
                          style: const TextStyle(fontSize: 12, color: DramaColors.ink, height: 1.45, fontWeight: FontWeight.w600),
                        ),
                      ),
                    if (ls == 'ok' && anyPlan)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: DramaColors.jade,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(54),
                          textStyle: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: busy || sel == null || selPrice == null ? null : () => Purchase.buy(sel.id),
                        child: busy
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                            : Text(
                                sel == null
                                    ? tr('이용권을 골라 주세요')
                                    : selPrice == null
                                    ? tr('스토어에 연결하는 중…')
                                    : '${tr('구매')} · $selPrice',
                              ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      isIOS ? tr('구독 해지: 설정 → 내 이름(Apple ID) → 구독 → Talkverse → 구독 취소') : tr('구독 해지: Google Play → 프로필 → 결제 및 정기 결제 → 정기 결제 → Talkverse → 해지'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11.5, color: DramaColors.muted, height: 1.4),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        side: const BorderSide(color: DramaColors.line),
                        minimumSize: const Size.fromHeight(44),
                      ),
                      onPressed: busy ? null : () => Purchase.restore(),
                      child: Text(
                        tr('이전 구매 복원'),
                        style: const TextStyle(color: DramaColors.ink, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ValueListenableBuilder(
                      valueListenable: Account.user,
                      builder: (c, u, _) => u == null
                          ? TextButton(
                              onPressed: () => LoginScreen.open(context),
                              child: Text(tr('로그인하면 다른 기기에서도 이용권이 열립니다 (선택)'), style: const TextStyle(fontSize: 12.5, color: DramaColors.jade)),
                            )
                          : Text(
                              tr('로그인됨 — 구매는 Talkverse 계정에 기록되어 다른 기기에서도 열립니다.'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12.5, color: DramaColors.muted),
                            ),
                    ),
                    Text(
                      isIOS ? tr('결제는 App Store 에서 처리됩니다. 표시 가격은 스토어 가격을 따르며 세금이 포함될 수 있습니다. 숨은 요금은 없습니다.') : tr('결제는 Google Play 에서 처리됩니다. 표시 가격은 스토어 가격을 따르며 세금이 포함될 수 있습니다. 숨은 요금은 없습니다.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: DramaColors.muted, height: 1.4),
                    ),
                    const RefundNotice(paywall: true),
                    const LegalLinks(),
                  ],
                ),
              ),
              // 오른쪽 위 닫기 — 스크롤과 상관없이 항상 보인다(외부 리뷰 12-13)
              Positioned(
                top: 0,
                right: 4,
                child: IconButton(
                  tooltip: tr('닫기'),
                  icon: const Icon(Icons.close, color: DramaColors.ink),
                  onPressed: () => Navigator.maybePop(c),
                ),
              ),
              ]),
            );
          },
        ),
      );
    },
  );

  /// 스토어 상품을 못 받았을 때 상품 자리에 넣는 칸 — 끝없이 돌지 않고 다시 시도·닫기(PAYWALL_SPEC §3). 시트의 나머지(해지·복원·안내·약관)는 그대로 보인다.
  Widget _notReady(BuildContext c, String ls) => Container(
    margin: const EdgeInsets.only(bottom: 4),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF6F8FA),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: DramaColors.line),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (ls == 'loading') ...[
          const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(height: 10),
          Text(tr('스토어에 연결하는 중…'), style: const TextStyle(color: DramaColors.muted)),
        ] else ...[
          const Icon(Icons.cloud_off, size: 30, color: DramaColors.muted),
          const SizedBox(height: 8),
          Text(
            tr('지금은 스토어에 연결할 수 없어요. 잠시 뒤 다시 시도해 주세요.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: DramaColors.ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () => Purchase.loadProducts(),
            style: FilledButton.styleFrom(backgroundColor: DramaColors.jade),
            child: Text(tr('다시 시도')),
          ),
        ],
        TextButton(onPressed: () => Navigator.of(c).maybePop(), child: Text(tr('닫기'))),
      ],
    ),
  );

  Widget _planTile(Plan p, bool busy) {
    final on = _sel == p.id;
    final price = Purchase.price(p.id) ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        selected: on,
        button: true,
        label: '${_title(p)} $price ${_terms(p)}',
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: busy ? null : () => setState(() => _sel = p.id),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: on ? DramaColors.jadeSoft : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: on ? DramaColors.jade : DramaColors.line, width: on ? 2 : 1),
            ),
            child: Row(
              children: [
                Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, size: 20, color: on ? DramaColors.jade : DramaColors.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _title(p),
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: DramaColors.ink),
                      ),
                      Text(_terms(p), style: const TextStyle(fontSize: 11.5, color: DramaColors.muted)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      price,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: DramaColors.ink),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: DramaColors.jade),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13.5, height: 1.35, color: DramaColors.ink, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
