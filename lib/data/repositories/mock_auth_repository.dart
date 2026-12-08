import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/app_user.dart';
import 'auth_repository.dart';

class MockAuthRepository implements AuthRepository {
  AppUser? _user;

  @override
  Stream<AppUser?> authChanges() => const Stream<AppUser?>.empty();

  @override
  Future<AppUser?> currentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('demo_user_id');
    if (id == null) return null;
    _user = AppUser(
      id: id,
      email: prefs.getString('demo_email') ?? '',
      fullName: prefs.getString('demo_name') ?? '',
      role: UserRole.owner,
    );
    return _user;
  }

  @override
  Future<AppUser> signIn(String email, String password) async {
    if (password.length < 6) throw Exception('Kata sandi minimal 6 karakter.');
    final normalized = email.trim().toLowerCase();
    const role = UserRole.owner;
    _user = AppUser(
      id: 'demo-${role.name}',
      email: normalized,
      fullName: 'Mitra Demo',
      role: role,
    );
    await _save(_user!);
    return _user!;
  }

  @override
  Future<AppUser> signUp(String email, String password, String fullName) async {
    if (password.length < 8) throw Exception('Kata sandi minimal 8 karakter.');
    _user = AppUser(
      id: 'demo-${DateTime.now().millisecondsSinceEpoch}',
      email: email.trim(),
      fullName: fullName.trim(),
      role: UserRole.owner,
    );
    await _save(_user!);
    return _user!;
  }

  @override
  Future<void> signInWithGoogle() async {
    throw Exception('Google Sign-In tersedia setelah menghubungkan Supabase.');
  }

  @override
  Future<void> signOut() async {
    _user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('demo_user_id');
    await prefs.remove('demo_email');
    await prefs.remove('demo_name');
    await prefs.remove('demo_role');
  }

  Future<void> _save(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('demo_user_id', user.id);
    await prefs.setString('demo_email', user.email);
    await prefs.setString('demo_name', user.fullName);
    await prefs.setString('demo_role', user.role.name);
  }
}
