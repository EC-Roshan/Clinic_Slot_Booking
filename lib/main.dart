import 'package:flutter/material.dart';
import 'screens/app_shell.dart';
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
      home: AppShell(repository: clinicRepo),
    );
  }
}
