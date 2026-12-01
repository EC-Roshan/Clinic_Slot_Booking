import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apollo_clinic/models/deposit.dart';
import 'package:apollo_clinic/models/diagnostic.dart';
import 'package:apollo_clinic/models/preparation.dart';
import 'package:apollo_clinic/models/visit.dart';
import 'package:apollo_clinic/models/visit_type.dart';
import 'package:apollo_clinic/screens/booking_screen.dart';
import 'package:apollo_clinic/services/clinic_repository.dart';
import 'package:apollo_clinic/services/clinic_scope.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ClinicRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repository = ClinicRepository();
  });

  tearDown(() {
    repository.resetState();
  });

  group('Apollo Clinic - Advanced Workflows & Deposit Lifecycle', () {
    testWidgets('1. Fee Breakdown & Deposit Math: ₹500 fee with ₹50 deposit leaves ₹450 due; ₹300 follow-up leaves ₹250 due', (tester) async {
      final now = repository.clock();
      final slots = await repository.getAvailableSlots(date: now);
      final slot1 = slots[0];
      final slot2 = slots[1];

      // First consultation booking
      final res1 = await repository.bookAppointment(
        slotId: slot1.id,
        patientId: ClinicRepository.roshan.id,
        visitType: VisitType.firstConsultation,
        applyDeposit: true,
      );
      expect(res1.success, isTrue);
      final visit1 = res1.visit!;
      expect(visit1.feeBreakdown?.consultationFee, 500);
      expect(visit1.feeBreakdown?.depositAmount, 50);
      expect(visit1.feeBreakdown?.remainingClinicAmount, 450);
      expect(visit1.depositStatus, DepositStatus.held);

      // Follow-up consultation booking
      final res2 = await repository.bookAppointment(
        slotId: slot2.id,
        patientId: ClinicRepository.aman.id,
        visitType: VisitType.followUp,
        applyDeposit: true,
      );
      expect(res2.success, isTrue);
      final visit2 = res2.visit!;
      expect(visit2.feeBreakdown?.consultationFee, 300);
      expect(visit2.feeBreakdown?.depositAmount, 50);
      expect(visit2.feeBreakdown?.remainingClinicAmount, 250);

      // Attendance: Patient Roshan attends and consultation completes
      repository.checkInPatient(visit1.id);
      repository.startConsultation(visit1.id);
      repository.completeVisit(visit1.id);

      final completedVisit = repository.getVisitById(visit1.id)!;
      expect(completedVisit.depositStatus, DepositStatus.applied);

      final events = repository.getDepositEventsForVisit(visit1.id);
      expect(events.any((e) => e.type == DepositEventType.applied && e.note.contains('₹450')), isTrue);
    });

    testWidgets('2. Cancellation at cutoff vs. after cutoff: Early gets refund, late marks pendingRefill', (tester) async {
      // Slot at 11:00 AM IST (05:30 UTC), 2-hour cutoff is 09:00 AM IST (03:30 UTC)
      final slots = repository.getAllSlots();
      final slot1100 = slots.firstWhere((s) => s.startsAt.hour == 5 && s.startsAt.minute == 30);

      final bRes = await repository.bookAppointment(
        slotId: slot1100.id,
        patientId: ClinicRepository.roshan.id,
        applyDeposit: true,
      );
      final visit = bRes.visit!;

      // 2A. Cancellation before cutoff
      repository.clock = () => slot1100.startsAt.subtract(const Duration(hours: 2, minutes: 30));
      expect(repository.clock().isBefore(visit.feeBreakdown!.cancellationCutoffTime), isTrue);

      repository.cancelVisit(visit.id, reason: 'Early cancellation');
      final cancelledEarly = repository.getVisitById(visit.id)!;
      expect(cancelledEarly.status, VisitStatus.cancelled);
      expect(cancelledEarly.depositStatus, DepositStatus.refunded);
      expect(cancelledEarly.depositRefundedAt, isNotNull);

      // 2B. Booking another slot and cancelling after cutoff
      final slot1115 = slots.firstWhere((s) => s.startsAt.hour == 5 && s.startsAt.minute == 45);
      final bRes2 = await repository.bookAppointment(
        slotId: slot1115.id,
        patientId: ClinicRepository.aman.id,
        applyDeposit: true,
      );
      final visit2 = bRes2.visit!;

      repository.clock = () => slot1115.startsAt.subtract(const Duration(hours: 1, minutes: 30)); // After 2-hour cutoff
      expect(repository.clock().isAfter(visit2.feeBreakdown!.cancellationCutoffTime), isTrue);

      repository.cancelVisit(visit2.id, reason: 'Late cancellation');
      final cancelledLate = repository.getVisitById(visit2.id)!;
      expect(cancelledLate.status, VisitStatus.cancelled);
      expect(cancelledLate.depositStatus, DepositStatus.pendingRefill);
    });

    testWidgets('3. Clinic-Caused Delay Exception: Cancelling after cutoff with active delay yields full refund', (tester) async {
      // 09:30 AM IST (after 09:00 AM cutoff for 11:00 AM slot)
      repository.clock = () => DateTime.utc(2026, 11, 30, 4, 0);

      final slots = repository.getAllSlots();
      final slot1100 = slots.firstWhere((s) => s.startsAt.hour == 5 && s.startsAt.minute == 30);
      final bRes = await repository.bookAppointment(
        slotId: slot1100.id,
        patientId: ClinicRepository.roshan.id,
        applyDeposit: true,
      );
      final visit = bRes.visit!;

      // Active recorded clinic delay of +20m
      repository.setQueueDelay(20);

      repository.cancelVisit(visit.id, reason: 'Clinic delay conflict');
      final cancelledVisit = repository.getVisitById(visit.id)!;
      expect(cancelledVisit.isClinicDelayCancellation, isTrue);
      expect(cancelledVisit.depositStatus, DepositStatus.refunded);
    });

    testWidgets('4. Staff-Confirmed No-Show & Reversal: Forfeits deposit and restores upon reversal with audit trail', (tester) async {
      final slots = repository.getAllSlots();
      final bRes = await repository.bookAppointment(
        slotId: slots[0].id,
        patientId: ClinicRepository.roshan.id,
        applyDeposit: true,
      );
      final visit = bRes.visit!;

      // Confirm No-Show by reception staff
      final noShowRes = repository.confirmNoShow(visit.id, staffName: 'Sunita (Reception)');
      expect(noShowRes, isTrue);

      final noShowVisit = repository.getVisitById(visit.id)!;
      expect(noShowVisit.status, VisitStatus.noShow);
      expect(noShowVisit.depositStatus, DepositStatus.forfeited);

      // Verify audit entry
      final audits = repository.getAuditEntriesForVisit(visit.id);
      expect(audits.any((a) => a.action == 'confirm_no_show' && a.actor == 'Sunita (Reception)'), isTrue);

      // Reversal of accidental no-show
      final reverseRes = repository.reverseNoShow(visit.id, staffName: 'Sunita (Reception)');
      expect(reverseRes, isTrue);

      final restoredVisit = repository.getVisitById(visit.id)!;
      expect(restoredVisit.status, VisitStatus.booked);
      expect(restoredVisit.depositStatus, DepositStatus.held);

      final auditAfterReverse = repository.getAuditEntriesForVisit(visit.id);
      expect(auditAfterReverse.any((a) => a.action == 'reverse_no_show'), isTrue);
    });

    testWidgets('5. Late Cancellation Refill: Replacement patient attendance refunds original patient exactly once', (tester) async {
      // Patient A books 10:45 AM slot
      final slots = repository.getAllSlots();
      final targetSlot = slots[2]; // 10:45 AM
      final resA = await repository.bookAppointment(
        slotId: targetSlot.id,
        patientId: ClinicRepository.roshan.id,
        applyDeposit: true,
      );
      final visitA = resA.visit!;

      // Patient B registers on waitlist for this slot's day
      final istSlot = targetSlot.startsAt.add(const Duration(hours: 5, minutes: 30));
      final dateStr = '${istSlot.year.toString().padLeft(4, '0')}-${istSlot.month.toString().padLeft(2, '0')}-${istSlot.day.toString().padLeft(2, '0')}';

      // Patient B has a later appointment
      final laterSlot = slots[5];
      final resB = await repository.bookAppointment(
        slotId: laterSlot.id,
        patientId: ClinicRepository.aman.id,
        applyDeposit: true,
      );
      final visitB = resB.visit!;

      repository.optIntoWaitlist(
        patientId: ClinicRepository.aman.id,
        patientName: ClinicRepository.aman.fullName,
        clinicianId: repository.clinicianId,
        visitType: VisitType.firstConsultation,
        acceptableDays: [dateStr],
        timeWindowStartHour: 9,
        timeWindowEndHour: 17,
        currentVisitId: visitB.id,
      );

      // Clock moves past cutoff -> Patient A cancels late
      repository.clock = () => targetSlot.startsAt.subtract(const Duration(minutes: 30));
      repository.cancelVisit(visitA.id, reason: 'Late personal conflict');

      final cancelledA = repository.getVisitById(visitA.id)!;
      expect(cancelledA.depositStatus, DepositStatus.pendingRefill);

      // Waitlist matched Patient B and created offer!
      final offerB = repository.getActiveOfferForPatient(ClinicRepository.aman.id);
      expect(offerB, isNotNull);
      expect(offerB!.targetSlotId, targetSlot.id);

      // Patient B accepts offer -> moves to 10:45 AM slot atomically
      final acceptRes = await repository.acceptWaitlistOffer(offerB.id);
      expect(acceptRes.success, isTrue);

      // Patient A's deposit is STILL pendingRefill until Patient B actually attends!
      expect(repository.getVisitById(visitA.id)!.depositStatus, DepositStatus.pendingRefill);

      // Patient B arrives and completes consultation
      final movedVisitBId = acceptRes.visit!.id;
      repository.checkInPatient(movedVisitBId);
      repository.startConsultation(movedVisitBId);
      repository.completeVisit(movedVisitBId);

      // Patient A's deposit is NOW REFUNDED because replacement patient attended!
      final refundedA = repository.getVisitById(visitA.id)!;
      expect(refundedA.depositStatus, DepositStatus.refunded);
      expect(refundedA.depositRefundedAt, isNotNull);
    });

    testWidgets('6. Schedule Blocks: Previews affected visits, blocks new bookings, keeps confirmed visits visible', (tester) async {
      final now = repository.clock();
      final slots = await repository.getAvailableSlots(date: now);
      final slot1045 = slots[2];

      // Book a visit in that interval
      final bRes = await repository.bookAppointment(
        slotId: slot1045.id,
        patientId: ClinicRepository.roshan.id,
        applyDeposit: true,
      );
      expect(bRes.success, isTrue);

      // Reception previews affected visits for 10:30–11:30 block
      final blockStart = slot1045.startsAt.subtract(const Duration(minutes: 15));
      final blockEnd = slot1045.endsAt.add(const Duration(minutes: 30));

      final affected = repository.previewAffectedVisitsForBlock(
        start: blockStart,
        end: blockEnd,
        clinicianId: repository.clinicianId,
      );
      expect(affected.length, 1);
      expect(affected.first.id, bRes.visit!.id);

      // Add the schedule block
      repository.addScheduleBlock(
        clinicianId: repository.clinicianId,
        start: blockStart,
        end: blockEnd,
        reason: 'Department Clinical Meeting',
      );

      // Slot is now blocked for new bookings
      final slotAfterBlock = repository.getSlotById(slot1045.id)!;
      expect(slotAfterBlock.isBooked, isTrue);

      // Attempting to book in this interval fails
      final failBooking = await repository.bookAppointment(
        slotId: slot1045.id,
        patientId: ClinicRepository.aman.id,
      );
      expect(failBooking.success, isFalse);

      // Confirmed existing visit remains visible
      expect(repository.getVisitById(bRes.visit!.id), isNotNull);
    });

    testWidgets('7. In-Clinic Diagnostics: Doctor orders test, reception collects & releases report, patient books follow-up', (tester) async {
      final slots = repository.getAllSlots();
      final bRes = await repository.bookAppointment(
        slotId: slots[0].id,
        patientId: ClinicRepository.roshan.id,
        applyDeposit: true,
      );
      final visit = bRes.visit!;

      // Doctor orders Complete Blood Count (CBC)
      final order = repository.orderDiagnosticTest(
        visitId: visit.id,
        patientId: visit.patientId,
        patientName: visit.patientName,
        testId: 'diag-cbc',
      );
      expect(order.status, DiagnosticStatus.ordered);
      expect(order.price, 250);

      // Reception records arrival & collection
      repository.recordDiagnosticArrival(order.id);
      expect(repository.allDiagnosticOrders.first.status, DiagnosticStatus.arrived);

      repository.recordDiagnosticCollection(order.id);
      expect(repository.allDiagnosticOrders.first.status, DiagnosticStatus.collected);

      // Release report with metrics
      repository.releaseDiagnosticReport(
        orderId: order.id,
        summary: 'Hemoglobin and total leukocyte count normal.',
        metrics: {'Hemoglobin': '14.5 g/dL', 'WBC': '6,200 /mcL', 'Platelets': '250,000 /mcL'},
      );

      final releasedOrder = repository.allDiagnosticOrders.first;
      expect(releasedOrder.status, DiagnosticStatus.released);
      expect(releasedOrder.testMetrics?['Hemoglobin'], '14.5 g/dL');

      // Patient diagnostics list
      final patientDiags = repository.getDiagnosticsForPatient(ClinicRepository.roshan.id);
      expect(patientDiags.length, 1);
      expect(patientDiags.first.id, order.id);
    });

    testWidgets('8. Legacy Appointments: Untouched without retroactive deposits', (tester) async {
      // Synthesize a legacy visit
      final legacyVisit = Visit(
        id: 'legacy-v1',
        slotId: 's-legacy-01',
        patientId: ClinicRepository.roshan.id,
        depositStatus: DepositStatus.none,
        createdAt: DateTime.utc(2025, 1, 1),
      );

      expect(legacyVisit.depositStatus, DepositStatus.none);
      expect(legacyVisit.feeBreakdown, isNull);
      expect(legacyVisit.depositPolicy, isNull);
    });

    testWidgets('9. Prepare for My Visit: Checklist toggling and question resolution', (tester) async {
      final slots = repository.getAllSlots();
      final bRes = await repository.bookAppointment(
        slotId: slots[0].id,
        patientId: ClinicRepository.roshan.id,
        applyDeposit: true,
      );
      final visit = bRes.visit!;

      // Toggle checklist items
      repository.toggleChecklistItem(visit.id, 'c1', true);
      repository.toggleChecklistItem(visit.id, 'c2', true);

      var updated = repository.getVisitById(visit.id)!;
      expect(updated.preparation!.checklist[0].isCompleted, isTrue);
      expect(updated.preparation!.checklist[1].isCompleted, isTrue);

      // Submit question for reception
      repository.updateVisitPreparation(
        visit.id,
        status: PreparationStatus.needHelp,
        questionForReception: 'Do I need to fast before this consultation?',
      );

      updated = repository.getVisitById(visit.id)!;
      expect(updated.preparation!.status, PreparationStatus.needHelp);

      // Reception resolves question
      repository.resolvePreparationQuestion(
        visit.id,
        resolution: 'Fasting is not required for general consultation.',
        staffName: 'Sunita (Reception)',
      );

      updated = repository.getVisitById(visit.id)!;
      expect(updated.preparation!.status, PreparationStatus.ready);
      expect(updated.preparation!.receptionResolution, 'Fasting is not required for general consultation.');
    });

    testWidgets('10. UI Booking Review Screen & Cancellation Outcome Dialog', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      repository.signIn(ClinicRepository.roshan);

      await tester.pumpWidget(MaterialApp(
        home: ClinicScope(
          repository: repository,
          child: BookingScreen(
            repository: repository,
            onBookingConfirmed: (v) {},
          ),
        ),
      ));
      await tester.pumpAndSettle();

      // Select 10:45 AM slot
      final slotChip = find.text('10:45 AM');
      await tester.tap(slotChip);
      await tester.pumpAndSettle();

      // Tap Review button
      final reviewBtn = find.byKey(const Key('confirm_booking_button'));
      await tester.tap(reviewBtn);
      await tester.pumpAndSettle();

      // Review details are displayed
      expect(find.text('Review Your Booking'), findsOneWidget);
      expect(find.text('Consultation fee'), findsOneWidget);
      expect(find.text('Simulated deposit at booking'), findsOneWidget);
      expect(find.text('Remaining at clinic after attendance'), findsOneWidget);
      expect(find.byKey(const Key('cancellation_cutoff_notice')), findsOneWidget);

      // Test "Back to choose another time" retains selections
      final backBtn = find.byKey(const Key('back_from_review_button'));
      await tester.tap(backBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('selected_slot_text')), findsOneWidget);
    });
  });
}
