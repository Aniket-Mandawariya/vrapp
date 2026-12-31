import 'package:flutter/material.dart';

import '../models/khata_account.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/whatsapp_helper.dart';
import 'khata_detail_screen.dart';

/// Tab 2: Sabhi Khate (Search, Status Filter, Sort Mode, Filtered Total, 1-tap Call)
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String _filter = 'active'; // 'active' | 'closed' | 'all'
  String _sortBy = 'name'; // 'name' | 'balance' | 'oldest'

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = SupabaseService.instance;

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final filtered = service.accounts.where((acc) {
          if (_filter == 'active' && !acc.isActive) return false;
          if (_filter == 'closed' && !acc.isClosed) return false;
          if (_query.isNotEmpty) {
            final q = _query.toLowerCase();
            return acc.customerName.toLowerCase().contains(q) ||
                acc.phone.toLowerCase().contains(q) ||
                (acc.guarantorName ?? '').toLowerCase().contains(q);
          }
          return true;
        }).toList();

        filtered.sort((a, b) {
          if (_sortBy == 'balance') {
            final sa = service.summaryForAccount(a).remainingBalance;
            final sb = service.summaryForAccount(b).remainingBalance;
            return sb.compareTo(sa);
          }
          if (_sortBy == 'oldest') {
            final da = service.summaryForAccount(a).daysSinceLastPayment;
            final db = service.summaryForAccount(b).daysSinceLastPayment;
            return db.compareTo(da);
          }
          return a.customerName
              .toLowerCase()
              .compareTo(b.customerName.toLowerCase());
        });

        final totalFilteredBaki = filtered.fold<double>(
          0,
          (sum, acc) => sum + service.summaryForAccount(acc).remainingBalance,
        );

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('Sabhi Khate'),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Sort Karein',
                icon: const Icon(Icons.sort_rounded, color: AppColors.primary),
                onSelected: (v) => setState(() => _sortBy = v),
                itemBuilder: (_) => [
                  _sortMenuItem('name', 'Naam (A - Z)'),
                  _sortMenuItem('balance', 'Sabse Zyada Baki'),
                  _sortMenuItem('oldest', 'Sabse Purana Pending'),
                ],
              ),
            ],
          ),
          body: Column(
            children: [
              // Search Bar + Filter Chips + Summary Strip
              Container(
                color: AppColors.surface,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v.trim()),
                      decoration: InputDecoration(
                        hintText: 'Naam, Phone ya Zamanatdar khojein...',
                        prefixIcon: const Icon(Icons.search_rounded,
                            color: AppColors.primary),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _FilterChipButton(
                          label: 'Active',
                          selected: _filter == 'active',
                          onTap: () => setState(() => _filter = 'active'),
                        ),
                        const SizedBox(width: 8),
                        _FilterChipButton(
                          label: 'Closed',
                          selected: _filter == 'closed',
                          onTap: () => setState(() => _filter = 'closed'),
                        ),
                        const SizedBox(width: 8),
                        _FilterChipButton(
                          label: 'All',
                          selected: _filter == 'all',
                          onTap: () => setState(() => _filter = 'all'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${filtered.length} Khate • ${_sortLabel(_sortBy)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          'Kul Baki: ${Formatters.inr(totalFilteredBaki)}',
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
              const Divider(height: 1),

              // Customer List
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: service.refreshAll,
                  child: filtered.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(32),
                          children: const [
                            SizedBox(height: 60),
                            Icon(Icons.search_off_rounded,
                                size: 48, color: AppColors.textMuted),
                            SizedBox(height: 12),
                            Text(
                              'Koi khata nahi mila',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Doosra naam ya filter try karein.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 108),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) =>
                              _CustomerListCard(account: filtered[index]),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  PopupMenuItem<String> _sortMenuItem(String value, String label) {
    final active = _sortBy == value;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(
            active ? Icons.check_rounded : Icons.circle_outlined,
            size: 18,
            color: active ? AppColors.primary : AppColors.textMuted,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              color: active ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  String _sortLabel(String key) {
    switch (key) {
      case 'balance':
        return 'Zyada Baki pehle';
      case 'oldest':
        return 'Purane Pending pehle';
      default:
        return 'Naam A-Z';
    }
  }
}

class _FilterChipButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: ChoiceChip(
        label: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.background,
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.divider,
        ),
      ),
    );
  }
}

class _CustomerListCard extends StatelessWidget {
  final KhataAccount account;

  const _CustomerListCard({required this.account});

  @override
  Widget build(BuildContext context) {
    final summary = SupabaseService.instance.summaryForAccount(account);
    final isClosed = account.isClosed;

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
              CircleAvatar(
                radius: 24,
                backgroundColor:
                    isClosed ? AppColors.diaryLine : AppColors.primaryLight,
                child: Text(
                  Formatters.initials(account.customerName),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color:
                        isClosed ? AppColors.textSecondary : AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            account.customerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (isClosed) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.diaryLine,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'CLOSED',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      account.phone,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Formatters.interestLabel(
                        account.interestType,
                        account.interestRate,
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Call',
                onPressed: () => WhatsAppHelper.makeCall(account.phone),
                style: IconButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  backgroundColor: AppColors.primaryLight,
                  foregroundColor: AppColors.primary,
                ),
                icon: const Icon(Icons.call_rounded, size: 20),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Formatters.inr(summary.remainingBalance),
                    style: AppTheme.moneyStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isClosed
                          ? AppColors.textSecondary
                          : (summary.remainingBalance > 0
                              ? AppColors.diyaRed
                              : AppColors.milaGreen),
                    ),
                  ),
                  const SizedBox(height: 2),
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
        ),
      ),
    );
  }
}
