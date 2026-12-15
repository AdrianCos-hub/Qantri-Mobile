import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class QueueStatusBadge extends StatelessWidget {
  final String status;

  const QueueStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    late final String label;
    late final Color bg;
    late final Color fg;

    switch (status.toLowerCase()) {
      case 'calling':
      case 'called':
        label = 'Dipanggil';
        bg = AppColors.softWarning;
        fg = AppColors.warning;
        break;
      case 'serving':
        label = 'Dilayani';
        bg = AppColors.softInfo;
        fg = AppColors.info;
        break;
      case 'completed':
        label = 'Selesai';
        bg = AppColors.softSuccess;
        fg = AppColors.success;
        break;
      case 'skipped':
        label = 'Terlewati';
        bg = AppColors.softError;
        fg = AppColors.error;
        break;
      case 'cancelled':
        label = 'Dibatalkan';
        bg = const Color(0xFFF3F4F6);
        fg = AppColors.textSecondary;
        break;
      default:
        label = 'Menunggu';
        bg = AppColors.softGold;
        fg = const Color(0xFF92600A);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
