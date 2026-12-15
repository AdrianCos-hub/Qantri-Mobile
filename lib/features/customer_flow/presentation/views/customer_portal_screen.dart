import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/presentation/widgets/empty_state_view.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/live_queue_controller.dart';
import '../widgets/queue_status_badge.dart';

class CustomerPortalScreen extends ConsumerStatefulWidget {
  const CustomerPortalScreen({super.key});

  @override
  ConsumerState<CustomerPortalScreen> createState() =>
      _CustomerPortalScreenState();
}

class _CustomerPortalScreenState extends ConsumerState<CustomerPortalScreen> {
  int _selectedIndex = 0;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      if (mounted) {
        setState(() {
          _searchQuery = _searchCtrl.text.trim().toLowerCase();
        });
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    await ref.read(authControllerProvider.notifier).signOut();
    if (mounted) {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.user;

    if (authState.isInitializing) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primaryMaroon),
        ),
      );
    }

    if (user == null || user.role != UserRole.customer) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primaryMaroon),
        ),
      );
    }

    const destinations = [
      (icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Beranda'),
      (
        icon: Icons.confirmation_number_outlined,
        activeIcon: Icons.confirmation_number,
        label: 'Tiket Aktif',
      ),
      (icon: Icons.history_outlined, activeIcon: Icons.history, label: 'Riwayat'),
      (icon: Icons.person_outline, activeIcon: Icons.person, label: 'Profil'),
    ];

    final pages = [
      _CustomerHomeTab(
        user: user,
        searchController: _searchCtrl,
        searchQuery: _searchQuery,
        onRefresh: () async {
          ref.invalidate(activeTenantsProvider);
          ref.invalidate(customerActiveTicketsProvider(user.id));
        },
      ),
      _CustomerActiveTicketsTab(
        customerId: user.id,
        onBrowseMerchants: () => setState(() => _selectedIndex = 0),
        onRefresh: () async {
          ref.invalidate(customerActiveTicketsProvider(user.id));
        },
      ),
      _CustomerHistoryTab(
        customerId: user.id,
        onRefresh: () async {
          ref.invalidate(customerQueueHistoryProvider(user.id));
        },
      ),
      _CustomerProfileTab(
        user: user,
        onRefreshProfile: () =>
            ref.read(authControllerProvider.notifier).refreshProfile(),
        onSignOut: _signOut,
      ),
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
              titleSpacing: 14,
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
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppConstants.appName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Portal Pelanggan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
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
                IconButton(
                  tooltip: 'Pindai QR Merchant',
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: () => context.push('/scan'),
                ),
                IconButton(
                  tooltip: 'Logout',
                  icon: const Icon(
                    Icons.logout,
                    color: AppColors.secondaryGold,
                  ),
                  onPressed: _signOut,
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
                              selectedIcon: Icon(d.activeIcon),
                              label: Text(d.label),
                            ),
                          )
                          .toList(),
                    ),
                  if (isWide) const VerticalDivider(width: 1),
                  Expanded(child: pages[_selectedIndex]),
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
                            activeIcon: Icon(d.activeIcon),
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

class _CustomerHomeTab extends ConsumerWidget {
  final UserEntity user;
  final TextEditingController searchController;
  final String searchQuery;
  final Future<void> Function() onRefresh;

