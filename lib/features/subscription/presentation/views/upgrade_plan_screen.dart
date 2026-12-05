import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/subscription_entity.dart';
import '../../domain/entities/subscription_plan_entity.dart';
import '../controllers/subscription_controller.dart';
import '../widgets/qris_payment_dialog.dart';

typedef SubscriptionUpgradeScreen = UpgradePlanScreen;

class UpgradePlanScreen extends ConsumerWidget {
  final String tenantId;
  final bool showAppBar;

  const UpgradePlanScreen({
    super.key,
    required this.tenantId,
    this.showAppBar = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plansAsync = ref.watch(subscriptionPlansProvider);
    final currentSubAsync = ref.watch(tenantSubscriptionStreamProvider(tenantId));
    final gatekeeper = ref.watch(subscriptionGatekeeperProvider(tenantId));

    final body = plansAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => ErrorStateView(
        message: 'Gagal memuat daftar paket langganan: $err',
        onRetry: () => ref.invalidate(subscriptionPlansProvider),
      ),
      data: (plans) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 1. Status Paket Aktif & Kuota Saat Ini
            currentSubAsync.when(
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (_, _) => const SizedBox.shrink(),
              data: (sub) => _CurrentSubscriptionCard(
                subscription: sub,
                gatekeeper: gatekeeper,
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'PILIHAN PAKET UPGRADE SAAS',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            // 2. Daftar Paket (Basic, Standard, Premium)
            ...plans.map(
              (plan) => _PlanCard(
                plan: plan,
                isCurrentPlan: (currentSubAsync.asData?.value?.plan.toLowerCase() ?? '')
                    .contains(plan.name.toLowerCase()),
                onSelect: () {
                  showDialog(
                    context: context,
                    builder: (dCtx) => QrisPaymentDialog(
                      plan: plan,
                      onUploadProof: (file, demoUrl) async {
                        await ref.read(subscriptionPaymentProvider.notifier).submitProof(
                              tenantId: tenantId,
                              planId: plan.id,
                              proofFile: file,
                              proofUrl: demoUrl,
                            );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Bukti pembayaran berhasil diunggah. Status berubah menjadi Menunggu Persetujuan (pending_approval).',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );

    if (!showAppBar) {
      return body;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Paket Langganan & Tagihan'),
      ),
      body: body,
    );
  }
}

class _CurrentSubscriptionCard extends StatelessWidget {
  final SubscriptionEntity? subscription;
  final SubscriptionGatekeeper gatekeeper;

  const _CurrentSubscriptionCard({
    required this.subscription,
    required this.gatekeeper,
  });

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return Colors.green;
      case 'trial':
        return Colors.blue;
      case 'pending_approval':
        return Colors.orange;
      default:
        return Colors.red;
    }
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return 'AKTIF';
      case 'trial':
        return 'TRIAL 7 HARI';
      case 'pending_approval':
        return 'MENUNGGU APPROVAL';
      default:
        return 'KADALUARSA';
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final sub = subscription;
    if (sub == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Belum ada paket langganan aktif. Silakan pilih paket di bawah.'),
        ),
      );
    }

    final statusColor = _statusColor(sub.status);
    final isUnlimited = gatekeeper.maxMonthlyQueues >= 999999;
    final used = sub.usedQueueCount;
    final max = gatekeeper.maxMonthlyQueues;
    final remaining = isUnlimited ? -1 : (max - used).clamp(0, max);
    final progress = isUnlimited ? 0.15 : (used / max).clamp(0.0, 1.0);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColor.withAlpha(120), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'STATUS LANGGANAN SAAT INI',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Paket ${sub.plan}',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor),
                  ),
                  child: Text(
                    _statusLabel(sub.status),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isUnlimited
                      ? 'Kuota Antrean Bulan Ini: Unlimited'
                      : 'Sisa Kuota Antrean: $remaining / $max',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text(
                  'Terpakai: $used',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(
                  progress > 0.9 ? Colors.red : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.event_outlined, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(
                  'Berlaku hingga: ${_formatDate(sub.endsAt)}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                Text(
                  'Maks. ${gatekeeper.maxDevices >= 99 ? "Unlimited" : gatekeeper.maxDevices} Device Admin',
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final SubscriptionPlanEntity plan;
  final bool isCurrentPlan;
  final VoidCallback onSelect;

  const _PlanCard({
    required this.plan,
    required this.isCurrentPlan,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isStandard = plan.name.toLowerCase() == 'standard';

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isStandard ? const BorderSide(color: AppColors.primary, width: 2) : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isStandard)
                  Container(
                    margin: const EdgeInsets.only(right: 8, bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'PALING POPULER',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                if (isCurrentPlan)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: const Text(
                      'PAKET AKTIF',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ),
              ],
            ),
            Text(
              'Paket ${plan.name}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Rp ${plan.price.toStringAsFixed(0)} / Bulan',
              style: const TextStyle(fontSize: 18, color: AppColors.primary, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              plan.description ?? '',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const Divider(height: 24),
            _FeatureRow(
              icon: Icons.check,
              text: plan.isUnlimitedQueues
                  ? 'Antrean Bulanan: Unlimited'
                  : 'Batas Antrean: Maks. ${plan.maxMonthlyQueues} / Bulan',
            ),
            _FeatureRow(
              icon: Icons.check,
              text: plan.maxDevices >= 99
                  ? 'Perangkat Admin: Unlimited Device & Multi-Outlet'
                  : 'Batas Perangkat Admin: ${plan.maxDevices} Device',
            ),
            _FeatureRow(
              icon: plan.hasPrinterSupport ? Icons.check : Icons.close,
              iconColor: plan.hasPrinterSupport ? Colors.green : Colors.grey,
              text: 'Dukungan Bluetooth Thermal Printer & Booking 24/7',
            ),
            _FeatureRow(
              icon: plan.hasWaGateway ? Icons.check : Icons.close,
              iconColor: plan.hasWaGateway ? Colors.green : Colors.grey,
              text: 'Notifikasi & WhatsApp Gateway Integration',
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onSelect,
              child: const Text('Pilih & Bayar QRIS'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String text;

  const _FeatureRow({
    required this.icon,
    this.iconColor,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor ?? Colors.green),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
