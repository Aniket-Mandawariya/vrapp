import '../utils/formatters.dart';

/// Represents a loan agreement with File Charge and EMI schedule.
class Loan {
  final String id;
  final String customerName;
  final String phone;
  final String? guarantorName;
  final double principalAmount;
  final double fileCharge;
  final String fileChargeMode; // 'deducted' | 'separate'
  final double netDisbursed;
  final double interestAmount;
  final double totalRepayable;
  final String frequency; // 'weekly' | 'daily' | 'monthly'
  final int totalInstallments;
  final double emiAmount;
  final DateTime startDate;
  final String status; // 'active' | 'closed'
  final String createdBy;
  final DateTime createdAt;

  const Loan({
    required this.id,
    required this.customerName,
    required this.phone,
    this.guarantorName,
    required this.principalAmount,
    required this.fileCharge,
    required this.fileChargeMode,
    required this.netDisbursed,
    required this.interestAmount,
    required this.totalRepayable,
    required this.frequency,
    required this.totalInstallments,
    required this.emiAmount,
    required this.startDate,
    required this.status,
    required this.createdBy,
    required this.createdAt,
  });

  bool get isActive => status == 'active';
  bool get isClosed => status == 'closed';
  double get totalKamai => fileCharge + interestAmount;

  factory Loan.fromJson(Map<String, dynamic> json) {
    return Loan(
      id: json['id'] as String,
      customerName: json['customer_name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      guarantorName: json['guarantor_name'] as String?,
      principalAmount: _toDouble(json['principal_amount']),
      fileCharge: _toDouble(json['file_charge']),
      fileChargeMode: json['file_charge_mode'] as String? ?? 'deducted',
      netDisbursed: _toDouble(json['net_disbursed']),
      interestAmount: _toDouble(json['interest_amount']),
      totalRepayable: _toDouble(json['total_repayable']),
      frequency: json['frequency'] as String? ?? 'weekly',
      totalInstallments: (json['total_installments'] as num?)?.toInt() ?? 1,
      emiAmount: _toDouble(json['emi_amount']),
      startDate: Formatters.parseDate(json['start_date']),
      status: json['status'] as String? ?? 'active',
      createdBy: json['created_by'] as String? ?? '',
      createdAt: Formatters.parseDate(json['created_at']),
    );
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }
}
