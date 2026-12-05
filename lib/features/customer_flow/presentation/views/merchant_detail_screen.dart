import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qantri/core/presentation/widgets/empty_state_view.dart';
import 'package:qantri/core/presentation/widgets/error_state_view.dart';
import 'package:qantri/core/theme/app_colors.dart';
import 'package:qantri/features/auth_customer/presentation/controllers/customer_auth_controller.dart';
import 'package:qantri/features/customer_flow/domain/entities/tenant_entity.dart';
import 'package:qantri/features/customer_flow/presentation/controllers/live_queue_controller.dart';
import 'package:qantri/features/subscription/presentation/controllers/subscription_controller.dart';

class MerchantDetailScreen extends ConsumerStatefulWidget {
  final String slug;

  const MerchantDetailScreen({super.key, required this.slug});

  @override
  ConsumerState<MerchantDetailScreen> createState() => _MerchantDetailScreenState();
}

class _MerchantDetailScreenState extends ConsumerState<MerchantDetailScreen> {
  ServiceEntity? _selectedService;
  bool _isSubmitting = false;

  @override
  Widget build(BuildContext context) {
    final tenantAsync = ref.watch(tenantBySlugProvider(widget.slug));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Qantri'),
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
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Pindai Merchant Lain',
            onPressed: () => context.push('/scan'),
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Akun Pelanggan',
            onPressed: () {
              final authUser = ref.read(customerAuthProvider).value;
              if (authUser == null) {
                context.push('/login?redirect=/toko/${widget.slug}');
              } else {
                _showProfileDialog(context, ref);
              }
            },
          ),
        ],
      ),
      body: tenantAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => ErrorStateView(
          message: 'Toko "${widget.slug}" tidak dapat dimuat: $err',
          onRetry: () => ref.refresh(tenantBySlugProvider(widget.slug)),
        ),
        data: (tenant) {
          if (tenant == null) {
            return EmptyStateView(
              icon: Icons.store_mall_directory_outlined,
              title: 'Toko Tidak Ditemukan',
              description: 'Toko dengan tautan "${widget.slug}" tidak terdaftar atau belum aktif.',
              actionLabel: 'Pindai QR Toko Lain',
              onAction: () => context.push('/scan'),
            );
          }

          final todayHour = tenant.todayOperatingHour;
          final isOpen = tenant.isOpenForLiveQueue;
          final activeQueueAsync = ref.watch(userActiveQueueProvider(tenant.id));

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(tenantBySlugProvider(widget.slug));
              ref.invalidate(userActiveQueueProvider(tenant.id));
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Merchant Header & Profile Card
                  _MerchantHeaderCard(
                    tenant: tenant,
                    isOpen: isOpen,
                    todayHour: todayHour,
                  ),
                  const SizedBox(height: 16),

                  // 2. Banner Antrean Aktif (Jika user sudah memiliki tiket hari ini)
                  activeQueueAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (activeTicket) {
                      if (activeTicket == null) return const SizedBox.shrink();
                      return _ActiveTicketBanner(
                        ticket: activeTicket,
                        onTap: () => context.push('/ticket/${activeTicket.id}'),
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // 3. Katalog Pilihan Layanan
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pilihan Layanan',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      if (_selectedService != null)
                        TextButton(
                          onPressed: () => setState(() => _selectedService = null),
                          child: const Text('Batal Pilih', style: TextStyle(fontSize: 12)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (tenant.services.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Belum ada layanan yang didaftarkan oleh toko ini.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  else
                    ...tenant.services.map((service) {
                      final isSelected = _selectedService?.id == service.id;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        elevation: isSelected ? 2 : 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isSelected ? AppColors.primary : AppColors.border,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _selectedService = isSelected ? null : service;
                            });
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.check_circle
                                      : Icons.radio_button_unchecked,
                                  color: isSelected ? AppColors.primary : Colors.grey,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        service.name,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                          color: isSelected
                                              ? AppColors.primaryDark
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Estimasi durasi: ${service.durationMinutes} menit',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  'Rp ${service.price.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),

                  const SizedBox(height: 28),

                  // 4. Tombol Aksi Utama: Ambil Antrean Hari Ini
                  ElevatedButton.icon(
                    onPressed: (!isOpen || _isSubmitting)
                        ? null
                        : () => _handleTakeLiveQueue(context, ref, tenant),
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.confirmation_number_outlined),
                    label: Text(
                      isOpen ? 'Ambil Antrean Hari Ini' : 'Antrean Live Tutup',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),

                  if (!isOpen) ...[
                    const SizedBox(height: 6),
                    Text(
                      todayHour == null
                          ? 'Toko tidak memiliki jadwal buka hari ini.'
                          : 'Toko buka pukul ${todayHour.openTime.substring(0, 5)} - ${todayHour.closeTime.substring(0, 5)} (Cutoff: ${todayHour.cutoffTime.substring(0, 5)}).',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: AppColors.statusSkipped),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // 5. Tombol Aksi Reservasi Jadwal (Booking 24/7)
                  OutlinedButton.icon(
                    onPressed: () => _showBookingModal(context, ref, tenant),
                    icon: const Icon(Icons.event_available_outlined),
                    label: const Text('Reservasi Jadwal (Booking 24/7)'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _handleTakeLiveQueue(
    BuildContext context,
    WidgetRef ref,
    TenantEntity tenant,
  ) async {
    // 0. Subscription Gatekeeper Check
    final gatekeeper = ref.read(subscriptionGatekeeperProvider(tenant.id));
    if (!gatekeeper.canTakeQueue) {
      if (context.mounted) {
        SubscriptionGatekeeper.showUpgradeDialog(context, tenant.id);
      }
      return;
    }

    final user = ref.read(customerAuthProvider).value;

    // 1. Mandatory Customer Login check
    if (user == null) {
      final shouldLogin = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Login Diperlukan'),
          content: const Text(
            'Untuk mengambil nomor antrean live dan memantau posisi giliran secara realtime, Anda wajib masuk terlebih dahulu.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Masuk Sekarang'),
            ),
          ],
        ),
      );

      if (shouldLogin == true && context.mounted) {
        context.push('/login?redirect=/toko/${widget.slug}');
      }
      return;
    }

    // 2. Anti-Spam Check: 1 Akun = 1 Antrean Aktif
    final hasActiveQueue = await ref
        .read(customerAuthProvider.notifier)
        .hasActiveQueueInTenant(tenant.id);

    if (hasActiveQueue) {
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Antrean Aktif Ditemukan'),
            content: const Text(
              'Anda sudah memiliki antrean aktif pada toko ini hari ini. Sesuai aturan sistem, 1 akun hanya diperbolehkan memiliki 1 antrean aktif.',
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Mengerti'),
              ),
            ],
          ),
        );
      }
      return;
    }

    // 3. Eksekusi pengambilan antrean
    setState(() => _isSubmitting = true);
    try {
      final ticket = await ref.read(userActiveQueueProvider(tenant.id).notifier).takeQueue(
            customerName: user.fullName.isNotEmpty ? user.fullName : (user.email.split('@').first),
            customerPhone: user.phone ?? '-',
            serviceId: _selectedService?.id,
          );

      if (ticket != null && context.mounted) {
        context.push('/ticket/${ticket.id}');
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showBookingModal(BuildContext context, WidgetRef ref, TenantEntity tenant) {
    final gatekeeper = ref.read(subscriptionGatekeeperProvider(tenant.id));
    if (!gatekeeper.canBookFutureSchedule) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Fitur Booking Tidak Tersedia'),
          content: const Text(
            'Layanan Reservasi Jadwal (Booking) memerlukan Paket Standard atau Premium. '
            'Silakan hubungi pemilik toko atau upgrade paket.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
      return;
    }

    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    TimeOfDay selectedTime = const TimeOfDay(hour: 10, minute: 0);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              top: 24,
              left: 24,
              right: 24,
              bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Reservasi Jadwal (24/7)',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(modalCtx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Reservasi antrean untuk tanggal dan jam di masa mendatang. Layanan booking dapat diakses kapan saja meskipun toko sedang tutup.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const Divider(height: 24),

                // Pilih Tanggal
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today, color: AppColors.primary),
                  title: const Text('Pilih Tanggal Reservasi'),
                  subtitle: Text(
                    '${selectedDate.day}-${selectedDate.month}-${selectedDate.year}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: modalCtx,
                      initialDate: selectedDate,
                      firstDate: DateTime.now().add(const Duration(days: 1)),
                      lastDate: DateTime.now().add(const Duration(days: 30)),
                    );
                    if (picked != null) {
                      setModalState(() => selectedDate = picked);
                    }
                  },
                ),
                const Divider(),

                // Pilih Jam
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.access_time, color: AppColors.primary),
                  title: const Text('Pilih Jam Kedatangan'),
                  subtitle: Text(
                    '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: modalCtx,
                      initialTime: selectedTime,
                    );
                    if (picked != null) {
                      setModalState(() => selectedTime = picked);
                    }
                  },
                ),
                const SizedBox(height: 20),

                ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(modalCtx);
                    final user = ref.read(customerAuthProvider).value;
                    if (user == null) {
                      context.push('/login?redirect=/toko/${widget.slug}');
                      return;
                    }

                    final bookingDateTime = DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                      selectedTime.hour,
                      selectedTime.minute,
                    );

                    try {
                      final ticket = await ref
                          .read(userActiveQueueProvider(tenant.id).notifier)
                          .bookQueue(
                            customerName: user.fullName.isNotEmpty
                                ? user.fullName
                                : (user.email.split('@').first),
                            customerPhone: user.phone ?? '-',
                            bookingTime: bookingDateTime,
                            serviceId: _selectedService?.id,
                          );

                      if (ticket != null && context.mounted) {
                        context.push('/ticket/${ticket.id}');
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Gagal booking: $e')),
                        );
                      }
                    }
                  },
                  child: const Text('Konfirmasi Reservasi'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showProfileDialog(BuildContext context, WidgetRef ref) {
    final user = ref.read(customerAuthProvider).value;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Akun Pelanggan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nama: ${user?.fullName ?? '-'}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Email: ${user?.email ?? '-'}'),
            const SizedBox(height: 4),
            Text('Peran: ${user?.role.toUpperCase() ?? '-'}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(customerAuthProvider.notifier).signOut();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }
}

class _MerchantHeaderCard extends StatelessWidget {
  final TenantEntity tenant;
  final bool isOpen;
  final OperatingHourEntity? todayHour;

  const _MerchantHeaderCard({
    required this.tenant,
    required this.isOpen,
    required this.todayHour,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: AppColors.primaryLight,
                  backgroundImage:
                      tenant.logoUrl != null ? NetworkImage(tenant.logoUrl!) : null,
                  child: tenant.logoUrl == null
                      ? const Icon(Icons.storefront, size: 36, color: AppColors.primary)
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tenant.name,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight.withAlpha(60),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tenant.businessType.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (tenant.phone != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          tenant.phone!,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      isOpen ? Icons.check_circle : Icons.access_time_filled,
                      size: 16,
                      color: isOpen ? Colors.green : Colors.red,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isOpen ? 'Buka Sekarang' : 'Sedang Tutup',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isOpen ? Colors.green : Colors.red,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                if (todayHour != null)
                  Text(
                    '${todayHour!.openTime.substring(0, 5)} - ${todayHour!.closeTime.substring(0, 5)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
              ],
            ),
            if (todayHour != null) ...[
              const SizedBox(height: 4),
              Text(
                'Batas akhir antrean live (Cutoff): ${todayHour!.cutoffTime.substring(0, 5)}',
                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActiveTicketBanner extends StatelessWidget {
  final dynamic ticket;
  final VoidCallback onTap;

  const _ActiveTicketBanner({required this.ticket, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.primaryLight.withAlpha(90),
          border: Border.all(color: AppColors.primary, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.confirmation_number, color: AppColors.primary, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Antrean Aktif Anda di Toko Ini',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Nomor: #${ticket.formattedQueueNumber} • Status: ${ticket.status.toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Text(
              'Lihat Tiket',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_forward_ios, size: 12, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}
