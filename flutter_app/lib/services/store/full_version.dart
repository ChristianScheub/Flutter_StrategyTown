import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'access.dart';
import 'shop.dart';

/// Only the builds for the stores sell anything (`--dart-define=STORE_BUILD=true`). The web version and the test APK
/// are wholly free and say nothing of a purchase.
const bool sellsFullVersion = bool.fromEnvironment('STORE_BUILD') && !kIsWeb;

/// The one product, as it is named in Play Console and App Store Connect.
const String fullVersionProduct = 'full_version';

/// What the purchase is doing just now.
enum PurchaseStep { idle, working, pending, failed, unreachable, nothingToRestore, thanks }

final class FullVersionState {
  const FullVersionState({required this.sells, required this.owned, this.price, this.step = PurchaseStep.idle});

  /// Whether this build sells the full version at all.
  final bool sells;
  final bool owned;

  /// The price as the store gives it; null until the store has answered.
  final String? price;
  final PurchaseStep step;

  Access get access => Access(full: !sells || owned);

  FullVersionState copyWith({bool? owned, String? price, PurchaseStep? step}) => FullVersionState(
      sells: sells, owned: owned ?? this.owned, price: price ?? this.price, step: step ?? this.step);
}

/// Buys, restores and remembers the full version. What was bought once stays open without a network.
///
/// Screens ask [access] what is open and listen to [instance] to follow a purchase. Nothing is sold unless the app's
/// start puts a selling one there ([startStore]), so tests and every other build are unlocked.
class FullVersion extends ValueNotifier<FullVersionState> {
  FullVersion({required bool sells, Shop? shop, this.restoreWait = const Duration(seconds: 10)})
      : _shop = sells ? shop ?? PlatformShop() : null,
        super(FullVersionState(sells: sells, owned: false));

  static FullVersion instance = FullVersion(sells: false);
  static Access get access => instance.value.access;

  /// The app's start: a store build remembers its purchase before the first screen asks what is open.
  static Future<void> startStore() async {
    if (!sellsFullVersion) return;
    instance = FullVersion(sells: true);
    await instance.start();
  }

  static const _ownedKey = 'full_version_owned';

  final Shop? _shop;
  final Duration restoreWait;
  StreamSubscription<List<PurchaseDetails>>? _listening;
  ProductDetails? _product;
  Future<void>? _restoring;
  Completer<void>? _answered;
  bool _disposed = false;

