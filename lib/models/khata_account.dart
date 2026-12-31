import '../utils/formatters.dart';

/// Represents a borrower's Digital Bahi-Khata account (one "panna").
class KhataAccount {
  final String id;
  final String customerName;
  final String phone;
  final String? guarantorName;
  final double principalAmount;
  final double interestRate;
  final String interestType; // 'monthly_percent' | 'fixed' | 'none'
  final DateTime startDate;
  final String status; // 'active' | 'closed'
  final String createdBy;
  final DateTime createdAt;

  const KhataAccount({
    required this.id,
    required this.customerName,
    required this.phone,
    this.guarantorName,
    required this.principalAmount,
    required this.interestRate,
    required this.interestType,
    required this.startDate,
    required this.status,
    required this.createdBy,
    required this.createdAt,
  });

  bool get isActive => status == 'active';
  bool get isClosed => status == 'closed';

  factory KhataAccount.fromJson(Map<String, dynamic> json) {
    return KhataAccount(
      id: json['id'] as String,
      customerName: json['customer_name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      guarantorName: json['guarantor_name'] as String?,
      principalAmount: _toDouble(json['principal_amount']),
      interestRate: _toDouble(json['interest_rate']),
      interestType: json['interest_type'] as String? ?? 'monthly_percent',
      startDate: Formatters.parseDate(json['start_date']),
      status: json['status'] as String? ?? 'active',
      createdBy: json['created_by'] as String? ?? '',
      createdAt: Formatters.parseDate(json['created_at']),
    );
  }

  Map<String, dynamic> toInsertJson() => {
        'customer_name': customerName.trim(),
        'phone': phone.trim(),
        'guarantor_name':
            (guarantorName != null && guarantorName!.trim().isNotEmpty)
                ? guarantorName!.trim()
                : null,
        'principal_amount': principalAmount,
        'interest_rate': interestRate,
        'interest_type': interestType,
        'start_date': Formatters.toIsoDate(startDate),
        'status': status,
        'created_by': createdBy,
      };

  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }
}
