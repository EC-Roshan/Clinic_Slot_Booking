import 'package:flutter/material.dart';
import '../services/clinic_scope.dart';
import '../router/app_router.dart';
import 'reception_workspace.dart';

class ReceptionScreen extends StatelessWidget {
  const ReceptionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ClinicScope.of(context);
    return Scaffold(
      body: Column(
        children: [
          _buildStaffHeader(
            context: context,
            roleName: 'Reception Desk',
            staffName: repo.currentUser?.displayName ?? 'Sunita (Front Desk)',
            icon: Icons.desk_rounded,
            onSignOut: () {
              repo.signOut();
              Navigator.pushReplacementNamed(context, AppRoutes.landing);
            },
          ),
          Expanded(
            child: ReceptionWorkspace(repository: repo),
          ),
        ],
      ),
    );
  }

  static Widget _buildStaffHeader({
    required BuildContext context,
    required String roleName,
    required String staffName,
    required IconData icon,
    required VoidCallback onSignOut,
  }) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF006B63)),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  roleName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Text(
                  staffName,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
            const Spacer(),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout, size: 16),
              label: const Text('Sign out'),
              onPressed: onSignOut,
            ),
          ],
        ),
      ),
    );
  }
}
