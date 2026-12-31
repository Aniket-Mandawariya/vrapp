import 'package:url_launcher/url_launcher.dart';

import '../models/khata_account.dart';
import '../models/khata_transaction.dart';
import 'formatters.dart';

/// 1-tap Call and WhatsApp receipt ("Parchi") launcher.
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

  /// Build clean Hindi/Hinglish receipt message for WhatsApp.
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

  /// Open WhatsApp chat with prefilled Hinglish receipt.
  static Future<bool> sendParchi({
    required KhataAccount account,
    required KhataTransaction transaction,
    required double remainingBalance,
  }) async {
    final phone = normalizeIndianPhone(account.phone);
    final message = buildParchiMessage(
      account: account,
      transaction: transaction,
      remainingBalance: remainingBalance,
    );

    final uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
