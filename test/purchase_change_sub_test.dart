import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:k_universe/data/purchase.dart';

/// 안드로이드 구독 바꾸기 — 월→연으로 바꿀 때 지금 구독을 넘겨 이중 구독을 막는다.
GooglePlayPurchaseDetails buy(String id, int time, {PurchaseStateWrapper state = PurchaseStateWrapper.purchased}) =>
    GooglePlayPurchaseDetails.fromPurchase(PurchaseWrapper(
      orderId: 'o$time', packageName: 'p', purchaseTime: time, purchaseToken: 't$time', signature: '', products: [id],
      isAutoRenewing: true, originalJson: '', isAcknowledged: true, purchaseState: state,
    )).first;

void main() {
  setUp(() => Purchase.lang = 'ko');
  String? old(String id, List<GooglePlayPurchaseDetails> a) => Purchase.subToReplace(id, a)?.productID;

  test('다른 기간·프로+TOPIK 으로 바꾸면 지금 구독을 넘긴다(오래전에 처음 산 갱신 구독도)', () {
    expect(old('lang_ko_1y', [buy('lang_ko_1m', 1)]), 'lang_ko_1m');
    expect(old('lang_ko_exam_1m', [buy('lang_ko_1y', 1)]), 'lang_ko_1y');
    expect(old('lang_ko_1y', [buy('lang_ko_1m', 1), buy('lang_ko_3m', 2)]), 'lang_ko_3m');
  });

  test('넘기지 않는 경우: 구독 없음·같은 상품·평생·종합·다른 언어·결제 대기', () {
    expect(old('lang_ko_1y', []), isNull);
    expect(old('lang_ko_1y', [buy('lang_ko_1y', 1)]), isNull);
    expect(old('lang_ko_life', [buy('lang_ko_1m', 1)]), isNull);
    expect(old('all_1y', [buy('lang_ko_1m', 1)]), isNull);
    expect(old('lang_ko_1y', [buy('lang_ko_life', 1), buy('all_1y', 2), buy('lang_id_1m', 3)]), isNull);
    expect(old('lang_ko_1y', [buy('lang_ko_1m', 1, state: PurchaseStateWrapper.pending)]), isNull);
  });

  test('갱신된 안드로이드 구독은 처음 산 지 오래여도 지금부터 3일 열린다', () {
    final now = DateTime(2026, 12, 25);
    int exp(String id, DateTime bought) => Purchase.expiry(id, buy(id, bought.millisecondsSinceEpoch), now: now);
    expect(exp('lang_ko_1m', DateTime(2026, 8, 1)), DateTime(2026, 12, 28).millisecondsSinceEpoch);
    expect(exp('lang_ko_1m', DateTime(2026, 12, 20)), DateTime(2027, 1, 23).millisecondsSinceEpoch);
    expect(exp('lang_ko_life', DateTime(2026, 8, 1)), 0);
  });

  test('누르지 않은 복원은 알리지 않고, 누른 복원과 새 구매는 알린다', () {
    bool q(PurchaseStatus s, {bool restoring = false, bool silent = false, bool embedded = false}) =>
        Purchase.quietRestore(s, restoring: restoring, silent: silent, embedded: embedded);
    expect(q(PurchaseStatus.restored, embedded: true), isTrue);
    expect(q(PurchaseStatus.restored, silent: true), isTrue);
    expect(q(PurchaseStatus.restored, embedded: true, restoring: true), isFalse);
    expect(q(PurchaseStatus.purchased, embedded: true), isFalse);
    expect(q(PurchaseStatus.restored), isFalse);
  });
}
