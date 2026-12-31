import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/installment.dart';
import '../models/loan.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/emi_payment_modal.dart';
import 'loan_detail_screen.dart';
import 'login_screen.dart';

/// Tab 1: Today / Home Dashboard
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _dueTab = 'today'; // 'today' | 'overdue' | 'upcoming'

  @override
  Widget build(BuildContext context) {
    final service = SupabaseService.instance;

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final user = service.currentUser;
        final collectedToday = service.todayCollected;
        final dueTodayTotal = service.todayDueTotal;
        final marketPending = service.marketPending;
        final totalProfit = service.totalKamai;

        final dueTodayList = service.dueTodayInstallments;
        final overdueList = service.overdueInstallments;
        final upcomingList = service.upcomingInstallments;

        final activeList = switch (_dueTab) {
          'overdue' => overdueList,
          'upcoming' => upcomingList,
          _ => dueTodayList,
        };

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                ClipOval(
                  child: Image.asset(
                    'assets/icon/logo.png',
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'VR Jeevan',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: service.isSynced
                                ? AppColors.green
                                : AppColors.amber,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          service.isSynced ? 'Synced' : 'Connecting...',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: service.isSynced
                                ? AppColors.green
                                : AppColors.amberText,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              if (user != null)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: ActionChip(
                    avatar: const Icon(
                      Icons.person_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    label: Text(
                      user.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    backgroundColor: AppColors.primaryLight,
                    side: const BorderSide(color: AppColors.primaryBorder),
                    onPressed: () => _openProfileMenu(context, service),
                  ),
                ),
            ],
          ),
          body: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: service.refreshAll,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 108),
              children: [
                // Hero Summary Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: AppTheme.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Today's Collection",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFD1FAE5),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            Formatters.inr(collectedToday),
                            style: AppTheme.moneyStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '/ ${Formatters.inr(dueTodayTotal)} due',
                            style: AppTheme.moneyStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFA7F3D0),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _HeroMetricBox(
                              label: 'Total Pending',
                              value: Formatters.inr(marketPending),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _HeroMetricBox(
                              label: 'Total Profit',
                              value: Formatters.inr(totalProfit),
                              subLabel: 'File Charge + Interest',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Smart Due Filter Pills
                Row(
                  children: [
                    _DueFilterPill(
                      label: 'Due Today (${dueTodayList.length})',
                      selected: _dueTab == 'today',
                      activeColor: AppColors.amberText,
                      activeBg: AppColors.amberSoft,
                      onTap: () => setState(() => _dueTab = 'today'),
                    ),
                    const SizedBox(width: 8),
                    _DueFilterPill(
                      label: 'Overdue (${overdueList.length})',
                      selected: _dueTab == 'overdue',
                      activeColor: AppColors.red,
                      activeBg: AppColors.redSoft,
                      onTap: () => setState(() => _dueTab = 'overdue'),
                    ),
                    const SizedBox(width: 8),
                    _DueFilterPill(
                      label: 'Upcoming (${upcomingList.length})',
                      selected: _dueTab == 'upcoming',
                      activeColor: AppColors.primary,
                      activeBg: AppColors.primaryLight,
                      onTap: () => setState(() => _dueTab = 'upcoming'),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                if (service.isLoading && activeList.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary),
                    ),
                  )
                else if (activeList.isEmpty)
                  _EmptyDueCard(tab: _dueTab)
                else
                  ...activeList.map((inst) {
                    final loan = service.loanById(inst.loanId);
                    if (loan == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _DueInstallmentCard(
                        loan: loan,
                        installment: inst,
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openProfileMenu(
    BuildContext context,
    SupabaseService service,
  ) async {
    final user = service.currentUser;
    if (user == null) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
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
              user.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              user.role == 'owner' ? 'Owner Account' : 'Partner Account',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  final ok = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => PinResetSheet(
                      user: user,
                      requireCurrentPin: true,
                    ),
                  );
                  if (ok == true && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Your PIN has been changed.'),
                        backgroundColor: AppColors.green,
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.lock_reset_rounded),
                label: const Text('Change PIN'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await _openRecoveryKeyDialog(context, service, user);
                },
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('Set Secret Recovery Key'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await service.logout();
                },
                icon: const Icon(Icons.switch_account_rounded),
                label: const Text('Switch Profile / Sign Out'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRecoveryKeyDialog(
    BuildContext context,
    SupabaseService service,
    AppUser user,
  ) async {
    final pinCtrl = TextEditingController();
    final keyCtrl = TextEditingController();
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Set Secret Recovery Key'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'This secret key is required to reset your PIN if you forget it.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Current 4-Digit PIN',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: keyCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'New Recovery Key (min 4 chars)',
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (pinCtrl.text.trim() != user.pinCode) {
                  setDialogState(() => error = 'Incorrect current PIN');
                  return;
                }
                if (keyCtrl.text.trim().length < 4) {
                  setDialogState(() => error = 'Enter at least 4 characters');
                  return;
                }
                await service.updateRecoveryCode(
                  user: user,
                  newCode: keyCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Recovery Key updated!'),
                      backgroundColor: AppColors.green,
                    ),
                  );
                }
              },
              child: const Text('Save Key'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMetricBox extends StatelessWidget {
  final String label;
  final String value;
  final String? subLabel;

  const _HeroMetricBox({
    required this.label,
    required this.value,
    this.subLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFFD1FAE5),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTheme.moneyStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          if (subLabel != null)
            Text(
              subLabel!,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Color(0xFFA7F3D0),
              ),
            ),
        ],
      ),
    );
  }
}

class _DueFilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color activeColor;
  final Color activeBg;
  final VoidCallback onTap;

  const _DueFilterPill({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.activeBg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? activeBg : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? activeColor : AppColors.divider,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? activeColor : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DueInstallmentCard extends StatelessWidget {
  final Loan loan;
  final Installment installment;

  const _DueInstallmentCard({
    required this.loan,
    required this.installment,
  });

  @override
  Widget build(BuildContext context) {
    final isOverdue = installment.isOverdue;
    final accent = isOverdue
        ? AppColors.red
        : (installment.isDueToday ? AppColors.amberText : AppColors.primary);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(
          color: isOverdue
              ? AppColors.red.withOpacity(0.4)
              : (installment.isDueToday
                  ? AppColors.amber.withOpacity(0.5)
                  : AppColors.divider),
        ),
        boxShadow: AppTheme.cardShadow,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => LoanDetailScreen(loanId: loan.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loan.customerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'EMI #${installment.emiNumber}/${loan.totalInstallments}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isOverdue
                              ? '${installment.daysOverdue}d overdue'
                              : Formatters.shortDate(installment.dueDate),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isOverdue
                                ? AppColors.red
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      Formatters.inr(installment.remainingAmount),
                      style: AppTheme.moneyStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                    if (installment.isPartial)
                      Text(
                        'Partial paid: ${Formatters.inr(installment.paidAmount)}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.amberText,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Call',
                onPressed: () => WhatsAppHelper.makeCall(loan.phone),
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: AppColors.primaryLight,
                  foregroundColor: AppColors.primary,
                ),
                icon: const Icon(Icons.call_rounded, size: 22),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () => showEmiPaymentModal(
                  context: context,
                  loan: loan,
                  installment: installment,
                ),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(74, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Pay',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyDueCard extends StatelessWidget {
  final String tab;

  const _EmptyDueCard({required this.tab});

  @override
  Widget build(BuildContext context) {
    final msg = switch (tab) {
      'overdue' => 'No overdue EMIs',
      'upcoming' => 'No upcoming EMIs',
      _ => 'No EMIs due today',
    };

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.event_available_rounded,
            size: 44,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 10),
          Text(
            msg,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tap the (+) button below to create a new loan.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
