import 'dart:math' as math;

/// Interest / Return configuration modes for the Math Expert Engine.
enum InterestMode {
  totalReturn, // e.g., Give ₹50,000, take back ₹55,000 total
  flatPercent, // e.g., 10% total flat interest on principal
  none, // 0% interest
}

/// One auto-generated installment inside the live schedule preview.
class PlannedInstallment {
  final int emiNumber;
  final DateTime dueDate;
  final double expectedAmount;

  const PlannedInstallment({
    required this.emiNumber,
    required this.dueDate,
    required this.expectedAmount,
  });
}

/// Complete zero-manual-math breakdown produced by [MathExpert.calculateLoan].
class LoanMathPlan {
  final double principalAmount;
  final double fileCharge;
  final String fileChargeMode; // 'deducted' | 'separate'
  final double netDisbursed; // Cash handed to customer
  final double interestAmount;
  final double totalRepayable; // Principal + Interest
  final String frequency; // 'weekly' | 'daily' | 'monthly'
  final int totalInstallments;
  final double baseEmiAmount; // Regular EMI (first N-1 kists)
  final double finalEmiAmount; // Adjusted last kist so sum == exact totalRepayable
  final double totalNetProfit; // File Charge + Total Interest
  final List<PlannedInstallment> schedule;

  const LoanMathPlan({
    required this.principalAmount,
    required this.fileCharge,
    required this.fileChargeMode,
    required this.netDisbursed,
    required this.interestAmount,
    required this.totalRepayable,
    required this.frequency,
    required this.totalInstallments,
    required this.baseEmiAmount,
    required this.finalEmiAmount,
    required this.totalNetProfit,
    required this.schedule,
  });

  bool get hasRoundingAdjustment =>
      (finalEmiAmount - baseEmiAmount).abs() >= 0.01;
}

/// Dedicated FinTech Math Expert Engine — ZERO manual calculation for Papa.
///
/// Guarantees:
/// 1. Exact sum of all generated EMIs == `totalRepayable` (final EMI absorbs rounding).
/// 2. Handles both `deducted` and `separate` File Charge (in ₹ or %).
/// 3. Clean calendar-accurate schedule generation for Daily / Weekly / Monthly.
class MathExpert {
  MathExpert._();

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Add one installment period cleanly (handles month-end dates like 31 Jan -> 28 Feb).
  static DateTime addInterval(DateTime base, String frequency, int steps) {
    final start = _dateOnly(base);
    switch (frequency) {
      case 'daily':
        return start.add(Duration(days: steps));
      case 'monthly':
        final targetMonthTotal = (start.year * 12 + start.month - 1) + steps;
        final year = targetMonthTotal ~/ 12;
        final month = (targetMonthTotal % 12) + 1;
        final lastDayOfMonth = DateTime(year, month + 1, 0).day;
        final day = math.min(start.day, lastDayOfMonth);
        return DateTime(year, month, day);
      case 'weekly':
      default:
        return start.add(Duration(days: 7 * steps));
    }
  }

