import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/queue_ticket_entity.dart';
import '../controllers/live_queue_controller.dart';
import '../widgets/queue_status_badge.dart';

class LiveTicketScreen extends ConsumerStatefulWidget {
  final String queueId;

  const LiveTicketScreen({super.key, required this.queueId});

  @override
  ConsumerState<LiveTicketScreen> createState() => _LiveTicketScreenState();
}

class _LiveTicketScreenState extends ConsumerState<LiveTicketScreen> {
  bool _cancelling = false;

  void _showQrModal(QueueTicketEntity ticket) {
    final code = DateFormatter.formatQueueNumber(ticket.queueNumber);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('QR Verifikasi Kasir', textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            QrImageView(
              data: ticket.id,
              size: 200,
              backgroundColor: Colors.white,
            ),
            const SizedBox(height: 10),
            Text(
              code,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryMaroon,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Tunjukkan QR ini ke petugas kasir ${ticket.tenantName ?? "Qantri"}.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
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

  Future<void> _cancelTicket(QueueTicketEntity ticket) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Antrean?'),
        content: const Text(
          'Nomor antrean Anda akan dibatalkan dan Anda harus mengambil antrean baru jika ingin dilayani.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Kembali'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _cancelling = true);
    try {
      await ref.read(queueRepositoryProvider).cancelTicket(ticket.id);
      if (!mounted) return;
      ref.invalidate(ticketByIdProvider(widget.queueId));
      NotificationService.instance.showSuccess(
        context,
        'Antrean berhasil dibatalkan.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticketAsync = ref.watch(ticketByIdProvider(widget.queueId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/customer'),
        ),
        title: const Text('Tiket Antrean Realtime'),
      ),
      body: ticketAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primaryMaroon),
        ),
        error: (err, _) => ErrorStateView(
          message: err.toString(),
          onRetry: () => ref.invalidate(ticketByIdProvider(widget.queueId)),
        ),
        data: (initialTicket) {
          final streamAsync = ref.watch(
            tenantQueuesStreamProvider((
              tenantId: initialTicket.tenantId,
              queueDate: initialTicket.queueDate,
            )),
          );

          final allQueues = streamAsync.valueOrNull ?? [initialTicket];
          final currentTicket = allQueues.firstWhere(
            (q) => q.id == initialTicket.id,
            orElse: () => initialTicket,
          );

          QueueTicketEntity? currentlyServing;
          for (final q in allQueues) {
            if (q.status == 'serving' ||
                q.status == 'calling' ||
                q.status == 'called') {
              currentlyServing = q;
              break;
            }
          }

          final queuesAhead = allQueues
              .where((q) =>
                  q.queueNumber < currentTicket.queueNumber &&
                  (q.status == 'waiting' ||
                      q.status == 'calling' ||
                      q.status == 'called' ||
                      q.status == 'serving'))
              .length;

          final estimatedMinutes =
              queuesAhead * AppConstants.defaultServiceDurationMinutes;
          final progress = currentTicket.status == 'completed'
              ? 1.0
              : currentTicket.status == 'serving' ||
                      currentTicket.status == 'calling' ||
                      currentTicket.status == 'called'
                  ? 0.9
                  : (1.0 / (queuesAhead + 1)).clamp(0.1, 0.85);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (currentTicket.status == 'calling' ||
                        currentTicket.status == 'called')
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.softWarning,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.warning),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.notifications_active,
                              color: AppColors.warning,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'GILIRAN ANDA DIPANGGIL! Segera menuju kasir dalam batas toleransi 5 menit.',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF78350F),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (currentTicket.status == 'skipped')
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.softError,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.error),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.warning_amber, color: AppColors.error),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Antrean Anda terlewati. Silakan konfirmasi ke kasir untuk panggilan ulang.',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Jumbo Ticket Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Text(
                              initialTicket.tenantName ?? 'Merchant Qantri',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (initialTicket.serviceName != null)
                              Text(
                                initialTicket.serviceName!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            const SizedBox(height: 16),
                            QueueStatusBadge(status: currentTicket.status),
                            const SizedBox(height: 14),
                            Text(
                              DateFormatter.formatQueueNumber(
                                currentTicket.queueNumber,
                              ),
                              style: const TextStyle(
                                fontSize: 56,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primaryMaroon,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Atas Nama: ${currentTicket.customerName}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 18),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 10,
                                backgroundColor: AppColors.softMaroon,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AppColors.primaryMaroon,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _MetricTile(
                                    label: 'Sedang Dilayani',
                                    value: currentlyServing != null
                                        ? DateFormatter.formatQueueNumber(
                                            currentlyServing.queueNumber,
                                          )
                                        : '-',
                                  ),
                                ),
                                Expanded(
                                  child: _MetricTile(
                                    label: 'Sisa Antrean',
                                    value: '$queuesAhead',
                                  ),
                                ),
                                Expanded(
                                  child: _MetricTile(
                                    label: 'Estimasi',
                                    value: '~$estimatedMinutes mnt',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    ElevatedButton.icon(
                      onPressed: () => _showQrModal(currentTicket),
                      icon: const Icon(Icons.qr_code_2),
                      label: const Text('Tunjukkan QR Code Verifikasi'),
                    ),
                    if (currentTicket.status == 'waiting') ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _cancelling
                            ? null
                            : () => _cancelTicket(currentTicket),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.error),
                        ),
                        icon: const Icon(Icons.cancel_outlined),
                        label: const Text('Batalkan Antrean'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MetricTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
