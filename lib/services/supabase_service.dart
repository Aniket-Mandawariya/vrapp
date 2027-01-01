import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';
import '../models/installment.dart';
import '../models/loan.dart';
import '../utils/formatters.dart';
import '../utils/math_expert.dart';

/// Calculated live progress & balance summary for one loan.
class LoanSummary {
  final int paidCount;
  final int partialCount;
  final int overdueCount;
  final int remainingKists;
  final double totalPaid;
  final double totalPending;
  final Installment? nextDueInstallment;

  const LoanSummary({
    required this.paidCount,
    required this.partialCount,
    required this.overdueCount,
    required this.remainingKists,
    required this.totalPaid,
    required this.totalPending,
    this.nextDueInstallment,
  });
}

/// Direct Supabase Realtime Service for VR Jeevan v2.0 (`users`, `loans`, `installments`).
class SupabaseService extends ChangeNotifier {
  SupabaseService._();

  static final SupabaseService instance = SupabaseService._();

  static const String _prefUserId = 'vr_jeevan_user_id';
  static const String _prefUserName = 'vr_jeevan_user_name';
  static const String _prefUserRole = 'vr_jeevan_user_role';
  static const String _prefUserPin = 'vr_jeevan_user_pin';
  static const String _prefUserRecovery = 'vr_jeevan_user_recovery';

  final SupabaseClient _client = Supabase.instance.client;

  RealtimeChannel? _channel;
  bool _isInitialized = false;
  bool _isLoading = false;
  bool _isSynced = false;
  String? _errorMessage;

  AppUser? _currentUser;
  List<AppUser> _users = [];
  List<Loan> _loans = [];
  List<Installment> _installments = [];

