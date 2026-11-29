import 'package:flutter/material.dart';
import '../models/clinic.dart';
import '../services/clinic_repository.dart';
import '../theme/app_theme.dart';

class SignInScreen extends StatefulWidget {
  final ClinicRepository repository;
  final VoidCallback onSignedIn;

  const SignInScreen({
    super.key,
    required this.repository,
    required this.onSignedIn,
  });

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _handleQuickSignIn(PatientUser patient) {
    widget.repository.signIn(patient);
    widget.onSignedIn();
  }

  void _handleEmailSignIn() {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() => _isLoading = true);
      widget.repository.signInWithEmail(_emailController.text.trim());
      setState(() => _isLoading = false);
      widget.onSignedIn();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.surfaceWhite,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.lg,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Understated Header
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.deepTealLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.local_hospital_rounded,
                          size: 20,
                          color: AppColors.deepTeal,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'Apollo Clinic',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: AppColors.inkBlue,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  Text(
                    'Outpatient Appointment Booking',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: AppColors.inkBlue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Select a reviewer profile below to test patient booking, race conflicts, and schedule deadlines.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.inkMuted,
                      height: 1.4,
                    ),
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  // Demo Profiles Section Header
                  const Text(
                    'REVIEWER TEST PROFILES',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: AppColors.deepTeal,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // Profile 1: Roshan
                  _ProfileSelectorCard(
                    title: 'Roshan Maddeshiya',
                    scenarioTag: 'Presentation Deadline Flow',
                    description:
                        'Plans 10:30 AM visit with an 11:30 AM leave-by deadline. Used to verify arrival guidance, conflict retry, and queue delay alerts.',
                    initials: 'RM',
                    isPrimary: true,
                    onTap: () => _handleQuickSignIn(ClinicRepository.roshan),
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // Profile 2: Aman
                  _ProfileSelectorCard(
                    title: 'Aman Kumar',
                    scenarioTag: 'Race & Collision Flow',
                    description:
                        'Competing patient targeting the exact same 10:30 AM slot on a second device. Used to verify slot locking and alternative offers.',
                    initials: 'AK',
                    isPrimary: false,
                    onTap: () => _handleQuickSignIn(ClinicRepository.aman),
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  // Subtle divider
                  const Row(
                    children: [
                      Expanded(child: Divider(color: AppColors.surfaceBorder)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                        child: Text(
                          'OR SIGN IN WITH EMAIL',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                            color: AppColors.inkLight,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: AppColors.surfaceBorder)),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Email Form
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          key: const Key('email_input'),
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(color: AppColors.inkBlue, fontSize: 14),
                          decoration: const InputDecoration(
                            labelText: 'Patient email address',
                            hintText: 'patient@example.com',
                            prefixIcon: Icon(Icons.mail_outline_rounded, size: 20, color: AppColors.inkMuted),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter your email';
                            }
                            if (!value.contains('@')) {
                              return 'Enter a valid email address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          height: AppSpacing.xxl, // 48px touch target
                          child: FilledButton(
                            key: const Key('sign_in_button'),
                            onPressed: _isLoading ? null : _handleEmailSignIn,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.deepTeal,
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: AppColors.surfaceWhite, strokeWidth: 2),
                                  )
                                : const Text('Continue to Booking'),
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
    );
  }
}

class _ProfileSelectorCard extends StatelessWidget {
  final String title;
  final String scenarioTag;
  final String description;
  final String initials;
  final bool isPrimary;
  final VoidCallback onTap;

  const _ProfileSelectorCard({
    required this.title,
    required this.scenarioTag,
    required this.description,
    required this.initials,
    required this.isPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpacing.xxl), // >= 48px touch target
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isPrimary ? AppColors.deepTeal : AppColors.surfaceBorder,
            width: isPrimary ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isPrimary ? AppColors.deepTealLight : AppColors.surfaceBorderSubtle,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  initials,
                  style: TextStyle(
                    color: isPrimary ? AppColors.deepTeal : AppColors.inkMuted,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.xs,
                    runSpacing: 4,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.inkBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isPrimary ? AppColors.deepTealLight : AppColors.surfaceBorderSubtle,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          scenarioTag,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isPrimary ? AppColors.deepTeal : AppColors.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      color: AppColors.inkMuted,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            const Padding(
              padding: EdgeInsets.only(top: 8.0),
              child: Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.inkLight),
            ),
          ],
        ),
      ),
    );
  }
}
