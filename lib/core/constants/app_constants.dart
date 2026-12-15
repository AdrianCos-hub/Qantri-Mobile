class AppConstants {
  AppConstants._();

  static const String appName = 'Qantri';
  static const String appSlogan = 'Antre Lebih Mudah, Layanan Lebih Teratur.';
  static const String deepLinkDomain = 'qantri.app';
  static const String logoAssetPath = 'assets/images/Logo.png';

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://hvyucbsajphxolcelasu.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imh2eXVjYnNhanBoeG9sY2VsYXN1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTQyODI0NDAsImV4cCI6MjEwOTg1ODQ0MH0.tCUywrLbPrujI7c5HZ2Vv8ON2GlTByiojIc0Flgn22k',
  );

  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );

  static const String qrisMerchantName = 'QANTRI OFFICIAL';
  static const String qrisNmid = 'ID1020039485712';
  static const String bankAccountInfo =
      'BCA 8820192831 a.n. PT Qantri Digital Nusantara';

  static const int autoSkipToleranceMinutes = 5;
  static const int maxRecallCount = 1;
  static const int defaultServiceDurationMinutes = 15;
}
