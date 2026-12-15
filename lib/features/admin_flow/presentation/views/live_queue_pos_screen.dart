import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/presentation/widgets/empty_state_view.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../customer_flow/presentation/widgets/queue_status_badge.dart';
import '../../domain/entities/admin_queue_entity.dart';
import '../../domain/entities/admin_service_entity.dart';
import '../controllers/admin_dashboard_controller.dart';
import '../widgets/thermal_printer_modal.dart';

class LiveQueuePosScreen extends ConsumerStatefulWidget {
  final String tenantId;

  const LiveQueuePosScreen({super.key, required this.tenantId});

  @override
  ConsumerState<LiveQueuePosScreen> createState() => _LiveQueuePosScreenState();
}

class _LiveQueuePosScreenState extends ConsumerState<LiveQueuePosScreen> {
  bool _busy = false;
  Timer? _tickerTimer;
  DateTime _now = DateTime.now();
  final Set<String> _autoExpiringIds = {};
  final ScrollController _heroScrollCtrl = ScrollController();
  final ScrollController _portraitScrollCtrl = ScrollController();
  final ScrollController _waitingScrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _tickerTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _tickerTimer?.cancel();
    _heroScrollCtrl.dispose();
    _portraitScrollCtrl.dispose();
    _waitingScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _runAction(
    Future<void> Function() action, {
    String? successMsg,
  }) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      if (successMsg != null) {
        NotificationService.instance.showSuccess(context, successMsg);
      }
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _scheduleAutoExpireSkipped(List<AdminQueueEntity> skippedList) {
    for (final q in skippedList) {
      final rem = q.skippedRemainingTolerance;
      if (rem != null &&
          rem <= Duration.zero &&
          !_autoExpiringIds.contains(q.id)) {
        _autoExpiringIds.add(q.id);
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          try {
            await ref
                .read(adminQueueRepositoryProvider)
                .expireSkippedQueue(q.id);
          } catch (_) {
            // Abaikan error sementara dan biarkan retry pada siklus berikutnya
            _autoExpiringIds.remove(q.id);
          }
        });
      }
    }
  }

  String _formatDuration(Duration d) {
    final totalSec = d.isNegative ? 0 : d.inSeconds;
    final hours = totalSec ~/ 3600;
    final minutes = (totalSec % 3600) ~/ 60;
    final seconds = totalSec % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$mm:$ss';
    }
    return '$mm:$ss';
  }

  List<AdminQueueEntity> _enrichWithServices(
    List<AdminQueueEntity> queues,
    List<AdminServiceEntity> services,
  ) {
    final serviceById = {for (final s in services) s.id: s};
    return queues.map((q) {
      final svc = q.serviceId != null ? serviceById[q.serviceId] : null;
      if (svc == null) return q;
      return AdminQueueEntity(
        id: q.id,
        tenantId: q.tenantId,
        customerId: q.customerId,
        serviceId: q.serviceId,
        serviceName: q.serviceName ?? svc.name,
        servicePrefix: svc.prefixCode,
        customerName: q.customerName,
        customerPhone: q.customerPhone,
        queueNumber: q.queueNumber,
        queueDate: q.queueDate,
        type: q.type,
        status: q.status,
        recallCount: q.recallCount,
        calledAt: q.calledAt,
        servingAt: q.servingAt,
        skippedAt: q.skippedAt,
        completedAt: q.completedAt,
        createdAt: q.createdAt,
      );
    }).toList();
  }

  Future<void> _openWalkInModal(
    String storeName,
    List<AdminServiceEntity> activeServices,
  ) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String? selectedServiceId =
        activeServices.isNotEmpty ? activeServices.first.id : null;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: const Text(
            '+ Antrean Walk-In',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Pelanggan *',
                    hintText: 'Contoh: Budi Santoso',
                  ),
                  validator: (val) => (val == null || val.trim().isEmpty)
                      ? 'Nama pelanggan wajib diisi'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'No. HP / WhatsApp (Opsional)',
                  ),
                ),
                if (activeServices.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedServiceId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Pilih Layanan',
                    ),
                    items: activeServices
                        .map(
                          (s) => DropdownMenuItem(
                            value: s.id,
                            child: Text(
                              '[${s.prefixCode}] ${s.name} (${DateFormatter.formatRupiah(s.price)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setModal(() => selectedServiceId = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            SizedBox(
              width: 140,
              child: ElevatedButton(
                onPressed: () {
                  if (formKey.currentState?.validate() == true) {
                    Navigator.pop(ctx, true);
                  }
                },
                child: const Text('Buat Tiket'),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    await _runAction(() async {
      final created = await ref
          .read(adminQueueRepositoryProvider)
          .createWalkInQueue(
            tenantId: widget.tenantId,
            customerName: nameCtrl.text,
            customerPhone: phoneCtrl.text,
            serviceId: selectedServiceId,
          );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => ThermalPrinterModal(
          queue: created,
          storeName: storeName,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final queuesAsync = ref.watch(adminQueuesStreamProvider(widget.tenantId));
    final storeAsync = ref.watch(adminStoreSettingsProvider(widget.tenantId));
    final servicesAsync = ref.watch(adminServicesProvider(widget.tenantId));

    final storeName = storeAsync.valueOrNull?.name ?? 'Merchant Qantri';
    final allServices = servicesAsync.valueOrNull ?? const <AdminServiceEntity>[];
    final activeServices = allServices.where((s) => s.isActive).toList();

    return queuesAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.primaryMaroon),
      ),
      error: (err, _) => ErrorStateView(
        message: err.toString(),
        onRetry: () => ref.invalidate(adminQueuesStreamProvider(widget.tenantId)),
      ),
      data: (rawQueues) {
        final queues = _enrichWithServices(rawQueues, allServices);

        AdminQueueEntity? activeQueue;
        for (final q in queues) {
          if (q.isCalledOrServing) {
            activeQueue = q;
            break;
          }
        }
        final waitingList =
            queues.where((q) => q.status == 'waiting').toList();
        final skippedList =
            queues.where((q) => q.status == 'skipped').toList();

        _scheduleAutoExpireSkipped(skippedList);

        Duration serviceElapsed = Duration.zero;
        if (activeQueue != null) {
          final startRef =
              activeQueue.servingAt ?? activeQueue.calledAt ?? activeQueue.createdAt;
          final diff = _now.toUtc().difference(startRef.toUtc());
          serviceElapsed = diff.isNegative ? Duration.zero : diff;
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final isLandscape = constraints.maxWidth >= 820;

            final heroPanel = _HeroControlPanel(
              activeQueue: activeQueue,
              waitingCount: waitingList.length,
              busy: _busy,
              serviceElapsedText: _formatDuration(serviceElapsed),
              onCallNext: () => _runAction(() async {
                final called = await ref
                    .read(adminQueueRepositoryProvider)
                    .callNextQueue(widget.tenantId);
                if (!mounted) return;
                if (called == null) {
                  NotificationService.instance.showWarning(
                    this.context,
                    'Tidak ada antrean menunggu saat ini.',
                  );
                } else {
                  final ticketNum = DateFormatter.formatQueueNumber(
                    called.queueNumber,
                    prefix: called.servicePrefix,
                  );
                  NotificationService.instance.showSuccess(
                    this.context,
                    'Memanggil nomor $ticketNum (${called.customerName}) & mengirim notifikasi pelanggan.',
                  );
                }
              }),
              onRecallActive: (activeQueue != null && activeQueue.canRecall)
                  ? () => _runAction(
                        () => ref
                            .read(adminQueueRepositoryProvider)
                            .recallQueue(activeQueue!.id),
                        successMsg:
                            'Panggil ulang ${DateFormatter.formatQueueNumber(activeQueue!.queueNumber, prefix: activeQueue.servicePrefix)} (1/1) terkirim.',
                      )
                  : null,
              onStartServing: (activeQueue != null && activeQueue.isCalled)
                  ? () => _runAction(
                        () => ref
                            .read(adminQueueRepositoryProvider)
                            .startServingQueue(activeQueue!.id),
                        successMsg: 'Layanan dimulai.',
                      )
                  : null,
              onComplete: activeQueue == null
                  ? null
                  : () => _runAction(
                        () => ref
                            .read(adminQueueRepositoryProvider)
                            .completeQueue(activeQueue!.id),
                        successMsg: 'Layanan selesai dicatat.',
                      ),
              onSkip: activeQueue == null
                  ? null
                  : () => _runAction(
                        () => ref
                            .read(adminQueueRepositoryProvider)
                            .skipQueue(activeQueue!.id),
                        successMsg:
                            'Antrean dilewati (toleransi 5 menit sebelum hangus otomatis).',
                      ),
              onPrintCurrent: activeQueue == null
                  ? null
                  : () => showDialog<void>(
                        context: context,
                        builder: (_) => ThermalPrinterModal(
                          queue: activeQueue!,
                          storeName: storeName,
                        ),
                      ),
              onWalkIn: () => _openWalkInModal(storeName, activeServices),
              onScanQrTicket: () =>
                  context.push('/admin/${widget.tenantId}/scan'),
            );

            final listPanel = _QueueWaitingPanel(
              scrollController: _waitingScrollCtrl,
              waiting: waitingList,
              skipped: skippedList,
              busy: _busy,
              formatDuration: _formatDuration,
              onRecall: (q) => _runAction(
                () => ref.read(adminQueueRepositoryProvider).recallQueue(q.id),
                successMsg:
                    'Memanggil ulang ${DateFormatter.formatQueueNumber(q.queueNumber, prefix: q.servicePrefix)}.',
              ),
            );

            if (isLandscape) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: SingleChildScrollView(
                        controller: _heroScrollCtrl,
                        primary: false,
                        child: heroPanel,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(flex: 6, child: listPanel),
                  ],
                ),
              );
            }

            return SingleChildScrollView(
              controller: _portraitScrollCtrl,
              primary: false,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heroPanel,
                  const SizedBox(height: 16),
                  SizedBox(height: 430, child: listPanel),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _HeroControlPanel extends StatelessWidget {
  final AdminQueueEntity? activeQueue;
  final int waitingCount;
  final bool busy;
  final String serviceElapsedText;
  final VoidCallback onCallNext;
  final VoidCallback? onRecallActive;
  final VoidCallback? onStartServing;
  final VoidCallback? onComplete;
  final VoidCallback? onSkip;
  final VoidCallback? onPrintCurrent;
  final VoidCallback onWalkIn;
  final VoidCallback onScanQrTicket;

  const _HeroControlPanel({
    required this.activeQueue,
    required this.waitingCount,
    required this.busy,
    required this.serviceElapsedText,
    required this.onCallNext,
    required this.onRecallActive,
    required this.onStartServing,
    required this.onComplete,
    required this.onSkip,
    required this.onPrintCurrent,
    required this.onWalkIn,
    required this.onScanQrTicket,
  });

  @override
  Widget build(BuildContext context) {
    final queueLabel = activeQueue != null
        ? DateFormatter.formatQueueNumber(
            activeQueue!.queueNumber,
            prefix: activeQueue!.servicePrefix,
          )
        : '---';

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: AppColors.secondaryGold.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Sedang Dipanggil / Dilayani',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                if (activeQueue != null)
                  QueueStatusBadge(status: activeQueue!.status),
              ],
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                queueLabel,
                style: const TextStyle(
                  fontSize: 52,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primaryMaroon,
                  height: 1.05,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                activeQueue != null
                    ? activeQueue!.customerName
                    : 'Belum ada antrean aktif ($waitingCount menunggu)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (activeQueue != null) ...[
              if (activeQueue!.serviceName != null) ...[
                const SizedBox(height: 2),
                Center(
                  child: Text(
                    activeQueue!.serviceName!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: activeQueue!.status == 'serving'
                        ? AppColors.softInfo
                        : AppColors.softGold,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        size: 15,
                        color: activeQueue!.status == 'serving'
                            ? AppColors.info
                            : AppColors.primaryMaroon,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        activeQueue!.status == 'serving'
                            ? 'Durasi Layanan: $serviceElapsedText'
                            : 'Menunggu Kedatangan: $serviceElapsedText',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: activeQueue!.status == 'serving'
                              ? AppColors.info
                              : AppColors.primaryMaroon,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),

            // 1. Panggil Berikutnya
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryMaroon,
                foregroundColor: Colors.white,
              ),
              onPressed: busy ? null : onCallNext,
              icon: const Icon(Icons.campaign_outlined),
              label: Text('Panggil Berikutnya ($waitingCount Menunggu)'),
            ),

            if (activeQueue != null) ...[
              const SizedBox(height: 10),
              if (activeQueue!.isCalled)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.info,
                    side: const BorderSide(color: AppColors.info),
                  ),
                  onPressed: busy ? null : onStartServing,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Pelanggan Hadir → Mulai Layani'),
                ),
              const SizedBox(height: 10),

              // 2. Panggil Ulang (maks 1x) & 3. Lewati (Skip)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryMaroon,
                        side: BorderSide(
                          color: onRecallActive != null
                              ? AppColors.primaryMaroon
                              : AppColors.border,
                        ),
                      ),
                      onPressed: busy ? null : onRecallActive,
                      icon: const Icon(Icons.replay, size: 18),
                      label: Text(
                        activeQueue!.recallCount >= 1
                            ? 'Ulang (1/1)'
                            : 'Panggil Ulang',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.warning,
                        side: const BorderSide(color: AppColors.warning),
                      ),
                      onPressed: busy ? null : onSkip,
                      icon: const Icon(Icons.skip_next, size: 18),
                      label: const Text('Lewati'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 4. Selesai (Complete)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                ),
                onPressed: busy ? null : onComplete,
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Selesai Layani (Complete)'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onPrintCurrent,
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const Text('Cetak Struk 58mm'),
              ),
            ],
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onWalkIn,
                    icon: const Icon(Icons.person_add_alt_1, size: 18),
                    label: const Text(
                      '+ Walk-In',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onScanQrTicket,
                    icon: const Icon(Icons.qr_code_scanner, size: 18),
                    label: const Text(
                      'Scan QR Tiket',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueWaitingPanel extends StatelessWidget {
  final ScrollController scrollController;
  final List<AdminQueueEntity> waiting;
  final List<AdminQueueEntity> skipped;
  final bool busy;
  final String Function(Duration) formatDuration;
  final void Function(AdminQueueEntity) onRecall;

  const _QueueWaitingPanel({
    required this.scrollController,
    required this.waiting,
    required this.skipped,
    required this.busy,
    required this.formatDuration,
    required this.onRecall,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Daftar Antrean Menunggu (${waiting.length})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: waiting.isEmpty && skipped.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.hourglass_empty,
                      title: 'Antrean Kosong',
                      subtitle:
                          'Pelanggan yang memindai QR toko atau walk-in akan muncul otomatis secara real-time.',
                    )
                  : ListView(
                      controller: scrollController,
                      primary: false,
                      children: [
                        ...waiting.map(
                          (q) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppColors.softMaroon.withValues(alpha: 0.5),
                              child: Text(
                                DateFormatter.formatQueueNumber(
                                  q.queueNumber,
                                  prefix: q.servicePrefix,
                                ),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryMaroon,
                                ),
                              ),
                            ),
                            title: Text(
                              q.customerName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${q.serviceName ?? "Layanan"} • ${q.type.toUpperCase()}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: QueueStatusBadge(status: q.status),
                          ),
                        ),
                        if (skipped.isNotEmpty) ...[
                          const Divider(height: 22),
                          Text(
                            'Terlewati / Toleransi 5 Menit (${skipped.length})',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.error,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...skipped.map((q) {
                            final rem = q.skippedRemainingTolerance ?? Duration.zero;
                            final remText = formatDuration(rem);
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${DateFormatter.formatQueueNumber(q.queueNumber, prefix: q.servicePrefix)} — ${q.customerName}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                rem > Duration.zero
                                    ? (q.canRecall
                                        ? 'Hangus otomatis dalam $remText • 1x panggil ulang'
                                        : 'Hangus otomatis dalam $remText • Panggilan ulang habis')
                                    : 'Waktu toleransi habis (menghanguskan...)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.error,
                                ),
                              ),
                              trailing: (q.canRecall && rem > Duration.zero)
                                  ? SizedBox(
                                      width: 125,
                                      height: 36,
                                      child: OutlinedButton(
                                        onPressed:
                                            busy ? null : () => onRecall(q),
                                        child: const Text(
                                          'Panggil Ulang',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    )
                                  : null,
                            );
                          }),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
