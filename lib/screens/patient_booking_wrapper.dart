import 'package:flutter/material.dart';
import '../models/visit.dart';
import '../services/clinic_scope.dart';
import '../router/app_router.dart';
import 'booking_screen.dart';

class PatientBookingRouteWrapper extends StatelessWidget {
  final DateTime? initialDate;
  final String? preselectedClinicianId;

  const PatientBookingRouteWrapper({
    super.key,
    this.initialDate,
    this.preselectedClinicianId,
  });

  @override
  Widget build(BuildContext context) {
    final repo = ClinicScope.of(context);
    return BookingScreen(
      repository: repo,
      initialDate: initialDate,
      preselectedClinicianId: preselectedClinicianId,
      onBookingConfirmed: (Visit visit) {
        Navigator.pushReplacementNamed(context, '${AppRoutes.patientVisits}?id=${visit.id}');
      },
    );
  }
}
