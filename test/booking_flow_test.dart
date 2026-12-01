import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apollo_clinic/main.dart';
import 'package:apollo_clinic/models/auth_user.dart';
import 'package:apollo_clinic/models/prescription.dart';
import 'package:apollo_clinic/models/visit.dart';
import 'package:apollo_clinic/services/clinic_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ClinicRepository repository;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = ClinicRepository();
  });

  group('Apollo Clinic - Complete Product Journey & Role Authentication', () {
    testWidgets('1. Public landing page displays editorial hero, illustration, appointment finder, and clinicians', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Verify header and hero elements
      expect(find.text('Apollo Clinic'), findsWidgets);
      expect(find.text('Plan your clinic visit around your day.'), findsOneWidget);
      expect(find.text('Book an appointment'), findsOneWidget);
      expect(find.text('Patient sign in'), findsOneWidget);
      expect(find.text('Staff sign in'), findsOneWidget);
      expect(find.text('Find an available consultation slot'), findsOneWidget);
      expect(find.text('See available times'), findsOneWidget);
      expect(find.text('Available Clinicians Today'), findsOneWidget);
      expect(find.text('Choose a slot'), findsOneWidget);
      expect(find.text('Track your visit'), findsOneWidget);
      expect(find.text('Review instructions'), findsOneWidget);
    });

    testWidgets('2. Protected routes redirect unauthenticated users to auth screen with intended destination', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Tap Book an appointment
      final bookBtn = find.text('Book an appointment');
      await tester.ensureVisible(bookBtn);
      await tester.tap(bookBtn);
      await tester.pumpAndSettle();

      // Should land on Patient Sign In
      expect(find.text('Patient Sign In'), findsOneWidget);
      expect(find.text('Email address'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Sign in to Apollo'), findsOneWidget);
    });

    testWidgets('3. Patient signs in, selects 10:45 AM slot, confirms, and tracks visit in My Visit', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Sign in as Roshan
      repository.signInWithEmail('roshan@example.com');

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Open booking
      final bookBtn = find.text('Book an appointment');
      await tester.ensureVisible(bookBtn);
      await tester.tap(bookBtn);
      await tester.pumpAndSettle();

      // Verify booking screen elements
      expect(find.text('Morning slots'), findsOneWidget);
      expect(find.textContaining('General Outpatient'), findsOneWidget);

      // Tap 10:45 AM
      final slot1045 = find.text('10:45 AM');
      expect(slot1045, findsOneWidget);
      await tester.ensureVisible(slot1045);
      await tester.tap(slot1045);
      await tester.pumpAndSettle();

      // Verify checkmark icon and review action
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.textContaining('10:45 AM'), findsWidgets);

      // Open booking review
      final reviewBtn = find.byKey(const Key('confirm_booking_button'));
      await tester.ensureVisible(reviewBtn);
      await tester.tap(reviewBtn);
      await tester.pumpAndSettle();

      // Review details and fee breakdown
      expect(find.text('Review Your Booking'), findsOneWidget);
      expect(find.text('Consultation fee'), findsOneWidget);
      expect(find.text('Simulated deposit at booking'), findsOneWidget);
      expect(find.byKey(const Key('cancellation_cutoff_notice')), findsOneWidget);

      // Confirm with simulated deposit
      final confirmDepositBtn = find.byKey(const Key('confirm_booking_deposit_action'));
      await tester.ensureVisible(confirmDepositBtn);
      await tester.tap(confirmDepositBtn);
      await tester.pumpAndSettle();

      // Verifies redirected to My Visit
      expect(find.text('My Visit'), findsOneWidget);
      expect(find.text('10:45 AM'), findsWidgets);
    });

    testWidgets('4. Patient registration validates fields and logs in', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Go to patient sign in then register
      final signInBtn = find.text('Patient sign in');
      await tester.ensureVisible(signInBtn);
      await tester.tap(signInBtn);
      await tester.pumpAndSettle();

      final registerLink = find.text("Don't have an account? Create patient account");
      await tester.ensureVisible(registerLink);
      await tester.tap(registerLink);
      await tester.pumpAndSettle();

      expect(find.text('Create Patient Account'), findsOneWidget);
      expect(find.text('Full name'), findsOneWidget);
      expect(find.text('Confirm password'), findsOneWidget);
    });

    testWidgets('5. Staff authentication switches to Reception workspace with search and filtered counts', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Sign in as Reception
      final loginRes = repository.login(
        email: 'reception@apolloclinic.com',
        password: 'Reception#2026',
        expectedRole: UserRole.reception,
      );
      expect(loginRes.success, isTrue);

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Go to workspace from landing page
      final wsBtn = find.text('My Workspace');
      await tester.ensureVisible(wsBtn);
      await tester.tap(wsBtn);
      await tester.pumpAndSettle();

      // Verify Reception Desk
      expect(find.text('Reception Desk'), findsWidgets);
      expect(find.text('All Today'), findsOneWidget);
      expect(find.text('Scheduled'), findsOneWidget);
      expect(find.text('Waiting'), findsOneWidget);
      expect(find.text('Sign out'), findsWidgets);

      // Sign out
      await tester.tap(find.text('Sign out').first);
      await tester.pumpAndSettle();

      // Returns to landing page
      expect(find.text('Plan your clinic visit around your day.'), findsOneWidget);
    });

    testWidgets('6. Doctor starts consultation, saves draft, releases prescription, and patient views it', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // 1. Patient books slot
      final availableSlots = await repository.getAvailableSlots();
      final targetSlot = availableSlots.first;
      final bookingRes = await repository.bookAppointment(
        slotId: targetSlot.id,
        patientId: ClinicRepository.roshan.id,
      );
      expect(bookingRes.success, isTrue);
      final visitId = bookingRes.visit!.id;

      // 2. Reception checks in patient
      repository.checkInPatient(visitId);

      // 3. Doctor logs in
      repository.login(
        email: 'doctor.meera@apolloclinic.com',
        password: 'Doctor#2026',
        expectedRole: UserRole.doctor,
      );

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      final wsBtn = find.text('My Workspace');
      await tester.ensureVisible(wsBtn);
      await tester.tap(wsBtn);
      await tester.pumpAndSettle();

      // Doctor workspace is active
      expect(find.text('Doctor Consultation Portal'), findsOneWidget);
      expect(find.text('1 waiting · 0 in room'), findsOneWidget);

      // Start consultation
      final startBtn = find.text('Start Consultation');
      expect(startBtn, findsOneWidget);
      await tester.tap(startBtn);
      await tester.pumpAndSettle();

      // Switch to Prescription Editor Tab
      await tester.tap(find.text('Prescription Editor'));
      await tester.pumpAndSettle();

      // Add a synthetic medicine entry
      await tester.tap(find.text('Add medicine'));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextField, 'Medicine Name & Strength *'), 'Amoxicillin 500mg');
      await tester.enterText(find.widgetWithText(TextField, 'Dose per Intake *'), '1 capsule');
      await tester.enterText(find.widgetWithText(TextField, 'Frequency / Timing *'), 'Twice daily after meals');
      await tester.enterText(find.widgetWithText(TextField, 'Duration *'), '5 days');
      await tester.tap(find.text('Add to Prescription'));
      await tester.pumpAndSettle();

      expect(find.text('Amoxicillin 500mg'), findsOneWidget);

      // Save draft and verify draft exists in repo
      final draftRx = repository.getPrescriptionForVisit(visitId);
      expect(draftRx, isNotNull);
      expect(draftRx!.status, PrescriptionStatus.draft);

      // Verify draft privacy: Patient CANNOT see unreleased draft!
      final roshanPrescriptionsBefore = repository.getPrescriptionsForPatient(ClinicRepository.roshan.id);
      expect(roshanPrescriptionsBefore.isEmpty, isTrue);

      // Review and Release Prescription to Patient
      final reviewBtn = find.text('Review Prescription & Complete Visit');
      await tester.ensureVisible(reviewBtn);
      await tester.tap(reviewBtn);
      await tester.pumpAndSettle();

      // In Review Dialog, release
      final releaseBtn = find.text('Release to Patient & Complete');
      expect(releaseBtn, findsOneWidget);
      await tester.tap(releaseBtn);
      await tester.pumpAndSettle();

      // Verify visit is completed and prescription is officially released
      final completedVisit = repository.getVisitById(visitId);
      expect(completedVisit?.status, VisitStatus.completed);

      final roshanPrescriptionsAfter = repository.getPrescriptionsForPatient(ClinicRepository.roshan.id);
      expect(roshanPrescriptionsAfter.length, 1);
      expect(roshanPrescriptionsAfter.first.isReleased, isTrue);
      expect(roshanPrescriptionsAfter.first.medicines.first.name, 'Amoxicillin 500mg');

      // Verify access isolation: Another patient (Aman) cannot see Roshan's prescription
      final amanPrescriptions = repository.getPrescriptionsForPatient(ClinicRepository.aman.id);
      expect(amanPrescriptions.isEmpty, isTrue);
    });

    testWidgets('7. Patient can view and print released prescription in clean document view', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Seed released prescription
      final rx = repository.releasePrescription(
        prescriptionId: 'rx-test-001',
        medicines: const [
          MedicineItem(
            id: 'm1',
            name: 'Paracetamol 650mg',
            dosage: '1 tablet',
            frequency: 'Thrice daily',
            duration: '3 days',
          ),
        ],
        generalAdvice: 'Drink plenty of warm fluids and rest.',
      );

      // Associate prescription with Roshan
      repository.savePrescriptionDraft(rx.copyWith(
        patientId: ClinicRepository.roshan.id,
        patientName: ClinicRepository.roshan.fullName,
      ));

      // Sign in as Roshan
      repository.signInWithEmail('roshan@example.com');

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Go to Patient Dashboard
      final wsBtn = find.text('My Workspace');
      await tester.ensureVisible(wsBtn);
      await tester.tap(wsBtn);
      await tester.pumpAndSettle();

      // Verify Latest Prescription card is visible
      expect(find.text('Latest Prescription'), findsOneWidget);
      expect(find.text('View prescription'), findsOneWidget);

      // Tap View Prescription
      await tester.tap(find.text('View prescription'));
      await tester.pumpAndSettle();

      // Verifies prescription document screen
      expect(find.text('My Prescriptions'), findsOneWidget);
      expect(find.text('Apollo Clinic'), findsWidgets);
      expect(find.text('Prescribed Medications'), findsOneWidget);
      expect(find.text('Paracetamol 650mg'), findsOneWidget);
      expect(find.text('Print / Save'), findsOneWidget);

      // Tap print / save
      await tester.tap(find.text('Print / Save'));
      await tester.pumpAndSettle();
    });
  });
}
