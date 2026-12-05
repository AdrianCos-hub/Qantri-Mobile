import 'package:device_preview/device_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/constants/app_constants.dart';
import 'core/routes/app_router.dart';
import 'core/services/notification_service.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi Push Notification & Local Notifications Engine
  await NotificationService.instance.initialize();

  // Inisialisasi Supabase SDK dengan credentials dari AppConstants / Environment Variables
  bool isSupabaseInitialized = false;
  try {
    debugPrint('[Qantri] Menginisialisasi koneksi Supabase...');
    debugPrint('[Qantri] URL: ${AppConstants.supabaseUrl}');
    
    await SupabaseService.initialize(
      url: AppConstants.supabaseUrl,
      anonKey: AppConstants.supabaseAnonKey,
    );
    isSupabaseInitialized = true;
    debugPrint('[Qantri] Supabase SDK siap digunakan.');
  } catch (e) {
    debugPrint('[Qantri] Peringatan: Supabase belum terkonfigurasi dengan kredensial aktif: $e');
    debugPrint('[Qantri] Silakan atur SUPABASE_URL dan SUPABASE_ANON_KEY di app_constants.dart atau via --dart-define');
  }

  runApp(
    DevicePreview(
      enabled: !kReleaseMode,
      builder: (context) => ProviderScope(
        child: QantriApp(isSupabaseInitialized: isSupabaseInitialized),
      ),
    ),
  );
}

class QantriApp extends StatelessWidget {
  final bool isSupabaseInitialized;

  const QantriApp({
    super.key,
    required this.isSupabaseInitialized,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: DevicePreview.locale(context),
      builder: DevicePreview.appBuilder,
      routerConfig: AppRouter.router,
    );
  }
}

/// Halaman Landing & Role Switcher Utama Qantri (Mode Simulasi & Testing Preview)
class QantriHomeScreen extends StatefulWidget {
  const QantriHomeScreen({super.key});

  @override
  State<QantriHomeScreen> createState() => _QantriHomeScreenState();
}

class _QantriHomeScreenState extends State<QantriHomeScreen> {
  bool _isTestingConnection = false;
  bool? _connectionSuccess;
  String? _connectionMessage;

  Future<void> _runConnectionTest() async {
    setState(() {
      _isTestingConnection = true;
      _connectionMessage = null;
    });

    final success = await SupabaseService.instance.testConnection();

    setState(() {
      _isTestingConnection = false;
      _connectionSuccess = success;
      _connectionMessage = success
          ? 'Koneksi ke database Supabase BERHASIL! Skema tabel aktif.'
          : 'Koneksi gagal. Pastikan skrip supabase_schema.sql sudah dijalankan di SQL Editor dan kredensial valid.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPlaceholder = AppConstants.supabaseUrl.contains('your-project-id') ||
        AppConstants.supabaseAnonKey.contains('your-anon-public-key');

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Header & App Branding
              const SizedBox(height: 12),
              Center(
                child: Image.asset(
                  'assets/images/Logo.png',
                  width: 130,
                  height: 130,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Qantri',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Smart Realtime Queue & SaaS Merchant POS',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 8),

              // Mode Preview Simulator Badge (Aksen Emas / Gold)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.secondary),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.tune, size: 14, color: AppColors.secondary),
                      SizedBox(width: 6),
                      Text(
                        'Role Switcher & Demo Mode',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 2. Banner Informasi Kredensial Supabase
              if (isPlaceholder)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.amber.shade900, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Kredensial Supabase menggunakan placeholder. Atur kredensial asli di app_constants.dart untuk sync data.',
                          style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
                        ),
                      ),
                    ],
                  ),
                ),

