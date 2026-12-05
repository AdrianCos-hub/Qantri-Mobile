/// Konfigurasi dan Konstanta Global Aplikasi Qantri
class AppConstants {
  static const String appName = 'Qantri';
  static const String appSlogan = 'Antre Lebih Mudah, Layanan Lebih Teratur.';

  // ===========================================================================
  // Konfigurasi Supabase (Dapat diatur via --dart-define atau ganti default value)
  // Contoh: flutter run --dart-define=SUPABASE_URL=https://your-id.supabase.co --dart-define=SUPABASE_ANON_KEY=ey...
  // ===========================================================================
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://hvyucbsajphxolcelasu.supabase.co', // Ganti dengan Supabase Project URL Anda
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imh2eXVjYnNhanBoeG9sY2VsYXN1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTQyODI0NDAsImV4cCI6MjEwOTg1ODQ0MH0.tCUywrLbPrujI7c5HZ2Vv8ON2GlTByiojIc0Flgn22k', // Ganti dengan Supabase Anon Public Key Anda
  );

  // Client ID Web untuk Google OAuth (Didapat dari Google Cloud Console & Supabase Auth Provider)
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );

  // Domain Deep Link untuk pemindaian QR Code Merchant
  static const String deepLinkDomain = 'qantri.app';
}
