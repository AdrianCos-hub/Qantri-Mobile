import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/presentation/widgets/empty_state_view.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../subscription/presentation/controllers/subscription_controller.dart';
import '../../../subscription/presentation/views/upgrade_plan_screen.dart';
import '../../domain/entities/admin_queue_entity.dart';
import '../../domain/entities/admin_service_entity.dart';
import '../controllers/admin_dashboard_controller.dart';
import '../widgets/thermal_printer_modal.dart';
import 'services_management_screen.dart';
import 'store_settings_screen.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final int initialTab;

  const AdminDashboardScreen({
    super.key,
    required this.tenantId,
    this.initialTab = 0,
  });

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab;
  }

  static const List<String> _tabTitles = [
    'Kontrol Antrean POS',
    'Manajemen Layanan',
    'Pengaturan Toko & QR',
    'Paket Langganan & Tagihan',
  ];

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 700;

    final pages = [
      _LiveQueuePosTab(tenantId: widget.tenantId),
      ServicesManagementScreen(tenantId: widget.tenantId),
      StoreSettingsScreen(tenantId: widget.tenantId),
      UpgradePlanScreen(tenantId: widget.tenantId, showAppBar: false),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/Logo.png',
              width: 28,
              height: 28,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _tabTitles[_currentIndex],
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (_currentIndex == 0) ...[
            IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              tooltip: 'Scan QR Tiket',
              onPressed: () => context.push('/admin/${widget.tenantId}/scan'),
            ),
            IconButton(
              icon: const Icon(Icons.print_outlined),
              tooltip: 'Printer Bluetooth',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => const ThermalPrinterModal(),
                );
              },
            ),
          ],
          IconButton(
            icon: const Icon(Icons.home_outlined),
            tooltip: 'Kembali ke Beranda',
            onPressed: () => context.go('/'),
          ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _currentIndex,
                  onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
                  labelType: NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12.0),
                    child: Image.asset(
                      'assets/images/Logo.png',
                      width: 38,
                      height: 38,
                      fit: BoxFit.contain,
                    ),
                  ),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.point_of_sale_outlined),
                      selectedIcon: Icon(Icons.point_of_sale),
                      label: Text('Antrean'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.design_services_outlined),
                      selectedIcon: Icon(Icons.design_services),
                      label: Text('Layanan'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.storefront_outlined),
                      selectedIcon: Icon(Icons.storefront),
                      label: Text('Toko & QR'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.workspace_premium_outlined),
                      selectedIcon: Icon(Icons.workspace_premium),
                      label: Text('Langganan'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: pages[_currentIndex]),
              ],
            )
          : pages[_currentIndex],
      bottomNavigationBar: isWide
          ? null
          : BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (idx) => setState(() => _currentIndex = idx),
              type: BottomNavigationBarType.fixed,
              selectedItemColor: AppColors.primary,
              unselectedItemColor: AppColors.textSecondary,
              selectedFontSize: 11,
              unselectedFontSize: 11,
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.point_of_sale_outlined),
                  activeIcon: Icon(Icons.point_of_sale),
                  label: 'Antrean POS',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.design_services_outlined),
                  activeIcon: Icon(Icons.design_services),
                  label: 'Layanan',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.storefront_outlined),
                  activeIcon: Icon(Icons.storefront),
                  label: 'Toko & QR',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.workspace_premium_outlined),
                  activeIcon: Icon(Icons.workspace_premium),
                  label: 'Langganan',
                ),
              ],
            ),
    );
  }
}

// =============================================================================
// TAB 1: KONTROL ANTREAN (LIVE QUEUE POS)
// =============================================================================
class _LiveQueuePosTab extends ConsumerStatefulWidget {
  final String tenantId;

  const _LiveQueuePosTab({required this.tenantId});

  @override
  ConsumerState<_LiveQueuePosTab> createState() => _LiveQueuePosTabState();
}

class _LiveQueuePosTabState extends ConsumerState<_LiveQueuePosTab> {
  Timer? _autoSkipTimer;
  String? _autoSkipQueueId;
  int _autoSkipSecondsRemaining = 0;

  @override
  void dispose() {
    _autoSkipTimer?.cancel();
    super.dispose();
  }

