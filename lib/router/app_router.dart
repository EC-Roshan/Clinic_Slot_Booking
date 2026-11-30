import 'package:flutter/material.dart';
import '../models/auth_user.dart';
import '../services/clinic_repository.dart';
import '../screens/landing_page.dart';
import '../screens/auth_screen.dart';
import '../screens/patient_dashboard_screen.dart';
import '../screens/patient_booking_wrapper.dart';
import '../screens/patient_visits_wrapper.dart';
import '../screens/patient_prescriptions_screen.dart';
import '../screens/reception_screen.dart';
import '../screens/clinician_screen.dart';

class AppRoutes {
  static const landing = '/';
  static const patientLogin = '/login/patient';
  static const patientRegister = '/register/patient';
  static const receptionLogin = '/login/reception';
  static const doctorLogin = '/login/doctor';
  static const patientDashboard = '/patient/dashboard';
  static const patientBooking = '/patient/book';
  static const patientVisits = '/patient/visits';
  static const patientPrescriptions = '/patient/prescriptions';
  static const receptionWorkspace = '/reception';
  static const doctorWorkspace = '/doctor';
}

Route<dynamic>? onGenerateAppRoute(RouteSettings settings, ClinicRepository repository) {
  final name = settings.name ?? AppRoutes.landing;
  final uri = Uri.parse(name);
  final path = uri.path;

  // Authentication guard helper
  Widget guardRoute({
    required Widget target,
    required List<UserRole> allowedRoles,
    required String redirectLoginRoute,
  }) {
    if (!repository.isAuthenticated) {
      return AuthScreen(
        initialRole: allowedRoles.contains(UserRole.patient)
            ? UserRole.patient
            : (allowedRoles.contains(UserRole.reception)
                ? UserRole.reception
                : UserRole.doctor),
        isRegistration: false,
        intendedDestination: name,
      );
    }

    if (!allowedRoles.contains(repository.currentRole)) {
      // Role mismatch, route to role-appropriate home
      switch (repository.currentRole) {
        case UserRole.patient:
          return const PatientDashboardScreen();
        case UserRole.reception:
          return const ReceptionScreen();
        case UserRole.doctor:
          return const ClinicianScreen();
        default:
          return const LandingPage();
      }
    }

    return target;
  }

  if (path.startsWith('${AppRoutes.patientVisits}/')) {
    final subId = path.substring('${AppRoutes.patientVisits}/'.length);
    return MaterialPageRoute(
      settings: settings,
      builder: (_) => guardRoute(
        target: PatientVisitsRouteWrapper(requestedVisitId: subId),
        allowedRoles: [UserRole.patient],
        redirectLoginRoute: AppRoutes.patientLogin,
      ),
    );
  }

  switch (path) {
    case AppRoutes.landing:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => const LandingPage(),
      );

    case AppRoutes.patientLogin:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => const AuthScreen(
          initialRole: UserRole.patient,
          isRegistration: false,
        ),
      );

    case AppRoutes.patientRegister:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => const AuthScreen(
          initialRole: UserRole.patient,
          isRegistration: true,
        ),
      );

    case AppRoutes.receptionLogin:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => const AuthScreen(
          initialRole: UserRole.reception,
          isRegistration: false,
        ),
      );

    case AppRoutes.doctorLogin:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => const AuthScreen(
          initialRole: UserRole.doctor,
          isRegistration: false,
        ),
      );

    case AppRoutes.patientDashboard:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => guardRoute(
          target: const PatientDashboardScreen(),
          allowedRoles: [UserRole.patient],
          redirectLoginRoute: AppRoutes.patientLogin,
        ),
      );

    case AppRoutes.patientBooking:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => guardRoute(
          target: const PatientBookingRouteWrapper(),
          allowedRoles: [UserRole.patient],
          redirectLoginRoute: AppRoutes.patientLogin,
        ),
      );

    case AppRoutes.patientVisits:
      final visitId = uri.queryParameters['id'];
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => guardRoute(
          target: PatientVisitsRouteWrapper(requestedVisitId: visitId),
          allowedRoles: [UserRole.patient],
          redirectLoginRoute: AppRoutes.patientLogin,
        ),
      );

    case AppRoutes.patientPrescriptions:
      final rxId = uri.queryParameters['id'];
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => guardRoute(
          target: PatientPrescriptionsScreen(initialPrescriptionId: rxId),
          allowedRoles: [UserRole.patient],
          redirectLoginRoute: AppRoutes.patientLogin,
        ),
      );

    case AppRoutes.receptionWorkspace:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => guardRoute(
          target: const ReceptionScreen(),
          allowedRoles: [UserRole.reception],
          redirectLoginRoute: AppRoutes.receptionLogin,
        ),
      );

    case AppRoutes.doctorWorkspace:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => guardRoute(
          target: const ClinicianScreen(),
          allowedRoles: [UserRole.doctor],
          redirectLoginRoute: AppRoutes.doctorLogin,
        ),
      );

    default:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => const LandingPage(),
      );
  }
}
