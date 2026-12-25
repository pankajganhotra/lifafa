import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// Play Console one-time (non-consumable) product, Rs 499: unlimited guests and events.
const unlimitedProductId = 'unlimited_499';

/// True once this device holds the purchase (Play entitlement, no server). Tests override this.
final iapProvider = Provider<InAppPurchase>((ref) => InAppPurchase.instance);

final unlockedProvider = StreamProvider<bool>((ref) async* {
  yield false;
  if (kIsWeb) return;
  final InAppPurchase iap;
  try {
    iap = ref.read(iapProvider);
    if (!await iap.isAvailable()) return;
  } catch (_) {
    return;
  }
  // Buffer everything the broadcast stream emits from now on, then restore: the restored
  // purchase is emitted once, inside restorePurchases(), so it must land in the buffer.
  final buffer = StreamController<List<PurchaseDetails>>();
  final sub = iap.purchaseStream.listen(buffer.add, onError: (_) {});
  ref.onDispose(() {
    sub.cancel();
    buffer.close();
  });
  try {
    await iap.restorePurchases();
  } catch (_) {}
  await for (final list in buffer.stream) {
    for (final p in list) {
      if (p.pendingCompletePurchase) await iap.completePurchase(p);
    }
    if (list.any((p) => p.productID == unlimitedProductId && (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored))) {
      yield true;
    }
  }
});

/// Opens the Play purchase sheet. Returns an error message, or null when the sheet opened.
final buyUnlimitedProvider = Provider<Future<String?> Function()>((ref) => () async {
      try {
        final r = await ref.read(iapProvider).queryProductDetails({unlimitedProductId});
        if (r.productDetails.isEmpty) return 'The purchase is not available right now. Try again later.';
        await ref.read(iapProvider).buyNonConsumable(purchaseParam: PurchaseParam(productDetails: r.productDetails.first));
        return null;
      } catch (_) {
        return 'The purchase is not available right now. Try again later.';
      }
    });
