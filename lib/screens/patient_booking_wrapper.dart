import 'package:flutter/material.dart';
import '../models/visit.dart';
import '../services/clinic_scope.dart';
import '../router/app_router.dart';
import 'booking_screen.dart';

class PatientBookingRouteWrapper extends StatelessWidget {
  const PatientBookingRouteWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ClinicScope.of(context);
    return BookingScreen(
      repository: repo,
      onBookingConfirmed: (Visit visit) {
        Navigator.pushReplacementNamed(context, AppRoutes.patientVisits);
      },
    );
  }
}