  /// Reads what is already known and starts listening to the store; call once when the app starts, before the first
  /// screen asks what is open.
  Future<void> start() async {
    final shop = _shop;
    if (shop == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    value = value.copyWith(owned: prefs.getBool(_ownedKey) ?? false);
    _listening = shop.purchases.listen(_arrived, onError: (Object e) => _failed(e));
    // The price is asked for without making the start wait for the store.
    unawaited(loadPrice());
    // On Android every start asks: a new install finds its purchase, and one that could not be confirmed yet is
    // confirmed now. On iOS this is left to "Restore purchase" (asking unbidden has not been tried on a device).
    if (defaultTargetPlatform == TargetPlatform.android) unawaited(restore(quiet: true));
  }

  /// Asks the store for the product; also the "try again" after it could not be reached.
  Future<void> loadPrice() async {
    final shop = _shop;
    if (shop == null) return;
    try {
      _product = await shop.product(fullVersionProduct);
    } catch (e) {
      debugPrint('The store could not be asked: $e');
      _product = null;
    }
    if (_disposed) return;
    final product = _product;
    if (product == null) {
      if (!value.owned) value = value.copyWith(step: PurchaseStep.unreachable);
    } else {
      value = value.copyWith(price: product.price, step: value.step == PurchaseStep.unreachable ? PurchaseStep.idle : value.step);
    }
  }

  Future<void> buy() async {
    final shop = _shop, product = _product;
    if (shop == null || value.owned || value.step == PurchaseStep.working) return;
    if (product == null) return loadPrice();
    value = value.copyWith(step: PurchaseStep.working);
    try {
      if (await shop.buy(product)) return;
      debugPrint('The store did not open the payment');
    } catch (e) {
      debugPrint('The purchase could not be started: $e');
    }
    // Bought before on this store account: the store refuses a second purchase, restoring brings it back.
    await restore();
    if (!_disposed && !value.owned && value.step != PurchaseStep.pending) value = value.copyWith(step: PurchaseStep.failed);
  }

  /// [quiet]: nobody asked, so only a purchase that is found shows.
  Future<void> restore({bool quiet = false}) async {
    if (_shop == null) return;
    if (!quiet) value = value.copyWith(step: PurchaseStep.working);
    // One question to the store at a time: a tap while the start still asks waits for that answer.
    final asking = _restoring ??= _askForPurchases().whenComplete(() => _restoring = null);
    try {
      await asking;
      if (!quiet && !_disposed && !value.owned && value.step == PurchaseStep.working) {
        value = value.copyWith(step: PurchaseStep.nothingToRestore);
      }
    } catch (e) {
      if (quiet) {
        debugPrint('No earlier purchase could be asked for: $e');
      } else {
        _failed(e);
      }
    }
  }

  Future<void> _askForPurchases() async {
    final answered = _answered = Completer<void>();
    await _shop!.restore().timeout(restoreWait);
    await answered.future.timeout(restoreWait, onTimeout: () {});
  }

  /// The window that showed the step was closed: the next one starts fresh.
  void dismiss() {
    if (value.step != PurchaseStep.working && value.step != PurchaseStep.pending) value = value.copyWith(step: PurchaseStep.idle);
  }

  Future<void> _arrived(List<PurchaseDetails> purchases) async {
    var lost = false;
    for (final purchase in purchases) {
      // Google Play names no product when a payment is cancelled or fails: while one is running, it is ours.
      final unnamed = purchase.productID.isEmpty && value.step == PurchaseStep.working;
      var stored = true;
      if (purchase.productID == fullVersionProduct || unnamed) {
        switch (purchase.status) {
          case PurchaseStatus.purchased || PurchaseStatus.restored:
            if (unnamed) {
              if (!_disposed) value = value.copyWith(step: PurchaseStep.idle);
            } else {
              stored = await _own();
            }
          case PurchaseStatus.pending:
            if (!_disposed && !value.owned) value = value.copyWith(step: PurchaseStep.pending);
          case PurchaseStatus.error:
            _failed(purchase.error);
            // "Already owned" arrives as an error too.
            lost = true;
          case PurchaseStatus.canceled:
            if (!_disposed) value = value.copyWith(step: PurchaseStep.idle);
        }
      }
      // Confirmed after the unlock is stored: if the app dies in between, the next start restores and confirms it.
      if (stored && purchase.pendingCompletePurchase) {
        try {
          await _shop!.complete(purchase);
        } catch (e) {
          debugPrint('The purchase could not be confirmed yet: $e');
        }
      }
    }
    final answered = _answered;
    if (answered != null && !answered.isCompleted) answered.complete();
    if (lost) unawaited(restore(quiet: true));
  }

  /// Unlocks, also when the device cannot store it: the player has paid. False then, and the purchase is left
  /// unconfirmed, so that the store reports it again.
  Future<bool> _own() async {
    // Found again at a later start: nothing new to say.
    if (value.owned) return true;
    var stored = false;
    try {
      stored = await (await SharedPreferences.getInstance()).setBool(_ownedKey, true);
    } catch (e) {
      debugPrint('The full version could not be stored: $e');
    }
    if (!_disposed) value = value.copyWith(owned: true, step: PurchaseStep.thanks);
    return stored;
  }

  void _failed(Object? error) {
    debugPrint('The purchase failed: $error');
    if (!_disposed && !value.owned) value = value.copyWith(step: PurchaseStep.failed);
  }

  @override
  void dispose() {
    _disposed = true;
    _listening?.cancel();
    super.dispose();
  }
}
