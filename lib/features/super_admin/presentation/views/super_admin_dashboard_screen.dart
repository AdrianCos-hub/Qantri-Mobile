import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/presentation/widgets/empty_state_view.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/entities/pending_subscription_entity.dart';
import '../controllers/super_admin_controller.dart';

class SuperAdminDashboardScreen extends ConsumerStatefulWidget {
  const SuperAdminDashboardScreen({super.key});

  @override
  ConsumerState<SuperAdminDashboardScreen> createState() =>
      _SuperAdminDashboardScreenState();
}

class _SuperAdminDashboardScreenState
    extends ConsumerState<SuperAdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(authStateProvider);
    final isDemoMode = ref.watch(superAdminDemoModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Super Admin Panel Qantri'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(
              icon: Icon(Icons.pending_actions),
              text: 'Verifikasi Pembayaran',
            ),
            Tab(icon: Icon(Icons.storefront_outlined), text: 'Semua Langganan'),
          ],
        ),
        actions: [
          if (isDemoMode)
            TextButton.icon(
              onPressed: () =>
                  ref.read(superAdminDemoModeProvider.notifier).state = false,
              icon: const Icon(Icons.logout, size: 18, color: Colors.orange),
              label: const Text(
                'Keluar Demo',
                style: TextStyle(color: Colors.orange, fontSize: 12),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Segarkan Data',
            onPressed: () {
              ref.invalidate(superAdminSubscriptionsProvider);
            },
          ),
          IconButton(
            icon: const Icon(Icons.home_outlined),
            tooltip: 'Kembali ke Beranda',
            onPressed: () => context.go('/'),
          ),
        ],
      ),
      body: userAsync.when(
        loading: () => isDemoMode
            ? _buildAuthorizedContent(isDemoMode: true)
            : const Center(child: CircularProgressIndicator()),
        error: (err, _) => isDemoMode
            ? _buildAuthorizedContent(isDemoMode: true)
            : ErrorStateView(
                message: 'Gagal memverifikasi hak akses pengguna: $err',
                onRetry: () => ref.refresh(authStateProvider),
              ),
        data: (user) {
          // Pengecekan otorisasi Role Super Admin atau Mode Simulasi Preview
          final isSuperAdmin = (user?.isSuperAdmin ?? false) || isDemoMode;

          if (!isSuperAdmin) {
            return _buildUnauthorizedView(context);
          }

          return _buildAuthorizedContent(
            isDemoMode: isDemoMode && !(user?.isSuperAdmin ?? false),
          );
        },
      ),
    );
  }

  Widget _buildAuthorizedContent({required bool isDemoMode}) {
    return Column(
      children: [
        if (isDemoMode)
          Container(
            width: double.infinity,
            color: Colors.amber.shade50,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.science_outlined,
                  size: 18,
                  color: Colors.amber.shade900,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mode Simulasi Super Admin Aktif — Anda dapat menguji Approve / Reject bukti transfer QRIS.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.amber.shade900,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [
              _SubscriptionListView(statusFilter: 'pending_approval'),
              _SubscriptionListView(statusFilter: null),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUnauthorizedView(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withAlpha(60),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.admin_panel_settings_outlined,
                size: 54,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Akses Dibatasi (Super Admin Only)',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Halaman ini khusus diperuntukkan bagi pemilik platform Qantri untuk memvalidasi pembayaran manual QRIS dan mengelola tenant.\n\n'
              'Untuk kebutuhan pengujian, Anda dapat masuk menggunakan akun dengan role superadmin atau mengaktifkan mode simulasi di bawah.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  ref.read(superAdminDemoModeProvider.notifier).state = true;
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.play_circle_outline),
                label: const Text('Masuk Mode Demo / Simulasi Super Admin'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => context.go('/'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.home_outlined),
                label: const Text('Kembali ke Beranda'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubscriptionListView extends ConsumerWidget {
  final String? statusFilter;

  const _SubscriptionListView({this.statusFilter});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscriptionsAsync = ref.watch(
      superAdminSubscriptionsProvider(statusFilter),
    );
    final actionState = ref.watch(superAdminActionProvider);

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(superAdminSubscriptionsProvider(statusFilter));
          },
          child: subscriptionsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => ErrorStateView(
              message: err.toString(),
              onRetry: () =>
                  ref.refresh(superAdminSubscriptionsProvider(statusFilter)),
            ),
            data: (list) {
              if (list.isEmpty) {
                return EmptyStateView(
                  icon: statusFilter == 'pending_approval'
                      ? Icons.check_circle_outline
                      : Icons.inventory_2_outlined,
                  title: statusFilter == 'pending_approval'
                      ? 'Tidak Ada Pembayaran Menunggu'
                      : 'Belum Ada Langganan',
                  description: statusFilter == 'pending_approval'
                      ? 'Semua bukti pembayaran QRIS telah diverifikasi atau belum ada permintaan upgrade baru.'
                      : 'Data langganan tenant belum tersedia di database.',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 14),
                itemBuilder: (ctx, idx) {
                  return _SubscriptionCard(subscription: list[idx]);
                },
              );
            },
          ),
        ),
        if (actionState.isLoading)
          Container(
            color: Colors.black38,
            child: const Center(
              child: Card(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(width: 16),
                      Text('Memproses permintaan...'),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SubscriptionCard extends ConsumerWidget {
  final PendingSubscriptionEntity subscription;

  const _SubscriptionCard({required this.subscription});

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return Colors.green;
      case 'pending_approval':
        return Colors.orange;
      case 'trial':
        return Colors.blue;
      case 'expired':
      default:
        return Colors.red;
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusColor = _getStatusColor(subscription.status);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: subscription.status == 'pending_approval'
              ? Colors.orange.shade300
              : AppColors.border,
          width: subscription.status == 'pending_approval' ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Tenant Name & Status Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        subscription.tenantName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (subscription.tenantSlug != null)
                        Text(
                          'qantri.app/toko/${subscription.tenantSlug}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.primary,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor, width: 1),
                  ),
                  child: Text(
                    subscription.status.toUpperCase().replaceAll('_', ' '),
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // Detail Paket & Kontak
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem(
                    'Paket Dipilih',
                    '${subscription.planName} (Rp ${subscription.planPrice.toStringAsFixed(0)})',
                    Icons.workspace_premium_outlined,
                  ),
                ),
                Expanded(
                  child: _buildInfoItem(
                    'Masa Aktif',
                    '${_formatDate(subscription.startsAt)} - ${_formatDate(subscription.endsAt)}',
                    Icons.calendar_today_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (subscription.tenantEmail != null ||
                subscription.tenantPhone != null) ...[
              _buildInfoItem(
                'Kontak Pemilik',
                '${subscription.tenantEmail ?? '-'} | ${subscription.tenantPhone ?? '-'}',
                Icons.contact_mail_outlined,
              ),
              const SizedBox(height: 12),
            ],

            // Preview Bukti Transfer QRIS Statis
            if (subscription.paymentProofUrl != null &&
                subscription.paymentProofUrl!.isNotEmpty) ...[
              const Text(
                'Bukti Transfer Manual (QRIS/Bank):',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => _showProofDialog(context, subscription),
                child: Container(
                  height: 120,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: subscription.paymentProofUrl!.startsWith('demo://')
                        ? _DemoReceiptPreview(
                            subscription: subscription,
                            compact: true,
                          )
                        : Image.network(
                            subscription.paymentProofUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.broken_image_outlined,
                                        color: Colors.grey,
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Format gambar bukti bayar (Klik untuk perbesar)',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Action Buttons for Approval/Rejection
            if (subscription.status == 'pending_approval') ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                      onPressed: () => _confirmReject(context, ref),
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Tolak'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => _confirmApprove(context, ref),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Approve & Aktifkan'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem(String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showProofDialog(BuildContext context, PendingSubscriptionEntity sub) {
    final url = sub.paymentProofUrl ?? '';
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Bukti Pembayaran QRIS',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: url.startsWith('demo://')
                    ? _DemoReceiptPreview(subscription: sub, compact: false)
                    : Image.network(
                        url,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const Padding(
                              padding: EdgeInsets.all(32.0),
                              child: Text(
                                'Bukti transfer tersimpan dalam bucket storage.',
                              ),
                            ),
                      ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tutup Preview'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmApprove(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Persetujuan'),
        content: Text(
          'Aktifkan paket ${subscription.planName} untuk merchant "${subscription.tenantName}"?\n\n'
          'Masa aktif paket akan diperpanjang selama 30 hari ke depan dan status akan menjadi Aktif.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref
                  .read(superAdminActionProvider.notifier)
                  .approve(
                    subscriptionId: subscription.id,
                    tenantId: subscription.tenantId,
                  );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Paket ${subscription.tenantName} berhasil diaktifkan!',
                    ),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text('Ya, Approve'),
          ),
        ],
      ),
    );
  }

  void _confirmReject(BuildContext context, WidgetRef ref) {
    final reasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tolak Pembayaran'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Berikan alasan penolakan bukti pembayaran untuk merchant:',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                hintText: 'Contoh: Nominal transfer tidak sesuai / bukti buram',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref
                  .read(superAdminActionProvider.notifier)
                  .reject(
                    subscriptionId: subscription.id,
                    tenantId: subscription.tenantId,
                    reason: reasonController.text.trim(),
                  );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Pembayaran berhasil ditolak.'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('Tolak Pembayaran'),
          ),
        ],
      ),
    );
  }
}

class _DemoReceiptPreview extends StatelessWidget {
  final PendingSubscriptionEntity subscription;
  final bool compact;

  const _DemoReceiptPreview({
    required this.subscription,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Container(
        color: Colors.green.shade50,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Icon(
                Icons.receipt_long,
                color: Colors.green.shade700,
                size: 32,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'BUKTI TRANSFER QRIS STATIS',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.green,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Nominal: Rp ${subscription.planPrice.toStringAsFixed(0)} (${subscription.planName})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Text(
                    'Klik untuk memperbesar struk pembayaran',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.zoom_in, color: Colors.green),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.green.shade200, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 42),
          const SizedBox(height: 8),
          const Text(
            'PEMBAYARAN QRIS BERHASIL',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Colors.green,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Rp ${subscription.planPrice.toStringAsFixed(0)}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          const Divider(height: 24),
          _receiptRow('Merchant Pengirim', subscription.tenantName),
          _receiptRow(
            'Paket Langganan',
            'Paket ${subscription.planName} (30 Hari)',
          ),
          _receiptRow('Penerima', 'PT Qantri Indonesia (QRIS Statis)'),
          _receiptRow('NMID', 'ID1020039281928'),
          _receiptRow(
            'Catatan',
            subscription.notes ?? 'Pembayaran manual QRIS',
          ),
        ],
      ),
    );
  }

  Widget _receiptRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            k,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
