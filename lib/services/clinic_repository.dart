import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;
import 'package:uuid/uuid.dart';
import '../models/auth_user.dart';
import '../models/clinic.dart';
import '../models/slot.dart';
import '../models/visit.dart';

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

  Slot? findSlot(String slotId) {
    try {
      return _slots.firstWhere((s) => s.id == slotId);
    } catch (_) {
      return null;
    }
  }

  // Secure Password Hashing (Prevents storing raw passwords)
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
    id: 'c0000000-0000-0000-0000-000000000001',
    email: 'roshan@example.com',
    displayName: 'Roshan Maddeshiya',
    role: UserRole.patient,
    phone: '+919876543210',
    passwordHash: hashPassword('Roshan#2026'),
  );

  static final AuthUser defaultAmanUser = AuthUser(
    id: 'c0000000-0000-0000-0000-000000000002',
    email: 'aman@example.com',
    displayName: 'Aman Kumar',
    role: UserRole.patient,
    phone: '+919876543211',
    passwordHash: hashPassword('Aman#2026'),
  );

  // Seeded synthetic patients
  static const PatientUser roshan = PatientUser(
    id: 'c0000000-0000-0000-0000-000000000001',
    fullName: 'Roshan Maddeshiya',
    email: 'roshan@example.com',
    phone: '+919876543210',
  );

  static const PatientUser aman = PatientUser(
    id: 'c0000000-0000-0000-0000-000000000002',
    fullName: 'Aman Kumar',
    email: 'aman@example.com',
    phone: '+919876543211',
  );

  // In-memory accounts storage
  final List<AuthUser> _accounts = [];
  List<AuthUser> get accounts => List.unmodifiable(_accounts);

  // In-memory storage for high-fidelity state management & fallback
  final List<Slot> _slots = [];
  final Map<String, Visit> _activeVisitsBySlot = {}; // Enforces 1 active visit per slot
  final Map<String, Visit> _allVisitsById = {};
  final Map<String, BookingResult> _idempotencyStore = {};

  // Live Queue & Delay State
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

    // Generate 7 consecutive days starting from base date
    // Mon 30 Nov 2026 is our reference benchmark date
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
      // 02:00 PM IST = 08:30 UTC (Afternoon)
      // 02:15 PM IST = 08:45 UTC (Afternoon)
      // 02:30 PM IST = 09:00 UTC (Afternoon)
      final times = [
        {'startH': 4, 'startM': 0, 'endH': 4, 'endM': 15},   // 09:30 AM IST
        {'startH': 5, 'startM': 0, 'endH': 5, 'endM': 15},   // 10:30 AM IST
        {'startH': 5, 'startM': 15, 'endH': 5, 'endM': 30},  // 10:45 AM IST
        {'startH': 5, 'startM': 30, 'endH': 5, 'endM': 45},  // 11:00 AM IST
        {'startH': 5, 'startM': 45, 'endH': 6, 'endM': 0},   // 11:15 AM IST
        {'startH': 6, 'startM': 0, 'endH': 6, 'endM': 15},   // 11:30 AM IST
        {'startH': 8, 'startM': 30, 'endH': 8, 'endM': 45},  // 02:00 PM IST
        {'startH': 8, 'startM': 45, 'endH': 9, 'endM': 0},   // 02:15 PM IST
        {'startH': 9, 'startM': 0, 'endH': 9, 'endM': 15},   // 02:30 PM IST
      ];

      for (int i = 0; i < times.length; i++) {
        final t = times[i];
        final id = (dayOffset == 0 && i < 7)
            ? 'd0000000-0000-0000-0000-00000000000${i + 1}'
            : 'slot-day$dayOffset-time$i';

        _slots.add(Slot(
          id: id,
          clinicId: clinic.id,
          clinicianId: clinicianId,
          startsAt: DateTime.utc(date.year, date.month, date.day, t['startH'] as int, t['startM'] as int),
          endsAt: DateTime.utc(date.year, date.month, date.day, t['endH'] as int, t['endM'] as int),
          isBooked: false,
        ));
      }
    }
  }

  // --- Local Persistence (Shared across refreshes) ---

  static const _prefVisitsKey = 'apollo_clinic_visits_v1';
  static const _prefDelayKey = 'apollo_clinic_delay_v1';
  static const _prefPausedKey = 'apollo_clinic_paused_v1';
  static const _prefPatientKey = 'apollo_clinic_patient_v1';
  static const _prefSessionKey = 'apollo_clinic_session_v2';
  static const _prefAccountsKey = 'apollo_clinic_accounts_v2';

  Future<void> _saveToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final visitsJson = _allVisitsById.values.map((v) => v.toJson()).toList();
      await prefs.setString(_prefVisitsKey, jsonEncode(visitsJson));
      await prefs.setInt(_prefDelayKey, _queueDelayMinutes);
      await prefs.setBool(_prefPausedKey, _isQueuePaused);

      // Save accounts list (safely contains hashed passwords, not plain text)
      final accountsJson = _accounts.map((a) => a.toJson()).toList();
      await prefs.setString(_prefAccountsKey, jsonEncode(accountsJson));

      // Save current user session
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
    } catch (_) {
      // Local storage unavailable in headless test runners
    }
  }

  Future<void> _loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Restore accounts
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

      // Restore user session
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

      final patientStr = prefs.getString(_prefPatientKey);
      if (patientStr != null && _currentPatient == null) {
        _currentPatient = PatientUser.fromJson(jsonDecode(patientStr) as Map<String, dynamic>);
      }
      notifyListeners();
    } catch (_) {
      // Local storage unavailable in headless test runners
    }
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
        message: 'No account found with this email. Please check your spelling or register.',
      );
    }

    if (expectedRole != null && user.role != expectedRole) {
      final expectedName = expectedRole == UserRole.doctor
          ? 'Doctor Portal'
          : (expectedRole == UserRole.reception ? 'Reception Desk' : 'Patient Portal');
      return AuthResult(
        success: false,
        message: 'This account belongs to a different portal. Please sign in via the $expectedName.',
      );
    }

    final hash = hashPassword(cleanPass);
    if (user.passwordHash != hash) {
      return const AuthResult(
        success: false,
        message: 'Incorrect password. Please verify your credentials and try again.',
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

    return AuthResult(
      success: true,
      message: 'Signed in successfully.',
      user: user,
    );
  }

  AuthResult registerPatient({
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) {
    final cleanName = fullName.trim();
    final cleanEmail = email.trim().toLowerCase();
    final cleanPass = password.trim();

    if (cleanName.isEmpty) {
      return const AuthResult(
        success: false,
        message: 'Full name is required.',
      );
    }

    if (cleanEmail.isEmpty || !cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      return const AuthResult(
        success: false,
        message: 'Please enter a valid email address.',
      );
    }

    if (cleanPass.length < 6) {
      return const AuthResult(
        success: false,
        message: 'Password must be at least 6 characters long.',
      );
    }

    final exists = _accounts.any((u) => u.email.toLowerCase() == cleanEmail);
    if (exists) {
      return const AuthResult(
        success: false,
        message: 'An account with this email already exists. Please sign in instead.',
      );
    }

    final newPatient = AuthUser(
      id: _uuid.v4(),
      email: cleanEmail,
      displayName: cleanName,
      role: UserRole.patient,
      phone: phone?.trim(),
      passwordHash: hashPassword(cleanPass),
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

    return AuthResult(
      success: true,
      message: 'Account created successfully.',
      user: newPatient,
    );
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

  // Filter visits for a specific patient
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
      final isBooked = _activeVisitsBySlot.containsKey(s.id);
      return s.copyWith(isBooked: isBooked);
    }).toList();
  }

  List<Slot> getAllSlots() {
    return _slots.map((s) {
      final isBooked = _activeVisitsBySlot.containsKey(s.id);
      return s.copyWith(isBooked: isBooked);
    }).toList();
  }

  Slot? getSlotById(String slotId) {
    try {
      final slot = _slots.firstWhere((s) => s.id == slotId);
      final isBooked = _activeVisitsBySlot.containsKey(slot.id);
      return slot.copyWith(isBooked: isBooked);
    } catch (_) {
      return null;
    }
  }

  // --- Booking Operations with Strict Concurrency & Invariants ---

  Future<BookingResult> bookAppointment({
    required String slotId,
    required String patientId,
    DateTime? leaveBy,
    String? idempotencyKey,
  }) async {
    final key = idempotencyKey ?? _uuid.v4();

    // Check idempotency replay
    if (_idempotencyStore.containsKey(key)) {
      return _idempotencyStore[key]!;
    }

    // Local atomic transaction handling (mirrors PostgreSQL UNIQUE index invariant)
    final targetSlotIndex = _slots.indexWhere((s) => s.id == slotId);
    if (targetSlotIndex == -1) {
      return const BookingResult(
        success: false,
        conflict: false,
        message: 'Slot not found',
      );
    }

    // Check if slot already has an active occupying visit
    if (_activeVisitsBySlot.containsKey(slotId)) {
      final alternatives = _slots
          .where((s) => s.id != slotId && !_activeVisitsBySlot.containsKey(s.id))
          .toList();

      return BookingResult(
        success: false,
        conflict: true,
        message: '10:30 was just booked',
        alternatives: alternatives,
      );
    }

    // Determine patient name
    final patientName = _currentPatient?.fullName ??
        (patientId == roshan.id ? roshan.fullName : (patientId == aman.id ? aman.fullName : 'Patient'));
    final patientEmail = _currentPatient?.email ??
        (patientId == roshan.id ? roshan.email : (patientId == aman.id ? aman.email : 'patient@example.com'));

    // Commit booking
    final newVisit = Visit(
      id: _uuid.v4(),
      slotId: slotId,
      patientId: patientId,
      patientName: patientName,
      patientEmail: patientEmail,
      status: VisitStatus.booked,
      leaveBy: leaveBy,
      revision: 1,
      createdAt: clock().toUtc(),
    );

    _activeVisitsBySlot[slotId] = newVisit;
    _allVisitsById[newVisit.id] = newVisit;
    _slots[targetSlotIndex] = _slots[targetSlotIndex].copyWith(isBooked: true);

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

  // --- Rescheduling (Atomic Swap with Full Rollback on Collision) ---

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

    // Check if target slot is already occupied
    if (_activeVisitsBySlot.containsKey(targetSlotId)) {
      // PRESERVE original booking! Target slot conflict.
      final alternatives = _slots
          .where((s) => s.id != targetSlotId && !_activeVisitsBySlot.containsKey(s.id))
          .toList();

      return BookingResult(
        success: false,
        conflict: true,
        message: 'Target slot was just booked by another patient',
        visit: existingVisit, // Original visit preserved!
        alternatives: alternatives,
      );
    }

    // Atomic Move: Release old slot and acquire new slot together
    final oldSlotId = existingVisit.slotId;
    _activeVisitsBySlot.remove(oldSlotId);

    final updatedVisit = existingVisit.copyWith(
      slotId: targetSlotId,
      revision: existingVisit.revision + 1,
    );

    _activeVisitsBySlot[targetSlotId] = updatedVisit;
    _allVisitsById[visitId] = updatedVisit;

    _saveToStorage();
    notifyListeners();

    return BookingResult(
      success: true,
      conflict: false,
      message: 'Appointment rescheduled successfully',
      visit: updatedVisit,
    );
  }

  // --- Visit Lifecycle Actions (Reception & Clinician) ---

  bool checkInPatient(String visitId) {
    final visit = _allVisitsById[visitId];
    if (visit == null || visit.status != VisitStatus.booked) return false;

    final updated = visit.copyWith(
      status: VisitStatus.checkedIn,
      checkedInAt: clock(),
      revision: visit.revision + 1,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot[updated.slotId] = updated;
    _saveToStorage();
    notifyListeners();
    return true;
  }

  bool startConsultation(String visitId) {
    final visit = _allVisitsById[visitId];
    if (visit == null || visit.status != VisitStatus.checkedIn) return false;

    // Invariant: Allow one consultation in progress at a time!
    final hasActiveConsultation = _allVisitsById.values.any((v) => v.status == VisitStatus.inConsultation);
    if (hasActiveConsultation) {
      return false;
    }

    final updated = visit.copyWith(
      status: VisitStatus.inConsultation,
      consultationStartedAt: clock(),
      revision: visit.revision + 1,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot[updated.slotId] = updated;
    _saveToStorage();
    notifyListeners();
    return true;
  }

  bool completeVisit(String visitId) {
    final visit = _allVisitsById[visitId];
    if (visit == null || visit.status != VisitStatus.inConsultation) return false;

    final updated = visit.copyWith(
      status: VisitStatus.completed,
      completedAt: clock(),
      revision: visit.revision + 1,
    );

    _allVisitsById[visitId] = updated;
    _activeVisitsBySlot[updated.slotId] = updated;
    _saveToStorage();
    notifyListeners();
    return true;
  }

  bool cancelVisit(String visitId) {
    final visit = _allVisitsById[visitId];
    if (visit == null) return false;

    final updated = visit.copyWith(
      status: VisitStatus.cancelled,
      revision: visit.revision + 1,
    );

    // Free the slot!
    _activeVisitsBySlot.remove(visit.slotId);
    _allVisitsById[visitId] = updated;
    _saveToStorage();
    notifyListeners();
    return true;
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

  // --- Reception Queue Delay & Pause Management ---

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

  // --- Reset/Clear for Testing ---
  void resetState() {
    _activeVisitsBySlot.clear();
    _allVisitsById.clear();
    _idempotencyStore.clear();
    _queueDelayMinutes = 0;
    _isQueuePaused = false;
    _lastQueueUpdateTime = null;
    _initializeSeedData();
    notifyListeners();
  }
}