  void _startAutoSkipCountdown(AdminQueueEntity queue) {
    _autoSkipTimer?.cancel();
    setState(() {
      _autoSkipQueueId = queue.id;
      _autoSkipSecondsRemaining = 300; // 5 menit toleransi
    });

    _autoSkipTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_autoSkipSecondsRemaining <= 1) {
        timer.cancel();
        setState(() {
          _autoSkipSecondsRemaining = 0;
          _autoSkipQueueId = null;
        });
        await ref.read(adminDashboardControllerProvider.notifier).skipQueue(queue.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Batas toleransi 5 menit habis. Antrean ${queue.formattedQueueNumber} otomatis dilewati (Skip).',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } else {
        setState(() => _autoSkipSecondsRemaining--);
      }
    });
  }

  void _cancelAutoSkipTimer() {
    _autoSkipTimer?.cancel();
    setState(() {
      _autoSkipQueueId = null;
      _autoSkipSecondsRemaining = 0;
    });
  }

  void _showSkipToleranceDialog(BuildContext context, AdminQueueEntity queue) {
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.timer_outlined, color: Colors.orange),
            SizedBox(width: 8),
            Text('Toleransi Keterlambatan (5 Menit)'),
          ],
        ),
        content: Text(
          'Pelanggan ${queue.formattedQueueNumber} (${queue.customerName}) belum hadir?\n\n'
          'Anda dapat mengaktifkan timer toleransi 5 menit (otomatis terlewati jika tidak hadir) atau langsung melewati antrean sekarang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Batal'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(dCtx);
              _startAutoSkipCountdown(queue);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Timer toleransi 5 menit (Auto-Skip) dimulai.'),
                ),
              );
            },
            icon: const Icon(Icons.hourglass_top, size: 16),
            label: const Text('Auto-Skip 5 Menit'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () async {
              Navigator.pop(dCtx);
              _cancelAutoSkipTimer();
              await ref.read(adminDashboardControllerProvider.notifier).skipQueue(queue.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Antrean ${queue.formattedQueueNumber} dilewati.')),
                );
              }
            },
            child: const Text('Lewati Sekarang'),
          ),
        ],
      ),
    );
  }

  void _showWalkInDialog(BuildContext context) {
    final gatekeeper = ref.read(subscriptionGatekeeperProvider(widget.tenantId));
    if (!gatekeeper.canTakeQueue) {
      SubscriptionGatekeeper.showUpgradeDialog(context, widget.tenantId);
      return;
    }

    final services = (ref.read(adminServicesProvider(widget.tenantId)).valueOrNull ?? [])
        .where((s) => s.isActive)
        .toList();

    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    AdminServiceEntity? selectedService = services.isNotEmpty ? services.first : null;
    bool printReceipt = true;

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          return AlertDialog(
            title: const Text('Tambah Antrean Walk-In'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Pelanggan *',
                      hintText: 'Contoh: Budi Santoso',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. WhatsApp / HP (Opsional)',
                      hintText: 'Contoh: 08123456789',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (services.isNotEmpty)
                    DropdownButtonFormField<AdminServiceEntity>(
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pilih Layanan',
                        border: OutlineInputBorder(),
                      ),
                      initialValue: selectedService,
                      items: services.map((s) {
                        return DropdownMenuItem(
                          value: s,
                          child: Text('${s.prefix} • ${s.name} (Rp ${s.price.toStringAsFixed(0)})'),
                        );
                      }).toList(),
                      onChanged: (val) => setModalState(() => selectedService = val),
                    ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: printReceipt,
                    onChanged: (v) => setModalState(() => printReceipt = v ?? true),
                    title: const Text('Cetak Struk Thermal Bluetooth', style: TextStyle(fontSize: 13)),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dCtx),
                child: const Text('Batal'),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  final name = nameController.text.trim();
                  final phone = phoneController.text.trim();
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Nama pelanggan wajib diisi.')),
                    );
                    return;
                  }

                  Navigator.pop(dCtx);
                  final created = await ref
                      .read(adminDashboardControllerProvider.notifier)
                      .createWalkInQueue(
                        tenantId: widget.tenantId,
                        customerName: name,
                        customerPhone: phone.isNotEmpty ? phone : '-',
                        serviceId: selectedService?.id,
                        serviceName: selectedService?.name,
                        servicePrice: selectedService?.price,
                      );

                  if (created != null && context.mounted) {
                    if (printReceipt) {
                      showDialog(
                        context: context,
                        builder: (_) => ThermalPrinterModal(queue: created),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Antrean Walk-In ${created.formattedQueueNumber} ditambahkan!',
                          ),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  }
                },
                icon: Icon(printReceipt ? Icons.print : Icons.add_circle_outline, size: 18),
                label: Text(printReceipt ? 'Tambah & Cetak' : 'Tambah Antrean'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final queuesAsync = ref.watch(adminTodayQueuesStreamProvider(widget.tenantId));
    final isLandscape = MediaQuery.of(context).size.width >= 750 ||
        MediaQuery.of(context).orientation == Orientation.landscape;

    return queuesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorStateView(
        message: 'Gagal memuat antrean: $e',
        onRetry: () => ref.refresh(adminTodayQueuesStreamProvider(widget.tenantId)),
      ),
      data: (queues) {
        // Prioritas Hero: status 'serving' atau 'calling', jika tidak ada tampilkan null (siap panggil next)
        final servingOrCalling = queues
            .where((q) => q.status == 'serving' || q.status == 'calling')
            .toList();
        final currentQueue = servingOrCalling.isNotEmpty ? servingOrCalling.first : null;
        final waitingCount = queues.where((q) => q.status == 'waiting').length;

        final heroPanel = _HeroControlPanel(
          tenantId: widget.tenantId,
          allQueues: queues,
          currentQueue: currentQueue,
          waitingCount: waitingCount,
          autoSkipQueueId: _autoSkipQueueId,
          autoSkipSecondsRemaining: _autoSkipSecondsRemaining,
          onCancelAutoSkip: _cancelAutoSkipTimer,
          onRequestSkip: (q) => _showSkipToleranceDialog(context, q),
          onAddWalkIn: () => _showWalkInDialog(context),
          onScanQr: () => context.push('/admin/${widget.tenantId}/scan'),
        );

        final listPanel = _QueueListView(
          tenantId: widget.tenantId,
          queues: queues,
        );

        if (isLandscape) {
          return Row(
            children: [
              Expanded(
                flex: 5,
                child: SingleChildScrollView(child: heroPanel),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                flex: 4,
                child: listPanel,
              ),
            ],
          );
        }

        return Column(
          children: [
            heroPanel,
            const Divider(height: 1),
            Expanded(child: listPanel),
          ],
        );
      },
    );
  }
}

