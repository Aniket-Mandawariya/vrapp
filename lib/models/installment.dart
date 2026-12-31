import '../utils/formatters.dart';

/// Represents a single EMI installment ("Kist") belonging to a [Loan].
class Installment {
  final String id;
  final String loanId;
  final int emiNumber;
  final DateTime dueDate;
  final double expectedAmount;
  final double paidAmount;
  final String status; // 'pending' | 'paid' | 'partial' | 'cancelled'
  final String? paymentMode; // 'CASH' | 'UPI'
  final DateTime? paidDate;
  final String? collectedBy;
  final String? note;
  final DateTime updatedAt;

  const Installment({
    required this.id,
    required this.loanId,
    required this.emiNumber,
    required this.dueDate,
    required this.expectedAmount,
    required this.paidAmount,
    required this.status,
    this.paymentMode,
    this.paidDate,
    this.collectedBy,
    this.note,
    required this.updatedAt,
  });

  bool get isPaid => status == 'paid';
  bool get isPartial => status == 'partial';
  bool get isPending => status == 'pending';
  bool get isCancelled => status == 'cancelled';

  double get remainingAmount {
    if (isPaid) return 0.0;
    final rem = expectedAmount - paidAmount;
    return rem > 0 ? rem : 0.0;
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool get isDueToday {
    if (isPaid || isCancelled) return false;
    final today = _dateOnly(DateTime.now());
    final due = _dateOnly(dueDate);
    return due == today;
  }

  bool get isOverdue {
    if (isPaid || isCancelled) return false;
    final today = _dateOnly(DateTime.now());
    final due = _dateOnly(dueDate);
    return due.isBefore(today);
  }

  bool get isUpcoming {
    if (isPaid || isCancelled) return false;
    final today = _dateOnly(DateTime.now());
    final due = _dateOnly(dueDate);
    return due.isAfter(today);
  }

  int get daysOverdue {
    if (!isOverdue) return 0;
    final today = _dateOnly(DateTime.now());
    return today.difference(_dateOnly(dueDate)).inDays;
  }

  factory Installment.fromJson(Map<String, dynamic> json) {
    return Installment(
      id: json['id'] as String,
      loanId: json['loan_id'] as String,
      emiNumber: (json['emi_number'] as num?)?.toInt() ?? 1,
      dueDate: Formatters.parseDate(json['due_date']),
      expectedAmount: _toDouble(json['expected_amount']),
      paidAmount: _toDouble(json['paid_amount']),
      status: json['status'] as String? ?? 'pending',
      paymentMode: json['payment_mode'] as String?,
      paidDate: json['paid_date'] != null
          ? DateTime.tryParse(json['paid_date'].toString())
          : null,
      collectedBy: json['collected_by'] as String?,
      note: json['note'] as String?,
      updatedAt: Formatters.parseDate(json['updated_at']),
    );
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }
}
