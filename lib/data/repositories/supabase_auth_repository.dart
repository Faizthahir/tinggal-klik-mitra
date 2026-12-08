import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../domain/models/app_user.dart';
import 'auth_repository.dart';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);
  final SupabaseClient _client;

  @override
  Stream<AppUser?> authChanges() =>
      _client.auth.onAuthStateChange.asyncMap<AppUser?>((event) async {
        if (event.session?.user == null) return null;
        return currentUser();
      });

  static Future<SupabaseAuthRepository> initialize() async {
    if (AppConfig.supabaseUrl.isEmpty || AppConfig.supabaseKey.isEmpty) {
      throw StateError(
        'Atur SUPABASE_URL dan SUPABASE_PUBLISHABLE_KEY (atau SUPABASE_ANON_KEY) lewat --dart-define.',
      );
    }
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseKey,
    );
    return SupabaseAuthRepository(Supabase.instance.client);
  }

  @override
  Future<AppUser?> currentUser() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final row = await _client
        .from('profiles')
        .select('id, display_name, role')
        .eq('id', user.id)
        .maybeSingle();
    if (row == null) {
      throw StateError(
        'Akun Auth ada, tetapi profil belum dibuat di public.profiles. '
        'Periksa trigger on_auth_user_created di Supabase.',
      );
    }
    return AppUser(
      id: user.id,
      email: user.email ?? '',
      fullName: row['display_name'] as String? ?? '',
      role: _parseRole(row['role'] as String?),
    );
  }

  UserRole _parseRole(String? value) => switch (value) {
        'owner' || 'kos_owner' => UserRole.owner,
        'admin' || 'super_admin' => UserRole.admin,
        _ => UserRole.user,
      };

  @override
  Future<AppUser> signIn(String email, String password) async {
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    return (await currentUser()) ??
        (throw StateError('Profil mitra belum tersedia.'));
  }

  @override
  Future<AppUser> signUp(String email, String password, String fullName) async {
    final result = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'display_name': fullName.trim(),
        'requested_role': 'kos_owner',
        'role': 'kos_owner',
      },
    );
    final user = result.user;
    if (user == null) throw Exception('Pendaftaran belum berhasil.');
    if (result.session == null) {
      throw Exception(
        'Pendaftaran berhasil. Buka tautan verifikasi yang dikirim ke email Anda, lalu masuk.',
      );
    }
    return (await currentUser()) ??
        (throw StateError('Profil mitra belum tersedia setelah pendaftaran.'));
  }

  @override
  Future<void> signInWithGoogle() async {
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: AppConfig.authRedirectUrl,
    );
  }

  @override
  Future<void> signOut() => _client.auth.signOut();
}
