import 'package:flutter_city_frontend/services/store/full_version.dart';
import 'package:flutter_city_frontend/services/store/shop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'fake_shop.dart';

PurchaseDetails _purchase(PurchaseStatus status, {bool unconfirmed = false}) => PurchaseDetails(
    productID: fullVersionProduct,
    verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: 'test'),
    transactionDate: null,
    status: status)
  ..pendingCompletePurchase = unconfirmed;

Future<void> _settle() => Future<void>.delayed(Duration.zero);

Future<(FullVersion, FakeShop)> _started([FakeShop? given]) async {
  final shop = given ?? FakeShop();
  final version = FullVersion(sells: true, shop: shop, restoreWait: const Duration(milliseconds: 20));
  await version.start();
  await _settle();
  return (version, shop);
}

/// A device with no room left.
class _FullStorage extends InMemorySharedPreferencesStore {
  _FullStorage() : super.empty();

  @override
  Future<bool> setValue(String valueType, String key, Object value) => throw StateError('no space left');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a build that sells nothing has everything open and never touches a store', () async {
    final version = FullVersion(sells: false);
    await version.start();
    await version.buy();
    await version.restore();
    expect(version.value.access.full, isTrue);
    expect(version.value.step, PurchaseStep.idle);
  });

  test('buying unlocks, confirms the purchase and is remembered without the store', () async {
    final (version, shop) = await _started();
    expect(version.value.access.full, isFalse);
    expect(version.value.price, '2,99 €');
    await version.buy();
    expect(shop.payments, 1);
    final bought = _purchase(PurchaseStatus.purchased, unconfirmed: true);
    shop.report([bought]);
    await _settle();
    expect(version.value.access.full, isTrue);
    expect(version.value.step, PurchaseStep.thanks);
    expect(shop.confirmed, [bought]);

    final (offline, _) = await _started(FakeShop()..reachable = false);
    expect(offline.value.access.full, isTrue);
    expect(offline.value.step, PurchaseStep.idle, reason: 'the owner is not told about an unreachable store');
  });

  test('a waiting or cancelled payment unlocks nothing', () async {
    final (version, shop) = await _started();
    await version.buy();
    shop.report([_purchase(PurchaseStatus.pending)]);
    await _settle();
    expect(version.value.step, PurchaseStep.pending);
    expect(version.value.access.full, isFalse);
    shop.report([_purchase(PurchaseStatus.canceled, unconfirmed: true)]);
    await _settle();
    expect(version.value.step, PurchaseStep.idle);
    expect(version.value.access.full, isFalse);
    shop.report([_purchase(PurchaseStatus.error)]);
    await _settle();
    expect(version.value.step, PurchaseStep.failed);
    version.dismiss();
    expect(version.value.step, PurchaseStep.idle);
  });

  test('restoring brings an earlier purchase back, or says there is none', () async {
    final (version, shop) = await _started();
    await version.restore();
    expect(version.value.step, PurchaseStep.nothingToRestore);
    shop.earlier.add(_purchase(PurchaseStatus.restored));
    await version.restore();
    await _settle();
    expect(version.value.access.full, isTrue);
  });

  test('a purchase the store refuses because it exists already is restored', () async {
    final shop = FakeShop()
      ..refuses = true
      ..earlier.add(_purchase(PurchaseStatus.restored));
    final (version, _) = await _started(shop);
    await version.buy();
    await _settle();
    expect(version.value.access.full, isTrue);
  });

  /// What Google Play sends when the sheet is closed or the payment fails: no product is named.
  PurchaseDetails unnamed(PurchaseStatus status) => PurchaseDetails(
      productID: '',
      verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: 'test'),
      transactionDate: null,
      status: status);

  test('a cancelled or failed payment without a product ends the wait', () async {
    final (version, shop) = await _started();
    for (final (status, step) in [(PurchaseStatus.canceled, PurchaseStep.idle), (PurchaseStatus.error, PurchaseStep.failed)]) {
      await version.buy();
      expect(version.value.step, PurchaseStep.working);
      shop.report([unnamed(status)]);
      await _settle();
      expect(version.value.step, step);
      expect(version.value.access.full, isFalse);
    }
    await version.buy();
    expect(shop.payments, 3);
  });

  test('"already owned", said as an error, brings the purchase back', () async {
    final (version, shop) = await _started();
    await version.buy();
    shop.earlier.add(_purchase(PurchaseStatus.restored));
    shop.report([unnamed(PurchaseStatus.error)]);
    await _settle();
    await _settle();
    expect(version.value.access.full, isTrue);
  });

  test('a purchase Google Play restores before it is paid stays waiting', () async {
    PurchaseDetails restored(PurchaseStateWrapper state) => asPaid(GooglePlayPurchaseDetails(
        productID: fullVersionProduct,
        verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: 'test'),
        transactionDate: null,
        status: PurchaseStatus.restored,
        billingClientPurchase: PurchaseWrapper(
            orderId: '1',
            packageName: 'p',
            purchaseTime: 0,
            purchaseToken: 't',
            signature: 's',
            products: const [fullVersionProduct],
            isAutoRenewing: false,
            originalJson: '{}',
            isAcknowledged: false,
            purchaseState: state)));
    final (version, shop) = await _started();
    shop.earlier.add(restored(PurchaseStateWrapper.pending));
    await version.restore();
    await _settle();
    expect(version.value.access.full, isFalse);
    expect(version.value.step, PurchaseStep.pending);
    expect(shop.confirmed, isEmpty);
    shop.earlier
      ..clear()
      ..add(restored(PurchaseStateWrapper.purchased));
    await version.restore();
    await _settle();
    expect(version.value.access.full, isTrue);
    expect(shop.confirmed, hasLength(1));
  });

  test('a purchase that could not be confirmed is confirmed at the next start', () async {
    final (first, shop) = await _started(FakeShop()..confirmFails = true);
    await first.buy();
    shop.report([_purchase(PurchaseStatus.purchased, unconfirmed: true)]);
    await _settle();
    expect(first.value.access.full, isTrue);
    expect(shop.confirmed, isEmpty);
    shop
      ..confirmFails = false
      ..earlier.add(_purchase(PurchaseStatus.restored, unconfirmed: true));
    first.dispose(); // the app was closed
    await _started(shop);
    await _settle();
    expect(shop.confirmed, hasLength(1));
  });

  test('a purchase the device cannot store unlocks anyway and is left unconfirmed', () async {
    final (version, shop) = await _started();
    SharedPreferencesStorePlatform.instance = _FullStorage();
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await version.buy();
    shop.report([_purchase(PurchaseStatus.purchased, unconfirmed: true)]);
    await _settle();
    expect(version.value.access.full, isTrue);
    expect(shop.confirmed, isEmpty);
  });

  test('an unreachable store is said, and asking again finds it', () async {
    final (version, shop) = await _started(FakeShop()..reachable = false);
    expect(version.value.step, PurchaseStep.unreachable);
    await version.buy();
    expect(shop.payments, 0);
    shop.reachable = true;
    await version.loadPrice();
    expect(version.value.step, PurchaseStep.idle);
    expect(version.value.price, '2,99 €');
  });
}
