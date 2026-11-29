import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apollo_clinic/services/clinic_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('R1 Booking Race & Concurrency Invariants', () {
    late ClinicRepository repository;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      repository = ClinicRepository();
    });

    test('Simultaneous booking: Roshan and Aman request the same slot concurrently', () async {
      final slots = await repository.getAvailableSlots();
      final targetSlot = slots.first; // 10:30 AM slot

      // Both patients initiate booking for targetSlot concurrently at the same barrier
      final futures = [
        repository.bookAppointment(
          slotId: targetSlot.id,
          patientId: ClinicRepository.roshan.id,
          leaveBy: DateTime.utc(2026, 11, 30, 6, 0), // 11:30 AM IST
          idempotencyKey: 'idemp-roshan-race-1',
        ),
        repository.bookAppointment(
          slotId: targetSlot.id,
          patientId: ClinicRepository.aman.id,
          idempotencyKey: 'idemp-aman-race-1',
        ),
      ];

      final results = await Future.wait(futures);

      // Invariant 1: Exactly ONE patient wins the slot
      final successes = results.where((r) => r.success).toList();
      final conflicts = results.where((r) => r.conflict).toList();

      expect(successes.length, equals(1), reason: 'Exactly one patient must win the slot');
      expect(conflicts.length, equals(1), reason: 'Competing patient must receive a conflict');

      // Invariant 2: Winner has confirmed visit with revision 1
      final winner = successes.first;
      expect(winner.visit, isNotNull);
      expect(winner.visit!.slotId, equals(targetSlot.id));
      expect(winner.visit!.revision, equals(1));

      // Invariant 3: Loser receives alternative slots and clean conflict message
      final loser = conflicts.first;
      expect(loser.message, contains('was just booked'));
      expect(loser.alternatives, isNotEmpty);
      expect(loser.alternatives.any((s) => s.id == targetSlot.id), isFalse,
          reason: 'Booked slot must not be in alternative list');

      // Invariant 4: Slot is marked booked in repository state
      final updatedSlots = await repository.getAvailableSlots();
      final slotInRepo = updatedSlots.firstWhere((s) => s.id == targetSlot.id);
      expect(slotInRepo.isBooked, isTrue);
    });

    test('Repeated race barrier test over 50 iterations on fresh slots', () async {
      const iterations = 50;
      int winnerCount = 0;
      int conflictCount = 0;

      for (int i = 0; i < iterations; i++) {
        repository.resetState();
        final slots = await repository.getAvailableSlots();
        final targetSlot = slots[i % slots.length];

        final results = await Future.wait([
          repository.bookAppointment(
            slotId: targetSlot.id,
            patientId: ClinicRepository.roshan.id,
            idempotencyKey: 'race-roshan-$i',
          ),
          repository.bookAppointment(
            slotId: targetSlot.id,
            patientId: ClinicRepository.aman.id,
            idempotencyKey: 'race-aman-$i',
          ),
        ]);

        if (results[0].success && !results[1].success && results[1].conflict) {
          winnerCount++;
          conflictCount++;
        } else if (!results[0].success && results[0].conflict && results[1].success) {
          winnerCount++;
          conflictCount++;
        } else {
          fail('Concurrency violation detected at iteration $i: $results');
        }
      }

      expect(winnerCount, equals(iterations));
      expect(conflictCount, equals(iterations));
    });

    test('R2 Idempotency: Replaying with identical key returns cached outcome', () async {
      final slots = await repository.getAvailableSlots();
      final targetSlot = slots[1]; // 10:45 AM slot
      const testKey = 'idemp-replay-key-123';

      final firstCall = await repository.bookAppointment(
        slotId: targetSlot.id,
        patientId: ClinicRepository.roshan.id,
        idempotencyKey: testKey,
      );
      expect(firstCall.success, isTrue);

      // Replay same request with same idempotency key
      final replayCall = await repository.bookAppointment(
        slotId: targetSlot.id,
        patientId: ClinicRepository.roshan.id,
        idempotencyKey: testKey,
      );

      expect(replayCall.success, isTrue);
      expect(replayCall.visit?.id, equals(firstCall.visit?.id));
    });
  });
}
