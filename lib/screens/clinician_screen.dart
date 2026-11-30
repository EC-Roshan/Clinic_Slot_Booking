import 'package:flutter/material.dart';
import '../services/clinic_scope.dart';
import '../router/app_router.dart';
import 'clinician_workspace.dart';

class ClinicianScreen extends StatelessWidget {
  const ClinicianScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ClinicScope.of(context);
    return Scaffold(
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  const Icon(Icons.medical_services_outlined, color: Color(0xFF006B63)),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Doctor Consultation Portal',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        repo.currentUser?.displayName ?? 'Dr Meera (General Physician)',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.logout, size: 16),
                    label: const Text('Sign out'),
                    onPressed: () {
                      repo.signOut();
                      Navigator.pushReplacementNamed(context, AppRoutes.landing);
                    },
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ClinicianWorkspace(repository: repo),
          ),
        ],
      ),
    );
  }
}
