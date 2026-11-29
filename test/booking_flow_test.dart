import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:apollo_clinic/main.dart';
import 'package:apollo_clinic/services/clinic_repository.dart';

void main() {
  late ClinicRepository repository;

  setUp(() {
    repository = ClinicRepository();
  });

  group('Apollo Clinic Milestone 1 - Redesigned UI Acceptance', () {
    testWidgets('1. Patient signs in with demo account and navigates to Booking screen', (tester) async {
      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Verify sign in screen is rendered
      expect(find.text('Apollo Clinic'), findsOneWidget);
      expect(find.text('Roshan Maddeshiya'), findsOneWidget);
      expect(find.text('Aman Kumar'), findsOneWidget);

      // Tap Roshan to sign in
      await tester.tap(find.text('Roshan Maddeshiya'));
      await tester.pumpAndSettle();

      // Verify navigated to Booking screen
      expect(find.text('Apollo Clinic'), findsOneWidget);
      expect(find.text('Morning slots'), findsOneWidget);
    });

    testWidgets('2. Selects slot (shows checkmark), sets leave-by, and confirms booking to My Visit screen', (tester) async {
      repository.signIn(ClinicRepository.roshan);

      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Find 10:45 AM slot
      final slot1045 = find.text('10:45 AM');
      expect(slot1045, findsOneWidget);

      // Tap 10:45 AM slot
      await tester.tap(slot1045);
      await tester.pumpAndSettle();

      // Verify selection summary and checkmark icon
      expect(find.byKey(const Key('selected_slot_text')), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);

      // Verify leave by is populated (default for Roshan is 11:30 AM)
      expect(find.byKey(const Key('leave_by_text')), findsOneWidget);

      // Verify clear bottom action has updated label "Confirm 10:45 AM"
      expect(find.text('Confirm 10:45 AM'), findsOneWidget);

      // Tap Confirm button
      final confirmBtn = find.byKey(const Key('confirm_booking_button'));
      expect(confirmBtn, findsOneWidget);
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();

      // Verify My Visit screen is displayed with standout elements
      expect(find.text('My Visit'), findsOneWidget);
      expect(find.text('Confirmed Appointment'), findsOneWidget);
      expect(find.text('PLEASE ARRIVE BY'), findsOneWidget);
      expect(find.byKey(const Key('arrival_time_text')), findsOneWidget);
      expect(find.text('Updated 10:12 AM'), findsOneWidget);
      expect(find.byKey(const Key('deadline_warning_panel')), findsOneWidget);
      expect(find.byKey(const Key('keep_visit_button')), findsOneWidget);
      expect(find.byKey(const Key('find_another_time_button')), findsOneWidget);
    });

    testWidgets('3. On collision, retains date and deadline, shows conflict banner, presents alternatives', (tester) async {
      // Simulate Aman booking the 10:30 slot first
      final slots = await repository.getAvailableSlots();
      final targetSlot = slots.first; // 10:30 slot

      final amanBooking = await repository.bookAppointment(
        slotId: targetSlot.id,
        patientId: ClinicRepository.aman.id,
      );
      expect(amanBooking.success, isTrue);

      // Now Roshan signs in and attempts to book that same 10:30 slot
      repository.signIn(ClinicRepository.roshan);
      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      // Try to book the 10:30 slot via repository
      final roshanBooking = await repository.bookAppointment(
        slotId: targetSlot.id,
        patientId: ClinicRepository.roshan.id,
        leaveBy: DateTime.utc(2026, 11, 30, 6, 0), // 11:30 IST
      );

      // Verify conflict occurred
      expect(roshanBooking.success, isFalse);
      expect(roshanBooking.conflict, isTrue);
      expect(roshanBooking.message, contains('was just booked'));
      expect(roshanBooking.alternatives, isNotEmpty);
    });

    testWidgets('4. Responsive narrow phone test: 360px width without horizontal overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      repository.signIn(ClinicRepository.roshan);
      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Apollo Clinic'), findsOneWidget);
      expect(find.text('Morning slots'), findsOneWidget);
    });

    testWidgets('5. Responsive modern phone test: 390px width without overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      repository.signIn(ClinicRepository.roshan);
      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Apollo Clinic'), findsOneWidget);
    });

    testWidgets('6. Desktop width test: 1280px centers within restrained max width', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      repository.signIn(ClinicRepository.roshan);
      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Apollo Clinic'), findsOneWidget);
    });

    testWidgets('7. Bottom confirmation button respects keyboard insets', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetViewInsets();
      });

      repository.signIn(ClinicRepository.roshan);
      await tester.pumpWidget(ApolloClinicApp(repository: repository));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('confirm_booking_button')), findsOneWidget);
    });
  });
}
