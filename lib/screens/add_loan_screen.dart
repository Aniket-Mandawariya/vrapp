import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/math_expert.dart';
import 'loan_detail_screen.dart';

/// Center (+) Action Modal — Fast 15-second Loan Creator with Live Math Expert Engine.
class AddLoanScreen extends StatefulWidget {
  const AddLoanScreen({super.key});

  @override
  State<AddLoanScreen> createState() => _AddLoanScreenState();
}

class _AddLoanScreenState extends State<AddLoanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _guarantorController = TextEditingController();
  final _principalController = TextEditingController(text: '50000');
  final _installmentsController = TextEditingController(text: '10');
  final _interestValueController = TextEditingController(text: '55000');
  final _fileChargeController = TextEditingController(text: '1000');

  String _frequency = 'weekly'; // 'weekly' | 'daily' | 'monthly'
  InterestMode _interestMode = InterestMode.totalReturn;
  bool _fileChargeIsPercent = false;
  String _fileChargeMode = 'deducted'; // 'deducted' | 'separate'
  DateTime _startDate = DateTime.now();
  bool _showSchedule = false;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _guarantorController.dispose();
    _principalController.dispose();
    _installmentsController.dispose();
    _interestValueController.dispose();
    _fileChargeController.dispose();
    super.dispose();
  }

  LoanMathPlan get _livePlan {
    final principal =
        double.tryParse(_principalController.text.replaceAll(',', '').trim()) ??
            0;
    final count = int.tryParse(_installmentsController.text.trim()) ?? 1;
    final interestVal =
        double.tryParse(_interestValueController.text.trim()) ?? 0;
    final fileVal = double.tryParse(_fileChargeController.text.trim()) ?? 0;

    return MathExpert.calculateLoan(
      principalAmount: principal,
      totalInstallments: count,
      frequency: _frequency,
      interestMode: _interestMode,
      interestValue: interestVal,
      fileChargeValue: fileVal,
      fileChargeIsPercent: _fileChargeIsPercent,
      fileChargeMode: _fileChargeMode,
      startDate: _startDate,
    );
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final plan = _livePlan;
    if (plan.principalAmount <= 0) return;

    setState(() => _saving = true);
    try {
      final created = await SupabaseService.instance.createLoanWithSchedule(
        customerName: _nameController.text,
        phone: _phoneController.text,
        guarantorName: _guarantorController.text,
        startDate: _startDate,
        plan: plan,
      );
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => LoanDetailScreen(loanId: created.id),
        ),
      );
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Loan save nahi hua: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _livePlan;
    final unit = MathExpert.frequencyUnit(_frequency);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Naya Loan Banayein'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
          children: [
            // Customer Info
            _CardSection(
              children: [
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Customer ka Naam *',
                    prefixIcon: Icon(Icons.person_rounded),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Naam likhein' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d+\s-]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number *',
                    prefixIcon: Icon(Icons.phone_rounded),
                  ),
                  validator: (v) {
                    final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                    return digits.length < 10 ? '10-digit number dalein' : null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _guarantorController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Zamanatdar / Guarantor (Optional)',
                    prefixIcon: Icon(Icons.verified_user_outlined),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // 4 Simple Math Expert Inputs
            _CardSection(
              children: [
                // 1. Loan Amount
                TextFormField(
                  controller: _principalController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                  ],
                  onChanged: (_) => setState(() {}),
                  style: AppTheme.moneyStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                  decoration: const InputDecoration(
                    labelText: '1. Loan Amount (Principal) *',
                    prefixText: '₹ ',
                  ),
                  validator: (v) {
                    final val = double.tryParse((v ?? '').trim());
                    return (val == null || val <= 0)
                        ? 'Sahi loan amount dalein'
                        : null;
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [10000, 20000, 50000, 100000].map((preset) {
                    return ActionChip(
                      label: Text(
                        Formatters.inr(preset),
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      onPressed: () {
                        setState(() {
                          _principalController.text = '$preset';
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // 2. Duration / Installments + Frequency
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _installmentsController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: '2. Kitni Kist *',
                          hintText: '10',
                        ),
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          return (n == null || n < 1 || n > 120)
                              ? '1–120'
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: InkWell(
                        onTap: _pickStartDate,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 54,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.divider),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today_rounded,
                                  size: 18, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  Formatters.date(_startDate),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _ChoicePill(
                      label: 'Weekly',
                      selected: _frequency == 'weekly',
                      onTap: () => setState(() => _frequency = 'weekly'),
                    ),
                    const SizedBox(width: 8),
                    _ChoicePill(
                      label: 'Daily',
                      selected: _frequency == 'daily',
                      onTap: () => setState(() => _frequency = 'daily'),
                    ),
                    const SizedBox(width: 8),
                    _ChoicePill(
                      label: 'Monthly',
                      selected: _frequency == 'monthly',
                      onTap: () => setState(() => _frequency = 'monthly'),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // 3. Interest / Return Setup
                const Text(
                  '3. Interest / Wapasi Setup',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _ChoicePill(
                      label: 'Total Return',
                      selected: _interestMode == InterestMode.totalReturn,
                      onTap: () => setState(() {
                        _interestMode = InterestMode.totalReturn;
                        _interestValueController.text =
                            (plan.principalAmount * 1.1).round().toString();
                      }),
                    ),
                    const SizedBox(width: 6),
                    _ChoicePill(
                      label: 'Flat %',
                      selected: _interestMode == InterestMode.flatPercent,
                      onTap: () => setState(() {
                        _interestMode = InterestMode.flatPercent;
                        _interestValueController.text = '10';
                      }),
                    ),
                    const SizedBox(width: 6),
                    _ChoicePill(
                      label: '0% (No)',
                      selected: _interestMode == InterestMode.none,
                      onTap: () => setState(() {
                        _interestMode = InterestMode.none;
                      }),
                    ),
                  ],
                ),
                if (_interestMode != InterestMode.none) ...[
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _interestValueController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                    ],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _interestMode == InterestMode.totalReturn
                          ? 'Total Wapas Lena Hai (₹)'
                          : 'Total Flat Interest (%)',
                      prefixText:
                          _interestMode == InterestMode.totalReturn ? '₹ ' : null,
                      suffixText:
                          _interestMode == InterestMode.flatPercent ? '%' : null,
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                // 4. File Charge / Processing Fee
                const Text(
                  '4. File Charge / Processing Fee',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _fileChargeController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'File Charge',
                          prefixText: _fileChargeIsPercent ? null : '₹ ',
                          suffixText: _fileChargeIsPercent ? '%' : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ToggleButtons(
                      isSelected: [!_fileChargeIsPercent, _fileChargeIsPercent],
                      onPressed: (i) =>
                          setState(() => _fileChargeIsPercent = i == 1),
                      borderRadius: BorderRadius.circular(12),
                      selectedColor: Colors.white,
                      fillColor: AppColors.primary,
                      constraints:
                          const BoxConstraints(minWidth: 44, minHeight: 48),
                      children: const [
                        Text('₹', style: TextStyle(fontWeight: FontWeight.w800)),
                        Text('%', style: TextStyle(fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _ChoicePill(
                      label: 'Loan se Kaato (Deduct)',
                      selected: _fileChargeMode == 'deducted',
                      onTap: () =>
                          setState(() => _fileChargeMode = 'deducted'),
                    ),
                    const SizedBox(width: 8),
                    _ChoicePill(
                      label: 'Alag se Lo (Separate)',
                      selected: _fileChargeMode == 'separate',
                      onTap: () =>
                          setState(() => _fileChargeMode = 'separate'),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Live Math Expert Preview Box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.primary, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.calculate_rounded,
                          color: AppColors.primary, size: 22),
                      SizedBox(width: 8),
                      Text(
                        'Live Math Expert Preview',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _PreviewRow(
                    label: 'Cash to Give (Net Disbursed)',
                    value: Formatters.inr(plan.netDisbursed),
                    bold: true,
                    color: AppColors.red,
                  ),
                  _PreviewRow(
                    label: 'File Charge (Direct Profit)',
                    value: Formatters.inr(plan.fileCharge),
                    color: AppColors.primary,
                  ),
                  _PreviewRow(
                    label: 'Total Interest',
                    value: Formatters.inr(plan.interestAmount),
                  ),
                  _PreviewRow(
                    label: 'Total Repayable Amount',
                    value: Formatters.inr(plan.totalRepayable),
                    bold: true,
                  ),
                  const Divider(height: 18, color: AppColors.primaryBorder),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Per-Installment EMI',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          if (plan.hasRoundingAdjustment)
                            Text(
                              'Last kist: ${Formatters.inr(plan.finalEmiAmount)} (auto-adjusted)',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.amberText,
                              ),
                            ),
                        ],
                      ),
                      Text(
                        '${Formatters.inr(plan.baseEmiAmount)} / $unit',
                        style: AppTheme.moneyStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppColors.greenSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppColors.green.withOpacity(0.35)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Net Profit (Kamai)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.green,
                          ),
                        ),
                        Text(
                          Formatters.inr(plan.totalNetProfit),
                          style: AppTheme.moneyStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _showSchedule = !_showSchedule),
                    icon: Icon(_showSchedule
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded),
                    label: Text(
                      _showSchedule
                          ? 'Schedule Chhupayein'
                          : 'Dekhein saari ${plan.totalInstallments} Kist Dates',
                    ),
                  ),
                  if (_showSchedule) ...[
                    const Divider(height: 8, color: AppColors.primaryBorder),
                    ...plan.schedule.map(
                      (s) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Kist #${s.emiNumber}  •  ${Formatters.date(s.dueDate)}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              Formatters.inr(s.expectedAmount),
                              style: AppTheme.moneyStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 18),

            SizedBox(
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_rounded, size: 24),
                label: Text(
                  _saving
                      ? 'Loan & Kist Card Save ho raha hai...'
                      : 'Loan + ${plan.totalInstallments} Kist Save Karein',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardSection extends StatelessWidget {
  final List<Widget> children;

  const _CardSection({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.divider),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.background,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.divider,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color color;

  const _PreviewRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.color = AppColors.textPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: AppTheme.moneyStyle(
              fontSize: bold ? 16 : 14,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
