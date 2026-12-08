abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
  );
  // Register this URI in Supabase Auth > URL Configuration > Redirect URLs.
  // Override with --dart-define=AUTH_REDIRECT_URL=... if the scheme changes.
  static const authRedirectUrl = String.fromEnvironment(
    'AUTH_REDIRECT_URL',
    defaultValue: 'tinggalklikmitra://login-callback',
  );
  static const useMockData = bool.fromEnvironment(
    'USE_MOCK_DATA',
    // Mock data must be explicitly enabled. Live Supabase is the default.
    defaultValue: false,
  );
}
