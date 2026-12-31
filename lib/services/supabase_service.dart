import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';
import '../models/khata_account.dart';
import '../models/khata_transaction.dart';
import '../utils/formatters.dart';
import '../utils/interest_calculator.dart';

/// Direct Supabase service with Realtime Postgres Changes sync for 2 users.
/// Uses ChangeNotifier so every screen updates instantly when either phone
/// creates, edits, or cancels an entry.
class SupabaseService extends ChangeNotifier {
  SupabaseService._();

  static final SupabaseService instance = SupabaseService._();

  static const String _prefUserId = 'vr_jeevan_user_id';
  static const String _prefUserName = 'vr_jeevan_user_name';
  static const String _prefUserRole = 'vr_jeevan_user_role';
  static const String _prefUserPin = 'vr_jeevan_user_pin';

  final SupabaseClient _client = Supabase.instance.client;

  RealtimeChannel? _channel;
  bool _isInitialized = false;
  bool _isLoading = false;
  bool _isSynced = false;
  String? _errorMessage;

  AppUser? _currentUser;
  List<AppUser> _users = [];
  List<KhataAccount> _accounts = [];
  List<KhataTransaction> _transactions = [];

  AppUser? get currentUser => _currentUser;
  List<AppUser> get users => List.unmodifiable(_users);
  List<KhataAccount> get accounts => List.unmodifiable(_accounts);
  List<KhataTransaction> get transactions => List.unmodifiable(_transactions);
  bool get isLoading => _isLoading;
  bool get isSynced => _isSynced;
  String? get errorMessage => _errorMessage;

