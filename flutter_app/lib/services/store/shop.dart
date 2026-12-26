import 'package:in_app_purchase/in_app_purchase.dart';

/// The store the app was installed from, as far as the one purchase needs it. Tests stand in for it.
abstract interface class Shop {
  /// What the store reports about purchases: new, pending, restored or failed ones. An empty list after [restore]
  /// means there is nothing to restore.
  Stream<List<PurchaseDetails>> get purchases;

  /// The product as the store sells it (with its price in the player's currency); null when the store cannot be
  /// reached or does not know it.
  Future<ProductDetails?> product(String id);

  /// Opens the store's payment sheet; what comes of it arrives on [purchases].
  Future<void> buy(ProductDetails product);

  Future<void> restore();

  /// Tells the store the purchase arrived. Google takes back a purchase that is never confirmed.
  Future<void> complete(PurchaseDetails purchase);
}

/// Google Play and the App Store, through the official plugin.
final class PlatformShop implements Shop {
  InAppPurchase get _store => InAppPurchase.instance;

  @override
  Stream<List<PurchaseDetails>> get purchases => _store.purchaseStream;

  @override
  Future<ProductDetails?> product(String id) async {
    if (!await _store.isAvailable()) return null;
    final response = await _store.queryProductDetails({id});
    return response.productDetails.where((p) => p.id == id).firstOrNull;
  }

  @override
  Future<void> buy(ProductDetails product) async =>
      _store.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));

  @override
  Future<void> restore() => _store.restorePurchases();

  @override
  Future<void> complete(PurchaseDetails purchase) => _store.completePurchase(purchase);
}
