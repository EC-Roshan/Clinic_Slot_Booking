import 'package:flutter/material.dart';
import 'models/visit.dart';
import 'screens/booking_screen.dart';
import 'screens/my_visit_screen.dart';
import 'screens/sign_in_screen.dart';
import 'services/clinic_repository.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.initialize();
  runApp(const ApolloClinicApp());
}

class ApolloClinicApp extends StatelessWidget {
  final ClinicRepository? repository;

  const ApolloClinicApp({super.key, this.repository});

  @override
  Widget build(BuildContext context) {
    final clinicRepo = repository ?? ClinicRepository(supabase: SupabaseService.client);

    return MaterialApp(
      title: 'Apollo Clinic',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: ApolloClinicHome(repository: clinicRepo),
    );
  }
}

class ApolloClinicHome extends StatefulWidget {
  final ClinicRepository repository;

  const ApolloClinicHome({super.key, required this.repository});

  @override
  State<ApolloClinicHome> createState() => _ApolloClinicHomeState();
}

class _ApolloClinicHomeState extends State<ApolloClinicHome> {
  Visit? _currentVisit;

  @override
  Widget build(BuildContext context) {
    final patient = widget.repository.currentPatient;

    // 1. If not authenticated, display Sign In Screen
    if (patient == null) {
      return SignInScreen(
        repository: widget.repository,
        onSignedIn: () => setState(() {}),
      );
    }

    // 2. If appointment has been booked, display My Visit Screen
    if (_currentVisit != null) {
      return MyVisitScreen(
        visit: _currentVisit!,
        repository: widget.repository,
        onFindAnotherTime: () {
          setState(() => _currentVisit = null);
        },
        onSignOut: () {
          widget.repository.signOut();
          setState(() => _currentVisit = null);
        },
      );
    }

    // 3. Otherwise, display Booking Screen
    return BookingScreen(
      repository: widget.repository,
      onBookingConfirmed: (visit) {
        setState(() => _currentVisit = visit);
      },
    );
  }
}
