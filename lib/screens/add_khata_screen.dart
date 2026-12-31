import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'khata_detail_screen.dart';

/// Center (+) Action Screen — Fast 15-second form to start a new Khata.
class AddKhataScreen extends StatefulWidget {
  const AddKhataScreen({super.key});

  @override
  State<AddKhataScreen> createState() => _AddKhataScreenState();
}

class _AddKhataScreenState extends State<AddKhataScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _amountController = TextEditingController();
  final _rateController = TextEditingController(text: '2');
  final _guarantorController = TextEditingController();

  String _interestType = 'monthly_percent'; // 'monthly_percent' | 'fixed' | 'none'
  String _paymentMode = 'CASH';
  DateTime _startDate = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _amountController.dispose();
    _rateController.dispose();
    _guarantorController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _startDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0;
    final rate = _interestType == 'none'
        ? 0.0
        : (double.tryParse(_rateController.text.trim()) ?? 0.0);

    setState(() => _saving = true);

    try {
      final created = await SupabaseService.instance.createKhata(
        customerName: _nameController.text,
        phone: _phoneController.text,
        guarantorName: _guarantorController.text,
        principalAmount: amount,
        interestType: _interestType,
        interestRate: rate,
        startDate: _startDate,
        paymentMode: _paymentMode,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => KhataDetailScreen(accountId: created.id),
        ),
      );
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Khata save nahi hua: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Naya Khata Shuru Karein'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            _FormCard(
              children: [
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Customer ka Naam *',
                    hintText: 'e.g., Ramesh Kumar',
                    prefixIcon: Icon(Icons.person_rounded),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Customer ka naam likhein';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d+\s-]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number *',
                    hintText: 'e.g., 9876543210',
                    prefixIcon: Icon(Icons.phone_rounded),
                  ),
                  validator: (v) {
                    final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                    if (digits.length < 10) {
                      return '10-digit mobile number dalein';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                  ],
                  style: AppTheme.moneyStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.diyaRed,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Kitna Paisa Diya (Amount) *',
                    hintText: '50000',
                    prefixText: '₹ ',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (v) {
                    final amt = double.tryParse((v ?? '').trim());
                    if (amt == null || amt <= 0) {
                      return 'Sahi rashi (amount) dalein';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [5000, 10000, 20000, 50000, 100000].map((preset) {
                    return ActionChip(
                      label: Text(
                        Formatters.inr(preset),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      backgroundColor: AppColors.primaryLight,
                      side: const BorderSide(color: AppColors.primaryBorder),
                      onPressed: () {
                        setState(() {
                          _amountController.text = preset.toString();
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Byaj (Interest) Section
            _FormCard(
              children: [
                const Text(
                  'Byaj ka Tarika (Interest Type)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _SelectPill(
                      label: '% Mahina / Sekda',
                      selected: _interestType == 'monthly_percent',
                      onTap: () => setState(() {
                        _interestType = 'monthly_percent';
                        if (_rateController.text == '0') {
                          _rateController.text = '2';
                        }
                      }),
                    ),
                    _SelectPill(
                      label: 'Fix Amount',
                      selected: _interestType == 'fixed',
                      onTap: () => setState(() {
                        _interestType = 'fixed';
                      }),
                    ),
                    _SelectPill(
                      label: 'Bina Byaj',
                      selected: _interestType == 'none',
                      onTap: () => setState(() {
                        _interestType = 'none';
                      }),
                    ),
                  ],
                ),
                if (_interestType != 'none') ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _rateController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                    ],
                    style: AppTheme.moneyStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      labelText: _interestType == 'monthly_percent'
                          ? 'Byaj Dar (₹ Sekda / % Mahina)'
                          : 'Fix Byaj (₹ per Mahina)',
                      hintText:
                          _interestType == 'monthly_percent' ? '2.0' : '1000',
                      prefixText:
                          _interestType == 'fixed' ? '₹ ' : null,
                      suffixText:
                          _interestType == 'monthly_percent' ? '% / mahina' : '/ mahina',
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (v) {
                      if (_interestType == 'none') return null;
                      final rate = double.tryParse((v ?? '').trim());
                      if (rate == null || rate < 0) {
                        return 'Sahi byaj rate dalein';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  Builder(
                    builder: (_) {
                      final amt = double.tryParse(
                            _amountController.text.replaceAll(',', '').trim(),
                          ) ??
                          0;
                      final rate = double.tryParse(
                            _rateController.text.trim(),
                          ) ??
                          0;
                      final monthlyByaj = _interestType == 'monthly_percent'
                          ? amt * (rate / 100.0)
                          : rate;
                      if (monthlyByaj <= 0) return const SizedBox.shrink();
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.byajAmberSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.byajAmber.withOpacity(0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calculate_rounded,
                              size: 18,
                              color: AppColors.byajAmber,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Mahine ka Byaj lagbhag: ${Formatters.inr(monthlyByaj)} / month',
                                style: AppTheme.moneyStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.byajAmber,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),

            const SizedBox(height: 14),

            // Date, Mode & Optional Guarantor
            _FormCard(
              children: [
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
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
                          'Tarikh: ${Formatters.date(_startDate)}',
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
                const Text(
                  'Payment Mode',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _SelectPill(
                        label: 'CASH (Nagad)',
                        selected: _paymentMode == 'CASH',
                        expand: true,
                        onTap: () => setState(() => _paymentMode = 'CASH'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SelectPill(
                        label: 'UPI / Online',
                        selected: _paymentMode == 'UPI',
                        expand: true,
                        onTap: () => setState(() => _paymentMode = 'UPI'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _guarantorController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Zamanatdar / Guarantor Name (Optional)',
                    hintText: 'Agar koi zamanatdar hai to naam likhein',
                    prefixIcon: Icon(Icons.verified_user_outlined),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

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
                  _saving ? 'Khata Save ho raha hai...' : 'Khata Save Karein',
                  style: const TextStyle(fontSize: 17),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  final List<Widget> children;

  const _FormCard({required this.children});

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

class _SelectPill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool expand;
  final VoidCallback onTap;

  const _SelectPill({
    required this.label,
    required this.selected,
    this.expand = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: expand ? Alignment.center : null,
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (selected) ...[
              const Icon(Icons.check_rounded,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
