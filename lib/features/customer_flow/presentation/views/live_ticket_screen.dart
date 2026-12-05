import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:qantri/core/presentation/widgets/empty_state_view.dart';
import 'package:qantri/core/presentation/widgets/error_state_view.dart';
import 'package:qantri/core/services/notification_service.dart';
import 'package:qantri/core/theme/app_colors.dart';
import 'package:qantri/features/customer_flow/domain/entities/queue_ticket_entity.dart';
import 'package:qantri/features/customer_flow/presentation/controllers/live_queue_controller.dart';
import 'package:qantri/features/customer_flow/presentation/widgets/queue_status_badge.dart';

class LiveTicketScreen extends ConsumerWidget {
  final String queueId;

  const LiveTicketScreen({super.key, required this.queueId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 1. Supabase Realtime Stream untuk tiket antrean ini
    final ticketAsync = ref.watch(liveTicketStreamProvider(queueId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tiket Antrean Realtime'),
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
      body: ticketAsync.when(
        loading: () => const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(
                'Menghubungkan ke Supabase Realtime Engine...',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
        error: (err, _) => ErrorStateView(
          message: 'Gagal memuat tiket realtime: $err',
          onRetry: () => ref.refresh(liveTicketStreamProvider(queueId)),
        ),
        data: (ticket) {
          if (ticket == null) {
            return EmptyStateView(
              icon: Icons.cancel_outlined,
              title: 'Tiket Tidak Ditemukan',
              description: 'Tiket antrean tidak ditemukan atau sudah dibatalkan oleh pengguna/admin.',
              actionLabel: 'Kembali ke Beranda',
              onAction: () => context.go('/'),
            );
          }

          // 2. Stream antrean aktif tenant untuk menghitung posisi giliran & progress
          final allQueuesAsync = ref.watch(activeTenantQueuesStreamProvider(ticket.tenantId));

          return allQueuesAsync.when(
            loading: () => _buildTicketBody(context, ref, ticket, null, 0, 0),
            error: (_, _) => _buildTicketBody(context, ref, ticket, null, 0, 0),
            data: (allQueues) {
              // Nomor yang sedang dilayani (status 'serving' atau 'calling')
              final servingList = allQueues
                  .where((q) => q.status == 'serving' || q.status == 'calling')
                  .toList();
              final currentServing = servingList.isNotEmpty ? servingList.first : null;

              // Sisa antrean di depan tiket user
              final queuesAhead = allQueues
                  .where((q) =>
                      q.queueNumber < ticket.queueNumber &&
                      (q.status == 'waiting' || q.status == 'calling' || q.status == 'serving'))
                  .length;

              // Trigger notifikasi otomatis
              if (ticket.status == 'calling') {
                NotificationService.instance.triggerCallingNotification(
                  queueId: ticket.id,
                  queueNumber: ticket.formattedQueueNumber,
                  serviceName: ticket.serviceId != null ? 'Layanan Terpilih' : null,
                );
              } else if (queuesAhead == 2 && ticket.status == 'waiting') {
                NotificationService.instance.triggerEarlyWarningNotification(
                  queueId: ticket.id,
                  queueNumber: ticket.formattedQueueNumber,
                  remainingPeople: queuesAhead,
                );
              }

              // Estimasi durasi (asumsi rata-rata 15 menit per antrean)
              const averageDurationMinutes = 15;
              final estimatedWaitMinutes = queuesAhead * averageDurationMinutes;

              return _buildTicketBody(
                context,
                ref,
                ticket,
                currentServing,
                queuesAhead,
                estimatedWaitMinutes,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildTicketBody(
    BuildContext context,
    WidgetRef ref,
    QueueTicketEntity ticket,
    QueueTicketEntity? currentServing,
    int queuesAhead,
    int estimatedWaitMinutes,
  ) {
    final isWaiting = ticket.status.toLowerCase() == 'waiting';
    final isCalling = ticket.status.toLowerCase() == 'calling';
    final isServing = ticket.status.toLowerCase() == 'serving';
    final isCompleted = ticket.status.toLowerCase() == 'completed';
    final isSkipped = ticket.status.toLowerCase() == 'skipped';

    // Kalkulasi rasio progress
    double progressRatio = 0.05;
    if (isCompleted || isServing) {
      progressRatio = 1.0;
    } else if (isCalling) {
      progressRatio = 0.95;
    } else if (ticket.queueNumber > 0) {
      final servedAhead = ticket.queueNumber - 1 - queuesAhead;
      progressRatio = (servedAhead / ticket.queueNumber).clamp(0.08, 0.90);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Calling Alert Banner (Dipanggil oleh Admin POS)
          if (isCalling)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber.shade800, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.amber.withAlpha(80),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.campaign, color: Colors.deepOrange, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'GILIRAN ANDA DIPANGGIL!',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.amber.shade900,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Silakan segera menuju ke meja layanan / kasir.',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          if (isSkipped)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.red.shade400, width: 1.5),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.red, size: 36),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ANTREAN TERLEWATI (SKIPPED)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                            fontSize: 15,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Antrean Anda terlewati. Silakan konfirmasi ke kasir untuk panggil ulang (maks. 1 kali).',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // 2. Card Jumbo Nomor Antrean
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          ticket.type == 'booking' ? 'RESERVASI' : 'LIVE QUEUE',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      QueueStatusBadge(status: ticket.status),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'NOMOR ANTREAN ANDA',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Nomor Antrean Jumbo: Misal #A-12
                  Text(
                    '#${ticket.formattedQueueNumber}',
                    style: const TextStyle(
                      fontSize: 64,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                      letterSpacing: -1,
                    ),
                  ),
                  Text(
                    'Atas Nama: ${ticket.customerName}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const Divider(height: 36),

                  // Sedang Dilayani Saat Ini
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.record_voice_over_outlined, size: 20, color: AppColors.statusServing),
                            SizedBox(width: 8),
                            Text(
                              'Sedang Dilayani:',
                              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                            ),
                          ],
                        ),
                        Text(
                          currentServing != null
                              ? '#${currentServing.formattedQueueNumber}'
                              : 'Belum Ada',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.statusServing,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Metrik Sisa Antrean & Estimasi Menunggu
                  Row(
                    children: [
                      Expanded(
                        child: _MetricTile(
                          label: 'Sisa Antrean Di Depan',
                          value: (isServing || isCompleted)
                              ? 'Giliran Anda!'
                              : (isWaiting ? '$queuesAhead Orang' : '-'),
                          icon: Icons.groups_outlined,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _MetricTile(
                          label: 'Estimasi Menunggu',
                          value: (isServing || isCompleted)
                              ? 'Sedang Dilayani'
                              : (isWaiting ? '± $estimatedWaitMinutes Menit' : '-'),
                          icon: Icons.access_time_outlined,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Progress Bar Dinamis
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Kemajuan Antrean',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                          Text(
                            '${(progressRatio * 100).toInt()}%',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: progressRatio,
                          minHeight: 10,
                          backgroundColor: Colors.grey.shade200,
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.bolt, size: 14, color: AppColors.secondary),
                      SizedBox(width: 4),
                      Text(
                        'Pembaruan otomatis via Supabase Realtime',
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 3. Tombol Tunjukkan QR Code Tiket (Untuk Kasir)
          ElevatedButton.icon(
            onPressed: () => _showQrModal(context, ticket),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.qr_code_2, size: 24),
            label: const Text('Tunjukkan QR Code Tiket'),
          ),
          const SizedBox(height: 12),

          // 4. Tombol Batalkan Antrean (Hanya jika status 'waiting')
          if (isWaiting)
            OutlinedButton.icon(
              onPressed: () => _confirmCancelQueue(context, ref, ticket),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Batalkan Antrean'),
            ),

          if (isCompleted) ...[
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade300),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Layanan telah selesai. Terima kasih telah menggunakan Qantri!',
                      style: TextStyle(color: Colors.green, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showQrModal(BuildContext context, QueueTicketEntity ticket) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('QR Code Verifikasi Tiket', textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: QrImageView(
                data: ticket.id,
                version: QrVersions.auto,
                size: 210.0,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '#${ticket.formattedQueueNumber}',
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
              ),
            ),
            Text(
              ticket.customerName,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tunjukkan kode QR ini ke kasir atau staf toko untuk diverifikasi saat nomor Anda tiba.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _confirmCancelQueue(
    BuildContext context,
    WidgetRef ref,
    QueueTicketEntity ticket,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Batalkan Antrean?'),
        content: const Text(
          'Apakah Anda yakin ingin membatalkan antrean ini? Nomor tiket Anda tidak akan dapat digunakan kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak, Tetap Antre'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref.read(userActiveQueueProvider(ticket.tenantId).notifier).cancelQueue(ticket.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nomor tiket antrean berhasil dibatalkan.')),
        );
      }
    }
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
