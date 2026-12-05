import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class QueueStatusBadge extends StatelessWidget {
  final String status;

  const QueueStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    String label;

    switch (status.toLowerCase()) {
      case 'waiting':
        bg = AppColors.statusWaiting.withAlpha(40);
        fg = AppColors.statusWaiting;
        label = 'Menunggu';
        break;
      case 'calling':
        bg = AppColors.statusCalling.withAlpha(40);
        fg = AppColors.statusCalling;
        label = 'Dipanggil';
        break;
      case 'serving':
        bg = AppColors.statusServing.withAlpha(40);
        fg = AppColors.statusServing;
        label = 'Dilayani';
        break;
      case 'completed':
        bg = AppColors.statusCompleted.withAlpha(40);
        fg = AppColors.statusCompleted;
        label = 'Selesai';
        break;
      case 'skipped':
        bg = AppColors.statusSkipped.withAlpha(40);
        fg = AppColors.statusSkipped;
        label = 'Terlewat';
        break;
      default:
        bg = AppColors.statusCancelled.withAlpha(40);
        fg = AppColors.statusCancelled;
        label = 'Batal';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }
}

