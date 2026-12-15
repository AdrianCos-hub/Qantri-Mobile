import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/presentation/widgets/empty_state_view.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../subscription/domain/entities/subscription_plan_entity.dart';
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
  late final TabController _tabController;
  final TextEditingController _tenantSearchCtrl = TextEditingController();
  final ScrollController _tab1ScrollCtrl = ScrollController();
  final ScrollController _tab2ScrollCtrl = ScrollController();
  final ScrollController _tab3ScrollCtrl = ScrollController();
  String _tenantSearchQuery = '';
  String _tenantStatusFilter = 'Semua';
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tenantSearchCtrl.addListener(() {
      if (mounted) {
        setState(() {
          _tenantSearchQuery = _tenantSearchCtrl.text.trim().toLowerCase();
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _tenantSearchCtrl.dispose();
    _tab1ScrollCtrl.dispose();
    _tab2ScrollCtrl.dispose();
    _tab3ScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    await ref.read(authControllerProvider.notifier).signOut();
    if (mounted) {
      context.go('/');
    }
  }

  Widget _buildNetworkOrDataImage(String url, {BoxFit fit = BoxFit.contain}) {
    if (url.startsWith('data:image')) {
      final commaIdx = url.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes = base64Decode(url.substring(commaIdx + 1));
          return Image.memory(bytes, fit: fit);
        } catch (_) {
          return const Center(child: Text('Format gambar tidak valid.'));
        }
      }
    }
    return Image.network(
      url,
      fit: fit,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primaryMaroon),
        );
      },
      errorBuilder: (_, _, _) => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text(
            'Gagal memuat gambar dari penyimpanan.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  void _inspectProof(PendingSubscriptionEntity sub) {
    final proofUrl = sub.paymentProofUrl;
    if (proofUrl == null || proofUrl.isEmpty) {
      NotificationService.instance.showWarning(
        context,
        'Merchant belum mengunggah gambar bukti transfer.',
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                decoration: const BoxDecoration(
                  color: AppColors.primaryMaroon,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long, color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bukti Transfer — ${sub.tenantName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            '${sub.planName} • ${DateFormatter.formatRupiah(sub.planPrice)}',
                            style: const TextStyle(
                              color: AppColors.softGold,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  width: double.infinity,
                  color: const Color(0xFF141414),
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.5,
                    child: Center(
                      child: _buildNetworkOrDataImage(proofUrl),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Cubit / geser gambar untuk memperbesar',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Tutup'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _approve(PendingSubscriptionEntity sub) async {
    try {
      await ref
          .read(superAdminActionControllerProvider.notifier)
          .approveSubscription(sub.id);
      if (!mounted) return;
      NotificationService.instance.showSuccess(
        context,
        'Langganan ${sub.planName} untuk ${sub.tenantName} aktif 30 hari & kuota direset.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    }
  }

  Future<void> _reject(PendingSubscriptionEntity sub) async {
    final formKey = GlobalKey<FormState>();
    final reasonCtrl = TextEditingController();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Tolak Pembayaran — ${sub.tenantName}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: reasonCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Alasan Penolakan *',
              hintText:
                  'Contoh: Nominal transfer tidak sesuai atau foto bukti buram',
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'Alasan penolakan wajib diisi';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Tolak Pembayaran'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await ref
          .read(superAdminActionControllerProvider.notifier)
          .rejectSubscription(
            subscriptionId: sub.id,
            reason: reasonCtrl.text,
          );
      if (!mounted) return;
      NotificationService.instance.showWarning(
        context,
        'Pengajuan ${sub.tenantName} ditolak beserta catatan alasan.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    }
  }

  Future<void> _extendTenant30Days(TenantOverviewEntity tenant) async {
    try {
      await ref
          .read(superAdminActionControllerProvider.notifier)
          .extendSubscription30Days(
            tenantId: tenant.tenantId,
            subscriptionId: tenant.subscriptionId,
            currentEndsAt: tenant.endsAt,
          );
      if (!mounted) return;
      NotificationService.instance.showSuccess(
        context,
        'Masa aktif ${tenant.tenantName} diperpanjang +30 hari.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    }
  }

  Future<void> _toggleTenantActive(TenantOverviewEntity tenant) async {
    final targetActive = !tenant.isActive;
    try {
      await ref
          .read(superAdminActionControllerProvider.notifier)
          .toggleTenantActive(
            tenantId: tenant.tenantId,
            isActive: targetActive,
          );
      if (!mounted) return;
      NotificationService.instance.showSuccess(
        context,
        targetActive
            ? 'Akses toko ${tenant.tenantName} diaktifkan kembali.'
            : 'Akses toko ${tenant.tenantName} ditangguhkan sementara.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    }
  }

  Future<void> _editPlan(SubscriptionPlanEntity plan) async {
    final formKey = GlobalKey<FormState>();
    final priceCtrl = TextEditingController(
      text: plan.price.toInt().toString(),
    );
    final quotaCtrl = TextEditingController(
      text: plan.maxMonthlyQueues.toString(),
    );

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Edit Master Paket ${plan.name}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Harga Bulanan (Rp)',
                  prefixText: 'Rp ',
                ),
                validator: (val) {
                  final parsed = double.tryParse(val?.trim() ?? '');
                  if (parsed == null || parsed < 0) {
                    return 'Masukkan nominal harga valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: quotaCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Batas Kuota Antrean Bulanan',
                  helperText: 'Isi -1 untuk kuota Unlimited',
                ),
                validator: (val) {
                  final parsed = int.tryParse(val?.trim() ?? '');
                  if (parsed == null || parsed == 0 || parsed < -1) {
                    return 'Isi angka positif atau -1 (Unlimited)';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Simpan Paket'),
          ),
        ],
      ),
    );

    if (save != true || !mounted) return;

    try {
      await ref
          .read(superAdminActionControllerProvider.notifier)
          .updateSubscriptionPlan(
            planId: plan.id,
            price: double.parse(priceCtrl.text.trim()),
            maxMonthlyQueues: int.parse(quotaCtrl.text.trim()),
          );
      if (!mounted) return;
      NotificationService.instance.showSuccess(
        context,
        'Master paket ${plan.name} berhasil diperbarui.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    }
  }

  Future<void> _pickAndUploadOfficialQris() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1400,
      imageQuality: 90,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;

    try {
      await ref
          .read(superAdminActionControllerProvider.notifier)
          .uploadOfficialQrisImage(
            imageBytes: bytes,
            fileName: picked.name,
          );
      if (!mounted) return;
      NotificationService.instance.showSuccess(
        context,
        'QRIS Statis Resmi Qantri berhasil diperbarui untuk semua merchant.',
      );
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final currentUser = SupabaseService.instance.auth.currentUser;
    final user = authState.user;

    if (authState.isInitializing) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primaryMaroon),
        ),
      );
    }

    // 1. Proteksi Belum Login -> arahkan langsung ke layar Login
    if (currentUser == null || user == null) {
      if (!_redirectScheduled) {
        _redirectScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            context.go('/login?redirect=%2Fsuperadmin');
          }
        });
      }
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: AppColors.primaryMaroon),
                const SizedBox(height: 16),
                const Text('Mengarahkan ke halaman Login...'),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => context.go('/login?redirect=%2Fsuperadmin'),
                  child: const Text('Buka Halaman Login'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 2. Proteksi Role != 'superadmin' -> tampilkan Akses Ditolak rapi + Beranda + Logout
    if (user.role != UserRole.superadmin) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.primaryMaroon,
          foregroundColor: Colors.white,
          title: Row(
            children: [
              Image.asset(
                AppConstants.logoAssetPath,
                height: 28,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.shield_outlined,
                  color: AppColors.secondaryGold,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Super Admin Qantri',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: AppColors.secondaryGold.withValues(alpha: 0.45),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: AppColors.softMaroon,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.lock_person_outlined,
                          size: 40,
                          color: AppColors.primaryMaroon,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Akses Ditolak',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryMaroon,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Akun Anda (${user.email ?? user.displayName}) berstatus "${user.role.value}". Halaman ini khusus untuk Super Admin platform Qantri.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryMaroon,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => context.go('/'),
                          icon: const Icon(Icons.home_outlined),
                          label: const Text('Kembali ke Beranda'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error),
                          ),
                          onPressed: _signOut,
                          icon: const Icon(Icons.logout),
                          label: const Text('Logout'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final bundleAsync = ref.watch(superAdminDashboardProvider);
    final isProcessing = ref.watch(superAdminActionControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryMaroon,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 12,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(3),
                child: Image.asset(
                  AppConstants.logoAssetPath,
                  height: 26,
                  width: 26,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.storefront,
                    size: 20,
                    color: AppColors.primaryMaroon,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Super Admin Qantri',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'Kontrol Eksekutif & Verifikasi QRIS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.softGold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang Data',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(superAdminDashboardProvider),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: _signOut,
              icon: const Icon(
                Icons.logout,
                size: 18,
                color: AppColors.secondaryGold,
              ),
              label: const Text(
                'Logout',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: bundleAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primaryMaroon),
          ),
          error: (err, _) => ErrorStateView(
            message: err.toString(),
            onRetry: () => ref.invalidate(superAdminDashboardProvider),
          ),
          data: (bundle) {
            return Stack(
              children: [
                Column(
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.primaryMaroon,
                            AppColors.primaryMaroonDark,
                          ],
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1000),
                          child: _KpiSummaryGrid(kpi: bundle.kpi),
                        ),
                      ),
                    ),
                    Material(
                      color: AppColors.surface,
                      child: Container(
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: AppColors.border),
                          ),
                        ),
                        child: TabBar(
                          controller: _tabController,
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          labelColor: AppColors.primaryMaroon,
                          unselectedLabelColor: AppColors.textSecondary,
                          indicatorColor: AppColors.primaryMaroon,
                          indicatorWeight: 3,
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                          tabs: [
                            Tab(
                              text:
                                  'Verifikasi QRIS (${bundle.pendingVerifications.length})',
                            ),
                            Tab(
                              text: 'Semua Tenant (${bundle.tenants.length})',
                            ),
                            const Tab(text: 'Master Paket & QRIS'),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _PendingVerificationTab(
                            scrollController: _tab1ScrollCtrl,
                            items: bundle.pendingVerifications,
                            processing: isProcessing,
                            onRefresh: () async =>
                                ref.invalidate(superAdminDashboardProvider),
                            onInspectProof: _inspectProof,
                            onApprove: _approve,
                            onReject: _reject,
                          ),
                          _TenantsManagementTab(
                            scrollController: _tab2ScrollCtrl,
                            tenants: bundle.tenants,
                            searchController: _tenantSearchCtrl,
                            searchQuery: _tenantSearchQuery,
                            statusFilter: _tenantStatusFilter,
                            processing: isProcessing,
                            onStatusFilterChanged: (status) =>
                                setState(() => _tenantStatusFilter = status),
                            onRefresh: () async =>
                                ref.invalidate(superAdminDashboardProvider),
                            onExtend30Days: _extendTenant30Days,
                            onToggleActive: _toggleTenantActive,
                          ),
                          _MasterPlansAndQrisTab(
                            scrollController: _tab3ScrollCtrl,
                            plans: bundle.plans,
                            platformSettings: bundle.platformSettings,
                            processing: isProcessing,
                            onRefresh: () async =>
                                ref.invalidate(superAdminDashboardProvider),
                            onEditPlan: _editPlan,
                            onUploadQris: _pickAndUploadOfficialQris,
                            imageBuilder: _buildNetworkOrDataImage,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (isProcessing)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      color: AppColors.secondaryGold,
                      backgroundColor: AppColors.primaryMaroonDark,
                      minHeight: 3,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _KpiSummaryGrid extends StatelessWidget {
  final SuperAdminKpiSummary kpi;

  const _KpiSummaryGrid({required this.kpi});

  @override
  Widget build(BuildContext context) {
    final cards = [
      _KpiCard(
        title: 'Total Merchant',
        value: '${kpi.totalMerchants}',
        icon: Icons.store_mall_directory_outlined,
        accent: AppColors.secondaryGold,
      ),
      _KpiCard(
        title: 'Langganan Aktif',
        value: '${kpi.activeSubscriptions}',
        icon: Icons.verified_outlined,
        accent: const Color(0xFF4ADE80),
      ),
      _KpiCard(
        title: 'Menunggu Verifikasi',
        value: '${kpi.pendingVerifications}',
        icon: Icons.hourglass_top_rounded,
        accent: const Color(0xFFFBBF24),
      ),
      _KpiCard(
        title: 'Estimasi Pendapatan',
        value: DateFormatter.formatRupiah(kpi.estimatedVerifiedRevenue),
        icon: Icons.payments_outlined,
        accent: AppColors.secondaryGold,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 680;
        if (isTablet) {
          return Row(
            children: cards
                .map(
                  (c) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: c,
                    ),
                  ),
                )
                .toList(),
          );
        }

        return Column(
          children: [
            Row(
              children: [
                Expanded(child: cards[0]),
                const SizedBox(width: 10),
                Expanded(child: cards[1]),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: cards[2]),
                const SizedBox(width: 10),
                Expanded(child: cards[3]),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color accent;

  const _KpiCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.secondaryGold.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.softGold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingVerificationTab extends StatelessWidget {
  final ScrollController scrollController;
  final List<PendingSubscriptionEntity> items;
  final bool processing;
  final Future<void> Function() onRefresh;
  final void Function(PendingSubscriptionEntity) onInspectProof;
  final void Function(PendingSubscriptionEntity) onApprove;
  final void Function(PendingSubscriptionEntity) onReject;

  const _PendingVerificationTab({
    required this.scrollController,
    required this.items,
    required this.processing,
    required this.onRefresh,
    required this.onInspectProof,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primaryMaroon,
        onRefresh: onRefresh,
        child: ListView(
          controller: scrollController,
          primary: false,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: const [
            SizedBox(height: 40),
            EmptyStateView(
              icon: Icons.verified_user_outlined,
              title: 'Tidak Ada Pengajuan Pending',
              subtitle:
                  'Semua pengajuan verifikasi pembayaran QRIS merchant sudah diproses.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primaryMaroon,
      onRefresh: onRefresh,
      child: ListView.separated(
        controller: scrollController,
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final sub = items[index];
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: AppColors.secondaryGold.withValues(alpha: 0.45),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sub.tenantName,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${AppConstants.deepLinkDomain}/toko/${sub.tenantSlug}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.primaryMaroon,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.softWarning,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'PENDING VERIFICATION',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          Text(
                            'Paket: ${sub.planName}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Nominal: ${DateFormatter.formatRupiah(sub.planPrice)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryMaroon,
                            ),
                          ),
                          Text(
                            'Diajukan: ${DateFormatter.formatDateTimeId(sub.submittedAt)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primaryMaroon,
                              side: const BorderSide(
                                color: AppColors.primaryMaroon,
                              ),
                            ),
                            onPressed: () => onInspectProof(sub),
                            icon: const Icon(Icons.zoom_in, size: 18),
                            label: const Text('Lihat Bukti Transfer'),
                          ),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: processing ? null : () => onApprove(sub),
                            icon: const Icon(Icons.check_circle, size: 18),
                            label: const Text('Setujui (Approve)'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: const BorderSide(color: AppColors.error),
                            ),
                            onPressed: processing ? null : () => onReject(sub),
                            icon: const Icon(Icons.cancel_outlined, size: 18),
                            label: const Text('Tolak (Reject)'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TenantsManagementTab extends StatelessWidget {
  final ScrollController scrollController;
  final List<TenantOverviewEntity> tenants;
  final TextEditingController searchController;
  final String searchQuery;
  final String statusFilter;
  final bool processing;
  final ValueChanged<String> onStatusFilterChanged;
  final Future<void> Function() onRefresh;
  final void Function(TenantOverviewEntity) onExtend30Days;
  final void Function(TenantOverviewEntity) onToggleActive;

  const _TenantsManagementTab({
    required this.scrollController,
    required this.tenants,
    required this.searchController,
    required this.searchQuery,
    required this.statusFilter,
    required this.processing,
    required this.onStatusFilterChanged,
    required this.onRefresh,
    required this.onExtend30Days,
    required this.onToggleActive,
  });

  @override
  Widget build(BuildContext context) {
    final filtered = tenants.where((t) {
      final matchesSearch = searchQuery.isEmpty ||
          t.tenantName.toLowerCase().contains(searchQuery) ||
          t.tenantSlug.toLowerCase().contains(searchQuery);
      if (!matchesSearch) return false;

      switch (statusFilter) {
        case 'Aktif':
          return t.subscriptionStatus == 'active' && !t.isExpired;
        case 'Trial':
          return t.subscriptionStatus == 'trial' && !t.isExpired;
        case 'Expired':
          return t.isExpired;
        default:
          return true;
      }
    }).toList();

    return RefreshIndicator(
      color: AppColors.primaryMaroon,
      onRefresh: onRefresh,
      child: ListView(
        controller: scrollController,
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: searchController,
                    decoration: InputDecoration(
                      hintText: 'Cari nama toko atau slug...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: searchQuery.isNotEmpty
                          ? IconButton(
                              onPressed: searchController.clear,
                              icon: const Icon(Icons.clear),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['Semua', 'Aktif', 'Trial', 'Expired'].map((f) {
                        final selected = statusFilter == f;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(f),
                            selected: selected,
                            selectedColor: AppColors.softMaroon,
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? AppColors.primaryMaroon
                                  : AppColors.textSecondary,
                            ),
                            onSelected: (_) => onStatusFilterChanged(f),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    const EmptyStateView(
                      icon: Icons.store_outlined,
                      title: 'Tidak Ada Merchant Cocok',
                      subtitle:
                          'Ubah kata kunci pencarian atau pilih filter status lainnya.',
                    )
                  else
                    ...filtered.map(
                      (tenant) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _TenantCard(
                          tenant: tenant,
                          processing: processing,
                          onExtend30Days: () => onExtend30Days(tenant),
                          onToggleActive: () => onToggleActive(tenant),
                        ),
                      ),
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

class _TenantCard extends StatelessWidget {
  final TenantOverviewEntity tenant;
  final bool processing;
  final VoidCallback onExtend30Days;
  final VoidCallback onToggleActive;

  const _TenantCard({
    required this.tenant,
    required this.processing,
    required this.onExtend30Days,
    required this.onToggleActive,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = tenant.displayStatus == 'Aktif'
        ? AppColors.softSuccess
        : tenant.displayStatus == 'Trial'
            ? AppColors.softGold
            : AppColors.softError;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tenant.tenantName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${tenant.businessType} • /toko/${tenant.tenantSlug}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  alignment: WrapAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${tenant.planName ?? 'Trial'} • ${tenant.displayStatus}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (!tenant.isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.softError,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'DITANGGUHKAN',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const Divider(height: 20),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                Text(
                  'Sisa Kuota: ${tenant.remainingQuotaText}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Berakhir: ${DateFormatter.formatDateLongId(tenant.endsAt)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryMaroon,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: processing ? null : onExtend30Days,
                  icon: const Icon(Icons.more_time, size: 17),
                  label: const Text('Perpanjang +30 Hari'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        tenant.isActive ? AppColors.error : AppColors.success,
                    side: BorderSide(
                      color:
                          tenant.isActive ? AppColors.error : AppColors.success,
                    ),
                  ),
                  onPressed: processing ? null : onToggleActive,
                  icon: Icon(
                    tenant.isActive
                        ? Icons.block
                        : Icons.check_circle_outline,
                    size: 17,
                  ),
                  label: Text(
                    tenant.isActive ? 'Tangguhkan Toko' : 'Aktifkan Toko',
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

class _MasterPlansAndQrisTab extends StatelessWidget {
  final ScrollController scrollController;
  final List<SubscriptionPlanEntity> plans;
  final PlatformSettingsEntity platformSettings;
  final bool processing;
  final Future<void> Function() onRefresh;
  final void Function(SubscriptionPlanEntity) onEditPlan;
  final VoidCallback onUploadQris;
  final Widget Function(String url, {BoxFit fit}) imageBuilder;

  const _MasterPlansAndQrisTab({
    required this.scrollController,
    required this.plans,
    required this.platformSettings,
    required this.processing,
    required this.onRefresh,
    required this.onEditPlan,
    required this.onUploadQris,
    required this.imageBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final qrisUrl = platformSettings.qrisImageUrl;

    return RefreshIndicator(
      color: AppColors.primaryMaroon,
      onRefresh: onRefresh,
      child: ListView(
        controller: scrollController,
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: AppColors.secondaryGold.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.qr_code_2,
                                color: AppColors.primaryMaroon,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'QRIS Statis Resmi Qantri',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Gambar ini tampil otomatis pada dialog upgrade paket seluruh Admin Merchant. Diperbarui: ${DateFormatter.formatDateTimeId(platformSettings.updatedAt)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.softGold.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.secondaryGold
                                    .withValues(alpha: 0.4),
                              ),
                            ),
                            child: Column(
                              children: [
                                if (qrisUrl != null && qrisUrl.isNotEmpty)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: SizedBox(
                                      height: 220,
                                      child: imageBuilder(qrisUrl),
                                    ),
                                  )
                                else
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 28),
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.qr_code_scanner,
                                          size: 52,
                                          color: AppColors.primaryMaroon,
                                        ),
                                        SizedBox(height: 8),
                                        Text(
                                          'Belum ada gambar QRIS statis diunggah.\nSaat ini merchant melihat QR generator NMID bawaan.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                const SizedBox(height: 10),
                                Text(
                                  '${platformSettings.qrisMerchantName} • NMID: ${platformSettings.qrisNmid}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  platformSettings.bankAccountInfo,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryMaroon,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: processing ? null : onUploadQris,
                              icon: const Icon(Icons.upload_file),
                              label: Text(
                                qrisUrl != null && qrisUrl.isNotEmpty
                                    ? 'Ganti Gambar QRIS Statis'
                                    : 'Upload Gambar QRIS Statis',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Master Paket Langganan (subscription_plans)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (plans.isEmpty)
                    const EmptyStateView(
                      icon: Icons.layers_outlined,
                      title: 'Master Paket Kosong',
                      subtitle:
                          'Pastikan seed data subscription_plans telah dijalankan di Supabase.',
                    )
                  else
                    ...plans.map(
                      (plan) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        plan.name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primaryMaroon,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Harga: ${DateFormatter.formatRupiah(plan.price)} / bulan',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        plan.isUnlimited
                                            ? 'Kuota Antrean: Unlimited / bulan'
                                            : 'Kuota Antrean: ${plan.maxMonthlyQueues} / bulan',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: processing
                                      ? null
                                      : () => onEditPlan(plan),
                                  icon: const Icon(Icons.edit, size: 17),
                                  label: const Text('Ubah'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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
