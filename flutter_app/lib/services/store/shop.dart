import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';

/// The store the app was installed from, as far as the one purchase needs it. Tests stand in for it.
abstract interface class Shop {
  /// What the store reports about purchases: new, pending, restored or failed ones.
  Stream<List<PurchaseDetails>> get purchases;

  /// The product as the store sells it (with its price in the player's currency); null when the store cannot be
  /// reached or does not know it.
  Future<ProductDetails?> product(String id);

  /// Opens the store's payment sheet; false when it could not be opened. What comes of it arrives on [purchases].
  Future<bool> buy(ProductDetails product);

  /// Asks for earlier purchases; they arrive on [purchases].
  Future<void> restore();

  /// Tells the store the purchase arrived; throws when the store did not take it. Google takes back a purchase that
  /// is never confirmed.
  Future<void> complete(PurchaseDetails purchase);
}

/// Google Play reports every purchase it restores as "restored", also one that is not paid yet. Such a one is waiting.
PurchaseDetails asPaid(PurchaseDetails purchase) {
  if (purchase is GooglePlayPurchaseDetails && purchase.billingClientPurchase.purchaseState != PurchaseStateWrapper.purchased) {
    purchase
      ..status = PurchaseStatus.pending
      // Nothing to confirm before the money is there.
      ..pendingCompletePurchase = false;
  }
  return purchase;
}

/// Google Play and the App Store, through the official plugin.
final class PlatformShop implements Shop {
  InAppPurchase get _store => InAppPurchase.instance;

  @override
  Stream<List<PurchaseDetails>> get purchases => _store.purchaseStream.map((all) => [for (final p in all) asPaid(p)]);

  @override
  Future<ProductDetails?> product(String id) async {
    if (!await _store.isAvailable()) return null;
    final response = await _store.queryProductDetails({id});
    return response.productDetails.where((p) => p.id == id).firstOrNull;
  }

  @override
  Future<bool> buy(ProductDetails product) => _store.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));

  @override
  Future<void> restore() => _store.restorePurchases();

  @override
  Future<void> complete(PurchaseDetails purchase) async {
    final platform = InAppPurchasePlatform.instance;
    if (platform is! InAppPurchaseAndroidPlatform) return _store.completePurchase(purchase);
    // Google answers with a code instead of throwing.
    final answer = await platform.completePurchase(purchase);
    if (answer.responseCode != BillingResponse.ok) throw StateError('not confirmed: ${answer.responseCode}');
  }
}