  /// Restore locally cached session & bootstrap initial data + Realtime.
  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    await _restoreLocalUser();
    await refreshAll();
    _subscribeRealtime();
  }

  /// Load saved user profile from SharedPreferences.
  Future<void> _restoreLocalUser() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_prefUserId);
    final name = prefs.getString(_prefUserName);
    final role = prefs.getString(_prefUserRole);
    final pin = prefs.getString(_prefUserPin);
    if (id != null && name != null && pin != null) {
      _currentUser = AppUser(
        id: id,
        name: name,
        pinCode: pin,
        role: role ?? 'partner',
      );
      notifyListeners();
    }
  }

  /// Persist selected user locally for instant next launch.
  Future<void> saveLocalUser(AppUser user) async {
    _currentUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUserId, user.id);
    await prefs.setString(_prefUserName, user.name);
    await prefs.setString(_prefUserRole, user.role);
    await prefs.setString(_prefUserPin, user.pinCode);
    notifyListeners();
  }

  /// Clear local login session to switch profile (Papa <-> Partner).
  Future<void> logout() async {
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUserId);
    await prefs.remove(_prefUserName);
    await prefs.remove(_prefUserRole);
    await prefs.remove(_prefUserPin);
    notifyListeners();
  }

  /// Verify 4-digit PIN for the chosen profile.
  bool verifyPin(AppUser user, String enteredPin) {
    return user.pinCode == enteredPin;
  }

  /// Fetch users, khata_accounts, and transactions directly from Supabase.
  Future<void> refreshAll() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _client.from('users').select().order('name', ascending: true),
        _client
            .from('khata_accounts')
            .select()
            .order('start_date', ascending: true),
        _client
            .from('transactions')
            .select()
            .order('entry_date', ascending: false)
            .order('updated_at', ascending: false),
      ]);

      _users = (results[0] as List<dynamic>)
          .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
          .toList();

      _accounts = (results[1] as List<dynamic>)
          .map((e) => KhataAccount.fromJson(e as Map<String, dynamic>))
          .toList();

      _transactions = (results[2] as List<dynamic>)
          .map((e) => KhataTransaction.fromJson(e as Map<String, dynamic>))
          .toList();

      // Refresh cached user object in case PIN or name changed on server.
      if (_currentUser != null) {
        final updated = _users.where((u) => u.id == _currentUser!.id);
        if (updated.isNotEmpty) {
          _currentUser = updated.first;
        }
      }

      _isSynced = true;
    } catch (e) {
      _errorMessage = 'Internet / Supabase se connect nahi ho paaya: $e';
      _isSynced = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Subscribe to live Postgres Changes across all 3 tables.
  void _subscribeRealtime() {
    _channel?.unsubscribe();

    _channel = _client
        .channel('vr_jeevan_live_sync')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'khata_accounts',
          callback: (payload) => _handleAccountChange(payload),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'transactions',
          callback: (payload) => _handleTransactionChange(payload),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'users',
          callback: (payload) => _refreshUsersSilently(),
        )
        .subscribe((status, [error]) {
          _isSynced = status == RealtimeSubscribeStatus.subscribed;
          notifyListeners();
        });
  }

  void _handleAccountChange(PostgresChangePayload payload) {
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'];
      if (oldId != null) {
        _accounts.removeWhere((a) => a.id == oldId);
      }
      notifyListeners();
      return;
    }

    final record = payload.newRecord;
    if (record.isEmpty) return;

    final updated = KhataAccount.fromJson(record);
    final idx = _accounts.indexWhere((a) => a.id == updated.id);
    if (idx >= 0) {
      _accounts[idx] = updated;
    } else {
      _accounts.add(updated);
    }
    _accounts.sort((a, b) => a.startDate.compareTo(b.startDate));
    _isSynced = true;
    notifyListeners();
  }

  void _handleTransactionChange(PostgresChangePayload payload) {
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'];
      if (oldId != null) {
        _transactions.removeWhere((t) => t.id == oldId);
      }
      notifyListeners();
      return;
    }

    final record = payload.newRecord;
    if (record.isEmpty) return;

    final updated = KhataTransaction.fromJson(record);
    final idx = _transactions.indexWhere((t) => t.id == updated.id);
    if (idx >= 0) {
      _transactions[idx] = updated;
    } else {
      _transactions.insert(0, updated);
    }
    _transactions.sort((a, b) {
      final cmp = b.entryDate.compareTo(a.entryDate);
      if (cmp != 0) return cmp;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    _isSynced = true;
    notifyListeners();
  }

  Future<void> _refreshUsersSilently() async {
    try {
      final rows = await _client.from('users').select().order('name');
      _users = (rows as List<dynamic>)
          .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    } catch (_) {
      // Keep cached users list if silent refresh fails.
    }
  }

  /// Resolve user ID to friendly name (e.g., "Papa" or "Partner").
  String userNameById(String? userId) {
    if (userId == null || userId.isEmpty) return 'Unknown';
    final match = _users.where((u) => u.id == userId);
    if (match.isNotEmpty) return match.first.name;
    return 'User';
  }

  /// Fetch all transactions belonging to one customer's Khata.
  List<KhataTransaction> transactionsForKhata(String khataId) {
    return _transactions.where((t) => t.khataId == khataId).toList();
  }

  /// Compute live financial summary for one Khata.
  KhataSummary summaryForAccount(KhataAccount account) {
    return InterestCalculator.calculate(
      account: account,
      transactions: transactionsForKhata(account.id),
    );
  }

  /// Total pending amount across all active accounts (Principal + Interest).
  double get totalMarketBaki {
    double sum = 0;
    for (final acc in _accounts.where((a) => a.isActive)) {
      sum += summaryForAccount(acc).remainingBalance;
    }
    return sum;
  }

  /// Total principal given across all active accounts.
  double get totalMarketPrincipal {
    double sum = 0;
    for (final acc in _accounts.where((a) => a.isActive)) {
      sum += summaryForAccount(acc).totalDiya;
    }
    return sum;
  }

  /// Total accrued interest across all active accounts.
  double get totalMarketByaj {
    double sum = 0;
    for (final acc in _accounts.where((a) => a.isActive)) {
      sum += summaryForAccount(acc).accruedInterest;
    }
    return sum;
  }

  /// Total money received (MILA + BYAJ_JAMA) today.
  double get todayCollection {
    final now = DateTime.now();
    double sum = 0;
    for (final tx in _transactions) {
      if (tx.isCancelled || !tx.isCredit) continue;
      if (tx.entryDate.year == now.year &&
          tx.entryDate.month == now.month &&
          tx.entryDate.day == now.day) {
        sum += tx.amount;
      }
    }
    return sum;
  }

  /// Total money given (DIYA) today.
  double get todayGiven {
    final now = DateTime.now();
    double sum = 0;
    for (final tx in _transactions) {
      if (tx.isCancelled || !tx.isDiya) continue;
      if (tx.entryDate.year == now.year &&
          tx.entryDate.month == now.month &&
          tx.entryDate.day == now.day) {
        sum += tx.amount;
      }
    }
    return sum;
  }

  /// Cash received this month.
  double get thisMonthCashCollection {
    final now = DateTime.now();
    double sum = 0;
    for (final tx in _transactions) {
      if (tx.isCancelled || !tx.isCredit || tx.paymentMode != 'CASH') continue;
      if (tx.entryDate.year == now.year && tx.entryDate.month == now.month) {
        sum += tx.amount;
      }
    }
    return sum;
  }

  /// UPI received this month.
  double get thisMonthUpiCollection {
    final now = DateTime.now();
    double sum = 0;
    for (final tx in _transactions) {
      if (tx.isCancelled || !tx.isCredit || tx.paymentMode != 'UPI') continue;
      if (tx.entryDate.year == now.year && tx.entryDate.month == now.month) {
        sum += tx.amount;
      }
    }
    return sum;
  }

  /// Lookup account by ID (nullable).
  KhataAccount? accountById(String khataId) {
    final match = _accounts.where((a) => a.id == khataId);
    return match.isNotEmpty ? match.first : null;
  }

  /// Most recent ledger entries across all customers (for live Home feed).
  List<KhataTransaction> recentTransactions({int limit = 5}) {
    final activeList = _transactions.where((t) => !t.isCancelled).toList();
    if (activeList.length <= limit) return activeList;
    return activeList.sublist(0, limit);
  }

  /// Total money received (MILA + BYAJ_JAMA) in the current calendar month.
  double get thisMonthCollection {
    final now = DateTime.now();
    double sum = 0;
    for (final tx in _transactions) {
      if (tx.isCancelled) continue;
      if (!tx.isCredit) continue;
      if (tx.entryDate.year == now.year && tx.entryDate.month == now.month) {
        sum += tx.amount;
      }
    }
    return sum;
  }

  /// Active accounts sorted by longest pending first (days since last payment).
  List<KhataAccount> get activeSortedByLongestPending {
    final active = _accounts.where((a) => a.isActive).toList();
    active.sort((a, b) {
      final sa = summaryForAccount(a);
      final sb = summaryForAccount(b);
      return sb.daysSinceLastPayment.compareTo(sa.daysSinceLastPayment);
    });
    return active;
  }

  /// Create a new Khata account + its opening DIYA transaction.
  Future<KhataAccount> createKhata({
    required String customerName,
    required String phone,
    String? guarantorName,
    required double principalAmount,
    required String interestType,
    required double interestRate,
    required DateTime startDate,
    required String paymentMode,
    String note = 'Naya Khata Shuru',
  }) async {
    final user = _currentUser;
    if (user == null) {
      throw StateError('Pehle user profile login karein.');
    }

    final accountPayload = {
      'customer_name': customerName.trim(),
      'phone': phone.trim(),
      'guarantor_name':
          (guarantorName != null && guarantorName.trim().isNotEmpty)
              ? guarantorName.trim()
              : null,
      'principal_amount': principalAmount,
      'interest_rate': interestType == 'none' ? 0.0 : interestRate,
      'interest_type': interestType,
      'start_date': Formatters.toIsoDate(startDate),
      'status': 'active',
      'created_by': user.id,
    };

    final insertedAccountRow = await _client
        .from('khata_accounts')
        .insert(accountPayload)
        .select()
        .single();

    final createdAccount = KhataAccount.fromJson(insertedAccountRow);

    // Update local list optimistically (Realtime event will deduplicate cleanly).
    if (!_accounts.any((a) => a.id == createdAccount.id)) {
      _accounts.add(createdAccount);
      _accounts.sort((a, b) => a.startDate.compareTo(b.startDate));
    }

    // Create opening DIYA transaction so ledger history is always complete.
    if (principalAmount > 0) {
      await addTransaction(
        khataId: createdAccount.id,
        type: 'DIYA',
        amount: principalAmount,
        paymentMode: paymentMode,
        note: note,
        entryDate: startDate,
      );
    }

    notifyListeners();
    return createdAccount;
  }

  /// Add a new ledger entry (`DIYA`, `MILA`, or `BYAJ_JAMA`).
  Future<KhataTransaction> addTransaction({
    required String khataId,
    required String type,
    required double amount,
    required String paymentMode,
    required String note,
    required DateTime entryDate,
  }) async {
    final user = _currentUser;
    if (user == null) {
      throw StateError('Pehle user profile login karein.');
    }

    final payload = {
      'khata_id': khataId,
      'type': type,
      'amount': amount,
      'payment_mode': paymentMode,
      'note': note.trim(),
      'entry_date': Formatters.toIsoDate(entryDate),
      'created_by': user.id,
      'is_cancelled': false,
    };

    final row =
        await _client.from('transactions').insert(payload).select().single();
    final createdTx = KhataTransaction.fromJson(row);

    if (!_transactions.any((t) => t.id == createdTx.id)) {
      _transactions.insert(0, createdTx);
      _transactions.sort((a, b) {
        final cmp = b.entryDate.compareTo(a.entryDate);
        if (cmp != 0) return cmp;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    }

    notifyListeners();
    return createdTx;
  }

  /// Soft-cancel a transaction (keeps audit trail, NO hard delete).
  Future<void> cancelTransaction(String transactionId) async {
    final user = _currentUser;
    if (user == null) {
      throw StateError('Pehle user profile login karein.');
    }

    final row = await _client
        .from('transactions')
        .update({
          'is_cancelled': true,
          'cancelled_by': user.id,
        })
        .eq('id', transactionId)
        .select()
        .single();

    final updated = KhataTransaction.fromJson(row);
    final idx = _transactions.indexWhere((t) => t.id == updated.id);
    if (idx >= 0) {
      _transactions[idx] = updated;
    }
    notifyListeners();
  }

  /// Mark a Khata account as `active` or `closed`.
  Future<void> updateAccountStatus(String khataId, String newStatus) async {
    final row = await _client
        .from('khata_accounts')
        .update({'status': newStatus})
        .eq('id', khataId)
        .select()
        .single();

    final updated = KhataAccount.fromJson(row);
    final idx = _accounts.indexWhere((a) => a.id == updated.id);
    if (idx >= 0) {
      _accounts[idx] = updated;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }
}
