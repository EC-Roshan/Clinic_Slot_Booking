import 'package:flutter/material.dart';
import '../models/auth_user.dart';
import '../services/clinic_scope.dart';
import '../theme/app_theme.dart';
import '../router/app_router.dart';

class AuthScreen extends StatefulWidget {
  final UserRole initialRole;
  final bool isRegistration;
  final String? intendedDestination;

  const AuthScreen({
    super.key,
    this.initialRole = UserRole.patient,
    this.isRegistration = false,
    this.intendedDestination,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late UserRole _selectedRole;
  late bool _isRegistering;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole;
    _isRegistering = widget.isRegistration && widget.initialRole == UserRole.patient;

    _populateDefaultsForRole(_selectedRole);
  }

  void _populateDefaultsForRole(UserRole role) {
    _errorMessage = null;
    if (_isRegistering) {
      _nameController.clear();
      _emailController.clear();
      _phoneController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
      return;
    }

    switch (role) {
      case UserRole.patient:
        _emailController.text = 'roshan@example.com';
        _passwordController.text = 'Roshan#2026';
        break;
      case UserRole.reception:
        _emailController.text = 'reception@apolloclinic.com';
        _passwordController.text = 'Reception#2026';
        break;
      case UserRole.doctor:
        _emailController.text = 'doctor.meera@apolloclinic.com';
        _passwordController.text = 'Doctor#2026';
        break;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final repo = ClinicScope.of(context);
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    try {
      if (_isRegistering) {
        final result = repo.registerPatient(
          fullName: _nameController.text.trim(),
          email: email,
          password: password,
          phone: _phoneController.text.trim().isNotEmpty ? _phoneController.text.trim() : null,
        );

        if (!mounted) return;
        if (!result.success) {
          setState(() {
            _isSubmitting = false;
            _errorMessage = result.message;
          });
          return;
        }

        // Navigate to patient booking or intended destination
        _navigateAfterAuth(UserRole.patient);
      } else {
        final result = repo.login(
          email: email,
          password: password,
          expectedRole: _selectedRole,
        );

        if (!mounted) return;
        if (!result.success) {
          setState(() {
            _isSubmitting = false;
            _errorMessage = result.message;
          });
          return;
        }

        _navigateAfterAuth(_selectedRole);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'An unexpected error occurred: $e';
        });
      }
    }
  }

