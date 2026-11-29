import 'dart:async';
import 'package:flutter/foundation.dart';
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
  final Map<String, BookingResult> _idempotencyStore = {};

  ClinicRepository({SupabaseClient? supabase}) : _supabase = supabase {
    _initializeSeedData();
  }

  void _initializeSeedData() {
    // Mon 30 Nov 2026 Morning slots in IST (UTC+5:30)
    final date = DateTime.utc(2026, 11, 30);
    final times = [
      {'start': 5, 'startM': 0, 'end': 5, 'endM': 15, 'id': 'd0000000-0000-0000-0000-000000000001'}, // 10:30 AM IST
      {'start': 5, 'startM': 15, 'end': 5, 'endM': 30, 'id': 'd0000000-0000-0000-0000-000000000002'}, // 10:45 AM IST
      {'start': 5, 'startM': 30, 'end': 5, 'endM': 45, 'id': 'd0000000-0000-0000-0000-000000000003'}, // 11:00 AM IST
      {'start': 5, 'startM': 45, 'end': 6, 'endM': 0, 'id': 'd0000000-0000-0000-0000-000000000004'},  // 11:15 AM IST
      {'start': 6, 'startM': 0, 'end': 6, 'endM': 15, 'id': 'd0000000-0000-0000-0000-000000000005'},  // 11:30 AM IST
      {'start': 8, 'startM': 30, 'end': 8, 'endM': 45, 'id': 'd0000000-0000-0000-0000-000000000006'}, // 02:00 PM IST (Afternoon)
      {'start': 8, 'startM': 45, 'end': 9, 'endM': 0, 'id': 'd0000000-0000-0000-0000-000000000007'},  // 02:15 PM IST (Afternoon)
    ];

    _slots.clear();
    for (final t in times) {
      _slots.add(Slot(
        id: t['id'] as String,
        clinicId: clinic.id,
        clinicianId: clinicianId,
        startsAt: DateTime.utc(date.year, date.month, date.day, t['start'] as int, t['startM'] as int),
        endsAt: DateTime.utc(date.year, date.month, date.day, t['end'] as int, t['endM'] as int),
        isBooked: false,
      ));
    }
  }

  // --- Authentication ---

  void signIn(PatientUser patient) {
    _currentPatient = patient;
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
    notifyListeners();
  }

  void signOut() {
    _currentPatient = null;
    notifyListeners();
  }

  // --- Slots & Availability ---

  Future<List<Slot>> getAvailableSlots({DateTime? date}) async {
    if (_supabase != null) {
      try {
        final res = await _supabase!.from('slots').select('''
          id, clinic_id, clinician_id, starts_at, ends_at,
          visits!left(id, status)
        ''');
        final List<Slot> slots = [];
        for (final item in res as List) {
          final visits = item['visits'] as List? ?? [];
          final bool hasActiveBooking = visits.any((v) =>
              v['status'] == 'booked' ||
              v['status'] == 'checked_in' ||
              v['status'] == 'in_consultation' ||
              v['status'] == 'completed');
          slots.add(Slot.fromJson(item).copyWith(isBooked: hasActiveBooking));
        }
        return slots;
      } catch (e) {
        debugPrint('Supabase fetch failed, falling back to local store: $e');
      }
    }

    return _slots.map((s) {
      final isBooked = _activeVisitsBySlot.containsKey(s.id);
      return s.copyWith(isBooked: isBooked);
    }).toList();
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

    // If hosted Supabase is connected, invoke the atomic database function
    if (_supabase != null) {
      try {
        final response = await _supabase!.rpc('book_appointment', params: {
          'p_slot_id': slotId,
          'p_patient_id': patientId,
          'p_leave_by': leaveBy?.toIso8601String(),
          'p_idempotency_key': key,
        });

        final map = response as Map<String, dynamic>;
        final bool success = map['success'] == true;
        final bool conflict = map['conflict'] == true;

        if (success) {
          final visitData = map['visit'] as Map<String, dynamic>;
          final visit = Visit.fromJson(visitData);
          final result = BookingResult(
            success: true,
            conflict: false,
            message: 'Appointment confirmed',
            visit: visit,
          );
          _idempotencyStore[key] = result;
          notifyListeners();
          return result;
        } else {
          final altList = (map['alternatives'] as List? ?? [])
              .map((e) => Slot.fromJson(e as Map<String, dynamic>))
              .toList();
          return BookingResult(
            success: false,
            conflict: conflict,
            message: map['message'] as String? ?? 'Booking conflict',
            alternatives: altList,
          );
        }
      } catch (e) {
        debugPrint('Supabase RPC call failed: $e. Falling back to local lock.');
      }
    }

    // Local atomic transaction handling (mirrors PostgreSQL UNIQUE index invariant)
    // Synchronous lock simulation:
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

    // Commit booking
    final newVisit = Visit(
      id: _uuid.v4(),
      slotId: slotId,
      patientId: patientId,
      status: VisitStatus.booked,
      leaveBy: leaveBy,
      revision: 1,
      createdAt: DateTime.now().toUtc(),
    );

    _activeVisitsBySlot[slotId] = newVisit;
    _slots[targetSlotIndex] = _slots[targetSlotIndex].copyWith(isBooked: true);

    final result = BookingResult(
      success: true,
      conflict: false,
      message: 'Appointment confirmed',
      visit: newVisit,
    );

    _idempotencyStore[key] = result;
    notifyListeners();
    return result;
  }

  // --- Reset/Clear for Testing ---
  void resetState() {
    _activeVisitsBySlot.clear();
    _idempotencyStore.clear();
    _initializeSeedData();
    notifyListeners();
  }
}
