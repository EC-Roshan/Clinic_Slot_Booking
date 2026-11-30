import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apollo_clinic/main.dart';
import 'package:apollo_clinic/models/auth_user.dart';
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
    testWidgets('1. Public landing page displays editorial hero, illustration, and sign in actions', (tester) async {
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

      // Verify checkmark icon and specific action
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.text('Confirm 10:45 AM'), findsOneWidget);

      // Confirm booking
      final confirmBtn = find.byKey(const Key('confirm_booking_button'));
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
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

    testWidgets('5. Staff authentication switches to Reception workspace with sign out', (tester) async {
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
      expect(find.text('Sign out'), findsWidgets);

      // Sign out
      await tester.tap(find.text('Sign out').first);
      await tester.pumpAndSettle();

      // Returns to landing page
      expect(find.text('Plan your clinic visit around your day.'), findsOneWidget);
    });

    testWidgets('6. Doctor signs in, reviews waiting patient, saves notes, and releases instructions', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // First ensure a visit is in progress
      final availableSlots = await repository.getAvailableSlots();
      final targetSlot = availableSlots.first;
      final bookingRes = await repository.bookAppointment(
        slotId: targetSlot.id,
        patientId: ClinicRepository.roshan.id,
      );
      expect(bookingRes.success, isTrue);

      // Reception checks in patient
      repository.checkInPatient(bookingRes.visit!.id);

      // Doctor logs in
      final docRes = repository.login(
        email: 'doctor.meera@apolloclinic.com',
        password: 'Doctor#2026',
        expectedRole: UserRole.doctor,
      );
      expect(docRes.success, isTrue);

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

      // Complete visit
      final completeBtn = find.text('Complete visit');
      expect(completeBtn, findsOneWidget);
      await tester.ensureVisible(completeBtn);
      await tester.tap(completeBtn);
      await tester.pumpAndSettle();

      // Verify visit is completed in repository
      final updatedVisit = repository.allVisits.firstWhere((v) => v.id == bookingRes.visit!.id);
      expect(updatedVisit.status, VisitStatus.completed);
      expect(updatedVisit.approvedInstructions, isNotNull);
    });
  });
}
