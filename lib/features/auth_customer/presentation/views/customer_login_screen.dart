import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qantri/core/theme/app_colors.dart';
import 'package:qantri/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:qantri/features/auth_customer/presentation/controllers/customer_auth_controller.dart';

class CustomerLoginScreen extends ConsumerStatefulWidget {
  final String? redirectTo;

  const CustomerLoginScreen({super.key, this.redirectTo});

  @override
  ConsumerState<CustomerLoginScreen> createState() => _CustomerLoginScreenState();
}

class _CustomerLoginScreenState extends ConsumerState<CustomerLoginScreen> {
  bool _isRegisterMode = false;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _onSuccessRedirect() {
    if (widget.redirectTo != null && widget.redirectTo!.isNotEmpty) {
      context.go(widget.redirectTo!);
      return;
    }

    final user = ref.read(customerAuthProvider).value;
    if (user != null) {
      if (user.role == 'superadmin') {
        context.go('/superadmin');
        return;
      } else if (user.role == 'admin') {
        context.go('/admin/${user.tenantId ?? 'demo-barber'}');
        return;
      }
    }

    context.go('/');
  }

  Future<void> _handleEmailAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email dan kata sandi wajib diisi.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (_isRegisterMode) {
        final name = _nameController.text.trim();
        final phone = _phoneController.text.trim();
        await ref.read(customerAuthProvider.notifier).signUpWithEmail(
              email: email,
              password: password,
              fullName: name.isNotEmpty ? name : null,
              phone: phone.isNotEmpty ? phone : null,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pendaftaran berhasil! Silakan periksa email untuk konfirmasi atau langsung masuk.'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        await ref.read(customerAuthProvider.notifier).signInWithEmail(email, password);
      }

      if (mounted) {
        _onSuccessRedirect();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleAuth() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(customerAuthProvider.notifier).signInWithGoogle();
      if (mounted) {
        _onSuccessRedirect();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isRegisterMode ? 'Daftar Akun Pelanggan' : 'Masuk Pelanggan'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Logo Resmi Qantri
                Center(
                  child: Image.asset(
                    'assets/images/Logo.png',
                    width: 96,
                    height: 96,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _isRegisterMode ? 'Buat Akun Qantri' : 'Selamat Datang!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Masuk untuk mengambil nomor antrean live, memantau giliran realtime, dan mencegah antrean spam.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 28),

                // Form Fields
                if (_isRegisterMode) ...[
                  AuthTextField(
                    controller: _nameController,
                    label: 'Nama Lengkap',
                    hint: 'Contoh: Ahmad Fauzi',
                    prefixIcon: Icons.badge_outlined,
                  ),
                  const SizedBox(height: 14),
                  AuthTextField(
                    controller: _phoneController,
                    label: 'Nomor WhatsApp / HP',
                    hint: 'Contoh: 081234567890',
                    keyboardType: TextInputType.phone,
                    prefixIcon: Icons.phone_android_outlined,
                  ),
                  const SizedBox(height: 14),
                ],

                AuthTextField(
                  controller: _emailController,
                  label: 'Alamat Email',
                  hint: 'nama@email.com',
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.email_outlined,
                ),
                const SizedBox(height: 14),
                AuthTextField(
                  controller: _passwordController,
                  label: 'Kata Sandi',
                  hint: 'Minimal 6 karakter',
                  obscureText: true,
                  prefixIcon: Icons.lock_outline,
                ),
                const SizedBox(height: 24),

                // Tombol Submit Utama
                ElevatedButton(
                  onPressed: _isLoading ? null : _handleEmailAuth,
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(_isRegisterMode ? 'Daftar Sekarang' : 'Masuk dengan Email'),
                ),
                const SizedBox(height: 16),

                // Divider ATAU
                const Row(
                  children: [
                    Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'ATAU',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ),
                    Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 16),

                // Tombol Google OAuth
                OutlinedButton.icon(
                  onPressed: _isLoading ? null : _handleGoogleAuth,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.g_mobiledata, size: 28, color: Colors.red),
                  label: const Text(
                    'Masuk Cepat dengan Google',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Toggle Mode Masuk vs Daftar
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _isRegisterMode ? 'Sudah memiliki akun?' : 'Belum memiliki akun?',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _isRegisterMode = !_isRegisterMode;
                        });
                      },
                      child: Text(
                        _isRegisterMode ? 'Masuk di sini' : 'Daftar sekarang',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