class _HeroControlPanel extends ConsumerWidget {
  final String tenantId;
  final List<AdminQueueEntity> allQueues;
  final AdminQueueEntity? currentQueue;
  final int waitingCount;
  final String? autoSkipQueueId;
  final int autoSkipSecondsRemaining;
  final VoidCallback onCancelAutoSkip;
  final void Function(AdminQueueEntity queue) onRequestSkip;
  final VoidCallback onAddWalkIn;
  final VoidCallback onScanQr;

  const _HeroControlPanel({
    required this.tenantId,
    required this.allQueues,
    required this.currentQueue,
    required this.waitingCount,
    required this.autoSkipQueueId,
    required this.autoSkipSecondsRemaining,
    required this.onCancelAutoSkip,
    required this.onRequestSkip,
    required this.onAddWalkIn,
    required this.onScanQr,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(adminDashboardControllerProvider.notifier);
    final q = currentQueue;
    final hasWaiting = waitingCount > 0;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Quick Actions Bar: + Walk-In & Scan QR
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAddWalkIn,
                  icon: const Icon(Icons.person_add_alt_1, size: 18),
                  label: const Text('+ Antrean Walk-In', style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onScanQr,
                  icon: const Icon(Icons.qr_code_scanner, size: 18),
                  label: const Text('Scan QR Tiket', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Kartu Hero Antrean Aktif
          Card(
            elevation: 3,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: q != null ? AppColors.primary : AppColors.border,
                width: q != null ? 1.5 : 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18.0),
              child: q == null
                  ? Column(
                      children: [
                        const Icon(Icons.notifications_none, size: 42, color: AppColors.primary),
                        const SizedBox(height: 8),
                        const Text(
                          'Siap Memanggil Antrean',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          hasWaiting
                              ? 'Ada $waitingCount antrean menunggu giliran.'
                              : 'Belum ada antrean menunggu saat ini.',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: hasWaiting
                              ? () => controller.callNextQueue(
                                    allQueues: allQueues,
                                    currentActive: null,
                                  )
                              : null,
                          icon: const Icon(Icons.campaign),
                          label: const Text('Panggil Berikutnya (Call Next)'),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: q.status == 'serving'
                                    ? Colors.green.shade50
                                    : Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: q.status == 'serving' ? Colors.green : Colors.blue,
                                ),
                              ),
                              child: Text(
                                q.status == 'serving' ? 'SEDANG DILAYANI' : 'SEDANG DIPANGGIL',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: q.status == 'serving' ? Colors.green : Colors.blue,
                                ),
                              ),
                            ),
                            _LiveDurationTimer(
                              startTime: q.servingAt ?? q.calledAt ?? q.createdAt,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          q.formattedQueueNumber,
                          style: const TextStyle(
                            fontSize: 54,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          q.customerName,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        if (q.serviceName != null)
                          Text(
                            q.serviceName!,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),

                        // Auto-Skip Countdown Indicator
                        if (autoSkipQueueId == q.id && autoSkipSecondsRemaining > 0) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.orange.shade300),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.timer, size: 16, color: Colors.orange),
                                const SizedBox(width: 6),
                                Text(
                                  'Auto-skip dalam ${(autoSkipSecondsRemaining ~/ 60).toString().padLeft(2, '0')}:${(autoSkipSecondsRemaining % 60).toString().padLeft(2, '0')}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.orange.shade900,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: onCancelAutoSkip,
                                  child: const Icon(Icons.close, size: 16, color: Colors.orange),
                                ),
                              ],
                            ),
                          ),
                        ],

                        if (q.status == 'calling') ...[
                          const SizedBox(height: 10),
                          TextButton.icon(
                            onPressed: () {
                              onCancelAutoSkip();
                              controller.startServing(q.id);
                            },
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Pelanggan Tiba → Mulai Layani'),
                          ),
                        ],
                        const SizedBox(height: 14),

                        // 4 Tombol 1-Touch Hero Action
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              onPressed: hasWaiting
                                  ? () {
                                      onCancelAutoSkip();
                                      controller.callNextQueue(
                                        allQueues: allQueues,
                                        currentActive: q,
                                      );
                                    }
                                  : null,
                              icon: const Icon(Icons.volume_up, size: 18),
                              label: const Text('Panggil Berikutnya'),
                            ),
                            ElevatedButton.icon(
                              onPressed: q.recallCount < 1
                                  ? () => controller.recallQueue(q.id)
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.statusWaiting,
                              ),
                              icon: const Icon(Icons.replay, size: 18),
                              label: Text(
                                q.recallCount < 1 ? 'Panggil Ulang' : 'Sudah Re-Call (1x)',
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: () {
                                onCancelAutoSkip();
                                controller.completeQueue(q.id);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.statusServing,
                              ),
                              icon: const Icon(Icons.check_circle_outline, size: 18),
                              label: const Text('Selesai'),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => onRequestSkip(q),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.statusSkipped,
                              ),
                              icon: const Icon(Icons.skip_next, size: 18),
                              label: const Text('Lewati'),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveDurationTimer extends StatefulWidget {
  final DateTime startTime;

  const _LiveDurationTimer({required this.startTime});

  @override
  State<_LiveDurationTimer> createState() => _LiveDurationTimerState();
}

