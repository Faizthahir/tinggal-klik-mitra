enum UserRole { user, owner, admin }

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.role,
    this.fullName = '',
  });
  final String id;
  final String email;
  final String fullName;
  final UserRole role;
}
