import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/installment.dart';
import '../models/loan.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/math_expert.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/emi_payment_modal.dart';

/// Loan Detail / Digital EMI Card
/// Includes:
/// - Summary strip (Loan Amount | Net Disbursed | File Charge | Total Paid | Balance)
/// - Smart Delete System (1-step if unpaid; PIN-protected safety guard if paid)
/// - Full EMI Schedule (EMI 1..N) with Partial Math, Undo/Audit Trail & WhatsApp Receipt
class LoanDetailScreen extends StatelessWidget {
  final String loanId;

  const LoanDetailScreen({super.key, required this.loanId});

  @override
  Widget build(BuildContext context) {
    final service = SupabaseService.instance;

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final loan = service.loanById(loanId);
        if (loan == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('EMI Card')),
            body: const Center(child: Text('Loan not found.')),
          );
        }

        final installments = service.installmentsForLoan(loan.id);
        final summary = service.summaryForLoan(loan);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loan.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${loan.phone} • ${MathExpert.frequencyLabel(loan.frequency)}',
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
                tooltip: 'Call',
                onPressed: () => WhatsAppHelper.makeCall(loan.phone),
                icon: const Icon(Icons.call_rounded, color: AppColors.primary),
              ),
              IconButton(
                tooltip: 'Full Statement (WhatsApp)',
                onPressed: () => WhatsAppHelper.sendFullStatement(
                  loan: loan,
                  installments: installments,
                  totalPaid: summary.totalPaid,
                  totalPending: summary.totalPending,
                  paidCount: summary.paidCount,
                ),
                icon: const Icon(Icons.chat_rounded, color: AppColors.green),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (value) async {
                  if (value == 'edit') {
                    await _openEditProfileSheet(context, service, loan);
                  } else if (value == 'toggle_status') {
                    final next = loan.isActive ? 'closed' : 'active';
                    await _confirmToggleStatus(context, service, loan, next);
                  } else if (value == 'delete') {
                    await _smartDeleteLoan(context, service, loan, summary);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(
                          Icons.edit_outlined,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        SizedBox(width: 10),
                        Text('Edit Loan Profile'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'toggle_status',
                    child: Row(
                      children: [
                        Icon(
                          loan.isActive
                              ? Icons.check_circle_outline_rounded
                              : Icons.replay_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Text(loan.isActive ? 'Close Loan' : 'Reopen Loan'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: AppColors.red,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Delete Loan',
                          style: TextStyle(
                            color: AppColors.red,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
            children: [
              // Summary Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                  border: Border.all(color: AppColors.divider),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _MiniStat(
                          label: 'Loan Amount',
                          value: Formatters.inr(loan.principalAmount),
                        ),
                        const SizedBox(width: 8),
                        _MiniStat(
                          label: 'Net Disbursed',
                          value: Formatters.inr(loan.netDisbursed),
                        ),
                        const SizedBox(width: 8),
                        _MiniStat(
                          label: 'File Charge',
                          value: Formatters.inr(loan.fileCharge),
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _MiniStat(
                          label: 'Total Paid',
                          value: Formatters.inr(summary.totalPaid),
                          color: AppColors.green,
                          bgColor: AppColors.greenSoft,
                        ),
                        const SizedBox(width: 8),
                        _MiniStat(
                          label: 'Pending Balance',
                          value: Formatters.inr(summary.totalPending),
                          color: summary.totalPending > 0
                              ? AppColors.red
                              : AppColors.green,
                          bgColor: summary.totalPending > 0
                              ? AppColors.redSoft
                              : AppColors.greenSoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (loan.guarantorName != null &&
                        loan.guarantorName!.trim().isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Guarantor: ${loan.guarantorName}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Progress: ${summary.paidCount}/${loan.totalInstallments} EMIs Paid',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Profit: ${Formatters.inr(loan.totalKamai)}',
                          style: AppTheme.moneyStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              const Text(
                'Full EMI Schedule',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),

              ...installments.map((emi) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _InstallmentCard(
                    loan: loan,
                    installment: emi,
                    remainingEmis: summary.remainingKists,
                    totalPending: summary.totalPending,
                    collectedByName: emi.collectedBy != null
                        ? service.userNameById(emi.collectedBy)
                        : null,
                    onUndo: () => _confirmUndo(context, service, emi),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openEditProfileSheet(
    BuildContext context,
    SupabaseService service,
    Loan loan,
  ) async {
    final nameCtrl = TextEditingController(text: loan.customerName);
    final phoneCtrl = TextEditingController(text: loan.phone);
    final guarantorCtrl =
        TextEditingController(text: loan.guarantorName ?? '');
    bool saving = false;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            margin: const EdgeInsets.only(top: 40),
            padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.divider,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Edit Loan Profile',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Update customer details. Existing EMI schedule stays safe.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Customer Name *',
                      prefixIcon: Icon(Icons.person_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d+\s-]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Mobile Number *',
                      prefixIcon: Icon(Icons.phone_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: guarantorCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Guarantor Name (Optional)',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      error!,
                      style: const TextStyle(
                        color: AppColors.red,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: saving
                          ? null
                          : () async {
                              final name = nameCtrl.text.trim();
                              final phone = phoneCtrl.text.trim();
                              final digits =
                                  phone.replaceAll(RegExp(r'\D'), '');
                              if (name.isEmpty) {
                                setSheetState(
                                    () => error = 'Enter customer name.');
                                return;
                              }
                              if (digits.length < 10) {
                                setSheetState(() =>
                                    error = 'Enter a valid 10-digit number.');
                                return;
                              }

                              setSheetState(() {
                                saving = true;
                                error = null;
                              });

                              try {
                                await service.updateLoanProfile(
                                  loanId: loan.id,
                                  customerName: name,
                                  phone: phone,
                                  guarantorName: guarantorCtrl.text,
                                );
                                HapticFeedback.mediumImpact();
                                if (ctx.mounted) Navigator.of(ctx).pop();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Loan profile updated!'),
                                      backgroundColor: AppColors.green,
                                    ),
                                  );
                                }
                              } catch (e) {
                                setSheetState(() {
                                  saving = false;
                                  error = 'Update failed: $e';
                                });
                              }
                            },
                      icon: saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_rounded),
                      label: Text(saving ? 'Saving...' : 'Save Changes'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmToggleStatus(
    BuildContext context,
    SupabaseService service,
    Loan loan,
    String nextStatus,
  ) async {
    final closing = nextStatus == 'closed';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(closing ? 'Close Loan?' : 'Reopen Loan?'),
        content: Text(
          closing
              ? 'This will move ${loan.customerName}\'s loan to the Closed list while keeping all payment history safe.'
              : 'This will move ${loan.customerName}\'s loan back to the Active list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(closing ? 'Close Loan' : 'Reopen'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await service.updateLoanStatus(loan.id, nextStatus);
    }
  }

  /// Smart Loan Delete System:
  /// - No payments yet -> simple confirmation dialog.
  /// - Payments already collected -> PIN-protected warning dialog with Close Loan option.
  Future<void> _smartDeleteLoan(
    BuildContext context,
    SupabaseService service,
    Loan loan,
    LoanSummary summary,
  ) async {
    final hasPayments = summary.totalPaid > 0;
    final currentUser = service.currentUser;

    if (!hasPayments) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete Loan?'),
          content: Text(
            'No payments have been collected yet for ${loan.customerName}.\n\nDelete this loan and all ${loan.totalInstallments} scheduled EMIs permanently?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete Permanently'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    } else {
      final pinController = TextEditingController();
      String? pinError;

      final action = await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: AppColors.red),
                SizedBox(width: 8),
                Expanded(child: Text('Smart Delete Guard')),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${Formatters.inr(summary.totalPaid)} has already been collected (${summary.paidCount}/${loan.totalInstallments} EMIs paid) for ${loan.customerName}.',
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Tip: Choose "Close Loan" to keep safe audit history. To permanently delete, enter your 4-digit PIN below.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pinController,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: 'Enter ${currentUser?.name ?? 'Your'} PIN',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    counterText: '',
                    errorText: pinError,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop('cancel'),
                child: const Text('Cancel'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop('close'),
                child: const Text('Close Loan'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (currentUser != null &&
                      pinController.text.trim() != currentUser.pinCode) {
                    setDialogState(() => pinError = 'Incorrect PIN');
                    return;
                  }
                  Navigator.of(ctx).pop('delete');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Delete'),
              ),
            ],
          ),
        ),
      );

      if (action == 'close') {
        await service.updateLoanStatus(loan.id, 'closed');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Loan closed safely.')),
          );
        }
        return;
      }
      if (action != 'delete') return;
    }

    try {
      await service.deleteLoanPermanently(loan.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${loan.customerName}\'s loan has been deleted.'),
            backgroundColor: AppColors.primary,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Delete failed: $e'),
            backgroundColor: AppColors.red,
          ),
        );
      }
    }
  }

  Future<void> _confirmUndo(
    BuildContext context,
    SupabaseService service,
    Installment installment,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Undo EMI #${installment.emiNumber}?'),
        content: const Text(
          'This payment will be reversed and marked as Pending with an audit note.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Yes, Undo'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await service.undoEmiPayment(installment);
    }
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  const _MiniStat({
    required this.label,
    required this.value,
    this.color = AppColors.textPrimary,
    this.bgColor = AppColors.background,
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
                fontSize: 10,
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

class _InstallmentCard extends StatelessWidget {
  final Loan loan;
  final Installment installment;
  final int remainingEmis;
  final double totalPending;
  final String? collectedByName;
  final VoidCallback onUndo;

  const _InstallmentCard({
    required this.loan,
    required this.installment,
    required this.remainingEmis,
    required this.totalPending,
    this.collectedByName,
    required this.onUndo,
  });

  @override
  Widget build(BuildContext context) {
    final isPaid = installment.isPaid;
    final isPartial = installment.isPartial;
    final isOverdue = installment.isOverdue;

    final badgeColor = isPaid
        ? AppColors.green
        : (isPartial
            ? AppColors.amberText
            : (isOverdue ? AppColors.red : AppColors.textSecondary));
    final badgeBg = isPaid
        ? AppColors.greenSoft
        : (isPartial
            ? AppColors.amberSoft
            : (isOverdue ? AppColors.redSoft : AppColors.background));
    final badgeLabel = isPaid
        ? 'PAID'
        : (isPartial
            ? 'PARTIAL'
            : (isOverdue
                ? '${installment.daysOverdue}d LATE'
                : (installment.isDueToday ? 'DUE TODAY' : 'DUE')));

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isPaid
              ? AppColors.green.withOpacity(0.35)
              : (isOverdue
                  ? AppColors.red.withOpacity(0.4)
                  : AppColors.divider),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: badgeColor.withOpacity(0.3)),
              ),
              child: Text(
                '#${installment.emiNumber}',
                style: AppTheme.moneyStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: badgeColor,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        Formatters.date(installment.dueDate),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badgeLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: badgeColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  if (isPartial)
                    Text(
                      'Paid: ${Formatters.inr(installment.paidAmount)} • Left: ${Formatters.inr(installment.remainingAmount)}',
                      style: AppTheme.moneyStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.amberText,
                      ),
                    )
                  else
                    Text(
                      Formatters.inr(installment.expectedAmount),
                      style: AppTheme.moneyStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isPaid ? AppColors.green : AppColors.textPrimary,
                      ),
                    ),
                  if (collectedByName != null && (isPaid || isPartial))
                    Text(
                      'Collected by $collectedByName (${installment.paymentMode ?? 'CASH'})',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  if (installment.note != null &&
                      installment.note!.trim().isNotEmpty)
                    Text(
                      installment.note!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (!isPaid)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Send Reminder',
                    onPressed: () => WhatsAppHelper.sendDueReminder(
                      loan: loan,
                      installment: installment,
                      totalRemainingBalance: totalPending,
                    ),
                    icon: const Icon(
                      Icons.chat_outlined,
                      size: 20,
                      color: AppColors.green,
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => showEmiPaymentModal(
                      context: context,
                      loan: loan,
                      installment: installment,
                    ),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(64, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      backgroundColor: AppColors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Pay',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              )
            else
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz_rounded,
                    color: AppColors.textMuted),
                onSelected: (v) {
                  if (v == 'receipt') {
                    WhatsAppHelper.sendEmiReceipt(
                      loan: loan,
                      installment: installment,
                      justPaidAmount: installment.paidAmount,
                      remainingEmis: remainingEmis,
                      totalRemainingBalance: totalPending,
                    );
                  } else if (v == 'undo') {
                    onUndo();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'receipt',
                    child: Row(
                      children: [
                        Icon(Icons.chat_rounded,
                            size: 18, color: AppColors.green),
                        SizedBox(width: 8),
                        Text('WhatsApp Receipt'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'undo',
                    child: Row(
                      children: [
                        Icon(Icons.undo_rounded,
                            size: 18, color: AppColors.red),
                        SizedBox(width: 8),
                        Text(
                          'Cancel / Undo',
                          style: TextStyle(color: AppColors.red),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