              // Bar Tes Koneksi Database
              Container(
                margin: const EdgeInsets.only(bottom: 20),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_queue, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    const Text(
                      'Uji Koneksi Supabase',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    _isTestingConnection
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : TextButton(
                            onPressed: _runConnectionTest,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Test Sekarang', style: TextStyle(fontSize: 12)),
                          ),
                  ],
                ),
              ),

              if (_connectionMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 18),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _connectionSuccess == true ? Colors.green.shade50 : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _connectionSuccess == true ? Colors.green.shade200 : Colors.red.shade200,
                    ),
                  ),
                  child: Text(
                    _connectionMessage!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _connectionSuccess == true ? Colors.green.shade800 : Colors.red.shade800,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

              // ===============================================================
              // 3. SISI PELANGGAN (CUSTOMER FLOW)
              // ===============================================================
              _buildSectionTitle('SISI PELANGGAN (CUSTOMER FLOW)', Icons.person_outline),
              const SizedBox(height: 8),

              // 3.1 Tombol Aksi Utama: Pindai QR Merchant di Toko (Maroon #9E1B24)
              ElevatedButton.icon(
                onPressed: () => context.push('/scan'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Pindai QR Merchant di Toko'),
              ),
              const SizedBox(height: 10),

              // 3.2 Demo Merchant Barber Barokah
              _RoleActionTile(
                icon: Icons.storefront_outlined,
                title: 'Buka Demo Merchant (Barber Barokah)',
                subtitle: 'Ambil antrean live hari ini atau reservasi jadwal booking',
                color: AppColors.secondary,
                onTap: () => context.push('/toko/demo-barber'),
              ),
              const SizedBox(height: 10),

              // 3.3 Akun Pelanggan (Masuk / Daftar)
              _RoleActionTile(
                icon: Icons.account_circle_outlined,
                title: 'Akun Pelanggan (Masuk / Daftar)',
                subtitle: 'Autentikasi pelanggan dengan Google OAuth atau Email & Password',
                color: AppColors.primaryDark,
                onTap: () => context.push('/login'),
              ),
              const SizedBox(height: 24),

              // ===============================================================
              // 4. SISI ADMIN MERCHANT (MERCHANT POS & SAAS GATEKEEPER)
              // ===============================================================
              _buildSectionTitle('SISI ADMIN MERCHANT (POS & SAAS)', Icons.point_of_sale_outlined),
              const SizedBox(height: 8),

              // 4.1 Admin POS Dashboard
              _RoleActionTile(
                icon: Icons.store_mall_directory,
                title: 'Masuk sebagai Admin Merchant (Demo POS Dashboard)',
                subtitle: 'Kontrol antrean (Panggil, Selesai, Skip), printer thermal, & walk-in input',
                color: AppColors.primary,
                highlight: true,
                onTap: () => context.push('/admin/demo-barber'),
              ),
              const SizedBox(height: 10),

              // 4.2 Upgrade Paket Langganan SaaS
              _RoleActionTile(
                icon: Icons.workspace_premium_outlined,
                title: 'Menu Upgrade Paket Langganan SaaS (QRIS Statis)',
                subtitle: 'Pilihan Paket Basic, Standard, Premium & unggah bukti transfer manual',
                color: AppColors.secondary,
                onTap: () => context.push('/subscription/upgrade/demo-barber'),
              ),
              const SizedBox(height: 24),

              // ===============================================================
              // 5. SISI SUPER ADMIN (PLATFORM OWNER)
              // ===============================================================
              _buildSectionTitle('SISI SUPER ADMIN PLATFORM', Icons.admin_panel_settings_outlined),
              const SizedBox(height: 8),

              // 5.1 Super Admin Dashboard
              _RoleActionTile(
                icon: Icons.verified_user_outlined,
                title: 'Super Admin Panel (Verifikasi QRIS Platform)',
                subtitle: 'Approval bukti bayar manual QRIS & aktivasi paket tenant selama 30 hari',
                color: AppColors.primaryDark,
                onTap: () => context.push('/superadmin'),
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.8,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _RoleActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final bool highlight;

  const _RoleActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: highlight ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: highlight ? color : AppColors.border,
          width: highlight ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withAlpha(highlight ? 40 : 25),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: highlight ? color : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, size: 14, color: highlight ? color : Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
