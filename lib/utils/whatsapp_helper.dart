import 'package:url_launcher/url_launcher.dart';

import '../models/khata_account.dart';
import '../models/khata_transaction.dart';
import '../utils/interest_calculator.dart';
import 'formatters.dart';

/// 1-tap Call and WhatsApp receipt ("Parchi"), reminder & full statement launcher.
class WhatsAppHelper {
  WhatsAppHelper._();

  /// Strip non-digits and add India country code (91) if missing.
  static String normalizeIndianPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '91$digits';
    if (digits.length == 11 && digits.startsWith('0')) {
      return '91${digits.substring(1)}';
    }
    return digits;
  }

  /// Open native phone dialer.
  static Future<bool> makeCall(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.isEmpty) return false;
    final uri = Uri(scheme: 'tel', path: cleaned);
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Build clean Hindi/Hinglish single-transaction receipt message for WhatsApp.
  static String buildParchiMessage({
    required KhataAccount account,
    required KhataTransaction transaction,
    required double remainingBalance,
  }) {
    final typeLine = switch (transaction.type) {
      'MILA' => 'Paisa Jama (Received)',
      'BYAJ_JAMA' => 'Byaj Jama (Interest Received)',
      _ => 'Aur Diya (Udhaar)',
    };

    final buffer = StringBuffer()
      ..writeln('🙏 *VR Jeevan — Digital Parchi*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Naam: *${account.customerName}*')
      ..writeln('Tarikh: *${Formatters.date(transaction.entryDate)}*')
      ..writeln('Entry: *$typeLine*')
      ..writeln('Rashi (Amount): *${Formatters.inr(transaction.amount)}*')
      ..writeln('Mode: *${transaction.paymentMode}*');

    if (transaction.note.trim().isNotEmpty) {
      buffer.writeln('Note: ${transaction.note.trim()}');
    }

    buffer
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Baki Balance: *${Formatters.inr(remainingBalance)}*')
      ..writeln('')
      ..writeln('Dhanyavaad! — VR Jeevan');

    return buffer.toString();
  }

  /// Build polite Hinglish payment reminder message.
  static String buildReminderMessage({
    required KhataAccount account,
    required KhataSummary summary,
  }) {
    final buffer = StringBuffer()
      ..writeln('🙏 Namaste *${account.customerName}* ji,')
      ..writeln('')
      ..writeln('VR Jeevan ki taraf se aapke khate ka chhota sa reminder hai:')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Mool Rashi: *${Formatters.inr(summary.totalDiya)}*')
      ..writeln('Ab tak ka Byaj: *${Formatters.inr(summary.accruedInterest)}*')
      ..writeln('Kul Jama: *${Formatters.inr(summary.totalJama)}*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Total Baki: *${Formatters.inr(summary.remainingBalance)}*');

    if (summary.daysSinceLastPayment > 0) {
      buffer.writeln('Pending: ${summary.daysSinceLastPayment} din');
    }

    buffer
      ..writeln('')
      ..writeln('Kripya suvidha anusar bhugtan kar dein. Dhanyavaad!')
      ..writeln('— *VR Jeevan*');

    return buffer.toString();
  }

  /// Build full Hinglish account statement ("Poora Hisaab").
  static String buildFullStatementMessage({
    required KhataAccount account,
    required KhataSummary summary,
    required List<KhataTransaction> transactions,
  }) {
    final activeTx = transactions.where((t) => !t.isCancelled).toList()
      ..sort((a, b) => a.entryDate.compareTo(b.entryDate));

    final buffer = StringBuffer()
      ..writeln('📒 *VR Jeevan — Poora Hisaab*')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Naam: *${account.customerName}*')
      ..writeln('Shuru Tarikh: ${Formatters.date(account.startDate)}')
      ..writeln('Byaj Rate: ${Formatters.interestLabel(account.interestType, account.interestRate)}')
      ..writeln('━━━━━━━━━━━━━━━━━━')
      ..writeln('Mool (Total Diya): *${Formatters.inr(summary.totalDiya)}*')
      ..writeln('Ab tak ka Byaj: *${Formatters.inr(summary.accruedInterest)}*')
      ..writeln('Kul Jama: *${Formatters.inr(summary.totalJama)}*')
      ..writeln('Total Baki: *${Formatters.inr(summary.remainingBalance)}*')
      ..writeln('━━━━━━━━━━━━━━━━━━');

    final recent = activeTx.length > 8 ? activeTx.sublist(activeTx.length - 8) : activeTx;
    if (recent.isNotEmpty) {
      buffer.writeln('*Haal ki Entries:*');
      for (final tx in recent) {
        final sign = tx.isDiya ? '-' : '+';
        buffer.writeln(
          '• ${Formatters.shortDate(tx.entryDate)} | $sign${Formatters.inr(tx.amount)} (${tx.type}, ${tx.paymentMode})',
        );
      }
      if (activeTx.length > recent.length) {
        buffer.writeln('_(+${activeTx.length - recent.length} purani entries)_');
      }
    }

    buffer
      ..writeln('')
      ..writeln('Aaj ki tarikh: ${Formatters.date(DateTime.now())}')
      ..writeln('Dhanyavaad! — VR Jeevan');

    return buffer.toString();
  }

  static Future<bool> _openWhatsApp(String rawPhone, String message) async {
    final phone = normalizeIndianPhone(rawPhone);
    final uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Open WhatsApp chat with prefilled Hinglish receipt.
  static Future<bool> sendParchi({
    required KhataAccount account,
    required KhataTransaction transaction,
    required double remainingBalance,
  }) {
    return _openWhatsApp(
      account.phone,
      buildParchiMessage(
        account: account,
        transaction: transaction,
        remainingBalance: remainingBalance,
      ),
    );
  }

  /// Open WhatsApp chat with polite payment reminder.
  static Future<bool> sendReminder({
    required KhataAccount account,
    required KhataSummary summary,
  }) {
    return _openWhatsApp(
      account.phone,
      buildReminderMessage(account: account, summary: summary),
    );
  }

  /// Open WhatsApp chat with complete account summary statement.
  static Future<bool> sendFullStatement({
    required KhataAccount account,
    required KhataSummary summary,
    required List<KhataTransaction> transactions,
  }) {
    return _openWhatsApp(
      account.phone,
      buildFullStatementMessage(
        account: account,
        summary: summary,
        transactions: transactions,
      ),
    );
  }
}