class _LiveDurationTimerState extends State<_LiveDurationTimer> {
  late Timer _timer;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _updateElapsed();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(_updateElapsed);
    });
  }

  @override
  void didUpdateWidget(covariant _LiveDurationTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startTime != widget.startTime) {
      _updateElapsed();
    }
  }

  void _updateElapsed() {
    final diff = DateTime.now().difference(widget.startTime);
    _elapsed = diff.isNegative ? Duration.zero : diff;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final minutes = _elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (_elapsed.inSeconds % 60).toString().padLeft(2, '0');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(
            '$minutes:$seconds',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueListView extends ConsumerWidget {
  final String tenantId;
  final List<AdminQueueEntity> queues;

  const _QueueListView({required this.tenantId, required this.queues});

  Color _badgeColor(String status) {
    switch (status) {
      case 'serving':
        return Colors.green;
      case 'calling':
        return AppColors.primary;
      case 'waiting':
        return Colors.orange;
      case 'skipped':
        return Colors.red;
      case 'completed':
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (queues.isEmpty) {
      return const EmptyStateView(
        icon: Icons.people_outline,
        title: 'Belum Ada Antrean Hari Ini',
        description: 'Daftar antrean pelanggan online maupun walk-in akan muncul di sini secara realtime.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Daftar Antrean Hari Ini',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              Text(
                'Menunggu: ${queues.where((q) => q.status == 'waiting').length}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: queues.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (ctx, idx) {
              final item = queues[idx];
              final color = _badgeColor(item.status);
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.border),
                ),
                leading: CircleAvatar(
                  backgroundColor: color.withAlpha(30),
                  child: Text(
                    item.formattedQueueNumber,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
                  ),
                ),
                title: Text(item.customerName, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${item.serviceName ?? "Layanan Umum"} • ${item.status.toUpperCase()}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: item.status == 'waiting'
                    ? IconButton(
                        icon: const Icon(Icons.campaign_outlined, color: AppColors.primary),
                        tooltip: 'Panggil Antrean Ini',
                        onPressed: () {
                          ref.read(adminDashboardControllerProvider.notifier).callQueue(item.id);
                        },
                      )
                    : item.status == 'skipped' && item.recallCount < 1
                        ? TextButton(
                            onPressed: () {
                              ref.read(adminDashboardControllerProvider.notifier).recallQueue(item.id);
                            },
                            child: const Text('Re-Call', style: TextStyle(fontSize: 12)),
                          )
                        : null,
              );
            },
          ),
        ),
      ],
    );
  }
}
