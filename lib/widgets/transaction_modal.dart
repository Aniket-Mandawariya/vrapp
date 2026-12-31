import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/khata_account.dart';
import '../models/khata_transaction.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/whatsapp_helper.dart';

/// Opens a fast, elder-friendly bottom sheet to record a DIYA, MILA, or BYAJ_JAMA entry.
/// After saving, shows a 1-tap "Send WhatsApp Parchi" confirmation sheet.
Future<void> showTransactionModal({
  required BuildContext context,
  required KhataAccount account,
  required String initialType, // 'DIYA' | 'MILA' | 'BYAJ_JAMA'
}) async {
  final savedTx = await showModalBottomSheet<KhataTransaction>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _TransactionEntrySheet(
      account: account,
      initialType: initialType,
    ),
  );

  if (savedTx != null && context.mounted) {
    final updatedBalance =
        SupabaseService.instance.summaryForAccount(account).remainingBalance;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _WhatsAppParchiSheet(
        account: account,
        transaction: savedTx,
        remainingBalance: updatedBalance,
      ),
    );
  }
}

class _TransactionEntrySheet extends StatefulWidget {
  final KhataAccount account;
  final String initialType;

  const _TransactionEntrySheet({
    required this.account,
    required this.initialType,
  });

  @override
  State<_TransactionEntrySheet> createState() => _TransactionEntrySheetState();
}

class _TransactionEntrySheetState extends State<_TransactionEntrySheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  late String _type;
  String _paymentMode = 'CASH';
  DateTime _entryDate = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool get _isDiya => _type == 'DIYA';
  Color get _accentColor => _isDiya ? AppColors.diyaRed : AppColors.milaGreen;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _entryDate,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _entryDate = picked);
    }
  }

  Future<void> _save() async {
    final raw = _amountController.text.replaceAll(',', '').trim();
    final amount = double.tryParse(raw);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Sahi rashi (amount) dalein.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final tx = await SupabaseService.instance.addTransaction(
        khataId: widget.account.id,
        type: _type,
        amount: amount,
        paymentMode: _paymentMode,
        note: _noteController.text,
        entryDate: _entryDate,
      );
      if (mounted) Navigator.of(context).pop(tx);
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
              widget.account.customerName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              _isDiya
                  ? 'Aur Paisa Diya (Udhaar Entry)'
                  : 'Paisa Mila (Jama Entry)',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _accentColor,
              ),
            ),
            const SizedBox(height: 16),

            // Toggle entry type when receiving money (MILA vs BYAJ_JAMA)
            if (!_isDiya) ...[
              Row(
                children: [
                  Expanded(
                    child: _ModeChoiceButton(
                      label: 'Paisa Mila (Jama)',
                      selected: _type == 'MILA',
                      color: AppColors.milaGreen,
                      onTap: () => setState(() => _type = 'MILA'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ModeChoiceButton(
                      label: 'Sirf Byaj Jama',
                      selected: _type == 'BYAJ_JAMA',
                      color: AppColors.byajAmber,
                      onTap: () => setState(() => _type = 'BYAJ_JAMA'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],

            TextField(
              controller: _amountController,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
              ],
              style: AppTheme.moneyStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: _accentColor,
              ),
              decoration: const InputDecoration(
                prefixText: '₹ ',
                labelText: 'Rashi / Amount',
                hintText: '5000',
              ),
            ),
            const SizedBox(height: 10),
            // Quick preset amount chips + "Poora Baki Bharein" for Jama
            Builder(
              builder: (_) {
                final balance = SupabaseService.instance
                    .summaryForAccount(widget.account)
                    .remainingBalance;
                return Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (!_isDiya && balance > 0)
                      ActionChip(
                        label: Text(
                          'Poora Baki (${Formatters.inr(balance)})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.milaGreen,
                          ),
                        ),
                        backgroundColor: AppColors.milaGreenSoft,
                        side: BorderSide(
                          color: AppColors.milaGreen.withOpacity(0.45),
                        ),
                        onPressed: () {
                          _amountController.text = balance % 1 == 0
                              ? balance.toInt().toString()
                              : balance.toStringAsFixed(2);
                        },
                      ),
                    ...[1000, 2000, 5000, 10000].map((preset) {
                      return ActionChip(
                        label: Text(
                          Formatters.inr(preset),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        backgroundColor: AppColors.background,
                        side: const BorderSide(color: AppColors.divider),
                        onPressed: () {
                          _amountController.text = preset.toString();
                        },
                      );
                    }),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),

            // Payment Mode selector
            Row(
              children: [
                Expanded(
                  child: _ModeChoiceButton(
                    label: 'CASH (Nagad)',
                    selected: _paymentMode == 'CASH',
                    color: AppColors.primary,
                    onTap: () => setState(() => _paymentMode = 'CASH'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeChoiceButton(
                    label: 'UPI / Online',
                    selected: _paymentMode == 'UPI',
                    color: AppColors.primary,
                    onTap: () => setState(() => _paymentMode = 'UPI'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Date Picker row
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_rounded,
                        size: 20, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Text(
                      'Tarikh: ${Formatters.date(_entryDate)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'Badlein',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note (Optional)',
                hintText: 'e.g., GPay se mila / dukaan pe diya',
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.diyaRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            const SizedBox(height: 18),
            SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accentColor,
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
                      : (_isDiya ? 'Save DIYA Entry' : 'Save JAMA Entry'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChoiceButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _ModeChoiceButton({
    required this.label,
    required this.selected,
    required this.color,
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
          color: selected ? color.withOpacity(0.12) : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : AppColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: selected ? color : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _WhatsAppParchiSheet extends StatelessWidget {
  final KhataAccount account;
  final KhataTransaction transaction;
  final double remainingBalance;

  const _WhatsAppParchiSheet({
    required this.account,
    required this.transaction,
    required this.remainingBalance,
  });

  @override
  Widget build(BuildContext context) {
    final isDiya = transaction.isDiya;
    final color = isDiya ? AppColors.diyaRed : AppColors.milaGreen;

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
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.check_rounded, color: color, size: 32),
          ),
          const SizedBox(height: 12),
          const Text(
            'Entry Save Ho Gayi!',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${account.customerName} • ${Formatters.inr(transaction.amount)} (${transaction.paymentMode})',
            style: AppTheme.moneyStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Baki Balance: ${Formatters.inr(remainingBalance)}',
            style: AppTheme.moneyStyle(
              fontSize: 15,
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
                final ok = await WhatsAppHelper.sendParchi(
                  account: account,
                  transaction: transaction,
                  remainingBalance: remainingBalance,
                );
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('WhatsApp open nahi ho paaya.'),
                    ),
                  );
                }
                if (context.mounted) Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.chat_rounded),
              label: const Text('Send WhatsApp Parchi'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: TextButton(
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
          ),
        ],
      ),
    );
  }
}
