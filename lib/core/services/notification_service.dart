import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  void showSuccess(BuildContext context, String message) {
    _showBanner(context, message, AppColors.success);
  }

  void showWarning(BuildContext context, String message) {
    _showBanner(context, message, AppColors.warning);
  }

  void showError(BuildContext context, String message) {
    _showBanner(context, message, AppColors.error);
  }

  void _showBanner(BuildContext context, String message, Color color) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
