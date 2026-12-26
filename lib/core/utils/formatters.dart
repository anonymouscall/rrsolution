import 'package:intl/intl.dart';

class Formatters {
  const Formatters._();

  static final NumberFormat _inrWholeFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _inrDecimalFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  /// Formats [amount] in Indian Rupees (`₹`) using Indian digit grouping.
  static String inr(num amount) {
    final isNegative = amount < 0;
    final absAmount = amount.abs();
    final isWhole = (absAmount - absAmount.roundToDouble()).abs() < 0.005;
    final formatted = isWhole
        ? _inrWholeFormat.format(absAmount.round())
        : _inrDecimalFormat.format(absAmount);
    return isNegative ? '-$formatted' : formatted;
  }

  /// Normalizes an Indian mobile input (`+91`, `0`, spaces, hyphens) to 10 digits when valid.
  static String normalizeTenDigitPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) {
      return digits;
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      return digits.substring(1);
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    return digits;
  }

  /// Returns `true` if [phone] normalizes to a valid 10-digit Indian mobile starting with `6-9`.
  static bool isValidIndianPhone(String phone) {
    final normalized = normalizeTenDigitPhone(phone);
    return RegExp(r'^[6-9]\d{9}$').hasMatch(normalized);
  }

  /// Returns `true` if [pincode] is a valid 6-digit Indian PIN code.
  static bool isValidPincode(String pincode) {
    return RegExp(r'^\d{6}$').hasMatch(pincode.trim());
  }

  /// Returns `true` if [utr] is a valid 12-digit numeric UPI UTR reference.
  static bool isValidUtr(String utr) {
    return RegExp(r'^\d{12}$').hasMatch(utr.trim());
  }

  /// Compares semantic versions (ignoring `+build` and `-pre` suffixes).
  /// Returns `true` when [current] is strictly lower than [minSupported].
  static bool isVersionLower(String current, String minSupported) {
    final minParts = _parseSemver(minSupported);
    if (minParts == null) {
      return false;
    }
    final currentParts = _parseSemver(current);
    if (currentParts == null) {
      return false;
    }
    for (var i = 0; i < 3; i++) {
      if (currentParts[i] < minParts[i]) {
        return true;
      }
      if (currentParts[i] > minParts[i]) {
        return false;
      }
    }
    return false;
  }

  static List<int>? _parseSemver(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final withoutBuild = trimmed.split('+').first.split('-').first;
    final segments = withoutBuild.split('.');
    if (segments.isEmpty) {
      return null;
    }
    final result = <int>[0, 0, 0];
    for (var i = 0; i < 3 && i < segments.length; i++) {
      final parsed = int.tryParse(segments[i].trim());
      if (parsed == null || parsed < 0) {
        return null;
      }
      result[i] = parsed;
    }
    return result;
  }

  /// Returns `true` if [now] falls within `[openTime, closeTime)`.
  /// Supports both 24-hour (`"10:00"`, `"20:00"`) and 12-hour (`"10:00 AM"`, `"8:00 PM"`) strings.
  static bool isWithinShopHours(
    DateTime now,
    String openTime,
    String closeTime,
  ) {
    final openMinutes = _parseMinutesOfDay(openTime);
    final closeMinutes = _parseMinutesOfDay(closeTime);
    if (openMinutes == null || closeMinutes == null) {
      return false;
    }
    final nowMinutes = now.hour * 60 + now.minute;
    if (openMinutes <= closeMinutes) {
      return nowMinutes >= openMinutes && nowMinutes < closeMinutes;
    }
    return nowMinutes >= openMinutes || nowMinutes < closeMinutes;
  }

  static int? _parseMinutesOfDay(String raw) {
    final cleaned = raw.trim().toUpperCase();
    final match = RegExp(
      r'^(\d{1,2})(?::(\d{2}))?\s*(AM|PM)?$',
    ).firstMatch(cleaned);
    if (match == null) {
      return null;
    }
    var hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2) ?? '0') ?? 0;
    final period = match.group(3);
    if (hour == null || minute < 0 || minute > 59) {
      return null;
    }
    if (period != null) {
      if (hour < 1 || hour > 12) {
        return null;
      }
      if (period == 'AM') {
        hour = hour == 12 ? 0 : hour;
      } else {
        hour = hour == 12 ? 12 : hour + 12;
      }
    } else if (hour < 0 || hour > 23) {
      return null;
    }
    return hour * 60 + minute;
  }
}
