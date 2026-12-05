import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/live_queue_controller.dart';
import '../../domain/entities/tenant_entity.dart';

class MerchantHomeScreen extends ConsumerStatefulWidget {
  final String slug;

  const MerchantHomeScreen({super.key, required this.slug});

  @override
  ConsumerState<MerchantHomeScreen> createState() => _MerchantHomeScreenState();
}

class _MerchantHomeScreenState extends ConsumerState<MerchantHomeScreen> {
  ServiceEntity? _selectedService;

  @override
  Widget build(BuildContext context) {
    final tenantAsync = ref.watch(tenantBySlugProvider(widget.slug));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Qantri'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan Merchant Lain',
            onPressed: () => context.push('/scan'),
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Akun',
            onPressed: () {
              final authUser = ref.read(authStateProvider).value;
              if (authUser == null) {
                context.push('/login');
              } else {
                _showProfileDialog(context, ref);
              }
            },
          ),
        ],
      ),
      body: tenantAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.store_mall_directory_outlined, size: 64, color: Colors.grey),
                const SizedBox(height: 16),
                Text('Merchant "${widget.slug}" tidak ditemukan.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => ref.refresh(tenantBySlugProvider(widget.slug)),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
        data: (tenant) {
          if (tenant == null) {
            return const Center(child: Text('Tenant tidak aktif atau tidak ditemukan.'));
          }

          final todayHour = tenant.todayOperatingHour;
          final isOpen = tenant.isOpenForLiveQueue;
          final activeQueueState = ref.watch(userActiveQueueProvider(tenant.id));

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
                  // Banner Header Merchant
                  _MerchantHeader(tenant: tenant, isOpen: isOpen, todayHour: todayHour),
                  const SizedBox(height: 20),

                  // Active Ticket Banner jika user sudah punya antrean aktif
                  activeQueueState.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (ticket) {
                      if (ticket == null) return const SizedBox.shrink();
                      return _ActiveTicketBanner(
                        ticket: ticket,
                        onTap: () => context.push('/ticket/${ticket.id}'),
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  // Katalog Layanan
                  const Text(
                    'Pilihan Layanan',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  if (tenant.services.isEmpty)
                    const Text('Belum ada layanan yang ditambahkan.',
                        style: TextStyle(color: AppColors.textSecondary))
                  else
                    ...tenant.services.map((service) {
                      final isSelected = _selectedService?.id == service.id;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isSelected ? AppColors.primary : AppColors.border,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: ListTile(
                          title: Text(service.name,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('Estimasi: ${service.durationMinutes} menit'),
                          trailing: Text(
                            'Rp ${service.price.toStringAsFixed(0)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                                fontSize: 15),
                          ),
                          selected: isSelected,
                          onTap: () {
                            setState(() {
                              _selectedService = service;
                            });
                          },
                        ),
                      );
                    }),

                  const SizedBox(height: 28),

                  // Tombol Aksi Utama
                  ElevatedButton.icon(
                    onPressed: !isOpen
                        ? null
                        : () => _handleTakeQueue(context, ref, tenant),
                    icon: const Icon(Icons.confirmation_number_outlined),
                    label: Text(
                      isOpen ? 'Ambil Antrean Hari Ini' : 'Antrean Live Tutup',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _showBookingModal(context, tenant),
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Reservasi Jadwal (24/7)'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _handleTakeQueue(BuildContext context, WidgetRef ref, TenantEntity tenant) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) {
      final shouldLogin = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Login Diperlukan'),
          content: const Text(
            'Untuk mencegah spam dan memantau tiket antrean Anda secara realtime, silakan masuk dengan akun Anda terlebih dahulu.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Masuk'),
            ),
          ],
        ),
      );

      if (shouldLogin == true && context.mounted) {
        context.push('/login');
      }
      return;
    }

    try {
      final ticket = await ref.read(userActiveQueueProvider(tenant.id).notifier).takeQueue(
            customerName: user.fullName.isNotEmpty ? user.fullName : 'Pelanggan',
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
            content: Text(e.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showBookingModal(BuildContext context, TenantEntity tenant) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Reservasi Jadwal (Booking)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Mode booking tersedia 24/7 untuk reservasi tanggal dan jam di masa mendatang.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(Icons.date_range, color: AppColors.primary),
              title: const Text('Pilih Tanggal & Jam Reservasi'),
              subtitle: const Text('Fitur booking Sprint 2 akan hadir segera.'),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.border),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      ),
    );
  }

  void _showProfileDialog(BuildContext context, WidgetRef ref) {
    final user = ref.read(authStateProvider).value;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Profil Anda'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nama: ${user?.fullName ?? '-'}'),
            Text('Email: ${user?.email ?? '-'}'),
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
              await ref.read(authControllerProvider.notifier).signOut();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }
}

class _MerchantHeader extends StatelessWidget {
  final TenantEntity tenant;
  final bool isOpen;
  final OperatingHourEntity? todayHour;

  const _MerchantHeader({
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
                  child: const Icon(Icons.storefront, size: 36, color: AppColors.primary),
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
                      Text(
                        tenant.businessType.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (tenant.phone != null)
                        Text(
                          tenant.phone!,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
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
                      size: 18,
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.primaryLight.withAlpha(80),
          border: Border.all(color: AppColors.primary),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.confirmation_number, color: AppColors.primary, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Anda Memiliki Antrean Aktif Hari Ini!',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  Text(
                    'Nomor: ${ticket.formattedQueueNumber} • Status: ${ticket.status.toUpperCase()}',
                    style: const TextStyle(fontSize: 12, color: AppColors.primaryDark),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}