  /// Calculate full loan breakdown, rounding-safe EMI, and exact due-date schedule.
  static LoanMathPlan calculateLoan({
    required double principalAmount,
    required int totalInstallments,
    required String frequency, // 'weekly' | 'daily' | 'monthly'
    required InterestMode interestMode,
    required double interestValue,
    required double fileChargeValue,
    required bool fileChargeIsPercent,
    required String fileChargeMode, // 'deducted' | 'separate'
    required DateTime startDate,
    DateTime? firstDueDate,
  }) {
    final safePrincipal = principalAmount < 0 ? 0.0 : principalAmount;
    final safeCount = totalInstallments < 1 ? 1 : totalInstallments;

    // 1. File charge (₹ or %)
    double fileCharge = 0.0;
    if (fileChargeValue > 0 && safePrincipal > 0) {
      fileCharge = fileChargeIsPercent
          ? (safePrincipal * fileChargeValue / 100.0)
          : fileChargeValue;
    }
    fileCharge = _round2(fileCharge);

    // 2. Net Cash handed to customer
    final netDisbursed = fileChargeMode == 'deducted'
        ? math.max(0.0, _round2(safePrincipal - fileCharge))
        : _round2(safePrincipal);

    // 3. Interest & Total Repayable
    double interestAmount = 0.0;
    if (safePrincipal > 0) {
      switch (interestMode) {
        case InterestMode.totalReturn:
          // User enters total return (e.g., 55000 on 50000 -> 5000 interest)
          interestAmount = math.max(0.0, interestValue - safePrincipal);
          break;
        case InterestMode.flatPercent:
          // Flat % total interest on principal (e.g., 10% -> 5000 on 50000)
          interestAmount =
              math.max(0.0, safePrincipal * (interestValue / 100.0));
          break;
        case InterestMode.none:
          interestAmount = 0.0;
          break;
      }
    }
    interestAmount = _round2(interestAmount);
    final totalRepayable = _round2(safePrincipal + interestAmount);

    // 4. Exact EMI rounding: round base EMI to whole ₹ so it's easy to collect in cash;
    // final EMI adjusts by ±₹1–₹N so SUM(all EMIs) == EXACT totalRepayable.
    double baseEmi = 0.0;
    double finalEmi = 0.0;
    if (totalRepayable > 0) {
      if (safeCount == 1) {
        baseEmi = totalRepayable;
        finalEmi = totalRepayable;
      } else {
        baseEmi = (totalRepayable / safeCount).floorToDouble();
        // If rounding down leaves a big remainder, round to nearest ₹1 instead.
        final nearest = (totalRepayable / safeCount).roundToDouble();
        final remFloor = totalRepayable - baseEmi * (safeCount - 1);
        final remNearest = totalRepayable - nearest * (safeCount - 1);
        if (remNearest > 0 &&
            (remNearest - nearest).abs() <= (remFloor - baseEmi).abs()) {
          baseEmi = nearest;
          finalEmi = _round2(remNearest);
        } else {
          finalEmi = _round2(remFloor);
        }
      }
    }

    // 5. Generate exact schedule starting from first due date
    final firstDue = _dateOnly(
      firstDueDate ?? addInterval(startDate, frequency, 1),
    );
    final schedule = List<PlannedInstallment>.generate(safeCount, (index) {
      final isLast = index == safeCount - 1;
      return PlannedInstallment(
        emiNumber: index + 1,
        dueDate: addInterval(firstDue, frequency, index),
        expectedAmount: isLast ? finalEmi : baseEmi,
      );
    });

    final totalNetProfit = _round2(fileCharge + interestAmount);

    return LoanMathPlan(
      principalAmount: _round2(safePrincipal),
      fileCharge: fileCharge,
      fileChargeMode: fileChargeMode,
      netDisbursed: netDisbursed,
      interestAmount: interestAmount,
      totalRepayable: totalRepayable,
      frequency: frequency,
      totalInstallments: safeCount,
      baseEmiAmount: baseEmi,
      finalEmiAmount: finalEmi,
      totalNetProfit: totalNetProfit,
      schedule: schedule,
    );
  }

  /// Frequency display label in easy Hinglish.
  static String frequencyLabel(String frequency) {
    switch (frequency) {
      case 'daily':
        return 'Rozana (Daily)';
      case 'monthly':
        return 'Mahine (Monthly)';
      case 'weekly':
      default:
        return 'Hafta (Weekly)';
    }
  }

  /// Compact unit suffix for EMI display (e.g., `/ hafta`).
  static String frequencyUnit(String frequency) {
    switch (frequency) {
      case 'daily':
        return 'din';
      case 'monthly':
        return 'mahina';
      case 'weekly':
      default:
        return 'hafta';
    }
  }

  static double _round2(double v) => (v * 100).roundToDouble() / 100;
}
