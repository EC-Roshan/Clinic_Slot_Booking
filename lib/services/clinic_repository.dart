import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;
import 'package:uuid/uuid.dart';

import '../models/auth_user.dart';
import '../models/clinic.dart';
import '../models/deposit.dart';
import '../models/diagnostic.dart';
import '../models/preparation.dart';
import '../models/prescription.dart';
import '../models/schedule_block.dart';
import '../models/slot.dart';
import '../models/visit.dart';
import '../models/visit_type.dart';
import '../models/waitlist.dart';

class BookingResult {
  final bool success;
  final bool conflict;
  final String message;
  final Visit? visit;
  final List<Slot> alternatives;

  const BookingResult({
    required this.success,
    this.conflict = false,
    required this.message,
    this.visit,
    this.alternatives = const [],
  });
}

class ClinicRepository extends ChangeNotifier {
  static const _uuid = Uuid();

  // Active configuration for hosted Supabase
  final SupabaseClient? _supabase;
  SupabaseClient? get supabase => _supabase;

  // Controlled clock for testing and time manipulation
  DateTime Function() clock;

  // Active authenticated user session
  AuthUser? _currentUser;
  AuthUser? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  UserRole? get currentRole => _currentUser?.role;

  // Current authenticated patient (for patient views and backwards compatibility)
  PatientUser? _currentPatient;
  PatientUser? get currentPatient => _currentPatient;

  // Selected clinic & staff
  final Clinic clinic = const Clinic(
    id: 'a0000000-0000-0000-0000-000000000001',
    name: 'Apollo Clinic',
    location: 'Indiranagar, Bengaluru',
    timezone: 'Asia/Kolkata',
  );

  final String clinicianId = 'b0000000-0000-0000-0000-000000000001';
  final String clinicianName = 'Dr Meera';

  // Configurable Deposit & Cutoff Settings
  int depositAmount = 50;
  int cancellationCutoffHours = 2;

  // Working Hours (IST hours: 09:00 to 17:00)
  int workingHoursStart = 9;
  int workingHoursEnd = 17;

  // Preconfigured Synthetic Accounts
  static final AuthUser defaultReceptionUser = AuthUser(
    id: 'staff-reception-001',
    email: 'reception@apolloclinic.com',
    displayName: 'Sunita (Reception Desk)',
    role: UserRole.reception,
    passwordHash: hashPassword('Reception#2026'),
  );

  static final AuthUser defaultDoctorUser = AuthUser(
    id: 'b0000000-0000-0000-0000-000000000001',
    email: 'doctor.meera@apolloclinic.com',
    displayName: 'Dr Meera',
    role: UserRole.doctor,
    passwordHash: hashPassword('Doctor#2026'),
  );

  static final AuthUser defaultRoshanUser = AuthUser(
    id: 'p0000000-0000-0000-0000-000000000001',
    email: 'roshan@example.com',
    displayName: 'Roshan Maddeshiya',
    role: UserRole.patient,
    phone: '+91 98765 43210',
    passwordHash: hashPassword('Roshan#2026'),
  );

  static final AuthUser defaultAmanUser = AuthUser(
    id: 'p0000000-0000-0000-0000-000000000002',
    email: 'aman@example.com',
    displayName: 'Aman Sharma',
    role: UserRole.patient,
    phone: '+91 91234 56789',
    passwordHash: hashPassword('Aman#2026'),
  );

  static const PatientUser roshan = PatientUser(
    id: 'p0000000-0000-0000-0000-000000000001',
    fullName: 'Roshan Maddeshiya',
    email: 'roshan@example.com',
    phone: '+91 98765 43210',
  );

  static const PatientUser aman = PatientUser(
    id: 'p0000000-0000-0000-0000-000000000002',
    fullName: 'Aman Sharma',
    email: 'aman@example.com',
    phone: '+91 91234 56789',
  );

  static String hashPassword(String password) {
    final bytes = utf8.encode('apollo_salt_2026_$password');
    int h1 = 0x811c9dc5;
    int h2 = 0x27d4eb2f;
    int h3 = 0x61c88647;
    int h4 = 0x1a2e3b4c;
    for (final b in bytes) {
      h1 = (h1 ^ b) * 0x01000193 & 0xFFFFFFFF;
      h2 = (h2 ^ (b + 17)) * 0x01000193 & 0xFFFFFFFF;
      h3 = (h3 ^ (b + 43)) * 0x01000193 & 0xFFFFFFFF;
      h4 = (h4 ^ (b + 71)) * 0x01000193 & 0xFFFFFFFF;
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}${h3.toRadixString(16).padLeft(8, '0')}${h4.toRadixString(16).padLeft(8, '0')}';
  }

  final List<AuthUser> _accounts = [];
  List<AuthUser> get allAccounts => List.unmodifiable(_accounts);

  // In-Memory Storage
  final List<Slot> _slots = [];
  final Map<String, Visit> _activeVisitsBySlot = {};
  final Map<String, Visit> _allVisitsById = {};
  final Map<String, BookingResult> _idempotencyStore = {};
  final Map<String, Prescription> _prescriptionsById = {};
  final List<DepositEvent> _depositEvents = [];
  final List<AuditEntry> _auditLog = [];
  final List<ScheduleBlock> _scheduleBlocks = [];
  final List<WaitlistEntry> _waitlistEntries = [];
  final List<WaitlistOffer> _waitlistOffers = [];
  final List<DiagnosticOrder> _diagnosticOrders = [];

  // Live Queue Delay State
  int _queueDelayMinutes = 0;
  int get queueDelayMinutes => _queueDelayMinutes;

  bool _isQueuePaused = false;
  bool get isQueuePaused => _isQueuePaused;

  DateTime? _lastQueueUpdateTime;
  DateTime get lastQueueUpdateTime => _lastQueueUpdateTime ?? clock();

  ClinicRepository({
    SupabaseClient? supabase,
    DateTime Function()? clock,
  })  : _supabase = supabase,
        clock = clock ?? (() => DateTime.now()) {
    _initializeSeedData();
    _loadFromStorage();
  }

