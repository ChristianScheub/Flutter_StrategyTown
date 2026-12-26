import 'dart:async';

import 'package:flutter_city_frontend/services/store/full_version.dart';
import 'package:flutter_city_frontend/services/store/shop.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// A store that answers what the test tells it to.
final class FakeShop implements Shop {
  final _stream = StreamController<List<PurchaseDetails>>.broadcast(sync: true);
  bool reachable = true, refuses = false, confirmFails = false;
  final List<PurchaseDetails> earlier = [];
  final List<PurchaseDetails> confirmed = [];
  int payments = 0;

  /// What the store reports by itself once a payment is started; null: nothing, the test reports.
  PurchaseStatus? later;

  void report(List<PurchaseDetails> purchases) => _stream.add(purchases);

  @override
  Stream<List<PurchaseDetails>> get purchases => _stream.stream;
  @override
  Future<ProductDetails?> product(String id) async => reachable
      ? ProductDetails(id: id, title: 'Full version', description: '', price: '2,99 €', rawPrice: 2.99, currencyCode: 'EUR')
      : null;
  @override
  Future<bool> buy(ProductDetails product) async {
    // As Google Play refuses a second purchase: the sheet does not open, nothing is thrown.
    if (refuses) return false;
    payments++;
    if (later case final status?) {
      report([
        PurchaseDetails(
            productID: product.id,
            verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: 'test'),
            transactionDate: null,
            status: status)
      ]);
    }
    return true;
  }

  @override
  Future<void> restore() async {
    await null; // the real stores answer later, never while the app is still handling an earlier answer
    report(earlier);
  }
  @override
  Future<void> complete(PurchaseDetails purchase) async {
    if (confirmFails) throw StateError('no network');
    confirmed.add(purchase);
  }
}

/// Makes this a store build that has not bought, until [unlockFullVersion].
Future<FakeShop> lockFullVersion({FakeShop? given}) async {
  final shop = given ?? FakeShop();
  FullVersion.instance = FullVersion(sells: true, shop: shop);
  await FullVersion.instance.start();
  return shop;
}

void unlockFullVersion() => FullVersion.instance = FullVersion(sells: false);
