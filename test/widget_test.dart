import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qantri/core/constants/app_constants.dart';
import 'package:qantri/core/routes/app_router.dart';
import 'package:qantri/core/services/thermal_printer_service.dart';
import 'package:qantri/core/theme/app_theme.dart';
import 'package:qantri/core/utils/date_formatter.dart';
import 'package:qantri/features/admin_flow/domain/entities/admin_queue_entity.dart';
import 'package:qantri/features/admin_flow/domain/entities/admin_service_entity.dart';
import 'package:qantri/features/auth/domain/entities/user_entity.dart';
import 'package:qantri/features/auth/domain/repositories/auth_repository.dart';
import 'package:qantri/features/auth/presentation/controllers/auth_controller.dart';
import 'package:qantri/features/subscription/domain/entities/subscription_entity.dart';
import 'package:qantri/features/super_admin/domain/entities/pending_subscription_entity.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeUnauthRepository implements AuthRepository {
  @override
  UserEntity? get cachedUser => null;

  @override
  Stream<AuthState> get onAuthStateChange => const Stream.empty();

  @override
  Future<UserEntity?> getCurrentUserProfile() async => null;

  @override
  Future<UserEntity> signInWithEmail({
    required String email,
    required String password,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<UserEntity?> signInWithGoogle() async => null;

  @override
  Future<void> signOut() async {}

  @override
  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String role,
    String? storeName,
    String? storePhone,
    String? businessType,
  }) {
    throw UnimplementedError();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('UserRole maps superadmin, admin, and customer roles accurately', () {
    expect(UserRole.fromString('superadmin'), UserRole.superadmin);
    expect(UserRole.fromString('admin'), UserRole.admin);
    expect(UserRole.fromString('customer'), UserRole.customer);
    expect(UserRole.fromString(null), UserRole.customer);
  });

  test('DateFormatter formats queue numbers and Indonesian days', () {
    expect(DateFormatter.formatQueueNumber(5), 'A-05');
    expect(DateFormatter.formatQueueNumber(12, prefix: 'B'), 'B-12');
    expect(DateFormatter.getDayNameId(1), 'Senin');
    expect(DateFormatter.getDayNameId(7), 'Minggu');
  });

  test('ThermalPrinterService instantiates cleanly across platforms', () {
    final service = ThermalPrinterService.create();
    expect(service, isNotNull);
  });

  test('SuperAdmin entities parse pending_verification and compute quota text', () {
    final pending = PendingSubscriptionEntity.fromJson({
      'id': 'sub-1',
      'tenant_id': 'ten-1',
      'plan_id': 'plan-1',
      'status': 'pending_verification',
      'starts_at': DateTime.now().toIso8601String(),
      'ends_at': DateTime.now().add(const Duration(days: 30)).toIso8601String(),
      'payment_proof_url': 'https://example.com/proof.png',
      'tenants': {'name': 'Pangkas Jaya', 'slug': 'pangkas-jaya'},
      'subscription_plans': {'id': 'plan-1', 'name': 'Standard', 'price': 100000},
    });
    expect(pending.isPendingVerification, true);
    expect(pending.tenantName, 'Pangkas Jaya');
    expect(pending.planPrice, 100000);

    final overview = TenantOverviewEntity(
      tenantId: 'ten-1',
      tenantName: 'Pangkas Jaya',
      tenantSlug: 'pangkas-jaya',
      businessType: 'Barbershop',
      isActive: true,
      createdAt: DateTime.now(),
      planName: 'Standard',
      subscriptionStatus: 'active',
      maxMonthlyQueues: 1500,
      usedMonthlyQueues: 120,
      endsAt: DateTime.now().add(const Duration(days: 10)),
    );
    expect(overview.displayStatus, 'Aktif');
    expect(overview.remainingQuotaText, '1380 / 1500 tersisa');
  });

  test('SubscriptionEntity exposes rejectionReason and pending status', () {
    final sub = SubscriptionEntity(
      id: 's1',
      tenantId: 't1',
      planId: 'p1',
      planName: 'Basic',
      planPrice: 50000,
      maxMonthlyQueues: 300,
      maxDevices: 1,
      hasPrinterSupport: false,
      hasWaGateway: false,
      status: 'rejected',
      startsAt: DateTime.now(),
      endsAt: DateTime.now(),
      rejectionReason: 'Nominal tidak sesuai',
    );
    expect(sub.isRejected, true);
    expect(sub.effectiveRejectionReason, 'Nominal tidak sesuai');
    expect(sub.isActive, false);
  });

  test('AdminServiceEntity parses prefix_code and AdminQueueEntity enforces 1x recall & 5m tolerance', () {
    final svc = AdminServiceEntity.fromJson({
      'id': 'svc-1',
      'tenant_id': 't1',
      'name': 'Cuci Mobil',
      'prefix_code': 'b',
      'duration_minutes': 45,
      'price': 55000,
      'is_active': true,
    });
    expect(svc.prefixCode, 'B');

    final called = AdminQueueEntity(
      id: 'q1',
      tenantId: 't1',
      customerName: 'Andi',
      customerPhone: '0812',
      queueNumber: 1,
      queueDate: '2026-12-05',
      type: 'live',
      status: 'called',
      recallCount: 0,
      createdAt: DateTime.now(),
    );
    expect(called.isCalled, true);
    expect(called.canRecall, true);

    final skippedFresh = AdminQueueEntity(
      id: 'q2',
      tenantId: 't1',
      customerName: 'Budi',
      customerPhone: '0813',
      queueNumber: 2,
      queueDate: '2026-12-05',
      type: 'live',
      status: 'skipped',
      recallCount: 1,
      skippedAt: DateTime.now().subtract(const Duration(minutes: 2)),
      createdAt: DateTime.now().subtract(const Duration(minutes: 10)),
    );
    expect(skippedFresh.canRecall, false);
    expect(skippedFresh.isSkippedExpired, false);

    final skippedExpired = AdminQueueEntity(
      id: 'q3',
      tenantId: 't1',
      customerName: 'Caca',
      customerPhone: '0814',
      queueNumber: 3,
      queueDate: '2026-12-05',
      type: 'live',
      status: 'skipped',
      recallCount: 0,
      skippedAt: DateTime.now().subtract(const Duration(minutes: 6)),
      createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
    );
    expect(skippedExpired.isSkippedExpired, true);
  });

  testWidgets(
      'Landing gate renders clean auth-only UI and blocks unauthenticated feature access',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeUnauthRepository()),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            final router = ref.watch(appRouterProvider);
            return MaterialApp.router(routerConfig: router);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(find.text(AppConstants.appSlogan), findsOneWidget);
    expect(find.text('Masuk ke Akun Anda'), findsOneWidget);
    expect(find.text('Merchant Terdaftar'), findsNothing);
    expect(find.text('Pindai QR Merchant di Toko'), findsNothing);
    expect(find.text('Uji Koneksi Supabase'), findsNothing);

    // Switch to Daftar tab and verify Pelanggan & Mitra Toko role tabs appear
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Pelanggan'), findsOneWidget);
    expect(find.text('Mitra Toko'), findsOneWidget);
  });

  testWidgets('AppTheme buttons lay out safely inside Row and Wrap', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Column(
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Paket Standard')),
                  OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.edit),
                    label: const Text('Ubah'),
                  ),
                ],
              ),
              Wrap(
                children: [
                  ElevatedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.check),
                    label: const Text('Setujui'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.close),
                    label: const Text('Tolak'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ubah'), findsOneWidget);
    expect(find.text('Setujui'), findsOneWidget);
    expect(find.text('Tolak'), findsOneWidget);
  });

  testWidgets(
      'TabBarView with dedicated ScrollControllers switches tabs without Scrollbar assertion',
      (WidgetTester tester) async {
    final c1 = ScrollController();
    final c2 = ScrollController();
    final c3 = ScrollController();
    addTearDown(() {
      c1.dispose();
      c2.dispose();
      c3.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DefaultTabController(
          length: 3,
          child: Scaffold(
            body: Column(
              children: [
                const TabBar(
                  tabs: [Tab(text: 'T1'), Tab(text: 'T2'), Tab(text: 'T3')],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      ListView(
                        controller: c1,
                        primary: false,
                        children: const [Text('Item 1')],
                      ),
                      ListView(
                        controller: c2,
                        primary: false,
                        children: const [Text('Item 2')],
                      ),
                      ListView(
                        controller: c3,
                        primary: false,
                        children: const [Text('Item 3')],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('T2'));
    await tester.pumpAndSettle();
    expect(find.text('Item 2'), findsOneWidget);

    await tester.tap(find.text('T3'));
    await tester.pumpAndSettle();
    expect(find.text('Item 3'), findsOneWidget);
  });
}
