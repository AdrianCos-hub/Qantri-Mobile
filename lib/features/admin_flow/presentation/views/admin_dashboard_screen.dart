import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../subscription/domain/entities/subscription_entity.dart';
import '../../../subscription/presentation/controllers/subscription_controller.dart';
import '../controllers/admin_dashboard_controller.dart';
import 'live_queue_pos_screen.dart';
import 'services_management_screen.dart';
import 'store_settings_screen.dart';
import 'subscription_upgrade_screen.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  final String tenantId;

  const AdminDashboardScreen({super.key, required this.tenantId});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  int _selectedIndex = 0;
  bool _redirectScheduled = false;

  Future<void> _signOut() async {
    await ref.read(authControllerProvider.notifier).signOut();
    if (mounted) {
      context.go('/');
    }
  }

  String _formatPlanBadge(SubscriptionEntity? sub) {
    if (sub == null) return 'Trial';
    if (sub.status == 'trial') return 'Trial';
    return sub.planName;
  }

  String _formatQuotaBadge(SubscriptionEntity? sub) {
    if (sub == null) return 'Kuota: -';
    if (sub.maxMonthlyQueues <= 0) return 'Kuota: Unlimited';
    final remaining = (sub.maxMonthlyQueues - sub.usedMonthlyQueues)
        .clamp(0, sub.maxMonthlyQueues);
    return 'Sisa Kuota: $remaining/${sub.maxMonthlyQueues}';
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

    // 1. Proteksi Belum Login -> arahkan ke Login Mitra
    if (currentUser == null || user == null) {
      if (!_redirectScheduled) {
        _redirectScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            context.go('/login?role=admin&redirect=%2Fadmin');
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
                const SizedBox(height: 14),
                const Text('Mengarahkan ke halaman Login Mitra...'),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () =>
                      context.go('/login?role=admin&redirect=%2Fadmin'),
                  child: const Text('Masuk ke Akun Mitra'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 2. Proteksi Role != 'admin' -> tampilkan Akses Ditolak rapi + Beranda + Logout
    if (user.role != UserRole.admin) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.primaryMaroon,
          foregroundColor: Colors.white,
          title: const Text('Panel Admin Merchant'),
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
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
                          Icons.lock_outline,
                          size: 38,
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
                        'Akun Anda (${user.email ?? user.displayName}) berstatus "${user.role.value}". Halaman ini khusus untuk Mitra Toko (Admin).',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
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

    // 3. Validasi tenant_id milik admin pada public.profiles
    final resolvedTenantId =
        (widget.tenantId.isNotEmpty && widget.tenantId != 'setup')
            ? widget.tenantId
            : (user.tenantId ?? '');

    if (resolvedTenantId.isEmpty ||
        user.tenantId == null ||
        user.tenantId!.isEmpty) {
      return const _AdminTenantSetupView();
    }

    final storeAsync = ref.watch(adminStoreSettingsProvider(resolvedTenantId));
    final subAsync = ref.watch(tenantSubscriptionProvider(resolvedTenantId));

    final storeName = storeAsync.valueOrNull?.name ?? 'Dashboard Toko';
    final sub = subAsync.valueOrNull;
    final planLabel = _formatPlanBadge(sub);
    final quotaLabel = _formatQuotaBadge(sub);

    final pages = [
      LiveQueuePosScreen(tenantId: resolvedTenantId),
      ServicesManagementScreen(tenantId: resolvedTenantId),
      StoreSettingsScreen(tenantId: resolvedTenantId),
      SubscriptionUpgradeScreen(tenantId: resolvedTenantId),
    ];

    const destinations = [
      (icon: Icons.point_of_sale, label: 'POS Antrean'),
      (icon: Icons.design_services_outlined, label: 'Layanan'),
      (icon: Icons.storefront_outlined, label: 'Toko & QR'),
      (icon: Icons.workspace_premium_outlined, label: 'Langganan'),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;

        return PopScope(
          canPop: _selectedIndex == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _selectedIndex != 0) {
              setState(() => _selectedIndex = 0);
            }
          },
          child: Scaffold(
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
                        width: 26,
                        height: 26,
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          storeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '$planLabel • $quotaLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.softGold,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                if (isWide)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryGold,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        planLabel.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primaryMaroonDark,
                        ),
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'Refresh Data',
                  icon: const Icon(Icons.refresh),
                  onPressed: () {
                    ref.invalidate(adminStoreSettingsProvider(resolvedTenantId));
                    ref.invalidate(tenantSubscriptionProvider(resolvedTenantId));
                    ref.invalidate(adminServicesProvider(resolvedTenantId));
                  },
                ),
                TextButton.icon(
                  onPressed: _signOut,
                  icon: const Icon(
                    Icons.logout,
                    size: 18,
                    color: AppColors.secondaryGold,
                  ),
                  label: Text(
                    isWide ? 'Logout (${user.displayName})' : 'Logout',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: Row(
                children: [
                  if (isWide)
                    NavigationRail(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: (i) =>
                          setState(() => _selectedIndex = i),
                      labelType: NavigationRailLabelType.all,
                      selectedIconTheme:
                          const IconThemeData(color: AppColors.primaryMaroon),
                      selectedLabelTextStyle: const TextStyle(
                        color: AppColors.primaryMaroon,
                        fontWeight: FontWeight.w700,
                      ),
                      destinations: destinations
                          .map(
                            (d) => NavigationRailDestination(
                              icon: Icon(d.icon),
                              label: Text(d.label),
                            ),
                          )
                          .toList(),
                    ),
                  if (isWide) const VerticalDivider(width: 1),
                  Expanded(
                    child: Column(
                      children: [
                        // Status strip ringkas di bawah AppBar agar paket & sisa kuota selalu terlihat jelas
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.softGold.withValues(alpha: 0.45),
                            border: const Border(
                              bottom: BorderSide(color: AppColors.border),
                            ),
                          ),
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 4,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryMaroon,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Paket $planLabel',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              Text(
                                quotaLabel,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryMaroon,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(child: pages[_selectedIndex]),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: isWide
                ? null
                : BottomNavigationBar(
                    currentIndex: _selectedIndex,
                    onTap: (i) => setState(() => _selectedIndex = i),
                    type: BottomNavigationBarType.fixed,
                    backgroundColor: AppColors.surface,
                    selectedItemColor: AppColors.primaryMaroon,
                    unselectedItemColor: AppColors.textSecondary,
                    selectedLabelStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                    unselectedLabelStyle: const TextStyle(fontSize: 11),
                    items: destinations
                        .map(
                          (d) => BottomNavigationBarItem(
                            icon: Icon(d.icon),
                            label: d.label,
                          ),
                        )
                        .toList(),
                  ),
          ),
        );
      },
    );
  }
}

class _AdminTenantSetupView extends ConsumerStatefulWidget {
  const _AdminTenantSetupView();

  @override
  ConsumerState<_AdminTenantSetupView> createState() =>
      _AdminTenantSetupViewState();
}

class _AdminTenantSetupViewState extends ConsumerState<_AdminTenantSetupView> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  final _typeCtrl = TextEditingController(text: 'Barbershop');
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _slugCtrl.dispose();
    _typeCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _createTenant() async {
    if (!_formKey.currentState!.validate()) return;
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;

    setState(() => _saving = true);
    try {
      final newTenantId = await ref
          .read(adminMerchantDataSourceProvider)
          .setupNewTenantForAdmin(
            userId: user.id,
            name: _nameCtrl.text,
            slug: _slugCtrl.text,
            businessType: _typeCtrl.text,
            phone: _phoneCtrl.text,
            address: _addressCtrl.text,
          );
      await ref.read(authControllerProvider.notifier).refreshProfile();
      if (!mounted) return;
      NotificationService.instance.showSuccess(
        context,
        'Usaha Anda berhasil didaftarkan beserta Free Trial 7 hari!',
      );
      context.go('/admin/$newTenantId');
    } catch (e) {
      if (!mounted) return;
      NotificationService.instance.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryMaroon,
        foregroundColor: Colors.white,
        title: const Text('Pengaturan Usaha Mitra'),
        actions: [
          TextButton.icon(
            onPressed: () =>
                ref.read(authControllerProvider.notifier).signOut(),
            icon: const Icon(
              Icons.logout,
              size: 18,
              color: AppColors.secondaryGold,
            ),
            label: const Text(
              'Logout',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Tautkan Usaha ke Akun Admin',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Akun ${user?.email ?? ""} belum terhubung ke tenant di tabel public.profiles. Lengkapi data usaha di bawah untuk mengaktifkan Free Trial 7 hari.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nama Usaha / Toko *',
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Nama usaha wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _slugCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Slug URL Unik *',
                          hintText: 'contoh: barber-barokah',
                        ),
                        validator: (v) => v == null || v.trim().length < 3
                            ? 'Slug minimal 3 karakter'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _typeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Jenis Usaha',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Nomor WhatsApp Toko',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _addressCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Alamat Usaha',
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _saving ? null : _createTenant,
                        child: Text(
                          _saving
                              ? 'Menyimpan...'
                              : 'Buat Usaha & Aktifkan Free Trial 7 Hari',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
