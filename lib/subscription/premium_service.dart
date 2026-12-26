import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

class PremiumService {
  PremiumService._();
  static final PremiumService instance = PremiumService._();

  static const String entitlementId = 'rysolve_premium';
  static const String _iosKey = String.fromEnvironment('REVENUECAT_IOS_API_KEY');
  static const String _androidKey = String.fromEnvironment('REVENUECAT_ANDROID_API_KEY');
  bool _configured = false;
  bool _authListenerAttached = false;

  bool get isConfigured => _configured;

  Future<void> initialize() async {
    final key = Platform.isIOS ? _iosKey : (Platform.isAndroid ? _androidKey : '');
    if (key.isEmpty) return;
    if (!_configured) {
      await Purchases.setLogLevel(LogLevel.warn);
      await Purchases.configure(PurchasesConfiguration(key));
      _configured = true;
    }
    if (!_authListenerAttached) {
      _authListenerAttached = true;
      FirebaseAuth.instance.authStateChanges().listen((user) async {
        if (!_configured) return;
        if (user == null) {
          await Purchases.logOut();
        } else {
          await Purchases.logIn(user.uid);
          try { await assertPremiumOnServer(); } catch (_) { /* Retry when Premium features are opened. */ }
        }
      });
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      await Purchases.logIn(uid);
      try { await assertPremiumOnServer(); } catch (_) { /* Offline startup must remain usable. */ }
    }
  }

  Future<bool> isPremium() async {
    if (!_configured) return false;
    try {
      final info = await Purchases.getCustomerInfo();
      return info.entitlements.active.containsKey(entitlementId);
    } catch (_) {
      return false;
    }
  }

  Future<Offerings> getOfferings() async {
    if (!_configured) throw StateError('RevenueCat API keys have not been configured.');
    return Purchases.getOfferings();
  }

Future<bool> purchase(Package package) async {
  if (!_configured) throw StateError('RevenueCat API keys have not been configured.');
  final result = await Purchases.purchase(PurchaseParams.package(package));
  final active = result.customerInfo.entitlements.active.containsKey(entitlementId);
  if (active) {
    await assertPremiumOnServer();
  }
  return active;
}

Future<bool> restore() async {
  if (!_configured) throw StateError('RevenueCat API keys have not been configured.');
  final info = await Purchases.restorePurchases();
  final active = info.entitlements.active.containsKey(entitlementId);
  if (active) {
    await assertPremiumOnServer();
  }
  return active;
}

  Future<void> assertPremiumOnServer() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in to use Rysolve Premium.');
    final result = await FirebaseFunctions.instanceFor(region: 'europe-west2')
        .httpsCallable('assertRysolvePremium').call();
    if ((result.data as Map)['isPremium'] != true) {
      throw StateError('Rysolve Premium is required for this feature.');
    }
  }

  Future<bool> getWeeklyEmailEnabled() async {
    final result = await FirebaseFunctions.instanceFor(region: 'europe-west2')
        .httpsCallable('getWeeklyReportEmailPreference').call();
    return (result.data as Map)['enabled'] != false;
  }

  Future<void> setWeeklyEmailEnabled(bool enabled) async {
    await FirebaseFunctions.instanceFor(region: 'europe-west2')
        .httpsCallable('setWeeklyReportEmailPreference')
        .call(<String, dynamic>{'enabled': enabled});
  }
}
