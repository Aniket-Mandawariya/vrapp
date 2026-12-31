import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/installment.dart';
import '../models/loan.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/whatsapp_helper.dart';

/// 1-tap [Jama] bottom sheet supporting full or partial EMI payments.
/// Shows auto-calculated remaining kist balance and 1-tap WhatsApp Parchi after saving.
Future<void> showEmiPaymentModal({
  required BuildContext context,
  required Loan loan,
  required Installment installment,
}) async {
  final result = await showModalBottomSheet<({Installment updated, double paidNow})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _EmiPaymentSheet(loan: loan, installment: installment),
  );

  if (result != null && context.mounted) {
    final summary = SupabaseService.instance.summaryForLoan(loan);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _WhatsAppEmiParchiSheet(
        loan: loan,
        installment: result.updated,
        paidNow: result.paidNow,
        remainingKists: summary.remainingKists,
        totalPending: summary.totalPending,
      ),
    );
  }
}

class _EmiPaymentSheet extends StatefulWidget {
  final Loan loan;
  final Installment installment;

  const _EmiPaymentSheet({
    required this.loan,
    required this.installment,
  });

  @override
  State<_EmiPaymentSheet> createState() => _EmiPaymentSheetState();
}

class _EmiPaymentSheetState extends State<_EmiPaymentSheet> {
  late final TextEditingController _amountController;
  final _noteController = TextEditingController();
  String _paymentMode = 'CASH';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final rem = widget.installment.remainingAmount;
    _amountController = TextEditingController(
      text: rem % 1 == 0 ? rem.toInt().toString() : rem.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Sahi rashi (amount) dalein.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final updated = await SupabaseService.instance.recordEmiPayment(
        installment: widget.installment,
        addAmount: amount,
        paymentMode: _paymentMode,
        note: _noteController.text,
      );
      HapticFeedback.mediumImpact();
      if (mounted) {
        Navigator.of(context).pop((updated: updated, paidNow: amount));
      }
    } catch (e) {
      setState(() {
        _error = 'Save nahi hua: $e';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final rem = widget.installment.remainingAmount;
    final typed =
        double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0;
    final afterPayment = (rem - typed) > 0 ? (rem - typed) : 0.0;

    return Container(
      margin: const EdgeInsets.only(top: 40),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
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
            const SizedBox(height: 14),
            Text(
              widget.loan.customerName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 2),
            Text(
              'Kist #${widget.installment.emiNumber}/${widget.loan.totalInstallments} • Due ${Formatters.date(widget.installment.dueDate)}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),

            // Auto-Math strip for partial vs full payment
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primaryBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Is Kist mein Baki: ${Formatters.inr(rem)}',
                    style: AppTheme.moneyStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  if (afterPayment > 0.01)
                    Text(
                      'Baad mein: ${Formatters.inr(afterPayment)}',
                      style: AppTheme.moneyStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.amberText,
                      ),
                    )
                  else
                    const Text(
                      'FULL PAID ✅',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _amountController,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
              ],
              onChanged: (_) => setState(() {}),
              style: AppTheme.moneyStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.green,
              ),
              decoration: const InputDecoration(
                prefixText: '₹ ',
                labelText: 'Aaj Kitna Mila (Partial ya Full)',
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: Text(
                    'Poora (${Formatters.inr(rem)})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.green,
                    ),
                  ),
                  backgroundColor: AppColors.greenSoft,
                  side: BorderSide(color: AppColors.green.withOpacity(0.45)),
                  onPressed: () {
                    setState(() {
                      _amountController.text = rem % 1 == 0
                          ? rem.toInt().toString()
                          : rem.toStringAsFixed(2);
                    });
                  },
                ),
                ...[500, 1000, 2000, 5000].map((preset) {
                  return ActionChip(
                    label: Text(
                      Formatters.inr(preset),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () =>
                        setState(() => _amountController.text = '$preset'),
                  );
                }),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: _ModeButton(
                    label: 'CASH (Nagad)',
                    selected: _paymentMode == 'CASH',
                    onTap: () => setState(() => _paymentMode = 'CASH'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeButton(
                    label: 'UPI / Online',
                    selected: _paymentMode == 'UPI',
                    onTap: () => setState(() => _paymentMode = 'UPI'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note (Optional)',
                hintText: 'e.g., GPay se mila / Aadha kal dega',
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],

            const SizedBox(height: 18),
            SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_rounded),
                label: Text(
                  _saving
                      ? 'Save ho raha hai...'
                      : (afterPayment > 0.01
                          ? 'Save Partial Jama'
                          : 'Mark Kist PAID'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _WhatsAppEmiParchiSheet extends StatelessWidget {
  final Loan loan;
  final Installment installment;
  final double paidNow;
  final int remainingKists;
  final double totalPending;

  const _WhatsAppEmiParchiSheet({
    required this.loan,
    required this.installment,
    required this.paidNow,
    required this.remainingKists,
    required this.totalPending,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: AppColors.greenSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: AppColors.green,
              size: 34,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            installment.isPaid ? 'Kist Paid Ho Gayi!' : 'Partial Jama Save!',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${loan.customerName} • Kist #${installment.emiNumber}/${loan.totalInstallments}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${Formatters.inr(paidNow)} (${installment.paymentMode ?? 'CASH'})',
            style: AppTheme.moneyStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.green,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Baki Kist: $remainingKists  •  Total Baki: ${Formatters.inr(totalPending)}',
            style: AppTheme.moneyStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton.icon(
              onPressed: () async {
                await WhatsAppHelper.sendEmiParchi(
                  loan: loan,
                  installment: installment,
                  justPaidAmount: paidNow,
                  remainingKists: remainingKists,
                  totalRemainingBalance: totalPending,
                );
                if (context.mounted) Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.chat_rounded),
              label: const Text('Send WhatsApp Parchi'),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'Done (Band Karein)',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
