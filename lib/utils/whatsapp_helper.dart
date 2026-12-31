import 'package:url_launcher/url_launcher.dart';

import '../models/installment.dart';
import '../models/loan.dart';
import 'formatters.dart';

/// 1-tap Call and WhatsApp receipt ("Parchi"), reminder & full EMI schedule launcher.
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
  static Future<bool> sendEmiParchi({
    required Loan loan,
    required Installment installment,
    required double justPaidAmount,
    required int remainingKists,
    required double totalRemainingBalance,
  }) {
    final statusLine = installment.isPaid
        ? 'Kist #${installment.emiNumber}/${loan.totalInstallments} — PAID ✅'
        : 'Kist #${installment.emiNumber}/${loan.totalInstallments} — PARTIAL (Baki: ${Formatters.inr(installment.remainingAmount)})';

    final buffer = StringBuffer()
      ..writeln('🙏 *VR Jeevan — EMI Parchi*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Naam: *${loan.customerName}*')
      ..writeln('Tarikh: *${Formatters.date(DateTime.now())}*')
      ..writeln('Kist: *$statusLine*')
      ..writeln('Aaj Jama: *${Formatters.inr(justPaidAmount)}*')
      ..writeln('Mode: *${installment.paymentMode ?? 'CASH'}*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Baki Kist: *$remainingKists / ${loan.totalInstallments}*')
      ..writeln('Total Baki: *${Formatters.inr(totalRemainingBalance)}*');

    if (installment.note != null && installment.note!.trim().isNotEmpty) {
      buffer.writeln('Note: ${installment.note!.trim()}');
    }

    buffer
      ..writeln('')
      ..writeln('Dhanyavaad! — VR Jeevan');

    return _openWhatsApp(loan.phone, buffer.toString());
  }

  /// Polite Hinglish reminder for a due or overdue installment.
  static Future<bool> sendDueReminder({
    required Loan loan,
    required Installment installment,
    required double totalRemainingBalance,
  }) {
    final overdueText = installment.isOverdue
        ? ' (${installment.daysOverdue} din late)'
        : (installment.isDueToday ? ' (Aaj due hai)' : '');

    final buffer = StringBuffer()
      ..writeln('🙏 Namaste *${loan.customerName}* ji,')
      ..writeln('')
      ..writeln(
        'Aapki Kist *#${installment.emiNumber}/${loan.totalInstallments}*$overdueText ki yaad-dilani hai:',
      )
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Due Date: *${Formatters.date(installment.dueDate)}*')
      ..writeln('Kist Amount: *${Formatters.inr(installment.remainingAmount)}*')
      ..writeln('Kul Baki: *${Formatters.inr(totalRemainingBalance)}*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Kripya samay par bhugtan kar dein. Dhanyavaad!')
      ..writeln('— *VR Jeevan*');

    return _openWhatsApp(loan.phone, buffer.toString());
  }

  /// Full loan summary & EMI schedule ("Poora Hisaab").
  static Future<bool> sendFullStatement({
    required Loan loan,
    required List<Installment> installments,
    required double totalPaid,
    required double totalPending,
    required int paidCount,
  }) {
    final buffer = StringBuffer()
      ..writeln('📒 *VR Jeevan — Poora Loan Hisaab*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Naam: *${loan.customerName}*')
      ..writeln('Diya (Principal): *${Formatters.inr(loan.principalAmount)}*')
      ..writeln('Kul Wapas: *${Formatters.inr(loan.totalRepayable)}*')
      ..writeln('Jama Kist: *$paidCount / ${loan.totalInstallments}*')
      ..writeln('Kul Jama: *${Formatters.inr(totalPaid)}*')
      ..writeln('Baki Balance: *${Formatters.inr(totalPending)}*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('*Kist Schedule:*');

    final sorted = [...installments]
      ..sort((a, b) => a.emiNumber.compareTo(b.emiNumber));
    for (final k in sorted) {
      final icon = k.isPaid
          ? '✅'
          : (k.isPartial ? '🟡' : (k.isOverdue ? '🔴' : '⏳'));
      buffer.writeln(
        '$icon #${k.emiNumber} (${Formatters.shortDate(k.dueDate)}): ${Formatters.inr(k.paidAmount)} / ${Formatters.inr(k.expectedAmount)}',
      );
    }

    buffer
      ..writeln('')
      ..writeln('Dhanyavaad! — VR Jeevan');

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
