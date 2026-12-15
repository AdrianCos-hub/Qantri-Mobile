import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../controllers/auth_controller.dart';
import 'login_screen.dart';

class AuthGateScreen extends ConsumerWidget {
  final String initialRole;
  final String? redirectTo;

  const AuthGateScreen({
    super.key,
    this.initialRole = 'customer',
    this.redirectTo,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    if (authState.isInitializing) {
      return Scaffold(
        backgroundColor: AppColors.primaryMaroon,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: AppColors.secondaryGold,
                      width: 2.5,
                    ),
                  ),
                  child: Image.asset(
                    AppConstants.logoAssetPath,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  AppConstants.appName,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  AppConstants.appSlogan,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.softGold,
                  ),
                ),
                const SizedBox(height: 24),
                const CircularProgressIndicator(
                  color: AppColors.secondaryGold,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LoginScreen(
      initialRole: initialRole,
      redirectTo: redirectTo,
      isRootGate: true,
    );
  }
}
