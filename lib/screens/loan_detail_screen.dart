import 'package:flutter/material.dart';

import '../models/installment.dart';
import '../models/loan.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/math_expert.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/emi_payment_modal.dart';

/// Loan Detail / Digital EMI Card
/// Summary strip: Diya | Haath mein diya | File Charge | Kul Jama | Baki
/// Full EMI Schedule: Kist 1..N with Partial Math, Undo/Audit Trail & WhatsApp Parchi.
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
            body: const Center(child: Text('Yeh loan nahi mila.')),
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
                tooltip: 'Poora Hisaab (WhatsApp)',
                onPressed: () => WhatsAppHelper.sendFullStatement(
                  loan: loan,
                  installments: installments,
                  totalPaid: summary.totalPaid,
                  totalPending: summary.totalPending,
                  paidCount: summary.paidCount,
                ),
                icon: const Icon(Icons.chat_rounded, color: AppColors.green),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
            children: [
              // Clean Summary Card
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
                          label: 'Diya (Principal)',
                          value: Formatters.inr(loan.principalAmount),
                        ),
                        const SizedBox(width: 8),
                        _MiniStat(
                          label: 'Haath mein diya',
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
                          label: 'Kul Jama',
                          value: Formatters.inr(summary.totalPaid),
                          color: AppColors.green,
                          bgColor: AppColors.greenSoft,
                        ),
                        const SizedBox(width: 8),
                        _MiniStat(
                          label: 'Total Baki',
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
                          'Zamanatdar: ${loan.guarantorName}',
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
                          'Progress: ${summary.paidCount}/${loan.totalInstallments} Kist Paid',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Kamai: ${Formatters.inr(loan.totalKamai)}',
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
                'Full EMI Schedule (Kist Card)',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),

              ...installments.map((kist) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _InstallmentCard(
                    loan: loan,
                    installment: kist,
                    remainingKists: summary.remainingKists,
                    totalPending: summary.totalPending,
                    collectedByName: kist.collectedBy != null
                        ? service.userNameById(kist.collectedBy)
                        : null,
                    onUndo: () => _confirmUndo(context, service, kist),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmUndo(
    BuildContext context,
    SupabaseService service,
    Installment installment,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Kist #${installment.emiNumber} Undo Karein?'),
        content: const Text(
          'Yeh payment delete nahi hoga, safe audit note ke saath wapas Pending mark ho jayega.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Nahi'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Haan, Undo Karein'),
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
  final int remainingKists;
  final double totalPending;
  final String? collectedByName;
  final VoidCallback onUndo;

  const _InstallmentCard({
    required this.loan,
    required this.installment,
    required this.remainingKists,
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
                : (installment.isDueToday ? 'AAJ DUE' : 'DUE')));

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
            // EMI Number Circle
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

            // Details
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
                      'Mila: ${Formatters.inr(installment.paidAmount)} • Baki: ${Formatters.inr(installment.remainingAmount)}',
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

            // Right Action
            if (!isPaid)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Reminder',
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
                      'Jama',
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
                  if (v == 'parchi') {
                    WhatsAppHelper.sendEmiParchi(
                      loan: loan,
                      installment: installment,
                      justPaidAmount: installment.paidAmount,
                      remainingKists: remainingKists,
                      totalRemainingBalance: totalPending,
                    );
                  } else if (v == 'undo') {
                    onUndo();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'parchi',
                    child: Row(
                      children: [
                        Icon(Icons.chat_rounded,
                            size: 18, color: AppColors.green),
                        SizedBox(width: 8),
                        Text('WhatsApp Parchi'),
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