  void _initializeSeedData() {
    _slots.clear();
    if (_accounts.isEmpty) {
      _accounts.addAll([
        defaultReceptionUser,
        defaultDoctorUser,
        defaultRoshanUser,
        defaultAmanUser,
      ]);
    }

    final baseDate = clock();
    final startDate = DateTime.utc(baseDate.year, baseDate.month, baseDate.day);

    for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
      final date = startDate.add(Duration(days: dayOffset));

      // Standard morning slots in UTC (IST is UTC + 5:30)
      // 09:30 AM IST = 04:00 UTC
      // 10:30 AM IST = 05:00 UTC
      // 10:45 AM IST = 05:15 UTC
      // 11:00 AM IST = 05:30 UTC
      // 11:15 AM IST = 05:45 UTC
      // 11:30 AM IST = 06:00 UTC
      // 11:45 AM IST = 06:15 UTC
      final slotTimes = [
        const Duration(hours: 4, minutes: 0),
        const Duration(hours: 5, minutes: 0),
        const Duration(hours: 5, minutes: 15),
        const Duration(hours: 5, minutes: 30),
        const Duration(hours: 5, minutes: 45),
        const Duration(hours: 6, minutes: 0),
        const Duration(hours: 6, minutes: 15),
      ];

      for (int i = 0; i < slotTimes.length; i++) {
        final start = date.add(slotTimes[i]);
        final slotId = dayOffset == 0
            ? 'd0000000-0000-0000-0000-00000000000${i + 1}'
            : 'slot-day$dayOffset-00${i + 1}';

        _slots.add(
          Slot(
            id: slotId,
            clinicId: clinic.id,
            clinicianId: clinicianId,
            startsAt: start,
            endsAt: start.add(const Duration(minutes: 15)),
            isBooked: false,
          ),
        );
      }
    }
  }

  // --- Persistence Keys ---
  static const _prefVisitsKey = 'apollo_clinic_visits_v3';
  static const _prefDelayKey = 'apollo_clinic_delay_v2';
  static const _prefPausedKey = 'apollo_clinic_paused_v2';
  static const _prefPatientKey = 'apollo_clinic_patient_v2';
  static const _prefSessionKey = 'apollo_clinic_session_v3';
  static const _prefAccountsKey = 'apollo_clinic_accounts_v3';
  static const _prefPrescriptionsKey = 'apollo_clinic_prescriptions_v2';
  static const _prefDepositEventsKey = 'apollo_clinic_deposit_events_v1';
  static const _prefAuditKey = 'apollo_clinic_audit_v1';
  static const _prefBlocksKey = 'apollo_clinic_blocks_v1';
  static const _prefWaitlistKey = 'apollo_clinic_waitlist_v1';
  static const _prefDiagnosticsKey = 'apollo_clinic_diagnostics_v1';

  Future<void> _saveToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final visitsJson = _allVisitsById.values.map((v) => v.toJson()).toList();
      await prefs.setString(_prefVisitsKey, jsonEncode(visitsJson));
      await prefs.setInt(_prefDelayKey, _queueDelayMinutes);
      await prefs.setBool(_prefPausedKey, _isQueuePaused);

      final rxJson = _prescriptionsById.values.map((p) => p.toJson()).toList();
      await prefs.setString(_prefPrescriptionsKey, jsonEncode(rxJson));

      final accountsJson = _accounts.map((a) => a.toJson()).toList();
      await prefs.setString(_prefAccountsKey, jsonEncode(accountsJson));

      final depEventsJson = _depositEvents.map((e) => e.toJson()).toList();
      await prefs.setString(_prefDepositEventsKey, jsonEncode(depEventsJson));

      final auditJson = _auditLog.map((a) => a.toJson()).toList();
      await prefs.setString(_prefAuditKey, jsonEncode(auditJson));

      final blocksJson = _scheduleBlocks.map((b) => b.toJson()).toList();
      await prefs.setString(_prefBlocksKey, jsonEncode(blocksJson));

      final waitlistJson = _waitlistEntries.map((w) => w.toJson()).toList();
      await prefs.setString(_prefWaitlistKey, jsonEncode(waitlistJson));

      final diagJson = _diagnosticOrders.map((d) => d.toJson()).toList();
      await prefs.setString(_prefDiagnosticsKey, jsonEncode(diagJson));

      if (_currentUser != null) {
        await prefs.setString(_prefSessionKey, jsonEncode(_currentUser!.toJson()));
      } else {
        await prefs.remove(_prefSessionKey);
      }

      if (_currentPatient != null) {
        await prefs.setString(_prefPatientKey, jsonEncode(_currentPatient!.toJson()));
      } else {
        await prefs.remove(_prefPatientKey);
      }
    } catch (_) {}
  }

  Future<void> _loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final accountsStr = prefs.getString(_prefAccountsKey);
      if (accountsStr != null) {
        final list = jsonDecode(accountsStr) as List;
        for (final item in list) {
          final acc = AuthUser.fromJson(item as Map<String, dynamic>);
          final idx = _accounts.indexWhere((a) => a.id == acc.id || a.email.toLowerCase() == acc.email.toLowerCase());
          if (idx >= 0) {
            _accounts[idx] = acc;
          } else {
            _accounts.add(acc);
          }
        }
      }

      final sessionStr = prefs.getString(_prefSessionKey);
      if (sessionStr != null) {
        _currentUser = AuthUser.fromJson(jsonDecode(sessionStr) as Map<String, dynamic>);
        if (_currentUser!.role == UserRole.patient) {
          _currentPatient = PatientUser(
            id: _currentUser!.id,
            fullName: _currentUser!.displayName,
            email: _currentUser!.email,
            phone: _currentUser!.phone,
          );
        }
      }

      final visitsStr = prefs.getString(_prefVisitsKey);
      if (visitsStr != null) {
        final list = jsonDecode(visitsStr) as List;
        for (final item in list) {
          final visit = Visit.fromJson(item as Map<String, dynamic>);
          _allVisitsById[visit.id] = visit;
          if (visit.status == VisitStatus.booked ||
              visit.status == VisitStatus.checkedIn ||
              visit.status == VisitStatus.inConsultation ||
              visit.status == VisitStatus.completed) {
            _activeVisitsBySlot[visit.slotId] = visit;
          }
        }
      }

      _queueDelayMinutes = prefs.getInt(_prefDelayKey) ?? 0;
      _isQueuePaused = prefs.getBool(_prefPausedKey) ?? false;

      final rxStr = prefs.getString(_prefPrescriptionsKey);
      if (rxStr != null) {
        final list = jsonDecode(rxStr) as List;
        for (final item in list) {
          final rx = Prescription.fromJson(item as Map<String, dynamic>);
          _prescriptionsById[rx.id] = rx;
        }
      }

      final depEventsStr = prefs.getString(_prefDepositEventsKey);
      if (depEventsStr != null) {
        final list = jsonDecode(depEventsStr) as List;
        _depositEvents.clear();
        for (final item in list) {
          _depositEvents.add(DepositEvent.fromJson(item as Map<String, dynamic>));
        }
      }

      final auditStr = prefs.getString(_prefAuditKey);
      if (auditStr != null) {
        final list = jsonDecode(auditStr) as List;
        _auditLog.clear();
        for (final item in list) {
          _auditLog.add(AuditEntry.fromJson(item as Map<String, dynamic>));
        }
      }

      final blocksStr = prefs.getString(_prefBlocksKey);
      if (blocksStr != null) {
        final list = jsonDecode(blocksStr) as List;
        _scheduleBlocks.clear();
        for (final item in list) {
          _scheduleBlocks.add(ScheduleBlock.fromJson(item as Map<String, dynamic>));
        }
      }

      final waitlistStr = prefs.getString(_prefWaitlistKey);
      if (waitlistStr != null) {
        final list = jsonDecode(waitlistStr) as List;
        _waitlistEntries.clear();
        for (final item in list) {
          _waitlistEntries.add(WaitlistEntry.fromJson(item as Map<String, dynamic>));
        }
      }

      final diagStr = prefs.getString(_prefDiagnosticsKey);
      if (diagStr != null) {
        final list = jsonDecode(diagStr) as List;
        _diagnosticOrders.clear();
        for (final item in list) {
          _diagnosticOrders.add(DiagnosticOrder.fromJson(item as Map<String, dynamic>));
        }
      }

      notifyListeners();
    } catch (_) {}
  }

  // --- Deposit Policy Settings ---
  void updateDepositSettings({int? amount, int? cutoffHours}) {
    if (amount != null) depositAmount = amount;
    if (cutoffHours != null) cancellationCutoffHours = cutoffHours;
    notifyListeners();
  }

  // --- Schedule Controls & Blocks ---
  List<ScheduleBlock> get scheduleBlocks => List.unmodifiable(_scheduleBlocks);

  bool isIntervalBlocked(DateTime start, DateTime end, String clinicianId) {
    return _scheduleBlocks.any((b) => b.clinicianId == clinicianId && b.overlapsWith(start, end));
  }

  ScheduleBlock? getBlockForSlot(Slot slot) {
    try {
      return _scheduleBlocks.firstWhere(
        (b) => b.clinicianId == slot.clinicianId && b.overlapsWith(slot.startsAt, slot.endsAt),
      );
    } catch (_) {
      return null;
    }
  }

  List<Visit> previewAffectedVisitsForBlock({
    required DateTime start,
    required DateTime end,
    required String clinicianId,
  }) {
    return _allVisitsById.values.where((v) {
      if (v.status == VisitStatus.cancelled || v.status == VisitStatus.completed) return false;
      final slot = getSlotById(v.slotId);
      if (slot == null || slot.clinicianId != clinicianId) return false;
      return slot.startsAt.isBefore(end) && slot.endsAt.isAfter(start);
    }).toList();
  }

  ScheduleBlock addScheduleBlock({
    required String clinicianId,
    required DateTime start,
    required DateTime end,
    required String reason,
    String actor = 'Reception',
  }) {
    final block = ScheduleBlock(
      id: _uuid.v4(),
      clinicianId: clinicianId,
      startTime: start,
      endTime: end,
      reason: reason,
      createdAt: clock(),
    );
    _scheduleBlocks.add(block);

    _recordAudit(
      visitId: '',
      actor: actor,
      action: 'add_schedule_block',
      details: 'Blocked $reason from ${start.toIso8601String()} to ${end.toIso8601String()}',
    );

    _saveToStorage();
    notifyListeners();
    return block;
  }

  void removeScheduleBlock(String blockId, {String actor = 'Reception'}) {
    _scheduleBlocks.removeWhere((b) => b.id == blockId);
    _recordAudit(
      visitId: '',
      actor: actor,
      action: 'remove_schedule_block',
      details: 'Removed block ID $blockId',
    );
    _saveToStorage();
    notifyListeners();
  }

  // --- Audit Log ---
  List<AuditEntry> getAuditEntriesForVisit(String visitId) {
    return _auditLog.where((a) => a.visitId == visitId).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  List<AuditEntry> get allAuditLogs => List.unmodifiable(_auditLog);

  void _recordAudit({
    required String visitId,
    required String actor,
    required String action,
    required String details,
  }) {
    _auditLog.add(
      AuditEntry(
        id: _uuid.v4(),
        visitId: visitId,
        actor: actor,
        action: action,
        timestamp: clock(),
        details: details,
      ),
    );
  }

  // --- Deposit Event Log ---
  List<DepositEvent> getDepositEventsForVisit(String visitId) {
    return _depositEvents.where((e) => e.visitId == visitId).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  void _recordDepositEvent({
    required String visitId,
    required String patientId,
    required DepositEventType type,
    required int amount,
    required String note,
    String actor = 'system',
  }) {
    _depositEvents.add(
      DepositEvent(
        id: _uuid.v4(),
        visitId: visitId,
        patientId: patientId,
        type: type,
        amount: amount,
        timestamp: clock(),
        note: note,
        actor: actor,
      ),
    );
  }

  // --- Authentication ---
  AuthResult login({
    required String email,
    required String password,
    UserRole? expectedRole,
  }) {
    final cleanEmail = email.trim().toLowerCase();
    final cleanPass = password.trim();

    final user = _accounts.firstWhere(
      (u) => u.email.toLowerCase() == cleanEmail,
      orElse: () => const AuthUser(
        id: '',
        email: '',
        displayName: '',
        role: UserRole.patient,
      ),
    );

    if (user.id.isEmpty) {
      return const AuthResult(
        success: false,
        message: 'No account found for this email address.',
      );
    }

    if (expectedRole != null && user.role != expectedRole) {
      return AuthResult(
        success: false,
        message: 'Role mismatch. Expected ${expectedRole.name}.',
      );
    }

    final computedHash = hashPassword(cleanPass);
    if (user.passwordHash != null && user.passwordHash != computedHash) {
      return const AuthResult(
        success: false,
        message: 'Incorrect password. Please try again.',
      );
    }

    _currentUser = user;
    if (user.role == UserRole.patient) {
      _currentPatient = PatientUser(
        id: user.id,
        fullName: user.displayName,
        email: user.email,
        phone: user.phone,
      );
    } else {
      _currentPatient = null;
    }

    _saveToStorage();
    notifyListeners();
    return AuthResult(success: true, message: 'Signed in successfully.', user: user);
  }

  AuthResult registerPatient({
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) {
    final cleanEmail = email.trim().toLowerCase();
    if (_accounts.any((a) => a.email.toLowerCase() == cleanEmail)) {
      return const AuthResult(
        success: false,
        message: 'An account with this email already exists.',
      );
    }

    final newPatient = AuthUser(
      id: _uuid.v4(),
      email: cleanEmail,
      displayName: fullName.trim(),
      role: UserRole.patient,
      phone: phone?.trim(),
      passwordHash: hashPassword(password.trim()),
    );

    _accounts.add(newPatient);
    _currentUser = newPatient;
    _currentPatient = PatientUser(
      id: newPatient.id,
      fullName: newPatient.displayName,
      email: newPatient.email,
      phone: newPatient.phone,
    );

    _saveToStorage();
    notifyListeners();
    return AuthResult(success: true, message: 'Account created successfully.', user: newPatient);
  }

  void signIn(PatientUser patient) {
    _currentPatient = patient;
    final match = _accounts.firstWhere(
      (a) => a.id == patient.id || a.email.toLowerCase() == patient.email.toLowerCase(),
      orElse: () => AuthUser(
        id: patient.id,
        email: patient.email,
        displayName: patient.fullName,
        role: UserRole.patient,
        phone: patient.phone,
        passwordHash: hashPassword('Roshan#2026'),
      ),
    );
    if (!_accounts.any((a) => a.id == match.id)) {
      _accounts.add(match);
    }
    _currentUser = match;
    _saveToStorage();
    notifyListeners();
  }

  void signInWithEmail(String email, {String? fullName}) {
    if (email.toLowerCase().contains('roshan')) {
      signIn(roshan);
    } else if (email.toLowerCase().contains('aman')) {
      signIn(aman);
    } else {
      final p = PatientUser(
        id: _uuid.v4(),
        fullName: fullName ?? (email.split('@').first),
        email: email,
      );
      signIn(p);
    }
  }

  void signInAsRole(UserRole role) {
    switch (role) {
      case UserRole.reception:
        _currentUser = defaultReceptionUser;
        _currentPatient = null;
        break;
      case UserRole.doctor:
        _currentUser = defaultDoctorUser;
        _currentPatient = null;
        break;
      case UserRole.patient:
        _currentUser = defaultRoshanUser;
        _currentPatient = roshan;
        break;
    }
    _saveToStorage();
    notifyListeners();
  }

  void signOut() {
    _currentUser = null;
    _currentPatient = null;
    _saveToStorage();
    notifyListeners();
  }

  List<Visit> getVisitsForPatient(String patientId) {
    return _allVisitsById.values
        .where((v) => v.patientId == patientId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  // --- Slots & Availability ---
  Future<List<Slot>> getAvailableSlots({DateTime? date}) async {
    final targetDate = date ?? clock();

    return _slots.where((s) {
      return s.startsAt.year == targetDate.year &&
          s.startsAt.month == targetDate.month &&
          s.startsAt.day == targetDate.day;
    }).map((s) {
      final isOccupied = _activeVisitsBySlot.containsKey(s.id);
      final isBlocked = isIntervalBlocked(s.startsAt, s.endsAt, s.clinicianId);
      return s.copyWith(isBooked: isOccupied || isBlocked);
    }).toList();
  }

  List<Slot> getAllSlots() {
    return _slots.map((s) {
      final isOccupied = _activeVisitsBySlot.containsKey(s.id);
      final isBlocked = isIntervalBlocked(s.startsAt, s.endsAt, s.clinicianId);
      return s.copyWith(isBooked: isOccupied || isBlocked);
    }).toList();
  }

  Slot? getSlotById(String slotId) {
    try {
      final slot = _slots.firstWhere((s) => s.id == slotId);
      final isOccupied = _activeVisitsBySlot.containsKey(slot.id);
      final isBlocked = isIntervalBlocked(slot.startsAt, slot.endsAt, slot.clinicianId);
      return slot.copyWith(isBooked: isOccupied || isBlocked);
    } catch (_) {
      return null;
    }
  }

  Slot? findSlot(String slotId) => getSlotById(slotId);

  // --- Booking Operations ---
  Future<BookingResult> bookAppointment({
    required String slotId,
    required String patientId,
    DateTime? leaveBy,
    VisitType visitType = VisitType.firstConsultation,
    bool applyDeposit = true,
    String? linkedPriorVisitId,
    String? reasonForVisit,
    String? idempotencyKey,
  }) async {
    final key = idempotencyKey ?? _uuid.v4();

    if (_idempotencyStore.containsKey(key)) {
      return _idempotencyStore[key]!;
    }

    final targetSlotIndex = _slots.indexWhere((s) => s.id == slotId);
    if (targetSlotIndex == -1) {
      return const BookingResult(
        success: false,
        conflict: false,
        message: 'Slot not found',
      );
    }

    final slot = _slots[targetSlotIndex];

    // Check if slot overlaps with any schedule block
    if (isIntervalBlocked(slot.startsAt, slot.endsAt, slot.clinicianId)) {
      final block = getBlockForSlot(slot);
      return BookingResult(
        success: false,
        conflict: true,
        message: 'Unavailable: Clinician schedule blocked (${block?.reason ?? 'Schedule Break'})',
      );
    }

    // Check if slot already has an active occupying visit
    if (_activeVisitsBySlot.containsKey(slotId)) {
      final alternatives = _slots
          .where((s) => s.id != slotId && !_activeVisitsBySlot.containsKey(s.id) && !isIntervalBlocked(s.startsAt, s.endsAt, s.clinicianId))
          .toList();

      return BookingResult(
        success: false,
        conflict: true,
        message: '10:30 was just booked',
        alternatives: alternatives,
      );
    }

    final patientName = _currentPatient?.fullName ??
        (patientId == roshan.id ? roshan.fullName : (patientId == aman.id ? aman.fullName : 'Patient'));
    final patientEmail = _currentPatient?.email ??
        (patientId == roshan.id ? roshan.email : (patientId == aman.id ? aman.email : 'patient@example.com'));

    final feeConfig = VisitTypeConfig.forType(visitType);
    final depAmount = applyDeposit ? depositAmount : 0;
    final remainingAmount = feeConfig.fee - depAmount;
    final cutoffTime = slot.startsAt.subtract(Duration(hours: cancellationCutoffHours));

    final policy = DepositPolicy(
      depositAmount: depAmount,
      cancellationCutoffHours: cancellationCutoffHours,
    );

    final breakdown = FeeBreakdown(
      consultationFee: feeConfig.fee,
      depositAmount: depAmount,
      remainingClinicAmount: remainingAmount,
      cancellationCutoffTime: cutoffTime,
    );

    final prep = VisitPreparation(
      status: PreparationStatus.stillPending,
      checklist: VisitPreparation.defaultChecklist(),
      reasonForVisit: reasonForVisit,
    );

    final newVisit = Visit(
      id: _uuid.v4(),
      slotId: slotId,
      patientId: patientId,
      patientName: patientName,
      patientEmail: patientEmail,
      status: VisitStatus.booked,
      visitType: visitType,
      depositStatus: applyDeposit ? DepositStatus.held : DepositStatus.none,
      depositPolicy: policy,
      feeBreakdown: breakdown,
      preparation: prep,
      leaveBy: leaveBy,
      linkedPriorVisitId: linkedPriorVisitId,
      revision: 1,
      createdAt: clock().toUtc(),
    );

    _activeVisitsBySlot[slotId] = newVisit;
    _allVisitsById[newVisit.id] = newVisit;
    _slots[targetSlotIndex] = _slots[targetSlotIndex].copyWith(isBooked: true);

    if (applyDeposit) {
      _recordDepositEvent(
        visitId: newVisit.id,
        patientId: patientId,
        type: DepositEventType.held,
        amount: depAmount,
        note: 'Simulated deposit of ₹$depAmount held at booking. Cancel by ${_formatCutoff(cutoffTime)} for full refund.',
        actor: 'patient',
      );
    }

    _recordAudit(
      visitId: newVisit.id,
      actor: patientName,
      action: 'book_appointment',
      details: 'Booked ${feeConfig.name} at slot $slotId with ₹$depAmount simulated deposit.',
    );

    final result = BookingResult(
      success: true,
      conflict: false,
      message: 'Appointment confirmed',
      visit: newVisit,
    );

    _idempotencyStore[key] = result;
    _saveToStorage();
    notifyListeners();
    return result;
  }

  String _formatCutoff(DateTime cutoff) {
    final ist = cutoff.add(const Duration(hours: 5, minutes: 30));
    final hour = ist.hour > 12 ? ist.hour - 12 : (ist.hour == 0 ? 12 : ist.hour);
    final ampm = ist.hour >= 12 ? 'PM' : 'AM';
    final minuteStr = ist.minute.toString().padLeft(2, '0');
    return '$hour:$minuteStr $ampm';
  }

  // --- Rescheduling ---
  Future<BookingResult> rescheduleVisit({
    required String visitId,
    required String targetSlotId,
  }) async {
    final existingVisit = _allVisitsById[visitId];
    if (existingVisit == null) {
      return const BookingResult(
        success: false,
        conflict: false,
        message: 'Original visit not found',
      );
    }

    final targetSlot = getSlotById(targetSlotId);
    if (targetSlot == null) {
      return const BookingResult(
        success: false,
        conflict: false,
        message: 'Target slot not found',
      );
    }

    if (isIntervalBlocked(targetSlot.startsAt, targetSlot.endsAt, targetSlot.clinicianId)) {
      return BookingResult(
        success: false,
        conflict: true,
        message: 'Target slot is blocked by clinician schedule',
        visit: existingVisit,
      );
    }

    if (_activeVisitsBySlot.containsKey(targetSlotId)) {
      final alternatives = _slots
          .where((s) => s.id != targetSlotId && !_activeVisitsBySlot.containsKey(s.id))
          .toList();

      return BookingResult(
        success: false,
        conflict: true,
        message: 'Target slot was just booked by another patient',
        visit: existingVisit,
        alternatives: alternatives,
      );
    }

    // Atomic Move
    final oldSlotId = existingVisit.slotId;
    _activeVisitsBySlot.remove(oldSlotId);

    // Update cancellation cutoff for target slot while keeping deposit amount immutable
    final newCutoff = targetSlot.startsAt.subtract(
      Duration(hours: existingVisit.depositPolicy?.cancellationCutoffHours ?? cancellationCutoffHours),
    );

    final updatedBreakdown = existingVisit.feeBreakdown != null
        ? FeeBreakdown(
            consultationFee: existingVisit.feeBreakdown!.consultationFee,
            depositAmount: existingVisit.feeBreakdown!.depositAmount,
            remainingClinicAmount: existingVisit.feeBreakdown!.remainingClinicAmount,
            cancellationCutoffTime: newCutoff,
          )
        : null;

    final updatedVisit = existingVisit.copyWith(
      slotId: targetSlotId,
      feeBreakdown: updatedBreakdown,
      revision: existingVisit.revision + 1,
    );

    _activeVisitsBySlot[targetSlotId] = updatedVisit;
    _allVisitsById[visitId] = updatedVisit;

    if (existingVisit.depositStatus == DepositStatus.held) {
      _recordDepositEvent(
        visitId: visitId,
        patientId: existingVisit.patientId,
        type: DepositEventType.transferred,
        amount: existingVisit.feeBreakdown?.depositAmount ?? 50,
        note: 'Deposit transferred to new slot ${_formatCutoff(targetSlot.startsAt)}. Cutoff updated to ${_formatCutoff(newCutoff)}.',
        actor: 'patient',
      );
    }

    _recordAudit(
      visitId: visitId,
      actor: existingVisit.patientName,
      action: 'reschedule_appointment',
      details: 'Moved from slot $oldSlotId to $targetSlotId.',
    );

    _saveToStorage();
    notifyListeners();

    return BookingResult(
      success: true,
      conflict: false,
      message: 'Appointment rescheduled successfully',
      visit: updatedVisit,
    );
  }

  // --- Visit Lifecycle Actions ---
  bool checkInPatient(String visitId) {
    final visit = _allVisitsById[visitId];
    if (visit == null || (visit.status != VisitStatus.booked && visit.status != VisitStatus.noShow)) return false;

    final updated = visit.copyWith(
      status: VisitStatus.checkedIn,
      checkedInAt: clock(),
      revision: visit.revision + 1,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot[updated.slotId] = updated;

    _recordAudit(
      visitId: visitId,
      actor: 'Reception',
      action: 'check_in',
      details: 'Patient arrived and checked in at ${clock().toIso8601String()}',
    );

    _saveToStorage();
    notifyListeners();
    return true;
  }

  bool startConsultation(String visitId) {
    final visit = _allVisitsById[visitId];
    if (visit == null || visit.status != VisitStatus.checkedIn) return false;

    final hasActiveConsultation = _allVisitsById.values.any((v) => v.status == VisitStatus.inConsultation);
    if (hasActiveConsultation) return false;

    final updated = visit.copyWith(
      status: VisitStatus.inConsultation,
      consultationStartedAt: clock(),
      revision: visit.revision + 1,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot[updated.slotId] = updated;

    _recordAudit(
      visitId: visitId,
      actor: clinicianName,
      action: 'start_consultation',
      details: 'Consultation initiated.',
    );

    _saveToStorage();
    notifyListeners();
    return true;
  }

  bool completeVisit(String visitId) {
    final visit = _allVisitsById[visitId];
    if (visit == null || visit.status != VisitStatus.inConsultation) return false;

    DepositStatus newDepositStatus = visit.depositStatus;
    if (visit.depositStatus == DepositStatus.held) {
      newDepositStatus = DepositStatus.applied;
      final depAmount = visit.feeBreakdown?.depositAmount ?? 50;
      final remAmount = visit.feeBreakdown?.remainingClinicAmount ?? 450;

      _recordDepositEvent(
        visitId: visitId,
        patientId: visit.patientId,
        type: DepositEventType.applied,
        amount: depAmount,
        note: 'Attended. ₹$depAmount deposit applied towards consultation fee. Remaining balance ₹$remAmount due at clinic.',
        actor: 'reception',
      );
    }

    final updated = visit.copyWith(
      status: VisitStatus.completed,
      depositStatus: newDepositStatus,
      completedAt: clock(),
      revision: visit.revision + 1,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot[updated.slotId] = updated;

    _recordAudit(
      visitId: visitId,
      actor: clinicianName,
      action: 'complete_visit',
      details: 'Visit completed successfully.',
    );

    // Replacement Refill Check:
    // If this visit was the replacement booking for a late-cancelled visit, refund the original patient!
    _checkAndFulfillLateCancellationRefill(visitId);

    _saveToStorage();
    notifyListeners();
    return true;
  }

  void _checkAndFulfillLateCancellationRefill(String replacementVisitId) {
    final lateCancelled = _allVisitsById.values.where(
      (v) => v.replacementVisitId == replacementVisitId && v.depositStatus == DepositStatus.pendingRefill,
    ).toList();

    for (final origVisit in lateCancelled) {
      final refundAmt = origVisit.feeBreakdown?.depositAmount ?? 50;
      final updatedOrig = origVisit.copyWith(
        depositStatus: DepositStatus.refunded,
        depositRefundedAt: clock(),
        revision: origVisit.revision + 1,
      );
      _allVisitsById[origVisit.id] = updatedOrig;

      _recordDepositEvent(
        visitId: origVisit.id,
        patientId: origVisit.patientId,
        type: DepositEventType.refunded,
        amount: refundAmt,
        note: 'Full refund: Replacement patient attended the released slot!',
        actor: 'system',
      );

      _recordAudit(
        visitId: origVisit.id,
        actor: 'system',
        action: 'late_cancel_refill_refund',
        details: 'Deposit refunded after replacement visit $replacementVisitId attended.',
      );
    }
  }

  // --- No-Show Management & Reversal ---
  bool confirmNoShow(String visitId, {String staffName = 'Sunita (Reception)'}) {
    final visit = _allVisitsById[visitId];
    if (visit == null || visit.status != VisitStatus.booked) return false;

    DepositStatus newDep = visit.depositStatus;
    if (visit.depositStatus == DepositStatus.held) {
      newDep = DepositStatus.forfeited;
      _recordDepositEvent(
        visitId: visitId,
        patientId: visit.patientId,
        type: DepositEventType.forfeited,
        amount: visit.feeBreakdown?.depositAmount ?? 50,
        note: 'Deposit retained by clinic due to confirmed no-show by $staffName.',
        actor: staffName,
      );
    }

    final updated = visit.copyWith(
      status: VisitStatus.noShow,
      depositStatus: newDep,
      revision: visit.revision + 1,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot.remove(visit.slotId);

    _recordAudit(
      visitId: visitId,
      actor: staffName,
      action: 'confirm_no_show',
      details: 'Patient marked as no-show. Deposit consequence applied.',
    );

    _saveToStorage();
    notifyListeners();
    return true;
  }

  bool reverseNoShow(String visitId, {String staffName = 'Sunita (Reception)', VisitStatus restoreStatus = VisitStatus.booked}) {
    final visit = _allVisitsById[visitId];
    if (visit == null || visit.status != VisitStatus.noShow) return false;

    DepositStatus restoredDep = visit.depositStatus;
    if (visit.depositStatus == DepositStatus.forfeited) {
      restoredDep = DepositStatus.held;
      _recordDepositEvent(
        visitId: visitId,
        patientId: visit.patientId,
        type: DepositEventType.reversed,
        amount: visit.feeBreakdown?.depositAmount ?? 50,
        note: 'No-show reversed by $staffName. Simulated deposit restored to held.',
        actor: staffName,
      );
    }

    final updated = visit.copyWith(
      status: restoreStatus,
      depositStatus: restoredDep,
      revision: visit.revision + 1,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot[visit.slotId] = updated;

    _recordAudit(
      visitId: visitId,
      actor: staffName,
      action: 'reverse_no_show',
      details: 'Accidental no-show reversed. Status set to ${restoreStatus.name}.',
    );

    _saveToStorage();
    notifyListeners();
    return true;
  }

  // --- Cancellation & Deposit Outcomes ---
  bool isVisitAffectedByClinicDelay(String visitId) {
    if (_queueDelayMinutes <= 0) return false;
    final visit = _allVisitsById[visitId];
    if (visit == null || visit.status != VisitStatus.booked) return false;
    return true;
  }

  bool cancelVisit(String visitId, {String? reason, String actor = 'patient'}) {
    final visit = _allVisitsById[visitId];
    if (visit == null) return false;

    final now = clock();
    final cutoff = visit.feeBreakdown?.cancellationCutoffTime ?? now.add(const Duration(hours: 1));
    final hasClinicDelay = isVisitAffectedByClinicDelay(visitId);

    DepositStatus newDepositStatus = visit.depositStatus;
    DateTime? refundTime;

    if (visit.depositStatus == DepositStatus.held) {
      if (hasClinicDelay) {
        // Clinic delay exception: full refund even after normal cutoff
        newDepositStatus = DepositStatus.refunded;
        refundTime = now;
        _recordDepositEvent(
          visitId: visitId,
          patientId: visit.patientId,
          type: DepositEventType.refunded,
          amount: visit.feeBreakdown?.depositAmount ?? 50,
          note: 'Full refund: Cancelled due to recorded clinic delay (+${_queueDelayMinutes}m).',
          actor: actor,
        );
      } else if (now.isBefore(cutoff) || now.isAtSameMomentAs(cutoff)) {
        // Early cancellation
        newDepositStatus = DepositStatus.refunded;
        refundTime = now;
        _recordDepositEvent(
          visitId: visitId,
          patientId: visit.patientId,
          type: DepositEventType.refunded,
          amount: visit.feeBreakdown?.depositAmount ?? 50,
          note: 'Full refund: Cancelled on or before the ${_formatCutoff(cutoff)} cutoff.',
          actor: actor,
        );
      } else {
        // Late cancellation
        newDepositStatus = DepositStatus.pendingRefill;
        _recordDepositEvent(
          visitId: visitId,
          patientId: visit.patientId,
          type: DepositEventType.pendingRefill,
          amount: visit.feeBreakdown?.depositAmount ?? 50,
          note: 'Late cancellation (after ${_formatCutoff(cutoff)}). Deposit held pending refill attendance.',
          actor: actor,
        );
      }
    }

    final updated = visit.copyWith(
      status: VisitStatus.cancelled,
      depositStatus: newDepositStatus,
      depositRefundedAt: refundTime,
      cancellationReason: reason,
      isClinicDelayCancellation: hasClinicDelay,
      revision: visit.revision + 1,
    );

    _activeVisitsBySlot.remove(visit.slotId);
    _allVisitsById[visitId] = updated;

    _recordAudit(
      visitId: visitId,
      actor: actor,
      action: 'cancel_visit',
      details: 'Cancelled appointment. Outcome: ${newDepositStatus.name}. Reason: ${reason ?? 'None'}',
    );

    // Trigger waitlist check for the newly released slot!
    checkWaitlistForSlot(visit.slotId, releasedByVisitId: visit.id);

    _saveToStorage();
    notifyListeners();
    return true;
  }

  // --- Waitlist Management ---
  List<WaitlistEntry> get allWaitlistEntries => List.unmodifiable(_waitlistEntries);
  List<WaitlistOffer> get allWaitlistOffers => List.unmodifiable(_waitlistOffers);

  WaitlistEntry optIntoWaitlist({
    required String patientId,
    required String patientName,
    required String clinicianId,
    required VisitType visitType,
    required List<String> acceptableDays,
    required int timeWindowStartHour,
    required int timeWindowEndHour,
    required String currentVisitId,
  }) {
    final entry = WaitlistEntry(
      id: _uuid.v4(),
      patientId: patientId,
      patientName: patientName,
      clinicianId: clinicianId,
      visitType: visitType,
      acceptableDays: acceptableDays,
      timeWindowStartHour: timeWindowStartHour,
      timeWindowEndHour: timeWindowEndHour,
      currentVisitId: currentVisitId,
      createdAt: clock(),
      isActive: true,
    );

    _waitlistEntries.add(entry);

    _recordAudit(
      visitId: currentVisitId,
      actor: patientName,
      action: 'waitlist_opt_in',
      details: 'Opted into waitlist for ${VisitTypeConfig.forType(visitType).name} earlier slots.',
    );

    _saveToStorage();
    notifyListeners();
    return entry;
  }

  WaitlistOffer? checkWaitlistForSlot(String slotId, {String? releasedByVisitId}) {
    final slot = getSlotById(slotId);
    if (slot == null) return null;

    final now = clock();

    // Find first active matching waitlist entry (FIFO order)
    for (int i = 0; i < _waitlistEntries.length; i++) {
      final entry = _waitlistEntries[i];
      if (!entry.isActive) continue;

      if (entry.matchesSlot(slot.startsAt, slot.clinicianId, entry.visitType)) {
        // Create 15-minute expiring offer
        final offer = WaitlistOffer(
          id: _uuid.v4(),
          waitlistEntryId: entry.id,
          patientId: entry.patientId,
          targetSlotId: slotId,
          offeredAt: now,
          expiresAt: now.add(const Duration(minutes: 15)),
          status: WaitlistOfferStatus.pending,
        );

        _waitlistOffers.add(offer);

        // If slot was released by a late-cancelled patient, link the offer!
        if (releasedByVisitId != null) {
          final relVisit = _allVisitsById[releasedByVisitId];
          if (relVisit != null) {
            _allVisitsById[releasedByVisitId] = relVisit.copyWith(
              replacementVisitId: offer.id,
            );
          }
        }

        _recordAudit(
          visitId: entry.currentVisitId,
          actor: 'system',
          action: 'waitlist_offer_created',
          details: 'Offered earlier slot $slotId to ${entry.patientName}, expires in 15m.',
        );

        _saveToStorage();
        notifyListeners();
        return offer;
      }
    }
    return null;
  }

  WaitlistOffer? getActiveOfferForPatient(String patientId) {
    final now = clock();
    try {
      return _waitlistOffers.firstWhere(
        (o) => o.patientId == patientId && o.status == WaitlistOfferStatus.pending && !o.isExpired(now),
      );
    } catch (_) {
      return null;
    }
  }

  Future<BookingResult> acceptWaitlistOffer(String offerId) async {
    final now = clock();
    final offerIdx = _waitlistOffers.indexWhere((o) => o.id == offerId);
    if (offerIdx == -1) {
      return const BookingResult(success: false, conflict: false, message: 'Offer not found');
    }

    final offer = _waitlistOffers[offerIdx];
    if (offer.isExpired(now) || offer.status != WaitlistOfferStatus.pending) {
      return const BookingResult(success: false, conflict: false, message: 'Waitlist offer has expired');
    }

    final entry = _waitlistEntries.firstWhere((e) => e.id == offer.waitlistEntryId);
    final targetSlot = getSlotById(offer.targetSlotId);

    // Recheck availability
    if (targetSlot == null || _activeVisitsBySlot.containsKey(offer.targetSlotId) || isIntervalBlocked(targetSlot.startsAt, targetSlot.endsAt, targetSlot.clinicianId)) {
      _waitlistOffers[offerIdx] = offer.copyWith(status: WaitlistOfferStatus.expired);
      notifyListeners();
      return const BookingResult(
        success: false,
        conflict: true,
        message: 'The offered slot was booked or is no longer available.',
      );
    }

    // Move visit and deposit together
    final res = await rescheduleVisit(
      visitId: entry.currentVisitId,
      targetSlotId: offer.targetSlotId,
    );

    if (res.success) {
      _waitlistOffers[offerIdx] = offer.copyWith(status: WaitlistOfferStatus.accepted);
      final entryIdx = _waitlistEntries.indexWhere((e) => e.id == entry.id);
      if (entryIdx != -1) {
        _waitlistEntries[entryIdx] = entry.copyWith(isActive: false);
      }

      // Link replacement visit ID to any late cancelled visit that held this slot
      final lateVisits = _allVisitsById.values.where(
        (v) => v.replacementVisitId == offer.id || v.slotId == offer.targetSlotId && v.status == VisitStatus.cancelled,
      ).toList();
      for (final lv in lateVisits) {
        _allVisitsById[lv.id] = lv.copyWith(replacementVisitId: res.visit!.id);
      }

      _saveToStorage();
      notifyListeners();
    }

    return res;
  }

  void declineWaitlistOffer(String offerId) {
    final offerIdx = _waitlistOffers.indexWhere((o) => o.id == offerId);
    if (offerIdx == -1) return;

    final offer = _waitlistOffers[offerIdx];
    _waitlistOffers[offerIdx] = offer.copyWith(status: WaitlistOfferStatus.declined);

    _recordAudit(
      visitId: '',
      actor: 'patient',
      action: 'waitlist_offer_declined',
      details: 'Patient declined offer for slot ${offer.targetSlotId}.',
    );

    // Pass the offer to the next patient on the waitlist!
    checkWaitlistForSlot(offer.targetSlotId);

    _saveToStorage();
    notifyListeners();
  }

  // --- Visit Preparation Operations ---
  void toggleChecklistItem(String visitId, String itemId, bool isCompleted) {
    final visit = _allVisitsById[visitId];
    if (visit == null || visit.preparation == null) return;

    final updatedChecklist = visit.preparation!.checklist.map((item) {
      return item.id == itemId ? item.copyWith(isCompleted: isCompleted) : item;
    }).toList();

    final allDone = updatedChecklist.every((i) => i.isCompleted);
    final newStatus = allDone ? PreparationStatus.ready : PreparationStatus.stillPending;

    final updatedPrep = visit.preparation!.copyWith(
      checklist: updatedChecklist,
      status: visit.preparation!.status == PreparationStatus.needHelp ? PreparationStatus.needHelp : newStatus,
    );

    _allVisitsById[visitId] = visit.copyWith(preparation: updatedPrep);
    _saveToStorage();
    notifyListeners();
  }

  void updateVisitPreparation(
    String visitId, {
    PreparationStatus? status,
    String? reasonForVisit,
    String? questionForReception,
  }) {
    final visit = _allVisitsById[visitId];
    if (visit == null) return;

    final currentPrep = visit.preparation ?? VisitPreparation(checklist: VisitPreparation.defaultChecklist());
    final updatedPrep = currentPrep.copyWith(
      status: status,
      reasonForVisit: reasonForVisit,
      questionForReception: questionForReception,
    );

    _allVisitsById[visitId] = visit.copyWith(preparation: updatedPrep);

    _recordAudit(
      visitId: visitId,
      actor: visit.patientName,
      action: 'update_preparation',
      details: 'Updated preparation status: ${status?.name ?? currentPrep.status.name}',
    );

    _saveToStorage();
    notifyListeners();
  }

  void resolvePreparationQuestion(
    String visitId, {
    required String resolution,
    required String staffName,
  }) {
    final visit = _allVisitsById[visitId];
    if (visit == null || visit.preparation == null) return;

    final updatedPrep = visit.preparation!.copyWith(
      status: PreparationStatus.ready,
      receptionResolution: resolution,
      resolvedAt: clock(),
      resolvedBy: staffName,
    );

    _allVisitsById[visitId] = visit.copyWith(preparation: updatedPrep);

    _recordAudit(
      visitId: visitId,
      actor: staffName,
      action: 'resolve_prep_question',
      details: 'Reception resolved prep question: $resolution',
    );

    _saveToStorage();
    notifyListeners();
  }

  // --- In-Clinic Diagnostics Catalog & Orders ---
  List<DiagnosticTest> get diagnosticCatalog => DiagnosticTest.catalog();
  List<DiagnosticOrder> get allDiagnosticOrders => List.unmodifiable(_diagnosticOrders);

  List<DiagnosticOrder> getDiagnosticsForPatient(String patientId) {
    return _diagnosticOrders.where((d) => d.patientId == patientId).toList()
      ..sort((a, b) => b.orderedAt.compareTo(a.orderedAt));
  }

  List<DiagnosticOrder> getDiagnosticsForVisit(String visitId) {
    return _diagnosticOrders.where((d) => d.visitId == visitId).toList();
  }

  DiagnosticOrder orderDiagnosticTest({
    required String visitId,
    required String patientId,
    required String patientName,
    required String testId,
  }) {
    final catalogItem = diagnosticCatalog.firstWhere((t) => t.id == testId);

    final order = DiagnosticOrder(
      id: _uuid.v4(),
      visitId: visitId,
      patientId: patientId,
      patientName: patientName,
      testId: testId,
      testName: catalogItem.name,
      price: catalogItem.price,
      status: DiagnosticStatus.ordered,
      orderedAt: clock(),
    );

    _diagnosticOrders.add(order);

    _recordAudit(
      visitId: visitId,
      actor: clinicianName,
      action: 'order_diagnostic_test',
      details: 'Ordered ${catalogItem.name} (₹${catalogItem.price})',
    );

    _saveToStorage();
    notifyListeners();
    return order;
  }

  void scheduleDiagnosticOrder(String orderId, DateTime scheduledTime) {
    final idx = _diagnosticOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return;

    _diagnosticOrders[idx] = _diagnosticOrders[idx].copyWith(
      scheduledAt: scheduledTime,
      status: DiagnosticStatus.scheduled,
    );
    _saveToStorage();
    notifyListeners();
  }

  void recordDiagnosticArrival(String orderId) {
    final idx = _diagnosticOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return;

    _diagnosticOrders[idx] = _diagnosticOrders[idx].copyWith(
      arrivedAt: clock(),
      status: DiagnosticStatus.arrived,
    );
    _saveToStorage();
    notifyListeners();
  }

  void recordDiagnosticCollection(String orderId) {
    final idx = _diagnosticOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return;

    _diagnosticOrders[idx] = _diagnosticOrders[idx].copyWith(
      collectedAt: clock(),
      status: DiagnosticStatus.collected,
    );
    _saveToStorage();
    notifyListeners();
  }

  void releaseDiagnosticReport({
    required String orderId,
    required String summary,
    required Map<String, String> metrics,
    String? labTechnicianNotes,
  }) {
    final idx = _diagnosticOrders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return;

    _diagnosticOrders[idx] = _diagnosticOrders[idx].copyWith(
      releasedAt: clock(),
      status: DiagnosticStatus.released,
      reportSummary: summary,
      testMetrics: metrics,
      labTechnicianNotes: labTechnicianNotes,
    );

    _saveToStorage();
    notifyListeners();
  }

  // --- Clinician Notes & Approved Instructions ---
  void saveClinicianNotes(String visitId, String notes) {
    final visit = _allVisitsById[visitId];
    if (visit == null) return;

    final updated = visit.copyWith(
      privateNotes: notes,
      notesVersion: visit.notesVersion + 1,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot[updated.slotId] = updated;
    _saveToStorage();
    notifyListeners();
  }

  void savePrivateNotes(String visitId, String notes) => saveClinicianNotes(visitId, notes);

  void savePrivateSummary(String visitId, String summary) {
    final visit = _allVisitsById[visitId];
    if (visit == null) return;

    final updated = visit.copyWith(
      privateSummary: summary,
      summaryVersion: visit.summaryVersion + 1,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot[updated.slotId] = updated;
    _saveToStorage();
    notifyListeners();
  }

  void approveInstructions(String visitId, String instructions) {
    final visit = _allVisitsById[visitId];
    if (visit == null) return;

    final updated = visit.copyWith(
      approvedInstructions: instructions,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot[updated.slotId] = updated;
    _saveToStorage();
    notifyListeners();
  }

  // --- Reception Queue Delay & Pause ---
  void setQueueDelay(int delayMinutes) {
    _queueDelayMinutes = delayMinutes;
    _lastQueueUpdateTime = clock();
    _saveToStorage();
    notifyListeners();
  }

  void pauseQueue() {
    _isQueuePaused = true;
    _lastQueueUpdateTime = clock();
    _saveToStorage();
    notifyListeners();
  }

  void resumeQueue() {
    _isQueuePaused = false;
    _lastQueueUpdateTime = clock();
    _saveToStorage();
    notifyListeners();
  }

  // --- Queries ---
  List<Visit> get allVisits => _allVisitsById.values.toList();
  Visit? getVisitById(String id) => _allVisitsById[id];

  Visit? getActiveVisitForPatient(String patientId) {
    try {
      return _allVisitsById.values.firstWhere(
        (v) =>
            v.patientId == patientId &&
            (v.status == VisitStatus.booked ||
                v.status == VisitStatus.checkedIn ||
                v.status == VisitStatus.inConsultation ||
                v.status == VisitStatus.completed),
      );
    } catch (_) {
      return null;
    }
  }

  // --- Prescriptions ---
  Prescription? getPrescriptionForVisit(String visitId) {
    try {
      final list = _prescriptionsById.values.where((p) => p.visitId == visitId).toList();
      if (list.isEmpty) return null;
      list.sort((a, b) => b.revision.compareTo(a.revision));
      return list.first;
    } catch (_) {
      return null;
    }
  }

  void savePrescriptionDraft(Prescription draft) {
    _prescriptionsById[draft.id] = draft;
    _saveToStorage();
    notifyListeners();
  }

  Prescription releasePrescription({
    required String prescriptionId,
    required List<MedicineItem> medicines,
    String? generalAdvice,
    DateTime? followUpDate,
  }) {
    final existing = _prescriptionsById[prescriptionId];
    final isNewRevision = existing != null && (existing.isReleased || existing.isRevised);

    final finalId = isNewRevision ? _uuid.v4() : prescriptionId;
    final revisionNum = isNewRevision ? (existing.revision + 1) : (existing?.revision ?? 1);

    if (isNewRevision) {
      _prescriptionsById[existing.id] = existing.copyWith(
        status: PrescriptionStatus.revised,
      );
    }

    final released = Prescription(
      id: finalId,
      visitId: existing?.visitId ?? '',
      patientId: existing?.patientId ?? '',
      patientName: existing?.patientName ?? 'Patient',
      doctorId: existing?.doctorId ?? clinicianId,
      doctorName: existing?.doctorName ?? clinicianName,
      issuedAt: clock(),
      medicines: List.unmodifiable(medicines),
      generalAdvice: generalAdvice,
      followUpDate: followUpDate,
      status: PrescriptionStatus.released,
      revision: revisionNum,
      previousVersionId: isNewRevision ? existing.id : null,
    );

    _prescriptionsById[released.id] = released;

    if (existing?.visitId != null && existing!.visitId.isNotEmpty) {
      final summary = StringBuffer();
      if (medicines.isNotEmpty) {
        summary.writeln('Prescribed Medications:');
        for (final m in medicines) {
          summary.writeln('• ${m.name}: ${m.dosage}, ${m.frequency} (${m.duration})');
        }
      }
      if (generalAdvice != null && generalAdvice.isNotEmpty) {
        if (summary.isNotEmpty) summary.writeln();
        summary.writeln('General Advice: $generalAdvice');
      }
      approveInstructions(existing.visitId, summary.toString().trim());
    }

    _saveToStorage();
    notifyListeners();
    return released;
  }

  List<Prescription> getPrescriptionsForPatient(String patientId) {
    return _prescriptionsById.values
        .where((p) => p.patientId == patientId && (p.isReleased || p.isRevised))
        .toList()
      ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
  }

  Prescription? getLatestPrescriptionForPatient(String patientId) {
    final list = getPrescriptionsForPatient(patientId);
    return list.firstOrNull;
  }

  String get availableClinicianName => clinicianName;

  Future<Slot?> getNextAvailableSlot({String? clinicianId}) async {
    final now = clock();
    final todaySlots = await getAvailableSlots(date: now);
    final unbooked = todaySlots.where((s) => !s.isBooked && s.startsAt.isAfter(now)).toList();
    if (unbooked.isNotEmpty) return unbooked.first;

    final tomorrowSlots = await getAvailableSlots(date: now.add(const Duration(days: 1)));
    final unbookedTomorrow = tomorrowSlots.where((s) => !s.isBooked).toList();
    return unbookedTomorrow.firstOrNull;
  }

  // --- Reset/Clear for Testing ---
  void resetState() {
    _activeVisitsBySlot.clear();
    _allVisitsById.clear();
    _prescriptionsById.clear();
    _idempotencyStore.clear();
    _depositEvents.clear();
    _auditLog.clear();
    _scheduleBlocks.clear();
    _waitlistEntries.clear();
    _waitlistOffers.clear();
    _diagnosticOrders.clear();
    _queueDelayMinutes = 0;
    _isQueuePaused = false;
    _lastQueueUpdateTime = null;
    depositAmount = 50;
    cancellationCutoffHours = 2;
    _initializeSeedData();
    notifyListeners();
  }
}
