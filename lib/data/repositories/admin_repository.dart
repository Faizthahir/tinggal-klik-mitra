import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';

abstract interface class AdminRepository {
  Future<Map<String, int>> totals();
  Future<List<Map<String, dynamic>>> pendingVerifications();
  Future<List<Map<String, dynamic>>> pendingProperties();
  Future<List<Uri>> verificationUrls(String ownerId);
  Future<void> reviewVerification(String ownerId, bool approve, String? reason);
  Future<void> reviewProperty(String id, bool approve, String? reason);
}

class DemoAdminRepository implements AdminRepository {
  @override
  Future<Map<String, int>> totals() async => {
        'profiles': 28,
        'properties': 12,
        'bookings': 7,
        'payments': 4,
      };
  @override
  Future<List<Map<String, dynamic>>> pendingVerifications() async => [];
  @override
  Future<List<Map<String, dynamic>>> pendingProperties() async => [];
  @override
  Future<List<Uri>> verificationUrls(String ownerId) async => [];
  @override
  Future<void> reviewVerification(
    String ownerId,
    bool approve,
    String? reason,
  ) async {}
  @override
  Future<void> reviewProperty(String id, bool approve, String? reason) async {}
}

class SupabaseAdminRepository implements AdminRepository {
  SupabaseAdminRepository(this.client);
  final SupabaseClient client;
  factory SupabaseAdminRepository.create() =>
      SupabaseAdminRepository(Supabase.instance.client);
  @override
  Future<Map<String, int>> totals() async {
    final users = await client.from('profiles').select('id').count();
    final properties = await client.from('kos_listings').select('id').count();
    final bookings = await client.from('bookings').select('id').count();
    final payments =
        await client.from('payment_submissions').select('id').count();
    return {
      'profiles': users.count,
      'properties': properties.count,
      'bookings': bookings.count,
      'payments': payments.count,
    };
  }

  @override
  Future<List<Map<String, dynamic>>> pendingVerifications() async =>
      List<Map<String, dynamic>>.from(
        await client
            .from('owner_verifications')
            .select(
              'owner_id,status,created_at,rejection_reason,ktp_object_path,selfie_object_path',
            )
            .inFilter('status', ['submitted', 'pending']).order('created_at'),
      );
  @override
  Future<List<Uri>> verificationUrls(String ownerId) async {
    final row = await client
        .from('owner_verifications')
        .select('ktp_object_path,selfie_object_path')
        .eq('owner_id', ownerId)
        .single();
    final ktp = await client.storage
        .from('ktp-verification')
        .createSignedUrl(row['ktp_object_path'] as String, 120);
    final selfie = await client.storage
        .from('ktp-verification')
        .createSignedUrl(row['selfie_object_path'] as String, 120);
    return [Uri.parse(ktp), Uri.parse(selfie)];
  }

  @override
  Future<List<Map<String, dynamic>>> pendingProperties() async =>
      List<Map<String, dynamic>>.from(
        await client
            .from('kos_listings')
            .select('id,name,address,owner_id,created_at')
            .eq('status', 'pending')
            .order('created_at'),
      );
  @override
  Future<void> reviewVerification(
    String ownerId,
    bool approve,
    String? reason,
  ) async =>
      client.from('owner_verifications').update({
        'status': approve ? 'approved' : 'rejected',
        'rejection_reason': approve ? null : reason,
        'review_note': approve ? null : reason,
        'reviewed_by': client.auth.currentUser!.id,
        'reviewed_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('owner_id', ownerId);
  @override
  Future<void> reviewProperty(String id, bool approve, String? reason) async {
    await client
        .from('kos_listings')
        .update({
          'status': approve ? 'approved' : 'rejected',
          'moderation_note': approve ? null : reason,
        })
        .eq('id', id)
        .eq('status', 'pending');
  }
}

AdminRepository makeAdminRepository() => AppConfig.useMockData
    ? DemoAdminRepository()
    : SupabaseAdminRepository.create();
