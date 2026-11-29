import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:apollo_clinic/services/clinic_repository.dart';

void main() {
  group('Database Integration Test - Live PostgreSQL / Supabase', () {
    const defineUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
    const defineKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
    final envUrl = Platform.environment['SUPABASE_URL'] ?? defineUrl;
    final envKey = Platform.environment['SUPABASE_ANON_KEY'] ?? defineKey;

    final isConfigured = envUrl.isNotEmpty &&
        envKey.isNotEmpty &&
        !envUrl.contains('placeholder');

    test(
      'Two different patients request the same slot simultaneously on live database',
      () async {
        // ignore: deprecated_member_use
        await Supabase.initialize(url: envUrl, anonKey: envKey);
        final client = Supabase.instance.client;
        final repo = ClinicRepository(supabase: client);

        const slotId = 'd0000000-0000-0000-0000-000000000001';
        final results = await Future.wait([
          repo.bookAppointment(
            slotId: slotId,
            patientId: ClinicRepository.roshan.id,
            idempotencyKey: 'live-roshan-${DateTime.now().millisecondsSinceEpoch}',
          ),
          repo.bookAppointment(
            slotId: slotId,
            patientId: ClinicRepository.aman.id,
            idempotencyKey: 'live-aman-${DateTime.now().millisecondsSinceEpoch}',
          ),
        ]);

        final successes = results.where((r) => r.success).length;
        final conflicts = results.where((r) => r.conflict).length;

        expect(successes, equals(1));
        expect(conflicts, equals(1));

        // Direct SQL count verification via Supabase REST / PostgREST
        final visits = await client
            .from('visits')
            .select('id, status')
            .eq('slot_id', slotId)
            .filter('status', 'in', '("booked","checked_in","in_consultation","completed")');

        expect((visits as List).length, equals(1));
      },
      skip: isConfigured
          ? null
          : 'Missing configuration: SUPABASE_URL and SUPABASE_ANON_KEY are not set.',
    );
  });
}
