/// Values come from Supabase -> Project Settings -> API.
/// Either paste them as the defaults below, or pass them at build time:
///   flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
class AppConfig {
  static const url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'YOUR_SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: 'YOUR_ANON_KEY');

  /// Deep link used when Google sign-in returns to the mobile app.
  static const mobileRedirect = 'io.dhartiputra.app://login-callback';
}