  void _navigateAfterAuth(UserRole role) {
    if (widget.intendedDestination != null && widget.intendedDestination!.isNotEmpty) {
      Navigator.pushReplacementNamed(context, widget.intendedDestination!);
      return;
    }

    switch (role) {
      case UserRole.patient:
        Navigator.pushReplacementNamed(context, AppRoutes.patientBooking);
        break;
      case UserRole.reception:
        Navigator.pushReplacementNamed(context, AppRoutes.receptionWorkspace);
        break;
      case UserRole.doctor:
        Navigator.pushReplacementNamed(context, AppRoutes.doctorWorkspace);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleTitle = switch (_selectedRole) {
      UserRole.patient => _isRegistering ? 'Create Patient Account' : 'Patient Sign In',
      UserRole.reception => 'Reception Desk Sign In',
      UserRole.doctor => 'Doctor Portal Sign In',
    };

    final roleSubtitle = switch (_selectedRole) {
      UserRole.patient => _isRegistering
          ? 'Enter your details to schedule and manage your clinic visits.'
          : 'Access your appointment schedule, arrival guidance, and visit instructions.',
      UserRole.reception => 'Manage today\'s patient check-ins, queue flow, and wait-time delays.',
      UserRole.doctor => 'Review checked-in patients, consultation notes, and post-visit instructions.',
    };

    return Scaffold(
      backgroundColor: AppColors.warmWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacementNamed(context, AppRoutes.landing);
            }
          },
        ),
        title: Row(
          children: [
            const Icon(Icons.local_hospital_rounded, color: AppColors.primaryTeal, size: 20),
            const SizedBox(width: 8),
            Text(
              'Apollo Clinic',
              style: AppTypography.heading3.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.cardBorder),
              ),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Role Selector Pills (if not registering)
                      if (!_isRegistering) ...[
                        _buildRoleSelector(),
                        const SizedBox(height: 24),
                      ],

                      Text(
                        roleTitle,
                        style: AppTypography.heading2,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        roleSubtitle,
                        style: AppTypography.bodySmall.copyWith(color: AppColors.mutedInk),
                      ),
                      const SizedBox(height: 24),

                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: AppTypography.bodySmall.copyWith(color: Colors.red.shade900),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      if (_isRegistering) ...[
                        TextFormField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                            hintText: 'e.g. Roshan Maddeshiya',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter your full name' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _phoneController,
                          decoration: const InputDecoration(
                            labelText: 'Phone number (optional)',
                            hintText: '+91 98765 43210',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Please enter your email';
                          if (!v.contains('@') || !v.contains('.')) return 'Please enter a valid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Please enter password';
                          if (v.length < 6) return 'Password must be at least 6 characters';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      if (_isRegistering) ...[
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _obscureConfirmPassword,
                          decoration: InputDecoration(
                            labelText: 'Confirm password',
                            prefixIcon: const Icon(Icons.lock_reset),
                            suffixIcon: IconButton(
                              icon: Icon(_obscureConfirmPassword ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                            ),
                          ),
                          validator: (v) {
                            if (v != _passwordController.text) {
                              return 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),
                      ] else ...[
                        const SizedBox(height: 8),
                      ],

                      FilledButton(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: _isSubmitting ? null : _handleSubmit,
                        child: _isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text(
                                _isRegistering
                                    ? 'Complete registration'
                                    : 'Sign in to ${_selectedRole == UserRole.patient ? "Apollo" : _selectedRole.name}',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                              ),
                      ),
                      const SizedBox(height: 16),

                      // Toggle between patient sign in and register
                      if (_selectedRole == UserRole.patient) ...[
                        if (_isRegistering)
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _isRegistering = false;
                                _populateDefaultsForRole(UserRole.patient);
                              });
                            },
                            child: const Text('Already have an account? Sign in'),
                          )
                        else
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _isRegistering = true;
                                _populateDefaultsForRole(UserRole.patient);
                              });
                            },
                            child: const Text('Don\'t have an account? Create patient account'),
                          ),
                      ],

                      const Divider(height: 32),

                      // Quick-fill helper test credentials notice
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.warmWhite,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Local preview — preconfigured test credentials:',
                              style: AppTypography.captionMedium.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _selectedRole == UserRole.reception
                                  ? 'Reception: reception@apolloclinic.com / Reception#2026'
                                  : _selectedRole == UserRole.doctor
                                      ? 'Doctor: doctor.meera@apolloclinic.com / Doctor#2026'
                                      : 'Patient: roshan@example.com / Roshan#2026',
                              style: AppTypography.captionMedium.copyWith(color: AppColors.mutedInk),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () {
                                setState(() {
                                  _populateDefaultsForRole(_selectedRole);
                                });
                              },
                              child: Text(
                                'Tap to reset test credentials',
                                style: AppTypography.captionMedium.copyWith(
                                  color: AppColors.primaryTeal,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.warmWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          _buildRoleTab(UserRole.patient, 'Patient', Icons.person_outline),
          _buildRoleTab(UserRole.reception, 'Reception', Icons.desk_rounded),
          _buildRoleTab(UserRole.doctor, 'Doctor', Icons.medical_services_outlined),
        ],
      ),
    );
  }

  Widget _buildRoleTab(UserRole role, String label, IconData icon) {
    final isSelected = _selectedRole == role;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedRole = role;
            _populateDefaultsForRole(role);
          });
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.inkBlue.withValues(alpha: 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected ? AppColors.primaryTeal : AppColors.mutedInk,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? AppColors.inkBlue : AppColors.mutedInk,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
