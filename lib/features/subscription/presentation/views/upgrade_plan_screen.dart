import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/presentation/widgets/error_state_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/subscription_entity.dart';
import '../../domain/entities/subscription_plan_entity.dart';
import '../controllers/subscription_controller.dart';
import '../widgets/qris_payment_dialog.dart';

class UpgradePlanScreen extends StatelessWidget {
  final String tenantId;

  const UpgradePlanScreen({super.key, required this.tenantId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Langganan & Upgrade Paket'),
      ),
      body: UpgradePlanBody(tenantId: tenantId),
    );
  }
}

class UpgradePlanBody extends ConsumerWidget {
  final String tenantId;

  const UpgradePlanBody({super.key, required this.tenantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subAsync = ref.watch(tenantSubscriptionProvider(tenantId));
    final historyAsync = ref.watch(tenantSubscriptionHistoryProvider(tenantId));
    final plansAsync = ref.watch(subscriptionPlansProvider);
    final platformAsync = ref.watch(platformSettingsProvider);

    return RefreshIndicator(
      color: AppColors.primaryMaroon,
      onRefresh: () async {
        ref.invalidate(tenantSubscriptionProvider(tenantId));
        ref.invalidate(tenantSubscriptionHistoryProvider(tenantId));
        ref.invalidate(subscriptionPlansProvider);
        ref.invalidate(platformSettingsProvider);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                subAsync.when(
                  loading: () => const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primaryMaroon,
                        ),
                      ),
                    ),
                  ),
                  error: (err, _) => ErrorStateView(
                    message: err.toString(),
                    onRetry: () =>
                        ref.invalidate(tenantSubscriptionProvider(tenantId)),
                  ),
                  data: (sub) => _CurrentSubscriptionCard(sub: sub),
                ),
                const SizedBox(height: 16),

                // Pratinjau QRIS Statis Resmi Qantri dari konfigurasi Super Admin
                platformAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                  data: (settings) {
                    return Card(
                      color: AppColors.softGold.withValues(alpha: 0.35),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: AppColors.secondaryGold.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.qr_code_2,
                              color: AppColors.primaryMaroon,
                              size: 28,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pembayaran Resmi: ${settings.qrisMerchantName}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    'NMID: ${settings.qrisNmid} • ${settings.bankAccountInfo}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 18),
                const Text(
                  'Pilihan Paket Langganan Qantri',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                plansAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primaryMaroon,
                    ),
                  ),
                  error: (err, _) => ErrorStateView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(subscriptionPlansProvider),
                  ),
                  data: (plans) {
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 680;
                        if (isWide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: plans
                                .map(
                                  (plan) => Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      child: _PlanCard(
                                        plan: plan,
                                        onSelect: () => showDialog<bool>(
                                          context: context,
                                          builder: (_) => QrisPaymentDialog(
                                            tenantId: tenantId,
                                            plan: plan,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        }
                        return Column(
                          children: plans
                              .map(
                                (plan) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _PlanCard(
                                    plan: plan,
                                    onSelect: () => showDialog<bool>(
                                      context: context,
                                      builder: (_) => QrisPaymentDialog(
                                        tenantId: tenantId,
                                        plan: plan,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        );
                      },
                    );
                  },
                ),

                const SizedBox(height: 22),
                const Text(
                  'Riwayat Pengajuan Pembayaran',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                historyAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primaryMaroon,
                      ),
                    ),
                  ),
                  error: (err, _) => ErrorStateView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(
                      tenantSubscriptionHistoryProvider(tenantId),
                    ),
                  ),
                  data: (history) {
                    if (history.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'Belum ada riwayat pengajuan pembayaran paket.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }
                    return Column(
                      children: history
                          .map((item) => _HistoryItemCard(item: item))
                          .toList(),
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

class _CurrentSubscriptionCard extends StatelessWidget {
  final SubscriptionEntity? sub;

  const _CurrentSubscriptionCard({required this.sub});

  @override
  Widget build(BuildContext context) {
    if (sub == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Text(
            'Belum ada paket langganan aktif. Pilih paket di bawah untuk mengaktifkan kuota antrean.',
          ),
        ),
      );
    }

    final unlimited = sub!.maxMonthlyQueues <= 0;
    final remaining = unlimited
        ? -1
        : (sub!.maxMonthlyQueues - sub!.usedMonthlyQueues)
            .clamp(0, sub!.maxMonthlyQueues);
    final ratio = unlimited
        ? 0.1
        : (sub!.usedMonthlyQueues / sub!.maxMonthlyQueues).clamp(0.0, 1.0);
    final reason = sub!.effectiveRejectionReason;

    final badgeColor = sub!.status == 'active'
        ? AppColors.softSuccess
        : sub!.isPendingVerification
            ? AppColors.softWarning
            : sub!.isRejected
                ? AppColors.softError
                : AppColors.softGold;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Status Langganan Saat Ini',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Paket ${sub!.planName}',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryMaroon,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    sub!.status.toUpperCase().replaceAll('_', ' '),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Berlaku hingga: ${DateFormatter.formatDateLongId(sub!.endsAt)}',
              style: const TextStyle(fontSize: 13),
            ),
            if (reason != null && reason.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.softError,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Alasan Penolakan Super Admin:',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.error,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      reason,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Sisa Kuota Bulanan',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                Text(
                  unlimited
                      ? 'Unlimited (${sub!.usedMonthlyQueues} terpakai)'
                      : '$remaining tersisa (${sub!.usedMonthlyQueues}/${sub!.maxMonthlyQueues})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                backgroundColor: AppColors.softMaroon,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.primaryMaroon,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryItemCard extends StatelessWidget {
  final SubscriptionEntity item;

  const _HistoryItemCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final badgeColor = item.status == 'active'
        ? AppColors.softSuccess
        : item.isPendingVerification
            ? AppColors.softWarning
            : item.isRejected
                ? AppColors.softError
                : AppColors.softGold;
    final reason = item.effectiveRejectionReason;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Paket ${item.planName} • ${DateFormatter.formatRupiah(item.planPrice)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      item.status.toUpperCase().replaceAll('_', ' '),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Periode: ${DateFormatter.formatDateLongId(item.startsAt)} - ${DateFormatter.formatDateLongId(item.endsAt)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              if (reason != null && reason.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.softError,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Alasan Penolakan: $reason',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final SubscriptionPlanEntity plan;
  final VoidCallback onSelect;

  const _PlanCard({required this.plan, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final isPopular = plan.name.toLowerCase().contains('standard');
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isPopular ? AppColors.secondaryGold : AppColors.border,
          width: isPopular ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  plan.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (isPopular)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.softGold,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'POPULER',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF92600A),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${DateFormatter.formatRupiah(plan.price)} / bulan',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryMaroon,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              plan.isUnlimited
                  ? '• Antrean Unlimited / bulan'
                  : '• Maks. ${plan.maxMonthlyQueues} antrean / bulan',
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              '• Maks. ${plan.maxDevices >= 999 ? "Unlimited" : plan.maxDevices} device admin',
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              plan.hasPrinterSupport
                  ? '• Printer Thermal Bluetooth + Booking'
                  : '• Live Queue & Notifikasi In-App',
              style: const TextStyle(fontSize: 12),
            ),
            if (plan.hasWaGateway)
              const Text(
                '• Multi-Outlet + WA Gateway API',
                style: TextStyle(fontSize: 12),
              ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onSelect,
              child: Text('Pilih ${plan.name}'),
            ),
          ],
        ),
      ),
    );
  }
}
