import 'package:flutter/material.dart';

import '../models/khata_account.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/whatsapp_helper.dart';
import '../widgets/transaction_modal.dart';
import 'khata_detail_screen.dart';

/// Tab 1: Aaj / Home Dashboard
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
        final monthCollection = service.thisMonthCollection;
        final activeAccounts = service.activeSortedByLongestPending;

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
                      service.isSynced ? 'Synced' : 'Connecting...',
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
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
              children: [
                // Hero Summary Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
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
                      const SizedBox(height: 2),
                      const Text(
                        '(Mool + Ab tak ka Byaj)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFFA7F3D0),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        Formatters.inr(totalBaki),
                        style: AppTheme.moneyStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.arrow_downward_rounded,
                              color: Color(0xFF86EFAC),
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Is Mahine Aaya\n(This Month Collection)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  height: 1.25,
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
                      ),
                    ],
                  ),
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
                const SizedBox(height: 4),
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

class _PendingKhataCard extends StatelessWidget {
  final KhataAccount account;

  const _PendingKhataCard({required this.account});

  @override
  Widget build(BuildContext context) {
    final service = SupabaseService.instance;
    final summary = service.summaryForAccount(account);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppColors.divider),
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
          child: Row(
            children: [
              // Avatar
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

              // Customer info & Total Baki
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
                    const SizedBox(height: 3),
                    Text(
                      'Baki: ${Formatters.inr(summary.remainingBalance)}',
                      style: AppTheme.moneyStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: summary.remainingBalance > 0
                            ? AppColors.diyaRed
                            : AppColors.milaGreen,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${summary.daysSinceLastPayment} din se pending',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              // Quick Call button (48x48 touch target)
              IconButton(
                tooltip: 'Call',
                onPressed: () async {
                  final ok = await WhatsAppHelper.makeCall(account.phone);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Call open nahi ho paaya.')),
                    );
                  }
                },
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: AppColors.primaryLight,
                  foregroundColor: AppColors.primary,
                ),
                icon: const Icon(Icons.call_rounded, size: 22),
              ),
              const SizedBox(width: 8),

              // Quick Jama button (48x48+ touch target)
              ElevatedButton(
                onPressed: () => showTransactionModal(
                  context: context,
                  account: account,
                  initialType: 'MILA',
                ),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(68, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  backgroundColor: AppColors.milaGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Jama',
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
