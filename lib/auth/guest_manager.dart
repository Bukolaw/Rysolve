import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GuestManager extends ChangeNotifier {
  static const String _guestKey = 'rysolve_guest_access';
  static const String _guestIdKey = 'rysolve_guest_id';

  bool _isGuest = false;
  bool _isInitialized = false;
  String? _guestId;

  bool get isGuest => _isGuest;
  bool get isInitialized => _isInitialized;
  String? get guestId => _guestId;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();

    _isGuest = prefs.getBool(_guestKey) ?? false;
    _guestId = prefs.getString(_guestIdKey);

    // Keep a stable local identity even when the current session is signed in.
    // Existing unowned local records are assigned to this identity during migration.
    if (_guestId == null || _guestId!.isEmpty) {
      _guestId = _generateGuestId();
      await prefs.setString(_guestIdKey, _guestId!);
    }

    _isInitialized = true;
    notifyListeners();
  }

  String _generateGuestId() {
    final random = Random.secure();

    final bytes = List<int>.generate(
      16,
      (_) => random.nextInt(256),
    );

    // Set UUID version 4 and variant bits.
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    final hex =
        bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  Future<void> continueAsGuest() async {
    final prefs = await SharedPreferences.getInstance();

    _guestId ??= _generateGuestId();

    await prefs.setString(_guestIdKey, _guestId!);
    await prefs.setBool(_guestKey, true);

    _isGuest = true;
    notifyListeners();
  }

  Future<void> clearGuestAccess() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_guestKey);

    // Deliberately retain the guest ID and its associated data.
    _isGuest = false;
    notifyListeners();
  }
}
