import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';

/// Profile Selector ("Vijay Kumar" / "Partner") + 4-digit PIN keypad + PIN Reset system.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final SupabaseService _service = SupabaseService.instance;
  AppUser? _selectedUser;
  String _pin = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceUpdate);
    _autoSelectFirstUser();
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceUpdate);
    super.dispose();
  }

  void _onServiceUpdate() {
    if (!mounted) return;
    _autoSelectFirstUser();
    setState(() {});
  }

  void _autoSelectFirstUser() {
    if (_selectedUser == null && _service.users.isNotEmpty) {
      _selectedUser = _service.users.first;
    } else if (_selectedUser != null) {
      final updated = _service.users.where((u) => u.id == _selectedUser!.id);
      if (updated.isNotEmpty) _selectedUser = updated.first;
    }
  }

  void _onDigitTap(String digit) {
    if (_selectedUser == null) return;
    if (_pin.length >= 4) return;
    HapticFeedback.lightImpact();

    setState(() {
      _error = null;
      _pin += digit;
    });

    if (_pin.length == 4) {
      _verifyPin();
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _error = null;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  void _onClear() {
    HapticFeedback.selectionClick();
    setState(() {
      _error = null;
      _pin = '';
    });
  }

  Future<void> _verifyPin() async {
    final user = _selectedUser;
    if (user == null) return;

    if (_service.verifyPin(user, _pin)) {
      HapticFeedback.mediumImpact();
      await _service.saveLocalUser(user);
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _error = 'Incorrect PIN. Please enter the correct 4-digit PIN.';
        _pin = '';
      });
    }
  }

  Future<void> _openPinResetSheet() async {
    final user = _selectedUser;
    if (user == null) return;

    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PinResetSheet(user: user),
    );

    if (updated == true && mounted) {
      setState(() {
        _pin = '';
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PIN updated successfully for ${user.name}.'),
          backgroundColor: AppColors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final users = _service.users;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Logo & Header
                  Column(
                    children: [
                      const SizedBox(height: 12),
                      Container(
                        width: 108,
                        height: 108,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: AppTheme.cardShadow,
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/icon/logo.png',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'VR Jeevan',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Digital Loan & EMI Ledger',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  if (_service.isLoading && users.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child:
                          CircularProgressIndicator(color: AppColors.primary),
                    )
                  else if (users.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius:
                            BorderRadius.circular(AppTheme.cardRadius),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.cloud_off_rounded,
                              color: AppColors.red, size: 36),
                          const SizedBox(height: 10),
                          Text(
                            _service.errorMessage ??
                                'No user profiles found in Supabase.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: _service.refreshAll,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    // 2-Button Profile Selector
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Select Your Profile',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: users.take(2).map((user) {
                            final selected = _selectedUser?.id == user.id;
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: user == users.first && users.length > 1
                                      ? 12
                                      : 0,
                                ),
                                child: InkWell(
                                  onTap: () {
                                    setState(() {
                                      _selectedUser = user;
                                      _pin = '';
                                      _error = null;
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(16),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    height: 64,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? AppColors.primary
                                          : AppColors.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: selected
                                            ? AppColors.primary
                                            : AppColors.divider,
                                        width: 1.8,
                                      ),
                                      boxShadow: AppTheme.cardShadow,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          user.role == 'owner'
                                              ? Icons.person_rounded
                                              : Icons.badge_rounded,
                                          color: selected
                                              ? Colors.white
                                              : AppColors.primary,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            user.name,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: selected
                                                  ? Colors.white
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    // PIN Dots
                    Column(
                      children: [
                        Text(
                          _selectedUser != null
                              ? 'Enter 4-digit PIN for ${_selectedUser!.name}'
                              : 'Enter 4-digit PIN',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(4, (index) {
                            final filled = index < _pin.length;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: filled
                                    ? AppColors.primary
                                    : AppColors.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _error != null
                                      ? AppColors.red
                                      : (filled
                                          ? AppColors.primary
                                          : AppColors.textMuted),
                                  width: 2,
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 22,
                          child: _error != null
                              ? Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.red,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                )
                              : null,
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    _PinKeypad(
                      onDigit: _onDigitTap,
                      onBackspace: _onBackspace,
                      onClear: _onClear,
                    ),

                    TextButton.icon(
                      onPressed: _openPinResetSheet,
                      icon: const Icon(Icons.lock_reset_rounded, size: 18),
                      label: const Text(
                        'Forgot / Reset PIN?',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 4),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable 2-step verified PIN Reset / Change PIN modal sheet.
/// - Inside app (`requireCurrentPin == true`): verifies Current 4-digit PIN.
/// - On Login screen (`requireCurrentPin == false`): strictly verifies identity
///   using the account's Secret Recovery Key (or Owner PIN for Partner).
class PinResetSheet extends StatefulWidget {
  final AppUser user;
  final bool requireCurrentPin;

  const PinResetSheet({
    super.key,
    required this.user,
    this.requireCurrentPin = false,
  });

  @override
  State<PinResetSheet> createState() => _PinResetSheetState();
}

class _PinResetSheetState extends State<PinResetSheet> {
  final _oldPinController = TextEditingController();
  final _verifyController = TextEditingController();
  final _newPinController = TextEditingController();
  final _confirmPinController = TextEditingController();

  bool _identityVerified = false;
  bool _useOwnerPin = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Inside the app we verify current PIN directly on the same step.
    _identityVerified = widget.requireCurrentPin;
  }

  @override
  void dispose() {
    _oldPinController.dispose();
    _verifyController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  void _verifyIdentity() {
    final entered = _verifyController.text.trim();
    if (entered.isEmpty) {
      setState(() {
        _error = _useOwnerPin
            ? 'Please enter the Owner\'s 4-digit PIN.'
            : 'Please enter your Secret Recovery Key.';
      });
      return;
    }

    final service = SupabaseService.instance;
    final ok = _useOwnerPin
        ? service.verifyOwnerPin(entered)
        : (entered == widget.user.recoveryCode);

    if (!ok) {
      HapticFeedback.heavyImpact();
      setState(() {
        _error = _useOwnerPin
            ? 'Incorrect Owner PIN. Verification failed.'
            : 'Incorrect Recovery Key. Identity could not be verified.';
      });
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() {
      _identityVerified = true;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final oldPin = _oldPinController.text.trim();
    final newPin = _newPinController.text.trim();
    final confirmPin = _confirmPinController.text.trim();

    if (widget.requireCurrentPin && oldPin != widget.user.pinCode) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Current PIN is incorrect.');
      return;
    }
    if (newPin.length != 4 || int.tryParse(newPin) == null) {
      setState(() => _error = 'New PIN must be exactly 4 digits.');
      return;
    }
    if (newPin != confirmPin) {
      setState(() => _error = 'New PIN and Confirm PIN do not match.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await SupabaseService.instance.updateUserPin(
        user: widget.user,
        newPin: newPin,
      );
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() {
        _error = 'Failed to update PIN: $e';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isPartner = widget.user.role != 'owner';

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
              widget.requireCurrentPin
                  ? 'Change PIN'
                  : (_identityVerified
                      ? 'Set New PIN'
                      : 'Verify Identity First'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Profile: ${widget.user.name}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 14),

            // STEP 1: Strict Identity Verification (for Forgot / Reset PIN)
            if (!_identityVerified) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.amberSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.amber.withOpacity(0.45),
                  ),
                ),
                child: Text(
                  _useOwnerPin
                      ? 'Enter the Owner (Vijay Kumar) 4-digit PIN to authorize resetting ${widget.user.name}\'s PIN.'
                      : 'To prevent unauthorized access, enter your Secret Recovery Key before resetting your PIN.',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.amberText,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (isPartner) ...[
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Recovery Key')),
                        selected: !_useOwnerPin,
                        showCheckmark: false,
                        onSelected: (_) => setState(() {
                          _useOwnerPin = false;
                          _verifyController.clear();
                          _error = null;
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Owner PIN')),
                        selected: _useOwnerPin,
                        showCheckmark: false,
                        onSelected: (_) => setState(() {
                          _useOwnerPin = true;
                          _verifyController.clear();
                          _error = null;
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _verifyController,
                obscureText: true,
                keyboardType:
                    _useOwnerPin ? TextInputType.number : TextInputType.text,
                maxLength: _useOwnerPin ? 4 : 20,
                inputFormatters: _useOwnerPin
                    ? [FilteringTextInputFormatter.digitsOnly]
                    : null,
                decoration: InputDecoration(
                  labelText: _useOwnerPin
                      ? 'Owner 4-Digit PIN'
                      : 'Secret Recovery Key',
                  prefixIcon: Icon(_useOwnerPin
                      ? Icons.admin_panel_settings_rounded
                      : Icons.verified_user_rounded),
                  counterText: '',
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
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _verifyIdentity,
                  icon: const Icon(Icons.verified_rounded),
                  label: const Text('Verify Identity'),
                ),
              ),
            ] else ...[
              // STEP 2: Verified -> Allow setting a new PIN
              if (!widget.requireCurrentPin)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.greenSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.green.withOpacity(0.4),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle_rounded,
                          color: AppColors.green, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Identity verified! You can now set a new PIN.',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.green,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (widget.requireCurrentPin) ...[
                TextField(
                  controller: _oldPinController,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Current 4-Digit PIN',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _newPinController,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'New 4-Digit PIN',
                  prefixIcon: Icon(Icons.pin_rounded),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmPinController,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Confirm New PIN',
                  prefixIcon: Icon(Icons.check_circle_outline_rounded),
                  counterText: '',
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
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_rounded),
                  label: Text(_saving ? 'Saving...' : 'Save New PIN'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PinKeypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  const _PinKeypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['C', '0', '<'],
    ];

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        children: rows.map((row) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: row.map((key) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: _KeypadButton(
                      label: key,
                      onTap: () {
                        if (key == '<') {
                          onBackspace();
                        } else if (key == 'C') {
                          onClear();
                        } else {
                          onDigit(key);
                        }
                      },
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _KeypadButton({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isAction = label == 'C' || label == '<';

    return Material(
      color: isAction ? AppColors.background : AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.divider),
            boxShadow: isAction ? null : AppTheme.cardShadow,
          ),
          child: label == '<'
              ? const Icon(
                  Icons.backspace_outlined,
                  size: 24,
                  color: AppColors.textPrimary,
                )
              : Text(
                  label,
                  style: TextStyle(
                    fontSize: isAction ? 18 : 26,
                    fontWeight: FontWeight.w700,
                    color: isAction
                        ? AppColors.textSecondary
                        : AppColors.textPrimary,
                  ),
                ),
        ),
      ),
    );
  }
}
