import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_text_field.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final String initialRole;
  final String? redirectTo;
  final bool isRootGate;

  const LoginScreen({
    super.key,
    this.initialRole = 'customer',
    this.redirectTo,
    this.isRootGate = false,
  });

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _storeNameCtrl = TextEditingController();
  final _storePhoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _isSignUp = false;
  bool _obscurePassword = true;
  late String _selectedRole;
  String _selectedBusinessType = 'Barbershop';

  static const _businessTypes = [
    'Barbershop',
    'Klinik / Dokter',
    'Salon Kecantikan',
    'Bengkel / Servis',
    'Laundry',
    'Kuliner / Resto',
    'Umum',
  ];

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole == 'admin' ? 'admin' : 'customer';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _storeNameCtrl.dispose();
    _storePhoneCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final controller = ref.read(authControllerProvider.notifier);

    if (_isSignUp) {
      await controller.signUpWithEmail(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        fullName: _nameCtrl.text,
        role: _selectedRole,
        storeName: _selectedRole == 'admin' ? _storeNameCtrl.text : null,
        storePhone: _selectedRole == 'admin' ? _storePhoneCtrl.text : null,
        businessType: _selectedRole == 'admin' ? _selectedBusinessType : null,
      );
    } else {
      await controller.signInWithEmail(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final showAppBar = !widget.isRootGate && context.canPop();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: showAppBar
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
              ),
              title: Text(
                _selectedRole == 'admin'
                    ? 'Masuk Mitra Toko / Pengelola'
                    : 'Masuk / Daftar Qantri',
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header Branding Resmi (Logo, Nama Aplikasi, Tagline)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          AppColors.primaryMaroon,
                          AppColors.primaryMaroonDark,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.secondaryGold.withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              AppColors.primaryMaroon.withValues(alpha: 0.22),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.secondaryGold,
                              width: 2,
                            ),
                          ),
                          child: Image.asset(
                            AppConstants.logoAssetPath,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          AppConstants.appName,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          AppConstants.appSlogan,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.softGold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _isSignUp
                                  ? (_selectedRole == 'admin'
                                      ? 'Daftar Mitra Toko Baru'
                                      : 'Buat Akun Baru')
                                  : 'Masuk ke Akun Anda',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _isSignUp
                                  ? (_selectedRole == 'admin'
                                      ? 'Lengkapi data usaha untuk mengaktifkan paket Trial 7 hari.'
                                      : 'Daftar sebagai Pelanggan atau Mitra Toko untuk mulai menggunakan Qantri.')
                                  : 'Silakan masuk terlebih dahulu untuk mengakses layanan sesuai peran akun Anda.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 18),

                      // Toggle Masuk / Daftar
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _ModeTabButton(
                                label: 'Masuk',
                                isSelected: !_isSignUp,
                                onTap: () {
                                  ref
                                      .read(authControllerProvider.notifier)
                                      .clearMessages();
                                  setState(() => _isSignUp = false);
                                },
                              ),
                            ),
                            Expanded(
                              child: _ModeTabButton(
                                label: 'Daftar',
                                isSelected: _isSignUp,
                                onTap: () {
                                  ref
                                      .read(authControllerProvider.notifier)
                                      .clearMessages();
                                  setState(() => _isSignUp = true);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (authState.errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.softError,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 18,
                                color: AppColors.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  authState.errorMessage!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      if (authState.infoMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.softSuccess,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.success.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_outline,
                                size: 18,
                                color: AppColors.success,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  authState.infoMessage!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.success,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      if (_isSignUp) ...[
                        const Text(
                          'Jenis Akun',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: _RoleChoiceChip(
                                title: 'Pelanggan',
                                subtitle: 'Ambil antrean & booking',
                                icon: Icons.person_outline,
                                selected: _selectedRole == 'customer',
                                onTap: () =>
                                    setState(() => _selectedRole = 'customer'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _RoleChoiceChip(
                                title: 'Mitra Toko',
                                subtitle: 'Kelola POS & antrean',
                                icon: Icons.storefront_outlined,
                                selected: _selectedRole == 'admin',
                                onTap: () =>
                                    setState(() => _selectedRole = 'admin'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        AuthTextField(
                          controller: _nameCtrl,
                          label: 'Nama Lengkap Pemilik',
                          hintText: 'Masukkan nama lengkap Anda',
                          prefixIcon: Icons.badge_outlined,
                          validator: (v) {
                            if (!_isSignUp) return null;
                            if (v == null || v.trim().length < 2) {
                              return 'Nama lengkap minimal 2 karakter';
                            }
                            return null;
                          },
                        ),
                        if (_selectedRole == 'admin') ...[
                          const SizedBox(height: 14),
                          AuthTextField(
                            controller: _storeNameCtrl,
                            label: 'Nama Toko / Usaha',
                            hintText: 'Contoh: Barbershop Jaya Abadi',
                            prefixIcon: Icons.store_mall_directory_outlined,
                            validator: (v) {
                              if (!_isSignUp || _selectedRole != 'admin') {
                                return null;
                              }
                              if (v == null || v.trim().length < 2) {
                                return 'Nama toko minimal 2 karakter';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          AuthTextField(
                            controller: _storePhoneCtrl,
                            label: 'Nomor WhatsApp Toko',
                            hintText: 'Contoh: 081234567890',
                            prefixIcon: Icons.phone_android_outlined,
                            keyboardType: TextInputType.phone,
                            validator: (v) {
                              if (!_isSignUp || _selectedRole != 'admin') {
                                return null;
                              }
                              final digits = (v ?? '')
                                  .replaceAll(RegExp(r'[^0-9+]'), '');
                              if (digits.length < 8) {
                                return 'Nomor WhatsApp toko minimal 8 digit';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedBusinessType,
                            decoration: const InputDecoration(
                              labelText: 'Kategori Usaha',
                              prefixIcon: Icon(
                                Icons.category_outlined,
                                size: 20,
                              ),
                            ),
                            items: _businessTypes
                                .map(
                                  (type) => DropdownMenuItem(
                                    value: type,
                                    child: Text(type),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedBusinessType = val);
                              }
                            },
                          ),
                        ],
                        const SizedBox(height: 14),
                      ],

                      AuthTextField(
                        controller: _emailCtrl,
                        label: 'Alamat Email',
                        hintText: 'nama@email.com',
                        prefixIcon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) {
                          if (v == null || !v.contains('@')) {
                            return 'Masukkan alamat email yang valid';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      AuthTextField(
                        controller: _passwordCtrl,
                        label: 'Kata Sandi',
                        hintText: 'Minimal 6 karakter',
                        prefixIcon: Icons.lock_outline,
                        obscureText: _obscurePassword,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 18,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.length < 6) {
                            return 'Kata sandi minimal 6 karakter';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      ElevatedButton(
                        onPressed: authState.isLoading ? null : _submit,
                        child: authState.isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _isSignUp
                                    ? (_selectedRole == 'admin'
                                        ? 'Daftar Toko & Mulai Trial 7 Hari'
                                        : 'Daftar Akun Sekarang')
                                    : 'Masuk ke Qantri',
                              ),
                      ),
                      const SizedBox(height: 14),

                      const Row(
                        children: [
                          Expanded(child: Divider()),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'atau lanjutkan dengan',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 14),

                      OutlinedButton.icon(
                        onPressed: authState.isLoading
                            ? null
                            : () => ref
                                .read(authControllerProvider.notifier)
                                .signInWithGoogle(),
                        icon: const Icon(Icons.g_mobiledata_rounded, size: 24),
                        label: const Text('Masuk dengan Google'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryMaroon : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _RoleChoiceChip extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleChoiceChip({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.softMaroon.withValues(alpha: 0.45)
              : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primaryMaroon : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? AppColors.primaryMaroon : AppColors.textSecondary,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected
                    ? AppColors.primaryMaroon
                    : AppColors.textPrimary,
              ),
            ),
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
    );
  }
}
