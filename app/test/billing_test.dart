import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:lifafa/billing.dart';

/// Play replays owned purchases from inside restorePurchases(), exactly like the real plugin.
class _FakeIap implements InAppPurchase {
  final _ctrl = StreamController<List<PurchaseDetails>>.broadcast();
  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _ctrl.stream;
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    _ctrl.add([
      PurchaseDetails(
        productID: unlimitedProductId,
        verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: 'test'),
        transactionDate: null,
        status: PurchaseStatus.restored,
      ),
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  test('a purchase restored on startup unlocks', () async {
    final c = ProviderContainer(overrides: [iapProvider.overrideWithValue(_FakeIap())]);
    addTearDown(c.dispose);
    final seen = <bool>[];
    c.listen(unlockedProvider, (_, n) => n.whenData(seen.add), fireImmediately: true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(seen.last, isTrue);
  });
}
