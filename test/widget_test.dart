import 'package:flutter_test/flutter_test.dart';
import 'package:apollo_clinic/main.dart';
import 'package:apollo_clinic/services/clinic_repository.dart';

void main() {
  testWidgets('Apollo Clinic App launches into Sign In screen', (WidgetTester tester) async {
    final repository = ClinicRepository();
    await tester.pumpWidget(ApolloClinicApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Apollo Clinic'), findsWidgets);
    expect(find.text('Outpatient Appointment Booking'), findsOneWidget);
  });
}
