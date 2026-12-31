import 'dart:math' as math;

import '../models/khata_account.dart';
import '../models/khata_transaction.dart';

/// Calculated summary snapshot for one customer's Khata ("Digital Panna").
class KhataSummary {
  final double totalDiya; // Total Principal given (Mool)
  final double accruedInterest; // Auto-calculated Byaj up to today
  final double totalJama; // Total Received (MILA + BYAJ_JAMA)
  final double totalByajJama; // Subset of Jama marked as interest
  final double remainingBalance; // Total Baki = max(0, Diya + Byaj - Jama)
  final int elapsedDays; // Days since start date
  final int daysSinceLastPayment; // Used to sort longest pending accounts

  const KhataSummary({
    required this.totalDiya,
    required this.accruedInterest,
    required this.totalJama,
    required this.totalByajJama,
    required this.remainingBalance,
    required this.elapsedDays,
    required this.daysSinceLastPayment,
  });
}

/// Pro-rata simple interest calculator tailored for Indian personal lending.
///
/// Convention:
/// - `monthly_percent`: e.g. 2.0 means ₹2 sekda/month (2% per 30 days).
/// - `fixed`: e.g. 500 means ₹500 fixed per 30-day month.
/// - `none`: Bina Byaj (0% interest).
class InterestCalculator {
  InterestCalculator._();

  static const double _daysPerMonth = 30.0;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Compute complete financial summary for an account and its transactions.
  static KhataSummary calculate({
    required KhataAccount account,
    required List<KhataTransaction> transactions,
    DateTime? asOfDate,
  }) {
    final today = _dateOnly(asOfDate ?? DateTime.now());
    final start = _dateOnly(account.startDate);
    final elapsedDays = math.max(0, today.difference(start).inDays);

    // Filter out cancelled entries so soft-deletes immediately recalculate.
    final activeTx = transactions.where((t) => !t.isCancelled).toList()
      ..sort((a, b) {
        final cmp = _dateOnly(a.entryDate).compareTo(_dateOnly(b.entryDate));
        if (cmp != 0) return cmp;
        return a.updatedAt.compareTo(b.updatedAt);
      });

    double totalDiya = 0;
    double totalMila = 0;
    double totalByajJama = 0;
    DateTime? lastPaymentDate;

    for (final tx in activeTx) {
      if (tx.isDiya) {
        totalDiya += tx.amount;
      } else if (tx.isMila) {
        totalMila += tx.amount;
        final d = _dateOnly(tx.entryDate);
        if (lastPaymentDate == null || d.isAfter(lastPaymentDate)) {
          lastPaymentDate = d;
        }
      } else if (tx.isByajJama) {
        totalByajJama += tx.amount;
        final d = _dateOnly(tx.entryDate);
        if (lastPaymentDate == null || d.isAfter(lastPaymentDate)) {
          lastPaymentDate = d;
        }
      }
    }

    // Fallback if an account was seeded directly in DB without an opening DIYA row
    final hasAnyDiyaRow = activeTx.any((t) => t.isDiya);
    if (!hasAnyDiyaRow && account.principalAmount > 0) {
      totalDiya = account.principalAmount;
    }

    final totalJama = totalMila + totalByajJama;
    final accruedInterest = _calculateAccruedInterest(
      account: account,
      activeTx: activeTx,
      hasAnyDiyaRow: hasAnyDiyaRow,
      today: today,
    );

    final rawBalance = (totalDiya + accruedInterest) - totalJama;
    final remainingBalance = rawBalance > 0 ? rawBalance : 0.0;

    final pendingRef = lastPaymentDate ?? start;
    final daysSinceLastPayment = math.max(0, today.difference(pendingRef).inDays);

    return KhataSummary(
      totalDiya: _round2(totalDiya),
      accruedInterest: _round2(accruedInterest),
      totalJama: _round2(totalJama),
      totalByajJama: _round2(totalByajJama),
      remainingBalance: _round2(remainingBalance),
      elapsedDays: elapsedDays,
      daysSinceLastPayment: daysSinceLastPayment,
    );
  }

  /// Segment-by-segment daily pro-rata simple interest.
  static double _calculateAccruedInterest({
    required KhataAccount account,
    required List<KhataTransaction> activeTx,
    required bool hasAnyDiyaRow,
    required DateTime today,
  }) {
    if (account.interestType == 'none' || account.interestRate <= 0) {
      return 0.0;
    }

    final start = _dateOnly(account.startDate);

    // Fixed monthly interest: pro-rata across elapsed days since start_date.
    if (account.interestType == 'fixed') {
      final days = math.max(0, today.difference(start).inDays);
      return (days / _daysPerMonth) * account.interestRate;
    }

    // Monthly percentage ("sekda"): compute day-accurate simple interest on
    // the running net principal across every DIYA / MILA event date.
    final dailyRate = (account.interestRate / 100.0) / _daysPerMonth;
    double runningPrincipal = hasAnyDiyaRow ? 0.0 : account.principalAmount;
    DateTime cursor = start;
    double totalInterest = 0.0;

    for (final tx in activeTx) {
      if (tx.isByajJama) continue; // Interest payment does not reduce principal

      final txDate = _dateOnly(tx.entryDate);
      if (txDate.isAfter(today)) break;

      if (txDate.isAfter(cursor) && runningPrincipal > 0) {
        final days = txDate.difference(cursor).inDays;
        totalInterest += runningPrincipal * dailyRate * days;
        cursor = txDate;
      }

      if (tx.isDiya) {
        runningPrincipal += tx.amount;
      } else if (tx.isMila) {
        runningPrincipal = math.max(0.0, runningPrincipal - tx.amount);
      }

      if (txDate.isBefore(cursor)) {
        // Backdated entry already covered above
      } else {
        cursor = txDate;
      }
    }

    // Final stretch from last transaction date up to today
    if (today.isAfter(cursor) && runningPrincipal > 0) {
      final days = today.difference(cursor).inDays;
      totalInterest += runningPrincipal * dailyRate * days;
    }

    return totalInterest;
  }

  static double _round2(double v) => (v * 100).roundToDouble() / 100;
}