  AppUser? get currentUser => _currentUser;
  List<AppUser> get users => List.unmodifiable(_users);
  List<Loan> get loans => List.unmodifiable(_loans);
  List<Installment> get installments => List.unmodifiable(_installments);
  bool get isLoading => _isLoading;
  bool get isSynced => _isSynced;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    await _restoreLocalUser();
    await refreshAll();
    _subscribeRealtime();
  }

  Future<void> _restoreLocalUser() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_prefUserId);
    final name = prefs.getString(_prefUserName);
    final role = prefs.getString(_prefUserRole);
    final pin = prefs.getString(_prefUserPin);
    final recovery = prefs.getString(_prefUserRecovery);
    if (id != null && name != null && pin != null) {
      _currentUser = AppUser(
        id: id,
        name: name,
        pinCode: pin,
        role: role ?? 'partner',
        recoveryCode: recovery ?? '112233',
      );
      notifyListeners();
    }
  }

  Future<void> saveLocalUser(AppUser user) async {
    _currentUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUserId, user.id);
    await prefs.setString(_prefUserName, user.name);
    await prefs.setString(_prefUserRole, user.role);
    await prefs.setString(_prefUserPin, user.pinCode);
    await prefs.setString(_prefUserRecovery, user.recoveryCode);
    notifyListeners();
  }

  Future<void> logout() async {
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUserId);
    await prefs.remove(_prefUserName);
    await prefs.remove(_prefUserRole);
    await prefs.remove(_prefUserPin);
    await prefs.remove(_prefUserRecovery);
    notifyListeners();
  }

  bool verifyPin(AppUser user, String enteredPin) => user.pinCode == enteredPin;

  Future<void> refreshAll() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _client.from('users').select().order('name', ascending: true),
        _client.from('loans').select().order('created_at', ascending: false),
        _client
            .from('installments')
            .select()
            .order('due_date', ascending: true)
            .order('emi_number', ascending: true),
      ]);

      _users = (results[0] as List<dynamic>)
          .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
          .toList();

      _loans = (results[1] as List<dynamic>)
          .map((e) => Loan.fromJson(e as Map<String, dynamic>))
          .toList();

      _installments = (results[2] as List<dynamic>)
          .map((e) => Installment.fromJson(e as Map<String, dynamic>))
          .toList();

      if (_currentUser != null) {
        final match = _users.where((u) => u.id == _currentUser!.id);
        if (match.isNotEmpty) _currentUser = match.first;
      }

      _isSynced = true;
    } catch (e) {
      _errorMessage = 'Could not connect to Supabase. Please check your internet connection.\n$e';
      _isSynced = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _subscribeRealtime() {
    _channel?.unsubscribe();

    _channel = _client
        .channel('vr_jeevan_v2_live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'loans',
          callback: _handleLoanChange,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'installments',
          callback: _handleInstallmentChange,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'users',
          callback: (_) => _refreshUsersSilently(),
        )
        .subscribe((status, [error]) {
          _isSynced = status == RealtimeSubscribeStatus.subscribed;
          notifyListeners();
        });
  }

  void _handleLoanChange(PostgresChangePayload payload) {
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'];
      if (oldId != null) _loans.removeWhere((l) => l.id == oldId);
      notifyListeners();
      return;
    }
    final record = payload.newRecord;
    if (record.isEmpty) return;
    final updated = Loan.fromJson(record);
    final idx = _loans.indexWhere((l) => l.id == updated.id);
    if (idx >= 0) {
      _loans[idx] = updated;
    } else {
      _loans.insert(0, updated);
    }
    _isSynced = true;
    notifyListeners();
  }

  void _handleInstallmentChange(PostgresChangePayload payload) {
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'];
      if (oldId != null) _installments.removeWhere((i) => i.id == oldId);
      notifyListeners();
      return;
    }
    final record = payload.newRecord;
    if (record.isEmpty) return;
    final updated = Installment.fromJson(record);
    final idx = _installments.indexWhere((i) => i.id == updated.id);
    if (idx >= 0) {
      _installments[idx] = updated;
    } else {
      _installments.add(updated);
    }
    _installments.sort((a, b) {
      final cmp = a.dueDate.compareTo(b.dueDate);
      if (cmp != 0) return cmp;
      return a.emiNumber.compareTo(b.emiNumber);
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
    } catch (_) {}
  }

  String userNameById(String? userId) {
    if (userId == null || userId.isEmpty) return 'Unknown';
    final match = _users.where((u) => u.id == userId);
    return match.isNotEmpty ? match.first.name : 'User';
  }

  Loan? loanById(String loanId) {
    final match = _loans.where((l) => l.id == loanId);
    return match.isNotEmpty ? match.first : null;
  }

  List<Installment> installmentsForLoan(String loanId) {
    final list = _installments.where((i) => i.loanId == loanId).toList()
      ..sort((a, b) => a.emiNumber.compareTo(b.emiNumber));
    return list;
  }

  LoanSummary summaryForLoan(Loan loan) {
    final list = installmentsForLoan(loan.id);
    int paidCount = 0;
    int partialCount = 0;
    int overdueCount = 0;
    double totalPaid = 0;
    double totalPending = 0;
    Installment? nextDue;

    for (final k in list) {
      if (k.isCancelled) continue;
      totalPaid += k.paidAmount;
      if (k.isPaid) {
        paidCount++;
      } else {
        totalPending += k.remainingAmount;
        if (k.isPartial) partialCount++;
        if (k.isOverdue) overdueCount++;
        nextDue ??= k;
      }
    }

    final remainingKists =
        (loan.totalInstallments - paidCount).clamp(0, loan.totalInstallments);

    return LoanSummary(
      paidCount: paidCount,
      partialCount: partialCount,
      overdueCount: overdueCount,
      remainingKists: remainingKists,
      totalPaid: totalPaid,
      totalPending: totalPending,
      nextDueInstallment: nextDue,
    );
  }

  // ---------- Dashboard KPIs ----------

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Total amount collected today (paid_date == today).
  double get todayCollected {
    final today = _dateOnly(DateTime.now());
    double sum = 0;
    for (final k in _installments) {
      if (k.isCancelled || k.paidAmount <= 0 || k.paidDate == null) continue;
      if (_dateOnly(k.paidDate!) == today) {
        sum += k.paidAmount;
      }
    }
    return sum;
  }

  /// Total amount expected due today (remaining + already paid today).
  double get todayDueTotal {
    final today = _dateOnly(DateTime.now());
    double sum = 0;
    for (final k in _installments) {
      if (k.isCancelled) continue;
      final loan = loanById(k.loanId);
      if (loan == null || !loan.isActive) continue;
      if (_dateOnly(k.dueDate) == today) {
        sum += k.expectedAmount;
      }
    }
    return sum;
  }

  /// Total remaining pending balance across all active loans.
  double get marketPending {
    double sum = 0;
    for (final loan in _loans.where((l) => l.isActive)) {
      sum += summaryForLoan(loan).totalPending;
    }
    return sum;
  }

  /// Total earnings across all loans (File Charges + Total Interest).
  double get totalKamai {
    double sum = 0;
    for (final loan in _loans) {
      sum += loan.totalKamai;
    }
    return sum;
  }

  /// Smart due lists for active loans.
  List<Installment> get dueTodayInstallments {
    return _installments.where((k) {
      final loan = loanById(k.loanId);
      return loan != null && loan.isActive && k.isDueToday;
    }).toList();
  }

  List<Installment> get overdueInstallments {
    final list = _installments.where((k) {
      final loan = loanById(k.loanId);
      return loan != null && loan.isActive && k.isOverdue;
    }).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return list;
  }

  List<Installment> get upcomingInstallments {
    final list = _installments.where((k) {
      final loan = loanById(k.loanId);
      return loan != null && loan.isActive && k.isUpcoming;
    }).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return list;
  }

  // ---------- Mutations ----------

  /// Create a new Loan + batch-insert all auto-generated Installments.
  Future<Loan> createLoanWithSchedule({
    required String customerName,
    required String phone,
    String? guarantorName,
    required DateTime startDate,
    required LoanMathPlan plan,
  }) async {
    final user = _currentUser;
    if (user == null) throw StateError('Please sign in first.');

    final loanPayload = {
      'customer_name': customerName.trim(),
      'phone': phone.trim(),
      'guarantor_name':
          (guarantorName != null && guarantorName.trim().isNotEmpty)
              ? guarantorName.trim()
              : null,
      'principal_amount': plan.principalAmount,
      'file_charge': plan.fileCharge,
      'file_charge_mode': plan.fileChargeMode,
      'net_disbursed': plan.netDisbursed,
      'interest_amount': plan.interestAmount,
      'total_repayable': plan.totalRepayable,
      'frequency': plan.frequency,
      'total_installments': plan.totalInstallments,
      'emi_amount': plan.baseEmiAmount,
      'start_date': Formatters.toIsoDate(startDate),
      'status': 'active',
      'created_by': user.id,
    };

    final insertedLoanRow =
        await _client.from('loans').insert(loanPayload).select().single();
    final createdLoan = Loan.fromJson(insertedLoanRow);

    final installmentRows = plan.schedule
        .map((p) => {
              'loan_id': createdLoan.id,
              'emi_number': p.emiNumber,
              'due_date': Formatters.toIsoDate(p.dueDate),
              'expected_amount': p.expectedAmount,
              'paid_amount': 0,
              'status': 'pending',
            })
        .toList();

    final insertedInst =
        await _client.from('installments').insert(installmentRows).select();

    final createdInstallments = (insertedInst as List<dynamic>)
        .map((e) => Installment.fromJson(e as Map<String, dynamic>))
        .toList();

    if (!_loans.any((l) => l.id == createdLoan.id)) {
      _loans.insert(0, createdLoan);
    }
    for (final inst in createdInstallments) {
      if (!_installments.any((i) => i.id == inst.id)) {
        _installments.add(inst);
      }
    }
    _installments.sort((a, b) {
      final cmp = a.dueDate.compareTo(b.dueDate);
      if (cmp != 0) return cmp;
      return a.emiNumber.compareTo(b.emiNumber);
    });

    notifyListeners();
    return createdLoan;
  }

  /// Record full or partial payment for an installment.
  /// Automatically marks loan `closed` when all non-cancelled EMIs are paid!
  Future<Installment> recordEmiPayment({
    required Installment installment,
    required double addAmount,
    required String paymentMode, // 'CASH' | 'UPI'
    String note = '',
  }) async {
    final user = _currentUser;
    if (user == null) throw StateError('Please sign in first.');

    final newPaid = (installment.paidAmount + addAmount);
    final cappedPaid = newPaid >= installment.expectedAmount - 0.01
        ? installment.expectedAmount
        : newPaid;
    final newStatus =
        cappedPaid >= installment.expectedAmount - 0.01 ? 'paid' : 'partial';

    final row = await _client
        .from('installments')
        .update({
          'paid_amount': cappedPaid,
          'status': newStatus,
          'payment_mode': paymentMode,
          'paid_date': DateTime.now().toIso8601String(),
          'collected_by': user.id,
          'note': note.trim().isEmpty ? installment.note : note.trim(),
        })
        .eq('id', installment.id)
        .select()
        .single();

    final updated = Installment.fromJson(row);
    final idx = _installments.indexWhere((i) => i.id == updated.id);
    if (idx >= 0) _installments[idx] = updated;

    // Auto-close loan if every installment is now paid
    final loan = loanById(updated.loanId);
    if (loan != null && loan.isActive) {
      final allPaid = installmentsForLoan(loan.id)
          .where((k) => !k.isCancelled)
          .every((k) => k.isPaid);
      if (allPaid) {
        await updateLoanStatus(loan.id, 'closed');
      }
    }

    notifyListeners();
    return updated;
  }

  /// Safely undo / reverse a mistaken payment (keeps audit note + reopens loan).
  Future<void> undoEmiPayment(Installment installment) async {
    final user = _currentUser;
    if (user == null) throw StateError('Please sign in first.');

    final auditNote =
        'Reverted by ${user.name} on ${Formatters.shortDate(DateTime.now())}';
    final row = await _client
        .from('installments')
        .update({
          'paid_amount': 0,
          'status': 'pending',
          'payment_mode': null,
          'paid_date': null,
          'collected_by': user.id,
          'note': auditNote,
        })
        .eq('id', installment.id)
        .select()
        .single();

    final updated = Installment.fromJson(row);
    final idx = _installments.indexWhere((i) => i.id == updated.id);
    if (idx >= 0) _installments[idx] = updated;

    // Re-open loan if it was auto-closed
    final loan = loanById(updated.loanId);
    if (loan != null && loan.isClosed) {
      await updateLoanStatus(loan.id, 'active');
    }

    notifyListeners();
  }

  /// Verify owner's PIN (so Owner can safely reset Partner's forgotten PIN).
  bool verifyOwnerPin(String enteredPin) {
    final owners = _users.where((u) => u.role == 'owner');
    if (owners.isEmpty) return false;
    return owners.first.pinCode == enteredPin;
  }

  /// Update a user's secret recovery key.
  Future<AppUser> updateRecoveryCode({
    required AppUser user,
    required String newCode,
  }) async {
    final trimmed = newCode.trim();
    if (trimmed.length < 4) {
      throw ArgumentError('Recovery code must be at least 4 characters.');
    }
    final row = await _client
        .from('users')
        .update({'recovery_code': trimmed})
        .eq('id', user.id)
        .select()
        .single();
    final updated = AppUser.fromJson(row);
    final idx = _users.indexWhere((u) => u.id == updated.id);
    if (idx >= 0) _users[idx] = updated;
    if (_currentUser?.id == updated.id) {
      await saveLocalUser(updated);
    } else {
      notifyListeners();
    }
    return updated;
  }

  /// Update a user's 4-digit PIN (PIN Reset / Change PIN system).
  Future<AppUser> updateUserPin({
    required AppUser user,
    required String newPin,
  }) async {
    if (newPin.length != 4 || int.tryParse(newPin) == null) {
      throw ArgumentError('PIN must be exactly 4 digits.');
    }

    final row = await _client
        .from('users')
        .update({'pin_code': newPin})
        .eq('id', user.id)
        .select()
        .single();

    final updated = AppUser.fromJson(row);
    final idx = _users.indexWhere((u) => u.id == updated.id);
    if (idx >= 0) _users[idx] = updated;

    if (_currentUser?.id == updated.id) {
      await saveLocalUser(updated);
    } else {
      notifyListeners();
    }
    return updated;
  }

  /// Update customer profile details on an existing loan without altering EMI math.
  Future<Loan> updateLoanProfile({
    required String loanId,
    required String customerName,
    required String phone,
    String? guarantorName,
  }) async {
    final row = await _client
        .from('loans')
        .update({
          'customer_name': customerName.trim(),
          'phone': phone.trim(),
          'guarantor_name':
              (guarantorName != null && guarantorName.trim().isNotEmpty)
                  ? guarantorName.trim()
                  : null,
        })
        .eq('id', loanId)
        .select()
        .single();

    final updated = Loan.fromJson(row);
    final idx = _loans.indexWhere((l) => l.id == updated.id);
    if (idx >= 0) _loans[idx] = updated;
    notifyListeners();
    return updated;
  }

  /// Smart permanent loan deletion: deletes child installments first, then loan.
  Future<void> deleteLoanPermanently(String loanId) async {
    await _client.from('installments').delete().eq('loan_id', loanId);
    await _client.from('loans').delete().eq('id', loanId);

    _installments.removeWhere((i) => i.loanId == loanId);
    _loans.removeWhere((l) => l.id == loanId);
    notifyListeners();
  }

  Future<void> updateLoanStatus(String loanId, String status) async {
    final row = await _client
        .from('loans')
        .update({'status': status})
        .eq('id', loanId)
        .select()
        .single();
    final updated = Loan.fromJson(row);
    final idx = _loans.indexWhere((l) => l.id == updated.id);
    if (idx >= 0) _loans[idx] = updated;
    notifyListeners();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }
}
