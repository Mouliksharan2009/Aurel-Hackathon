import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

class BillingService {
  BillingService({
    this.productIds = const ['aurel_plus_monthly', 'aurel_plus_yearly'],
  });

  List<String> productIds;
  final InAppPurchase _iap = InAppPurchase.instance;

  Stream<List<PurchaseDetails>> get purchaseStream => _iap.purchaseStream;

  Future<bool> isAvailable() => _iap.isAvailable();

  Future<List<ProductDetails>> loadProducts() async {
    final response = await _iap.queryProductDetails(productIds.toSet());
    if (response.error != null) {
      throw BillingException(response.error!.message);
    }
    return response.productDetails;
  }

  Future<void> buy(ProductDetails product) async {
    final added = await _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: product),
    );
    if (!added) {
      throw const BillingException('Google Play did not start the purchase flow.');
    }
  }

  Future<void> restore() async {
    await _iap.restorePurchases();
  }

  Future<void> complete(PurchaseDetails purchase) async {
    if (!purchase.pendingCompletePurchase) return;
    try {
      await _iap.completePurchase(purchase);
    } catch (_) {
      // The backend already acknowledged the subscription. Some billing
      // clients reject a second acknowledgement; the entitlement is still
      // valid and the next restore will verify it again.
    }
  }
}

class BillingException implements Exception {
  const BillingException(this.message);
  final String message;

  @override
  String toString() => message;
}
