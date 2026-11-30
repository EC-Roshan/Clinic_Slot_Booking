import 'package:flutter/material.dart';
import '../services/clinic_repository.dart';

class ClinicScope extends InheritedNotifier<ClinicRepository> {
  const ClinicScope({
    super.key,
    required ClinicRepository repository,
    required super.child,
  }) : super(notifier: repository);

  static ClinicRepository of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ClinicScope>();
    assert(scope != null && scope.notifier != null, 'No ClinicScope found in context');
    return scope!.notifier!;
  }
}
