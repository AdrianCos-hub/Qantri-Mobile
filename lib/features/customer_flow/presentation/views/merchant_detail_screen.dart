import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/entities/tenant_entity.dart';
import '../controllers/live_queue_controller.dart';
import '../widgets/queue_status_badge.dart';

class MerchantDetailScreen extends ConsumerStatefulWidget {
  final String slug;

  const MerchantDetailScreen({super.key, required this.slug});

  @override
  ConsumerState<MerchantDetailScreen> createState() =>
      _MerchantDetailScreenState();
}

class _MerchantDetailScreenState extends ConsumerState<MerchantDetailScreen> {
  String? _selectedServiceId;
  bool _submitting = false;

  Future<void> _handleTakeQueue({
    required TenantEntity tenant,
    required String type,
    DateTime? bookingTime,
  }) async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) {
      context.push('/login?redirect=/toko/${widget.slug}');
      return;
    }

    final serviceId = _selectedServiceId ??
        (tenant.services.isNotEmpty ? tenant.services.first.id : null);
    if (serviceId == null) {
      NotificationService.instance.showError(
        context,
        'Merchant belum memiliki layanan aktif.',
      );
      return;
    }

    final phoneCtrl = TextEditingController(text: user.phone ?? '');
    final nameCtrl = TextEditingController(text: user.displayName);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          type == 'booking'
              ? 'Konfirmasi Reservasi Jadwal'
              : 'Konfirmasi Ambil Antrean Live',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Pelanggan',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Nomor WhatsApp / HP',
                hintText: '08xxxxxxxxxx',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          SizedBox(
            width: 130,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lanjutkan'),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _submitting = true);
    try {
      final ticket = await ref.read(queueRepositoryProvider).takeQueueTicket(
            tenantId: tenant.id,
            customerId: user.id,
            serviceId: serviceId,
            customerName: nameCtrl.text,
            customerPhone: phoneCtrl.text,
            type: type,
            bookingTime: bookingTime,
          );
      if (!mounted) return;
      ref.invalidate(customerActiveTicketsProvider(user.id));
      NotificationService.instance.showSuccess(
        context,
        'Tiket antrean ${DateFormatter.formatQueueNumber(ticket.queueNumber)} berhasil dibuat.',
      );
      context.push('/ticket/${ticket.id}');
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openBookingModal(TenantEntity tenant) async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) {
      context.push('/login?redirect=/toko/${widget.slug}');
      return;
    }

    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    TimeOfDay selectedTime = const TimeOfDay(hour: 10, minute: 0);

    final picked = await showDialog<DateTime>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return AlertDialog(
            title: const Text('Reservasi Jadwal (24/7)'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pilih tanggal dan perkiraan jam kedatangan Anda:',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 30)),
                    );
                    if (d != null) {
                      setModalState(() => selectedDate = d);
                    }
                  },
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(DateFormatter.formatDateLongId(selectedDate)),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(
                      context: ctx,
                      initialTime: selectedTime,
                    );
                    if (t != null) {
                      setModalState(() => selectedTime = t);
                    }
                  },
                  icon: const Icon(Icons.access_time, size: 16),
                  label: Text(
                    '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              SizedBox(
                width: 140,
                child: ElevatedButton(
                  onPressed: () {
                    final dt = DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                      selectedTime.hour,
                      selectedTime.minute,
                    );
                    Navigator.pop(ctx, dt);
                  },
                  child: const Text('Booking Sekarang'),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (picked != null && mounted) {
      await _handleTakeQueue(
        tenant: tenant,
        type: 'booking',
        bookingTime: picked,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tenantAsync = ref.watch(tenantDetailBySlugProvider(widget.slug));
    final user = ref.watch(authControllerProvider).user;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/customer'),
        ),
        title: const Text('Detail Merchant'),
      ),
      body: tenantAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primaryMaroon),
        ),
        error: (err, _) => ErrorStateView(
          message: err.toString(),
          onRetry: () =>
              ref.invalidate(tenantDetailBySlugProvider(widget.slug)),
        ),
        data: (tenant) {
          final todayHour = tenant.todayOperatingHour;
          final isLiveOpen = todayHour != null
              ? DateFormatter.isTimeWithinWindow(
                  openTime: todayHour.openTime,
                  cutoffTime: todayHour.cutoffTime,
                  isClosed: todayHour.isClosed,
                )
              : true;
          final canTakeLive = isLiveOpen &&
              tenant.hasActiveSubscription &&
              tenant.hasMonthlyQuotaRemaining;

          final selectedId = _selectedServiceId ??
              (tenant.services.isNotEmpty ? tenant.services.first.id : null);

          final activeTicketsAsync = user != null
              ? ref.watch(customerActiveTicketsProvider(user.id))
              : null;

          final activeTicketForThisTenant = activeTicketsAsync?.maybeWhen(
            data: (list) {
              for (final t in list) {
                if (t.tenantId == tenant.id && t.isActive) return t;
              }
              return null;
            },
            orElse: () => null,
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Merchant Header Card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: AppColors.softMaroon
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.storefront,
                                    color: AppColors.primaryMaroon,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tenant.name,
                                        style: const TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${tenant.businessType} • ${AppConstants.deepLinkDomain}/toko/${tenant.slug}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isLiveOpen
                                        ? AppColors.softSuccess
                                        : AppColors.softError,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    isLiveOpen ? 'Buka' : 'Tutup / Cutoff',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isLiveOpen
                                          ? AppColors.success
                                          : AppColors.error,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (todayHour != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                todayHour.isClosed
                                    ? 'Hari ini toko libur. Anda tetap dapat melakukan reservasi jadwal (jika paket mendukung).'
                                    : 'Jam Operasional Hari Ini: ${todayHour.openTime} - ${todayHour.closeTime} (Batas Antrean Live: ${todayHour.cutoffTime})',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    if (activeTicketForThisTenant != null) ...[
                      const SizedBox(height: 14),
                      Card(
                        color: AppColors.softGold.withValues(alpha: 0.6),
                        child: ListTile(
                          leading: const Icon(
                            Icons.confirmation_number_outlined,
                            color: AppColors.primaryMaroon,
                          ),
                          title: Text(
                            'Anda memiliki antrean aktif: ${DateFormatter.formatQueueNumber(activeTicketForThisTenant.queueNumber)}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text(
                            'Ketuk untuk membuka tiket antrean real-time Anda.',
                            style: TextStyle(fontSize: 12),
                          ),
                          trailing: QueueStatusBadge(
                            status: activeTicketForThisTenant.status,
                          ),
                          onTap: () => context.push(
                            '/ticket/${activeTicketForThisTenant.id}',
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),
                    const Text(
                      'Pilih Layanan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),

                    if (tenant.services.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Belum ada layanan aktif yang tersedia pada merchant ini.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    else
                      ...tenant.services.map((service) {
                        final isSelected = service.id == selectedId;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Card(
                            color: isSelected
                                ? AppColors.softMaroon.withValues(alpha: 0.35)
                                : AppColors.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: isSelected
                                    ? AppColors.primaryMaroon
                                    : AppColors.border,
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            child: ListTile(
                              onTap: () => setState(
                                () => _selectedServiceId = service.id,
                              ),
                              leading: Icon(
                                isSelected
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_off,
                                color: isSelected
                                    ? AppColors.primaryMaroon
                                    : AppColors.textSecondary,
                              ),
                              title: Text(
                                service.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                'Estimasi ${service.durationMinutes} menit',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                DateFormatter.formatRupiah(service.price),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryMaroon,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),

                    const SizedBox(height: 18),

                    if (!tenant.hasActiveSubscription ||
                        !tenant.hasMonthlyQuotaRemaining)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.softError,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Kuota antrean merchant bulan ini telah penuh atau langganan belum aktif.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.error,
                          ),
                        ),
                      ),

                    ElevatedButton.icon(
                      onPressed: (!_submitting &&
                              canTakeLive &&
                              activeTicketForThisTenant == null &&
                              tenant.services.isNotEmpty)
                          ? () => _handleTakeQueue(
                                tenant: tenant,
                                type: 'live',
                              )
                          : null,
                      icon: const Icon(Icons.confirmation_number),
                      label: Text(
                        user == null
                            ? 'Masuk untuk Ambil Antrean Hari Ini'
                            : 'Ambil Antrean Hari Ini (Live)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: (!_submitting &&
                              tenant.services.isNotEmpty &&
                              activeTicketForThisTenant == null)
                          ? () => _openBookingModal(tenant)
                          : null,
                      icon: const Icon(Icons.calendar_month),
                      label: const Text('Reservasi Jadwal (Booking 24/7)'),
                    ),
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
