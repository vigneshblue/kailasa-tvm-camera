import 'package:shared_preferences/shared_preferences.dart';

import 'license_key.dart';

const validFor = Duration(days: 30);

/// A key must be entered this soon after it is made.
const enterWithin = Duration(hours: 48);

/// How far a clock may be out before it counts as changed.
const clockTolerance = Duration(minutes: 10);

enum LicenseState { none, active, expired, clockWrong }

class LicenseStatus {
  const LicenseStatus(this.state, [this.expires]);

  final LicenseState state;
  final DateTime? expires;

  bool get isActive => state == LicenseState.active;
}

class License {
  License({required this.secret, this.clock = DateTime.now});

  final String secret;
  final DateTime Function() clock;

  static const _issuedKey = 'license_issued';
  static const _seenKey = 'license_seen';

  Future<LicenseStatus> check() async {
    final prefs = await SharedPreferences.getInstance();
    final issuedMs = prefs.getInt(_issuedKey);
    if (issuedMs == null) return const LicenseStatus(LicenseState.none);
    final issued = DateTime.fromMillisecondsSinceEpoch(issuedMs);
    final expires = issued.add(validFor);
    final now = clock();

    // The latest time seen only moves forward, so a clock set back shows up.
    final seen = DateTime.fromMillisecondsSinceEpoch(
      prefs.getInt(_seenKey) ?? issuedMs,
    );
    if (now.isBefore(seen.subtract(clockTolerance)) ||
        now.isBefore(issued.subtract(clockTolerance))) {
      return LicenseStatus(LicenseState.clockWrong, expires);
    }
    if (now.isAfter(seen)) {
      await prefs.setInt(_seenKey, now.millisecondsSinceEpoch);
    }
    return LicenseStatus(
      now.isBefore(expires) ? LicenseState.active : LicenseState.expired,
      expires,
    );
  }

  /// Returns null on success, otherwise why the key was refused.
  Future<String?> activate(String phoneCode, String key) async {
    final issued = readKey(secret, phoneCode, key);
    if (issued == null) return 'This is not a key for this phone.';
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_issuedKey);
    if (current != null && issued.millisecondsSinceEpoch <= current) {
      return 'This key was already used. Ask for a new one.';
    }
    final now = clock();
    final age = now.difference(issued);
    if (age > enterWithin) {
      return 'This key is more than 48 hours old. Ask for a new one.';
    }
    if (age < -clockTolerance) return 'Check the date and time on this phone.';
    await prefs.setInt(_issuedKey, issued.millisecondsSinceEpoch);
    // A newer key also clears an earlier wrong clock.
    await prefs.setInt(_seenKey, now.millisecondsSinceEpoch);
    return null;
  }
}
