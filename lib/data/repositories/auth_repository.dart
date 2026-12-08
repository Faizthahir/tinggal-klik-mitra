import '../../domain/models/app_user.dart';

abstract interface class AuthRepository {
  Stream<AppUser?> authChanges();
  Future<AppUser?> currentUser();
  Future<AppUser> signIn(String email, String password);
  Future<AppUser> signUp(String email, String password, String fullName);
  Future<void> signInWithGoogle();
  Future<void> signOut();
}
