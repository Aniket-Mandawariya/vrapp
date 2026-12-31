import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';

/// Profile Selector ("Papa" / "Partner") + Elder-friendly 4-digit PIN keypad.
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
        _error = 'Galat PIN! Kripya sahi 4-digit PIN dalein.';
        _pin = '';
      });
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
                      const SizedBox(height: 16),
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: AppTheme.cardShadow,
                        ),
                        child: const Icon(
                          Icons.menu_book_rounded,
                          color: Colors.white,
                          size: 38,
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
                        'Apna Digital Bahi-Khata',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // 2-Button Profile Selector
                  if (_service.isLoading && users.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: CircularProgressIndicator(color: AppColors.primary),
                    )
                  else if (users.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.cloud_off_rounded,
                              color: AppColors.diyaRed, size: 36),
                          const SizedBox(height: 10),
                          Text(
                            _service.errorMessage ??
                                'Supabase users table se data nahi mila.',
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
                            label: const Text('Dobara Koshish Karein'),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Kaun login kar raha hai?',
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
                                    height: 68,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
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
                                          size: 24,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            user.name,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 18,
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

                    const SizedBox(height: 26),

                    // PIN Dots
                    Column(
                      children: [
                        Text(
                          _selectedUser != null
                              ? '${_selectedUser!.name} ka 4-digit PIN dalein'
                              : '4-digit PIN dalein',
                          style: const TextStyle(
                            fontSize: 15,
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
                              margin: const EdgeInsets.symmetric(horizontal: 10),
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: filled
                                    ? AppColors.primary
                                    : AppColors.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _error != null
                                      ? AppColors.diyaRed
                                      : (filled
                                          ? AppColors.primary
                                          : AppColors.textMuted),
                                  width: 2,
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 22,
                          child: _error != null
                              ? Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: AppColors.diyaRed,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                )
                              : null,
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Big Elder-Friendly Keypad
                    _PinKeypad(
                      onDigit: _onDigitTap,
                      onBackspace: _onBackspace,
                      onClear: _onClear,
                    ),
                  ],

                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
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
            padding: const EdgeInsets.only(bottom: 12),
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
          height: 62,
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
