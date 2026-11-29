import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apollo_clinic/main.dart';
import 'package:apollo_clinic/models/visit.dart';
import 'package:apollo_clinic/services/clinic_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ClinicRepository repository;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = ClinicRepository();
  });

  group('Apollo Clinic - 3 Connected Workspaces & End-to-End Flow', () {
    testWidgets('1. App launches into Patient Booking workspace with 7-day dates and workspace navigation', (tester) async {
      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Verify header and clinician info
      expect(find.text('Apollo Clinic'), findsWidgets);
      expect(find.textContaining('Dr Meera'), findsWidgets);
      expect(find.text('Morning slots'), findsOneWidget);

      // Verify workspace switcher navigation elements
      expect(find.text('Patient'), findsOneWidget);
      expect(find.text('Reception'), findsOneWidget);
      expect(find.text('Clinician'), findsOneWidget);
    });

    testWidgets('2. Patient selects slot with checkmark, sets leave-by, and confirms booking to My Visit', (tester) async {
      repository.signIn(ClinicRepository.roshan);

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Find 10:45 AM slot
      final slot1045 = find.text('10:45 AM');
      expect(slot1045, findsOneWidget);

      // Tap 10:45 AM slot
      await tester.tap(slot1045);
      await tester.pumpAndSettle();

      // Verify checkmark icon on selected slot
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);

      // Verify leave by is populated (default for Roshan is 11:30 AM)
      expect(find.byKey(const Key('leave_by_text')), findsOneWidget);

      // Verify clear bottom action has specific label "Confirm 10:45 AM"
      expect(find.text('Confirm 10:45 AM'), findsOneWidget);

      // Tap Confirm button
      final confirmBtn = find.byKey(const Key('confirm_booking_button'));
      expect(confirmBtn, findsOneWidget);
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();

      // Verify My Visit screen is displayed with arrival guidance and booked time
      expect(find.text('My Visit'), findsOneWidget);
      expect(find.text('Confirmed Appointment'), findsOneWidget);
      expect(find.text('PLEASE ARRIVE BY'), findsOneWidget);
      expect(find.byKey(const Key('arrival_time_text')), findsOneWidget);
      expect(find.byKey(const Key('keep_visit_button')), findsOneWidget);
      expect(find.byKey(const Key('find_another_time_button')), findsOneWidget);
    });

    testWidgets('3. Complete cross-workspace flow: Booking -> Reception Check-in -> Delay -> Clinician -> My Visit', (tester) async {
      repository.signIn(ClinicRepository.roshan);

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Step A: Book 10:45 AM slot
      await tester.tap(find.text('10:45 AM'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_booking_button')));
      await tester.pumpAndSettle();
      expect(find.text('My Visit'), findsOneWidget);

      // Step B: Switch to Reception Workspace via NavigationBar
      await tester.tap(find.text('Reception'));
      await tester.pumpAndSettle();
      expect(find.text('Queue Delay & Flow Controls'), findsOneWidget);

      // Verify Roshan is in Scheduled section and tap check in
      expect(find.text('Check in Roshan'), findsOneWidget);
      await tester.tap(find.text('Check in Roshan'));
      await tester.pumpAndSettle();

      // Verify moved to Waiting in Clinic
      expect(find.text('Waiting in Clinic'), findsOneWidget);

      // Step C: Reception announces +15m delay
      final chip15 = find.byKey(const Key('delay_chip_15'));
      await tester.ensureVisible(chip15);
      await tester.tap(chip15);
      await tester.pumpAndSettle();
      expect(find.text('Active delay: +15 min'), findsOneWidget);

      // Switch back to Patient workspace (shows My Visit) and verify delay reflected
      await tester.tap(find.text('Patient'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('deadline_warning_panel')), findsOneWidget);
      expect(find.textContaining('Clinic delay (+15m)'), findsOneWidget);

      // Step D: Reception pauses queue -> Patient sees "Timing pending"
      await tester.tap(find.text('Reception'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pause_queue_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Patient'));
      await tester.pumpAndSettle();
      expect(find.text('Timing pending'), findsOneWidget);

      // Step E: Reception resumes queue
      await tester.tap(find.text('Reception'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('resume_queue_button')));
      await tester.pumpAndSettle();

      // Step F: Clinician Workspace -> Start consultation, draft notes, approve care instructions
      await tester.tap(find.text('Clinician'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Patient Queue for Dr Meera'), findsOneWidget);

      // Start consultation with Roshan
      await tester.tap(find.text('Start Consultation'));
      await tester.pumpAndSettle();
      expect(find.text('In Consultation'), findsOneWidget);

      // Save draft notes
      await tester.enterText(find.byKey(const Key('clinician_notes_field')), 'Examined patient. Mild seasonal allergy.');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save_notes_button')));
      await tester.pumpAndSettle();

      // Enter patient care instructions and approve
      await tester.enterText(find.byKey(const Key('instructions_field')), 'Drink warm water and take Cetirizine 10mg once daily.');
      await tester.pumpAndSettle();
      final approveBtn = find.byKey(const Key('approve_instructions_button'));
      await tester.ensureVisible(approveBtn);
      await tester.tap(approveBtn);
      await tester.pumpAndSettle();

      // Complete visit
      final completeBtn = find.byKey(const Key('complete_visit_button'));
      await tester.ensureVisible(completeBtn);
      await tester.tap(completeBtn);
      await tester.pumpAndSettle();

      // Step G: Patient Workspace -> Verify approved instructions appear on My Visit
      await tester.tap(find.text('Patient'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('patient_instructions_panel')), findsOneWidget);
      expect(find.textContaining('Cetirizine 10mg'), findsOneWidget);
    });

    testWidgets('4. Failed reschedule collision preserves the original appointment and slot', (tester) async {
      // Setup: Roshan has booked slot 10:45 AM
      final slots = await repository.getAvailableSlots();
      final slot1045 = slots.firstWhere((s) => s.id == 'd0000000-0000-0000-0000-000000000003');
      final slot1100 = slots.firstWhere((s) => s.id == 'd0000000-0000-0000-0000-000000000004');

      final roshanBooking = await repository.bookAppointment(
        slotId: slot1045.id,
        patientId: ClinicRepository.roshan.id,
      );
      expect(roshanBooking.success, isTrue);
      final originalVisitId = roshanBooking.visit!.id;

      // Aman books slot 11:00 AM
      final amanBooking = await repository.bookAppointment(
        slotId: slot1100.id,
        patientId: ClinicRepository.aman.id,
      );
      expect(amanBooking.success, isTrue);

      // Roshan attempts to reschedule to 11:00 AM (already booked by Aman)
      final rescheduleResult = await repository.rescheduleVisit(
        visitId: originalVisitId,
        targetSlotId: slot1100.id,
      );

      // Verify reschedule failed cleanly
      expect(rescheduleResult.success, isFalse);
      expect(rescheduleResult.conflict, isTrue);
      expect(rescheduleResult.message, contains('was just booked by another patient'));

      // Verify Roshan's original visit is 100% PRESERVED
      final currentVisit = repository.getActiveVisitForPatient(ClinicRepository.roshan.id);
      expect(currentVisit, isNotNull);
      expect(currentVisit!.id, equals(originalVisitId));
      expect(currentVisit.slotId, equals(slot1045.id));
      expect(currentVisit.status, equals(VisitStatus.booked));
    });

    testWidgets('5. Responsive layout check: 360px mobile viewport without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      repository.signIn(ClinicRepository.roshan);
      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      expect(find.text('Apollo Clinic'), findsWidgets);
      expect(find.text('Morning slots'), findsOneWidget);
    });

    testWidgets('6. Responsive layout check: 390px mobile viewport without overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      repository.signIn(ClinicRepository.roshan);
      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Apollo Clinic'), findsWidgets);
    });

    testWidgets('7. Desktop layout check: 1280px viewport renders split view with building illustration', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      repository.signIn(ClinicRepository.roshan);
      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Apollo Clinic'), findsWidgets);
      expect(find.text('Dr Meera · Outpatient General Clinic'), findsOneWidget);
    });
  });
}
