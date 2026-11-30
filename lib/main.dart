import 'package:flutter/material.dart';
import 'router/app_router.dart';
import 'services/clinic_repository.dart';
import 'services/clinic_scope.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.initialize();
  runApp(const ApolloClinicApp());
}

class ApolloClinicApp extends StatefulWidget {
  final ClinicRepository? repository;

  const ApolloClinicApp({super.key, this.repository});

  @override
  State<ApolloClinicApp> createState() => _ApolloClinicAppState();
}

class _ApolloClinicAppState extends State<ApolloClinicApp> {
  late final ClinicRepository _clinicRepo;

  @override
  void initState() {
    super.initState();
    _clinicRepo = widget.repository ?? ClinicRepository(supabase: SupabaseService.client);
  }

  @override
  Widget build(BuildContext context) {
    return ClinicScope(
      repository: _clinicRepo,
      child: ListenableBuilder(
        listenable: _clinicRepo,
        builder: (context, _) {
          return MaterialApp(
            title: 'Apollo Clinic',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            initialRoute: AppRoutes.landing,
            onGenerateRoute: (settings) => onGenerateAppRoute(settings, _clinicRepo),
          );
        },
      ),
    );
  }
}
