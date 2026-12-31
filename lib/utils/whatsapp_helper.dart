import 'package:url_launcher/url_launcher.dart';

import '../models/installment.dart';
import '../models/loan.dart';
import 'formatters.dart';

/// 1-tap Call and WhatsApp receipt, reminder & full EMI statement launcher.
class WhatsAppHelper {
  WhatsAppHelper._();

  static String normalizeIndianPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '91$digits';
    if (digits.length == 11 && digits.startsWith('0')) {
      return '91${digits.substring(1)}';
    }
    return digits;
  }

  static Future<bool> makeCall(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.isEmpty) return false;
    final uri = Uri(scheme: 'tel', path: cleaned);
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Receipt sent right after collecting a full or partial EMI payment.
  static Future<bool> sendEmiReceipt({
    required Loan loan,
    required Installment installment,
    required double justPaidAmount,
    required int remainingEmis,
    required double totalRemainingBalance,
  }) {
    final statusLine = installment.isPaid
        ? 'EMI #${installment.emiNumber}/${loan.totalInstallments} — PAID'
        : 'EMI #${installment.emiNumber}/${loan.totalInstallments} — PARTIAL (Remaining: ${Formatters.inr(installment.remainingAmount)})';

    final buffer = StringBuffer()
      ..writeln('*VR Jeevan — Payment Receipt*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Name: *${loan.customerName}*')
      ..writeln('Date: *${Formatters.date(DateTime.now())}*')
      ..writeln('Installment: *$statusLine*')
      ..writeln('Amount Paid: *${Formatters.inr(justPaidAmount)}*')
      ..writeln('Mode: *${installment.paymentMode ?? 'CASH'}*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Remaining EMIs: *$remainingEmis / ${loan.totalInstallments}*')
      ..writeln('Total Balance: *${Formatters.inr(totalRemainingBalance)}*');

    if (installment.note != null && installment.note!.trim().isNotEmpty) {
      buffer.writeln('Note: ${installment.note!.trim()}');
    }

    buffer
      ..writeln('')
      ..writeln('Thank you! — VR Jeevan');

    return _openWhatsApp(loan.phone, buffer.toString());
  }

  /// Polite English reminder for a due or overdue installment.
  static Future<bool> sendDueReminder({
    required Loan loan,
    required Installment installment,
    required double totalRemainingBalance,
  }) {
    final statusNote = installment.isOverdue
        ? ' (${installment.daysOverdue} days overdue)'
        : (installment.isDueToday ? ' (Due today)' : '');

    final buffer = StringBuffer()
      ..writeln('Hello *${loan.customerName}*,')
      ..writeln('')
      ..writeln(
        'This is a gentle reminder for EMI *#${installment.emiNumber}/${loan.totalInstallments}*$statusNote:',
      )
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Due Date: *${Formatters.date(installment.dueDate)}*')
      ..writeln('EMI Amount: *${Formatters.inr(installment.remainingAmount)}*')
      ..writeln('Total Balance: *${Formatters.inr(totalRemainingBalance)}*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Please arrange the payment at your convenience. Thank you!')
      ..writeln('— *VR Jeevan*');

    return _openWhatsApp(loan.phone, buffer.toString());
  }

  /// Full loan summary & EMI schedule statement.
  static Future<bool> sendFullStatement({
    required Loan loan,
    required List<Installment> installments,
    required double totalPaid,
    required double totalPending,
    required int paidCount,
  }) {
    final buffer = StringBuffer()
      ..writeln('*VR Jeevan — Loan Statement*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Name: *${loan.customerName}*')
      ..writeln('Loan Amount: *${Formatters.inr(loan.principalAmount)}*')
      ..writeln('Total Repayable: *${Formatters.inr(loan.totalRepayable)}*')
      ..writeln('Paid EMIs: *$paidCount / ${loan.totalInstallments}*')
      ..writeln('Total Paid: *${Formatters.inr(totalPaid)}*')
      ..writeln('Remaining Balance: *${Formatters.inr(totalPending)}*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('*EMI Schedule:*');

    final sorted = [...installments]
      ..sort((a, b) => a.emiNumber.compareTo(b.emiNumber));
    for (final k in sorted) {
      final tag = k.isPaid
          ? 'PAID'
          : (k.isPartial ? 'PARTIAL' : (k.isOverdue ? 'OVERDUE' : 'DUE'));
      buffer.writeln(
        '• #${k.emiNumber} (${Formatters.shortDate(k.dueDate)}): ${Formatters.inr(k.paidAmount)} / ${Formatters.inr(k.expectedAmount)} [$tag]',
      );
    }

    buffer
      ..writeln('')
      ..writeln('Thank you! — VR Jeevan');

    return _openWhatsApp(loan.phone, buffer.toString());
  }

  static Future<bool> _openWhatsApp(String rawPhone, String message) async {
    final phone = normalizeIndianPhone(rawPhone);
    final uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
