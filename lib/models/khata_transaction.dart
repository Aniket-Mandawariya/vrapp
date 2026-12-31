import '../utils/formatters.dart';

/// Represents a single ledger entry inside a customer's digital panna.
class KhataTransaction {
  final String id;
  final String khataId;
  final String type; // 'DIYA' | 'MILA' | 'BYAJ_JAMA'
  final double amount;
  final String paymentMode; // 'CASH' | 'UPI'
  final String note;
  final DateTime entryDate;
  final String createdBy;
  final bool isCancelled;
  final String? cancelledBy;
  final DateTime updatedAt;

  const KhataTransaction({
    required this.id,
    required this.khataId,
    required this.type,
    required this.amount,
    required this.paymentMode,
    required this.note,
    required this.entryDate,
    required this.createdBy,
    required this.isCancelled,
    this.cancelledBy,
    required this.updatedAt,
  });

  bool get isDiya => type == 'DIYA';
  bool get isMila => type == 'MILA';
  bool get isByajJama => type == 'BYAJ_JAMA';
  bool get isCredit => type == 'MILA' || type == 'BYAJ_JAMA';

  String get displayLabel {
    switch (type) {
      case 'DIYA':
        return 'DIYA (Udhaar)';
      case 'BYAJ_JAMA':
        return 'BYAJ JAMA';
      case 'MILA':
      default:
        return 'MILA (Jama)';
    }
  }

  factory KhataTransaction.fromJson(Map<String, dynamic> json) {
    return KhataTransaction(
      id: json['id'] as String,
      khataId: json['khata_id'] as String,
      type: json['type'] as String? ?? 'DIYA',
      amount: _toDouble(json['amount']),
      paymentMode: json['payment_mode'] as String? ?? 'CASH',
      note: json['note'] as String? ?? '',
      entryDate: Formatters.parseDate(json['entry_date']),
      createdBy: json['created_by'] as String? ?? '',
      isCancelled: json['is_cancelled'] as bool? ?? false,
      cancelledBy: json['cancelled_by'] as String?,
      updatedAt: Formatters.parseDate(json['updated_at']),
    );
  }

  Map<String, dynamic> toInsertJson() => {
        'khata_id': khataId,
        'type': type,
        'amount': amount,
        'payment_mode': paymentMode,
        'note': note.trim(),
        'entry_date': Formatters.toIsoDate(entryDate),
        'created_by': createdBy,
        'is_cancelled': false,
      };

  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }
}