  const _CustomerHomeTab({
    required this.user,
    required this.searchController,
    required this.searchQuery,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tenantsAsync = ref.watch(activeTenantsProvider);
    final activeTicketsAsync = ref.watch(customerActiveTicketsProvider(user.id));

    return RefreshIndicator(
      color: AppColors.primaryMaroon,
      onRefresh: onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Customer Welcome & QR Scan Card
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        AppColors.primaryMaroon,
                        AppColors.primaryMaroonDark,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryMaroon.withValues(alpha: 0.22),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Halo, ${user.displayName}',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Pindai QR di toko atau pilih merchant terdaftar di bawah untuk mengambil nomor antrean real-time.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.white70,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => context.push('/scan'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.secondaryGold,
                            foregroundColor: const Color(0xFF2B1B00),
                          ),
                          icon: const Icon(Icons.qr_code_scanner),
                          label: const Text('Pindai QR Merchant di Toko'),
                        ),
                      ),
                    ],
                  ),
                ),

                // Quick banner if customer has active tickets today
                activeTicketsAsync.maybeWhen(
                  data: (tickets) {
                    if (tickets.isEmpty) return const SizedBox.shrink();
                    final first = tickets.first;
                    return Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Card(
                        color: AppColors.softGold.withValues(alpha: 0.55),
                        child: ListTile(
                          leading: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryMaroon,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              DateFormatter.formatQueueNumber(first.queueNumber),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          title: Text(
                            first.tenantName ?? 'Antrean Aktif',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            first.serviceName ?? 'Ketuk untuk pantau antrean',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: QueueStatusBadge(status: first.status),
                          onTap: () => context.push('/ticket/${first.id}'),
                        ),
                      ),
                    );
                  },
                  orElse: () => const SizedBox.shrink(),
                ),

                const SizedBox(height: 20),
                const Text(
                  'Merchant Terdaftar',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pilih merchant aktif atau pindai QR Code langsung di lokasi toko.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari nama toko atau kategori usaha...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: searchController.clear,
                            icon: const Icon(Icons.clear),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 12),

                tenantsAsync.when(
                  loading: () => const Card(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primaryMaroon,
                        ),
                      ),
                    ),
                  ),
                  error: (err, _) => ErrorStateView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(activeTenantsProvider),
                  ),
                  data: (tenants) {
                    final filtered = tenants.where((t) {
                      if (searchQuery.isEmpty) return true;
                      return t.name.toLowerCase().contains(searchQuery) ||
                          t.businessType.toLowerCase().contains(searchQuery) ||
                          t.slug.toLowerCase().contains(searchQuery);
                    }).toList();

                    if (filtered.isEmpty) {
                      return Card(
                        child: EmptyStateView(
                          icon: Icons.store_mall_directory_outlined,
                          title: searchQuery.isEmpty
                              ? 'Belum Ada Merchant Aktif'
                              : 'Merchant Tidak Ditemukan',
                          subtitle: searchQuery.isEmpty
                              ? 'Merchant yang terdaftar dan aktif akan tampil di sini.'
                              : 'Coba kata kunci lain atau pindai QR Code langsung di lokasi toko.',
                        ),
                      );
                    }

                    return Column(
                      children: filtered.map((tenant) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              leading: Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: AppColors.softMaroon
                                      .withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.storefront,
                                  color: AppColors.primaryMaroon,
                                ),
                              ),
                              title: Text(
                                tenant.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              subtitle: Text(
                                '${tenant.businessType} • ${AppConstants.deepLinkDomain}/toko/${tenant.slug}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: AppColors.primaryMaroon,
                              ),
                              onTap: () =>
                                  context.push('/toko/${tenant.slug}'),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomerActiveTicketsTab extends ConsumerWidget {
  final String customerId;
  final VoidCallback onBrowseMerchants;
  final Future<void> Function() onRefresh;

  const _CustomerActiveTicketsTab({
    required this.customerId,
    required this.onBrowseMerchants,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ticketsAsync = ref.watch(customerActiveTicketsProvider(customerId));

    return RefreshIndicator(
      color: AppColors.primaryMaroon,
      onRefresh: onRefresh,
      child: ticketsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primaryMaroon),
        ),
        error: (err, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            ErrorStateView(
              message: err.toString(),
              onRetry: () =>
                  ref.invalidate(customerActiveTicketsProvider(customerId)),
            ),
          ],
        ),
        data: (tickets) {
          if (tickets.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 40),
                EmptyStateView(
                  icon: Icons.confirmation_number_outlined,
                  title: 'Belum Ada Tiket Aktif',
                  subtitle:
                      'Ambil nomor antrean atau pindai QR merchant di toko untuk memantau giliran Anda secara real-time.',
                  action: ElevatedButton.icon(
                    onPressed: onBrowseMerchants,
                    icon: const Icon(Icons.storefront_outlined),
                    label: const Text('Cari Merchant'),
                  ),
                ),
              ],
            );
          }

          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: tickets.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final ticket = tickets[index];
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Card(
                    color: AppColors.softGold.withValues(alpha: 0.45),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryMaroon,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          DateFormatter.formatQueueNumber(ticket.queueNumber),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      title: Text(
                        ticket.tenantName ?? 'Merchant Qantri',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${ticket.serviceName ?? "Layanan Reguler"} • ${ticket.queueDate}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          QueueStatusBadge(status: ticket.status),
                          const SizedBox(width: 6),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () => context.push('/ticket/${ticket.id}'),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _CustomerHistoryTab extends ConsumerWidget {
  final String customerId;
  final Future<void> Function() onRefresh;

  const _CustomerHistoryTab({
    required this.customerId,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(customerQueueHistoryProvider(customerId));

    return RefreshIndicator(
      color: AppColors.primaryMaroon,
      onRefresh: onRefresh,
      child: historyAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primaryMaroon),
        ),
        error: (err, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            ErrorStateView(
              message: err.toString(),
              onRetry: () =>
                  ref.invalidate(customerQueueHistoryProvider(customerId)),
            ),
          ],
        ),
        data: (tickets) {
          if (tickets.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: const [
                SizedBox(height: 40),
                EmptyStateView(
                  icon: Icons.history_outlined,
                  title: 'Belum Ada Riwayat Antrean',
                  subtitle:
                      'Antrean yang telah selesai, dilewati, atau dibatalkan akan tercatat otomatis di sini.',
                ),
              ],
            );
          }

          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: tickets.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final ticket = tickets[index];
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.softMaroon.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          DateFormatter.formatQueueNumber(ticket.queueNumber),
                          style: const TextStyle(
                            color: AppColors.primaryMaroon,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      title: Text(
                        ticket.tenantName ?? 'Merchant Qantri',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${ticket.serviceName ?? "Layanan Reguler"} • ${DateFormatter.formatDateTimeId(ticket.createdAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      trailing: QueueStatusBadge(status: ticket.status),
                      onTap: () => context.push('/ticket/${ticket.id}'),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _CustomerProfileTab extends StatelessWidget {
  final UserEntity user;
  final Future<void> Function() onRefreshProfile;
  final Future<void> Function() onSignOut;

  const _CustomerProfileTab({
    required this.user,
    required this.onRefreshProfile,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 34,
                      backgroundColor: AppColors.primaryMaroon,
                      child: Text(
                        user.displayName.isNotEmpty
                            ? user.displayName[0].toUpperCase()
                            : 'P',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    user.displayName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.softGold,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Pelanggan',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF3E2700),
                        ),
                      ),
                    ),
                  ),
                  const Divider(height: 28),
                  _ProfileRow(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: user.email ?? '-',
                  ),
                  const SizedBox(height: 12),
                  _ProfileRow(
                    icon: Icons.phone_outlined,
                    label: 'Nomor HP / WhatsApp',
                    value: (user.phone != null && user.phone!.isNotEmpty)
                        ? user.phone!
                        : '-',
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: onRefreshProfile,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Sinkronkan Profil'),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.error,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onSignOut,
                    icon: const Icon(Icons.logout),
                    label: const Text('Keluar (Logout)'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primaryMaroon),
        const SizedBox(width: 10),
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
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
