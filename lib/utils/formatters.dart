import 'package:intl/intl.dart';

/// Indian currency and date formatting utilities.
class Formatters {
  Formatters._();

  static final NumberFormat _inrWhole = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _inrDecimal = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final DateFormat _displayDate = DateFormat('dd MMM yyyy');
  static final DateFormat _shortDate = DateFormat('dd MMM');
  static final DateFormat _isoDate = DateFormat('yyyy-MM-dd');

  /// Format amount in Indian grouping (e.g. ₹1,25,000).
  /// Shows decimals only when non-zero (unless [forceDecimals] is true).
  static String inr(num amount, {bool forceDecimals = false}) {
    final rounded = amount.roundToDouble();
    if (!forceDecimals && (amount - rounded).abs() < 0.01) {
      return _inrWhole.format(rounded);
    }
    return _inrDecimal.format(amount);
  }

  /// Format date for UI display (e.g. "31 Dec 2026").
  static String date(DateTime value) => _displayDate.format(value);

  /// Format compact date (e.g. "31 Dec").
  static String shortDate(DateTime value) => _shortDate.format(value);

  /// Format date for Supabase `date` column (`YYYY-MM-DD`).
  static String toIsoDate(DateTime value) => _isoDate.format(value);

  /// Parse Supabase `date` string safely.
  static DateTime parseDate(dynamic value) {
    if (value is DateTime) return value;
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    return DateTime.now();
  }

  /// Return up to 2 uppercase initials for customer avatar.
  static String initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  /// Human-readable Hinglish label for interest type + rate.
  static String interestLabel(String type, double rate) {
    switch (type) {
      case 'monthly_percent':
        final rateStr = rate % 1 == 0 ? rate.toInt().toString() : rate.toStringAsFixed(1);
        return '₹$rateStr sekda / mahina';
      case 'fixed':
        return '${inr(rate)} fix / mahina';
      case 'none':
      default:
        return 'Bina Byaj';
    }
  }
}
