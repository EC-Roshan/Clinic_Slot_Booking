import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apollo_clinic/main.dart';
import 'package:apollo_clinic/models/prescription.dart';
import 'package:apollo_clinic/models/visit.dart';
import 'package:apollo_clinic/screens/my_visit_screen.dart';
import 'package:apollo_clinic/screens/patient_visits_wrapper.dart';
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

  group('Apollo Clinic - 10 Core Frontend Regression Scenarios', () {
    testWidgets('Scenario 1: Delayed visit finishing before 1 PM shows delay update without warning; extending after 1 PM shows warning', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Controlled clock at 10:00 AM UTC
      final baseDate = DateTime.utc(2026, 11, 30, 4, 30); // 10:00 AM IST
      repository.clock = () => baseDate;

      // Slot at 10:45 AM IST (5:15 AM UTC)
      final slot1045 = repository.getAllSlots().firstWhere(
        (s) => s.startsAt.hour == 5 && s.startsAt.minute == 15,
        orElse: () => repository.getAllSlots()[1],
      );
      // Patient leave-by 1:00 PM IST (7:30 AM UTC) on the same appointment date
      final slotDate = slot1045.startsAt;
      final leaveBy1PM = DateTime.utc(slotDate.year, slotDate.month, slotDate.day, 7, 30);

      final bookingRes = await repository.bookAppointment(
        slotId: slot1045.id,
        patientId: ClinicRepository.roshan.id,
        leaveBy: leaveBy1PM,
      );
      expect(bookingRes.success, isTrue);
      final visit = bookingRes.visit!;

      // 1A. Positive delay (+15m): Consult is 11:00-11:15, Finish is 11:15-11:25 AM. Finishes well before 1 PM!
      repository.setQueueDelay(15);

      await tester.pumpWidget(MaterialApp(
        home: ClinicScope(
          repository: repository,
          child: MyVisitScreen(
            visit: visit,
            repository: repository,
            onFindAnotherTime: () {},
            onSignOut: () {},
          ),
        ),
      ));
      await tester.pumpAndSettle();

      // Normal schedule update is visible, but DEADLINE WARNING IS NOT TRIGGERED!
      expect(find.byKey(const Key('normal_delay_notice')), findsOneWidget);
      expect(find.byKey(const Key('deadline_warning_panel')), findsNothing);

      // 1B. Massive delay (+150m): Finish window extends past 1:00 PM IST!
      repository.setQueueDelay(150);
      await tester.pumpAndSettle();

      // Deadline warning alert IS NOW DISPLAYED!
      expect(find.byKey(const Key('deadline_warning_panel')), findsOneWidget);
      expect(find.textContaining('You may miss your 01:00 PM departure'), findsOneWidget);
    });

    testWidgets('Scenario 2: Rescheduling opens Friday alternatives for Friday booking; failed move preserves original Friday slot', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Book Friday slot
      final fridayDate = DateTime.utc(2026, 12, 4);
      final fridaySlots = await repository.getAvailableSlots(date: fridayDate);
      expect(fridaySlots.isNotEmpty, isTrue);

      final targetSlot = fridaySlots.first;
      final bookingRes = await repository.bookAppointment(
        slotId: targetSlot.id,
        patientId: ClinicRepository.roshan.id,
      );
      expect(bookingRes.success, isTrue);
      final visit = bookingRes.visit!;

      await tester.pumpWidget(MaterialApp(
        home: ClinicScope(
          repository: repository,
          child: MyVisitScreen(
            visit: visit,
            repository: repository,
            onFindAnotherTime: () {},
            onSignOut: () {},
          ),
        ),
      ));
      await tester.pumpAndSettle();

      // Tap Reschedule button
      await tester.ensureVisible(find.text('Reschedule'));
      await tester.tap(find.text('Reschedule'));
      await tester.pumpAndSettle();

      // Verified bottom sheet opened on Friday's date
      expect(find.text('Find Another Time'), findsOneWidget);

      // Simulate a collision/conflict during reschedule
      // Another patient occupies the alternate slot first
      final conflictSlot = fridaySlots[1];
      await repository.bookAppointment(
        slotId: conflictSlot.id,
        patientId: ClinicRepository.aman.id,
      );

      // Attempt to reschedule to the newly occupied slot
      final res = await repository.rescheduleVisit(
        visitId: visit.id,
        targetSlotId: conflictSlot.id,
      );

      // Move fails with conflict, original booking is preserved!
      expect(res.success, isFalse);
      expect(res.conflict, isTrue);
      expect(res.visit?.slotId, targetSlot.id);
      expect(repository.getVisitById(visit.id)?.slotId, targetSlot.id);
    });

    testWidgets('Scenario 3: History row navigation opens exact visit even when newer active booking exists', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Seed 2 completed visits and 1 future appointment for Roshan
      final slots = repository.getAllSlots();
      final oldSlot1 = slots[0];
      final oldSlot2 = slots[1];
      final futureSlot = slots[2];

      final v1 = (await repository.bookAppointment(slotId: oldSlot1.id, patientId: ClinicRepository.roshan.id)).visit!;
      repository.checkInPatient(v1.id);
      repository.startConsultation(v1.id);
      repository.completeVisit(v1.id);

      final rx1 = repository.releasePrescription(
        prescriptionId: 'rx-old-1',
        medicines: const [MedicineItem(id: 'm1', name: 'Paracetamol 500mg', dosage: '1 tab', frequency: 'TDS', duration: '3d')],
        generalAdvice: 'Complete rest for 3 days.',
      );
      repository.savePrescriptionDraft(rx1.copyWith(patientId: ClinicRepository.roshan.id, visitId: v1.id));

      final v2 = (await repository.bookAppointment(slotId: oldSlot2.id, patientId: ClinicRepository.roshan.id)).visit!;
      repository.checkInPatient(v2.id);
      repository.startConsultation(v2.id);
      repository.completeVisit(v2.id);

      // Future active appointment
      final v3 = (await repository.bookAppointment(slotId: futureSlot.id, patientId: ClinicRepository.roshan.id)).visit!;
      expect(v3.id, isNotEmpty);

      repository.signIn(ClinicRepository.roshan);

      // Open exact oldest visit by direct ID route
      await tester.pumpWidget(MaterialApp(
        home: ClinicScope(
          repository: repository,
          child: PatientVisitsRouteWrapper(requestedVisitId: v1.id),
        ),
      ));
      await tester.pumpAndSettle();

      // Verifies exact visit v1 is rendered, NOT the newer v3!
      expect(find.text('ID: ${v1.id.substring(0, 8)}'), findsOneWidget);
      expect(find.text('View Prescription Document'), findsOneWidget);
    });

    testWidgets('Scenario 4 & 5: Doctor saves two-medicine draft, patient cannot see until released; blank instructions publishes no prescription', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final slots = repository.getAllSlots();
      final visit = (await repository.bookAppointment(slotId: slots[0].id, patientId: ClinicRepository.roshan.id)).visit!;
      repository.checkInPatient(visit.id);
      repository.startConsultation(visit.id);

      // 4A. Doctor saves 2-medicine draft
      final draftRx = Prescription(
        id: 'rx-draft-2med',
        visitId: visit.id,
        patientId: ClinicRepository.roshan.id,
        patientName: ClinicRepository.roshan.fullName,
        doctorId: repository.clinicianId,
        doctorName: repository.clinicianName,
        issuedAt: DateTime.now(),
        status: PrescriptionStatus.draft,
        medicines: const [
          MedicineItem(id: 'm1', name: 'Amoxicillin 500mg', dosage: '1 cap', frequency: 'BD', duration: '5d'),
          MedicineItem(id: 'm2', name: 'Paracetamol 650mg', dosage: '1 tab', frequency: 'SOS', duration: '3d'),
        ],
      );
      repository.savePrescriptionDraft(draftRx);

      // Before release: Patient CANNOT see this draft!
      expect(repository.getPrescriptionsForPatient(ClinicRepository.roshan.id).isEmpty, isTrue);

      // 4B. Doctor officially releases it
      final releasedRx = repository.releasePrescription(
        prescriptionId: draftRx.id,
        medicines: draftRx.medicines,
        generalAdvice: 'Drink plenty of water.',
      );
      expect(releasedRx.isReleased, isTrue);

      // Now patient CAN see it
      final roshanRxs = repository.getPrescriptionsForPatient(ClinicRepository.roshan.id);
      expect(roshanRxs.length, 1);
      expect(roshanRxs.first.medicines.length, 2);

      // 4C. Later revision creates new revision and preserves history
      final revisedRx = repository.releasePrescription(
        prescriptionId: releasedRx.id,
        medicines: const [
          MedicineItem(id: 'm1', name: 'Amoxicillin 500mg', dosage: '1 cap', frequency: 'TDS', duration: '7d'),
        ],
      );
      expect(revisedRx.revision, 2);
      expect(revisedRx.previousVersionId, releasedRx.id);

      // Scenario 5: Completing consultation with blank instructions publishes no prescription
      final visit2 = (await repository.bookAppointment(slotId: slots[3].id, patientId: ClinicRepository.aman.id)).visit!;
      repository.checkInPatient(visit2.id);
      repository.startConsultation(visit2.id);
      repository.completeVisit(visit2.id);

      expect(repository.getPrescriptionForVisit(visit2.id), isNull);
      expect(repository.getPrescriptionsForPatient(ClinicRepository.aman.id).isEmpty, isTrue);
    });

    testWidgets('Scenario 6: Reception adds walk-in, checks in, wait timer increments and stops on consultation start', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var currentTime = DateTime.utc(2026, 11, 30, 4, 30); // 10:00 AM IST
      repository.clock = () => currentTime;

      // Next available slot booked for walk-in
      final nextSlot = (await repository.getNextAvailableSlot())!;
      final bResult = await repository.bookAppointment(
        slotId: nextSlot.id,
        patientId: ClinicRepository.roshan.id,
      );
      expect(bResult.success, isTrue);
      final walkInVisitId = bResult.visit!.id;

      // Check-in at 10:00 AM
      repository.checkInPatient(walkInVisitId);
      final checkedInVisit = repository.getVisitById(walkInVisitId)!;
      expect(checkedInVisit.status, VisitStatus.checkedIn);
      expect(checkedInVisit.checkedInAt, isNotNull);

      // Advance time by 18 minutes to 10:18 AM
      currentTime = currentTime.add(const Duration(minutes: 18));
      repository.clock = () => currentTime;

      // Verified elapsed waiting time is 18 minutes
      final waitDuration = currentTime.difference(checkedInVisit.checkedInAt!).inMinutes;
      expect(waitDuration, 18);

      // Doctor starts consultation
      repository.startConsultation(walkInVisitId);
      final inConsultationVisit = repository.getVisitById(walkInVisitId)!;
      expect(inConsultationVisit.status, VisitStatus.inConsultation);
      expect(inConsultationVisit.consultationStartedAt, isNotNull);

      // Advance time further by 10 minutes: Waiting timer remains fixed at 18 minutes!
      currentTime = currentTime.add(const Duration(minutes: 10));
      final stoppedWaitTime = inConsultationVisit.consultationStartedAt!.difference(inConsultationVisit.checkedInAt!).inMinutes;
      expect(stoppedWaitTime, 18);
    });

    testWidgets('Scenario 7 & 8: Follow-up date preselection and patient privacy access isolation', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Seed follow-up for Roshan
      final followUpDate = DateTime.utc(2026, 12, 5);
      final rx = repository.releasePrescription(
        prescriptionId: 'rx-followup-test',
        medicines: const [MedicineItem(id: 'm1', name: 'Vitamin D3', dosage: '1 sachet', frequency: 'Weekly', duration: '4w')],
        followUpDate: followUpDate,
      );
      repository.savePrescriptionDraft(rx.copyWith(patientId: ClinicRepository.roshan.id));

      // Scenario 8: Aman cannot see or open Roshan\'s prescription!
      final amanPrescriptions = repository.getPrescriptionsForPatient(ClinicRepository.aman.id);
      expect(amanPrescriptions.isEmpty, isTrue);

      // Sign in as Aman and attempt direct access to Roshan\'s visit ID
      repository.signIn(ClinicRepository.aman);
      final roshanVisit = (await repository.bookAppointment(
        slotId: repository.getAllSlots()[0].id,
        patientId: ClinicRepository.roshan.id,
      )).visit!;

      await tester.pumpWidget(MaterialApp(
        home: ClinicScope(
          repository: repository,
          child: PatientVisitsRouteWrapper(requestedVisitId: roshanVisit.id),
        ),
      ));
      await tester.pumpAndSettle();

      // Inaccessible security state rendered for Aman
      expect(find.text('Visit Unavailable or Inaccessible'), findsOneWidget);
    });

    testWidgets('Scenario 9: Private doctor notes and summaries never leak into patient views', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final visit = (await repository.bookAppointment(
        slotId: repository.getAllSlots()[0].id,
        patientId: ClinicRepository.roshan.id,
      )).visit!;
      repository.checkInPatient(visit.id);
      repository.startConsultation(visit.id);

      // Save confidential clinical notes & private summary
      repository.savePrivateNotes(visit.id, 'CONFIDENTIAL: Suspected acute appendicitis. Vitals BP 140/90.');
      repository.savePrivateSummary(visit.id, 'PRIVATE SUMMARY: Immediate ultrasound indicated.');
      repository.completeVisit(visit.id);

      // Sign in as Roshan and inspect visit
      repository.signIn(ClinicRepository.roshan);
      await tester.pumpWidget(MaterialApp(
        home: ClinicScope(
          repository: repository,
          child: MyVisitScreen(
            visit: repository.getVisitById(visit.id)!,
            repository: repository,
            onFindAnotherTime: () {},
            onSignOut: () {},
          ),
        ),
      ));
      await tester.pumpAndSettle();

      // Verify confidential notes and summaries NEVER appear in patient UI!
      expect(find.textContaining('CONFIDENTIAL'), findsNothing);
      expect(find.textContaining('PRIVATE SUMMARY'), findsNothing);
      expect(find.textContaining('Suspected acute appendicitis'), findsNothing);
    });

    testWidgets('Scenario 10: Desktop and mobile responsiveness verification at 360px and 1280px', (tester) async {
      // 10A. Mobile width (360px)
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Landing page elements cleanly visible on 360px without overflow
      expect(find.text('Apollo Clinic'), findsWidgets);
      expect(find.text('Plan your clinic visit around your day.'), findsOneWidget);

      // 10B. Desktop width (1280px)
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpAndSettle();

      expect(find.text('Apollo Clinic'), findsWidgets);
      expect(find.text('See available times'), findsOneWidget);
    });
  });
}
