import 'package:flutter/material.dart';

import '../models/khata_account.dart';
import '../models/khata_transaction.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/transaction_modal.dart';
import 'khata_detail_screen.dart';

/// Tab 1: Aaj / Home Dashboard (Enhanced with Today strip, Mool/Byaj breakdown,
/// Cash/UPI split, 1-tap WhatsApp reminder, and live Recent Activity feed).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = SupabaseService.instance;

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final user = service.currentUser;
        final totalBaki = service.totalMarketBaki;
        final totalPrincipal = service.totalMarketPrincipal;
        final totalByaj = service.totalMarketByaj;
        final monthCollection = service.thisMonthCollection;
        final monthCash = service.thisMonthCashCollection;
        final monthUpi = service.thisMonthUpiCollection;
        final todayCollection = service.todayCollection;
        final todayGiven = service.todayGiven;
        final activeAccounts = service.activeSortedByLongestPending;
        final recentTx = service.recentTransactions(limit: 5);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            titleSpacing: 18,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'VR Jeevan',
                  style: TextStyle(
                    fontSize: 21,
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
                            ? AppColors.milaGreen
                            : AppColors.byajAmber,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      service.isSynced ? 'Live Synced' : 'Connecting...',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: service.isSynced
                            ? AppColors.milaGreen
                            : AppColors.byajAmber,
                      ),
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
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    backgroundColor: AppColors.primaryLight,
                    side: const BorderSide(color: AppColors.primaryBorder),
                    onPressed: () => _confirmSwitchUser(context, service),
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
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF065F46), Color(0xFF047857)],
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
                        'Total Market mein Baki',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFD1FAE5),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        Formatters.inr(totalBaki),
                        style: AppTheme.moneyStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Mool vs Byaj pills
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _HeroMiniPill(
                            label: 'Mool: ${Formatters.inr(totalPrincipal)}',
                          ),
                          _HeroMiniPill(
                            label: 'Byaj: ${Formatters.inr(totalByaj)}',
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.arrow_downward_rounded,
                                  color: Color(0xFF86EFAC),
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'Is Mahine Aaya',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Text(
                                  Formatters.inr(monthCollection),
                                  style: AppTheme.moneyStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFFDCFCE7),
                                  ),
                                ),
                              ],
                            ),
                            if (monthCollection > 0) ...[
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    'Cash: ${Formatters.inr(monthCash)}  •  UPI: ${Formatters.inr(monthUpi)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFD1FAE5),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Aaj ka Hisaab (Today Received / Given strip)
                Row(
                  children: [
                    Expanded(
                      child: _TodayStatCard(
                        icon: Icons.south_west_rounded,
                        label: 'Aaj Aaya (Jama)',
                        value: Formatters.inr(todayCollection),
                        color: AppColors.milaGreen,
                        bgColor: AppColors.milaGreenSoft,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TodayStatCard(
                        icon: Icons.north_east_rounded,
                        label: 'Aaj Diya (Udhaar)',
                        value: Formatters.inr(todayGiven),
                        color: AppColors.diyaRed,
                        bgColor: AppColors.diyaRedSoft,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // Section Title
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Active Khate / Byaj Baki',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${activeAccounts.length} Active',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                const Text(
                  'Sabse purane baki pehle dikhaye gaye hain',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),

                if (service.isLoading && activeAccounts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary),
                    ),
                  )
                else if (activeAccounts.isEmpty)
                  _EmptyActiveCard()
                else
                  ...activeAccounts.map(
                    (account) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _PendingKhataCard(account: account),
                    ),
                  ),

                // Live Recent Activity Feed (2-User Sync Visibility)
                if (recentTx.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Haal ki Entries (Live Sync)',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                      border: Border.all(color: AppColors.divider),
                      boxShadow: AppTheme.cardShadow,
                    ),
                    child: Column(
                      children: recentTx.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final tx = entry.value;
                        final acc = service.accountById(tx.khataId);
                        return Column(
                          children: [
                            _RecentActivityRow(
                              transaction: tx,
                              customerName: acc?.customerName ?? 'Customer',
                              addedBy: service.userNameById(tx.createdBy),
                              onTap: acc == null
                                  ? null
                                  : () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => KhataDetailScreen(
                                            accountId: acc.id,
                                          ),
                                        ),
                                      );
                                    },
                            ),
                            if (idx < recentTx.length - 1)
                              const Divider(height: 1, indent: 14, endIndent: 14),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmSwitchUser(
    BuildContext context,
    SupabaseService service,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Profile Badlein?'),
        content: Text(
          'Abhi "${service.currentUser?.name ?? ''}" login hain. Doosre profile (Papa / Partner) pe switch karein?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Nahi'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Haan, Switch Karein'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await service.logout();
    }
  }
}

class _HeroMiniPill extends StatelessWidget {
  final String label;

  const _HeroMiniPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFFECFDF5),
        ),
      ),
    );
  }
}

class _TodayStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  const _TodayStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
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
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: AppTheme.moneyStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingKhataCard extends StatelessWidget {
  final KhataAccount account;

  const _PendingKhataCard({required this.account});

  @override
  Widget build(BuildContext context) {
    final service = SupabaseService.instance;
    final summary = service.summaryForAccount(account);
    final isOverdue = summary.daysSinceLastPayment >= 30;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(
          color: isOverdue
              ? AppColors.byajAmber.withOpacity(0.45)
              : AppColors.divider,
        ),
        boxShadow: AppTheme.cardShadow,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => KhataDetailScreen(accountId: account.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.primaryLight,
                    child: Text(
                      Formatters.initials(account.customerName),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${summary.daysSinceLastPayment} din se pending',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isOverdue
                                ? AppColors.byajAmber
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Formatters.inr(summary.remainingBalance),
                        style: AppTheme.moneyStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: summary.remainingBalance > 0
                              ? AppColors.diyaRed
                              : AppColors.milaGreen,
                        ),
                      ),
                      const Text(
                        'Total Baki',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => WhatsAppHelper.makeCall(account.phone),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        side: const BorderSide(color: AppColors.divider),
                        foregroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      icon: const Icon(Icons.call_rounded, size: 18),
                      label: const Text('Call', style: TextStyle(fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => WhatsAppHelper.sendReminder(
                        account: account,
                        summary: summary,
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        side: const BorderSide(color: AppColors.divider),
                        foregroundColor: const Color(0xFF15803D),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label: const Text('Yaad', style: TextStyle(fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => showTransactionModal(
                        context: context,
                        account: account,
                        initialType: 'MILA',
                      ),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        backgroundColor: AppColors.milaGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Jama', style: TextStyle(fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentActivityRow extends StatelessWidget {
  final KhataTransaction transaction;
  final String customerName;
  final String addedBy;
  final VoidCallback? onTap;

  const _RecentActivityRow({
    required this.transaction,
    required this.customerName,
    required this.addedBy,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDiya = transaction.isDiya;
    final color = isDiya
        ? AppColors.diyaRed
        : (transaction.isByajJama ? AppColors.byajAmber : AppColors.milaGreen);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                isDiya ? Icons.north_east_rounded : Icons.south_west_rounded,
                color: color,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    '${Formatters.shortDate(transaction.entryDate)} • ${transaction.paymentMode} • by $addedBy',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${isDiya ? '-' : '+'} ${Formatters.inr(transaction.amount)}',
              style: AppTheme.moneyStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyActiveCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.divider),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.menu_book_rounded,
            size: 46,
            color: AppColors.textMuted,
          ),
          SizedBox(height: 12),
          Text(
            'Abhi koi Active Khata nahi hai',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Niche (+) button dabakar pehla khata jodein.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
