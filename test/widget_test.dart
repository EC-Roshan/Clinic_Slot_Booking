import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apollo_clinic/main.dart';
import 'package:apollo_clinic/services/clinic_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Apollo Clinic App launches into Public Landing Page with Hero and Action', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final repository = ClinicRepository();
    await tester.pumpWidget(ApolloClinicApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Apollo Clinic'), findsWidgets);
    expect(find.text('Plan your clinic visit around your day.'), findsOneWidget);
    expect(find.text('Book an appointment'), findsOneWidget);
    expect(find.text('Patient sign in'), findsOneWidget);
    expect(find.text('Staff sign in'), findsOneWidget);
  });
}
