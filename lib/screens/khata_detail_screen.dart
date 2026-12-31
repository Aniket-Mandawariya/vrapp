import 'package:flutter/material.dart';

import '../models/khata_account.dart';
import '../models/khata_transaction.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/transaction_modal.dart';

/// Customer Digital Panna — Looks like a clean diary page for one borrower.
class KhataDetailScreen extends StatefulWidget {
  final String accountId;

  const KhataDetailScreen({super.key, required this.accountId});

  @override
  State<KhataDetailScreen> createState() => _KhataDetailScreenState();
}

class _KhataDetailScreenState extends State<KhataDetailScreen> {
  String _txFilter = 'all'; // 'all' | 'diya' | 'jama' | 'cancelled'

  @override
  Widget build(BuildContext context) {
    final service = SupabaseService.instance;

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final match = service.accounts.where((a) => a.id == widget.accountId);
        if (match.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Digital Panna')),
            body: const Center(child: Text('Yeh khata nahi mila.')),
          );
        }

        final account = match.first;
        final allTransactions = service.transactionsForKhata(account.id);
        final transactions = allTransactions.where((t) {
          if (_txFilter == 'diya') return !t.isCancelled && t.isDiya;
          if (_txFilter == 'jama') return !t.isCancelled && t.isCredit;
          if (_txFilter == 'cancelled') return t.isCancelled;
          return true;
        }).toList();
        final summary = service.summaryForAccount(account);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${account.phone} • ${Formatters.interestLabel(account.interestType, account.interestRate)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Call Customer',
                onPressed: () => WhatsAppHelper.makeCall(account.phone),
                icon: const Icon(Icons.call_rounded, color: AppColors.primary),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (value) async {
                  if (value == 'toggle_status') {
                    final next = account.isActive ? 'closed' : 'active';
                    await _confirmToggleStatus(context, service, account, next);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'toggle_status',
                    child: Row(
                      children: [
                        Icon(
                          account.isActive
                              ? Icons.check_circle_outline_rounded
                              : Icons.replay_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          account.isActive
                              ? 'Khata Band Karein (Close)'
                              : 'Khata Dobara Kholen',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: Column(
            children: [
              // Top Summary Strip: Mool | Ab tak ka Byaj | Kul Jama | Total Baki
              Container(
                color: AppColors.surface,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  children: [
                    if (account.guarantorName != null &&
                        account.guarantorName!.trim().isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Text(
                          'Zamanatdar (Guarantor): ${account.guarantorName}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                    Row(
                      children: [
                        _SummaryTile(
                          label: 'Mool',
                          value: Formatters.inr(summary.totalDiya),
                          color: AppColors.textPrimary,
                          bgColor: AppColors.background,
                        ),
                        const SizedBox(width: 8),
                        _SummaryTile(
                          label: 'Byaj',
                          value: Formatters.inr(summary.accruedInterest),
                          color: AppColors.byajAmber,
                          bgColor: AppColors.byajAmberSoft,
                        ),
                        const SizedBox(width: 8),
                        _SummaryTile(
                          label: 'Kul Jama',
                          value: Formatters.inr(summary.totalJama),
                          color: AppColors.milaGreen,
                          bgColor: AppColors.milaGreenSoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: summary.remainingBalance > 0
                            ? AppColors.diyaRedSoft
                            : AppColors.milaGreenSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: summary.remainingBalance > 0
                              ? AppColors.diyaRed.withOpacity(0.3)
                              : AppColors.milaGreen.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total Baki (Balance Due)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Shuru: ${Formatters.date(account.startDate)} (${summary.elapsedDays} din)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            Formatters.inr(summary.remainingBalance),
                            style: AppTheme.moneyStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: summary.remainingBalance > 0
                                  ? AppColors.diyaRed
                                  : AppColors.milaGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    // 1-tap Action Row: Call | Poora Hisaab | Reminder
                    Row(
                      children: [
                        Expanded(
                          child: _QuickPannaAction(
                            icon: Icons.call_rounded,
                            label: 'Call',
                            color: AppColors.primary,
                            onTap: () => WhatsAppHelper.makeCall(account.phone),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickPannaAction(
                            icon: Icons.receipt_long_rounded,
                            label: 'Poora Hisaab',
                            color: const Color(0xFF15803D),
                            onTap: () => WhatsAppHelper.sendFullStatement(
                              account: account,
                              summary: summary,
                              transactions: allTransactions,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _QuickPannaAction(
                            icon: Icons.notifications_active_outlined,
                            label: 'Yaad-Dilani',
                            color: AppColors.byajAmber,
                            onTap: () => WhatsAppHelper.sendReminder(
                              account: account,
                              summary: summary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (account.isActive && summary.remainingBalance <= 0.01) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.milaGreenSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: AppColors.milaGreen.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_rounded,
                                color: AppColors.milaGreen, size: 20),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Hisaab Poora! Khata band karein?',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.milaGreen,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _confirmToggleStatus(
                                context,
                                service,
                                account,
                                'closed',
                              ),
                              child: const Text(
                                'Close',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.milaGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    // Ledger filter pills
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _LedgerFilterChip(
                            label: 'Sabhi (${allTransactions.length})',
                            selected: _txFilter == 'all',
                            onTap: () => setState(() => _txFilter = 'all'),
                          ),
                          const SizedBox(width: 6),
                          _LedgerFilterChip(
                            label: 'Diya',
                            selected: _txFilter == 'diya',
                            onTap: () => setState(() => _txFilter = 'diya'),
                          ),
                          const SizedBox(width: 6),
                          _LedgerFilterChip(
                            label: 'Jama',
                            selected: _txFilter == 'jama',
                            onTap: () => setState(() => _txFilter = 'jama'),
                          ),
                          const SizedBox(width: 6),
                          _LedgerFilterChip(
                            label: 'Cancelled',
                            selected: _txFilter == 'cancelled',
                            onTap: () =>
                                setState(() => _txFilter = 'cancelled'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Chronological Diary Ledger
              Expanded(
                child: transactions.isEmpty
                    ? const Center(
                        child: Text(
                          'Abhi koi entry nahi hai.',
                          style: TextStyle(
                            fontSize: 16,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                        itemCount: transactions.length,
                        itemBuilder: (context, index) {
                          final tx = transactions[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _LedgerEntryCard(
                              account: account,
                              transaction: tx,
                              remainingBalance: summary.remainingBalance,
                              addedByName: service.userNameById(tx.createdBy),
                              cancelledByName: tx.cancelledBy != null
                                  ? service.userNameById(tx.cancelledBy)
                                  : null,
                              onCancel: () =>
                                  _confirmCancelEntry(context, service, tx),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),

          // Sticky Bottom Bar: [+ Aur Diya] (Red) and [+ Paisa Mila] (Green)
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: const Border(
                  top: BorderSide(color: AppColors.divider),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: ElevatedButton.icon(
                        onPressed: () => showTransactionModal(
                          context: context,
                          account: account,
                          initialType: 'DIYA',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.diyaRed,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.add_rounded, size: 22),
                        label: const Text('Aur Diya'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: ElevatedButton.icon(
                        onPressed: () => showTransactionModal(
                          context: context,
                          account: account,
                          initialType: 'MILA',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.milaGreen,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.add_rounded, size: 22),
                        label: const Text('Paisa Mila'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmCancelEntry(
    BuildContext context,
    SupabaseService service,
    KhataTransaction tx,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Entry Cancel Karein?'),
        content: Text(
          'Yeh entry (${Formatters.inr(tx.amount)} - ${tx.displayLabel}) delete nahi hogi, sirf laal line se CANCEL mark ho jayegi aur balance dobara calculate hoga.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Wapas'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.diyaRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Haan, Cancel Karein'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await service.cancelTransaction(tx.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Entry cancel ho gayi (audit safe).')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Cancel nahi hua: $e')),
          );
        }
      }
    }
  }

  Future<void> _confirmToggleStatus(
    BuildContext context,
    SupabaseService service,
    KhataAccount account,
    String nextStatus,
  ) async {
    final closing = nextStatus == 'closed';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(closing ? 'Khata Band Karein?' : 'Khata Dobara Kholen?'),
        content: Text(
          closing
              ? '${account.customerName} ka khata "Closed" list mein chala jayega. History hamesha safe rahegi.'
              : '${account.customerName} ka khata phir se "Active" list mein aa jayega.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Nahi'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(closing ? 'Haan, Band Karein' : 'Haan, Kholen'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await service.updateAccountStatus(account.id, nextStatus);
    }
  }
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  const _SummaryTile({
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: AppTheme.moneyStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LedgerEntryCard extends StatelessWidget {
  final KhataAccount account;
  final KhataTransaction transaction;
  final double remainingBalance;
  final String addedByName;
  final String? cancelledByName;
  final VoidCallback onCancel;

  const _LedgerEntryCard({
    required this.account,
    required this.transaction,
    required this.remainingBalance,
    required this.addedByName,
    this.cancelledByName,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final isCancelled = transaction.isCancelled;
    final isDiya = transaction.isDiya;
    final accentColor = isCancelled
        ? AppColors.diyaRed
        : (isDiya
            ? AppColors.diyaRed
            : (transaction.isByajJama
                ? AppColors.byajAmber
                : AppColors.milaGreen));

    return Container(
      decoration: BoxDecoration(
        color: isCancelled ? AppColors.diyaRedSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCancelled
              ? AppColors.diyaRed.withOpacity(0.35)
              : AppColors.divider,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date column (diary style)
            Container(
              width: 54,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                children: [
                  Text(
                    Formatters.shortDate(transaction.entryDate),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    '${transaction.entryDate.year}',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          transaction.displayLabel,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                            decoration: isCancelled
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Text(
                          transaction.paymentMode,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (transaction.note.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      transaction.note,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        decoration:
                            isCancelled ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Added by $addedByName',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      if (isCancelled)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.diyaRed.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            cancelledByName != null
                                ? 'CANCELLED by $cancelledByName'
                                : 'CANCELLED',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.diyaRed,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // Amount + Actions Menu
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${isDiya ? '-' : '+'} ${Formatters.inr(transaction.amount)}',
                  style: AppTheme.moneyStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                    decoration:
                        isCancelled ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (!isCancelled)
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    icon: const Icon(
                      Icons.more_horiz_rounded,
                      color: AppColors.textMuted,
                    ),
                    onSelected: (value) {
                      if (value == 'whatsapp') {
                        WhatsAppHelper.sendParchi(
                          account: account,
                          transaction: transaction,
                          remainingBalance: remainingBalance,
                        );
                      } else if (value == 'cancel') {
                        onCancel();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'whatsapp',
                        child: Row(
                          children: [
                            Icon(Icons.chat_rounded,
                                size: 18, color: AppColors.milaGreen),
                            SizedBox(width: 8),
                            Text('WhatsApp Parchi'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'cancel',
                        child: Row(
                          children: [
                            Icon(Icons.cancel_outlined,
                                size: 18, color: AppColors.diyaRed),
                            SizedBox(width: 8),
                            Text(
                              'Cancel Entry',
                              style: TextStyle(color: AppColors.diyaRed),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickPannaAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickPannaAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LedgerFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LedgerFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : AppColors.textPrimary,
        ),
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.background,
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.divider,
      ),
    );
  }
}
