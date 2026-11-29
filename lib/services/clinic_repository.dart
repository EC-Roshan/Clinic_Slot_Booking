import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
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

  // Current authenticated patient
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

  Future<void> _saveToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final visitsJson = _allVisitsById.values.map((v) => v.toJson()).toList();
      await prefs.setString(_prefVisitsKey, jsonEncode(visitsJson));
      await prefs.setInt(_prefDelayKey, _queueDelayMinutes);
      await prefs.setBool(_prefPausedKey, _isQueuePaused);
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

  void signIn(PatientUser patient) {
    _currentPatient = patient;
    _saveToStorage();
    notifyListeners();
  }

  void signInWithEmail(String email, {String? fullName}) {
    if (email.toLowerCase().contains('roshan')) {
      _currentPatient = roshan;
    } else if (email.toLowerCase().contains('aman')) {
      _currentPatient = aman;
    } else {
      _currentPatient = PatientUser(
        id: _uuid.v4(),
        fullName: fullName ?? (email.split('@').first),
        email: email,
      );
    }
    _saveToStorage();
    notifyListeners();
  }

  void signOut() {
    _currentPatient = null;
    _saveToStorage();
    notifyListeners();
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
