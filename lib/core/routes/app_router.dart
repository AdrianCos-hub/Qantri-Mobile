import 'package:go_router/go_router.dart';
import '../../features/admin_flow/presentation/views/admin_dashboard_screen.dart';
import '../../features/admin_flow/presentation/views/admin_qr_scanner_screen.dart';
import '../../features/auth_customer/presentation/views/customer_login_screen.dart';
import '../../features/customer_flow/presentation/views/live_ticket_screen.dart';
import '../../features/customer_flow/presentation/views/merchant_detail_screen.dart';
import '../../features/customer_flow/presentation/views/qr_scanner_screen.dart';
import '../../features/subscription/presentation/views/upgrade_plan_screen.dart';
import '../../features/super_admin/presentation/views/super_admin_dashboard_screen.dart';
import '../../main.dart';

class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const QantriHomeScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) {
          final redirectTo = state.uri.queryParameters['redirect'];
          return CustomerLoginScreen(redirectTo: redirectTo);
        },
      ),
      GoRoute(
        path: '/scan',
        builder: (context, state) => const QrScannerScreen(),
      ),
      GoRoute(
        path: '/toko/:slug',
        builder: (context, state) {
          final slug = state.pathParameters['slug'] ?? '';
          return MerchantDetailScreen(slug: slug);
        },
      ),
      GoRoute(
        path: '/ticket/:queueId',
        builder: (context, state) {
          final queueId = state.pathParameters['queueId'] ?? '';
          return LiveTicketScreen(queueId: queueId);
        },
      ),
      GoRoute(
        path: '/admin/:tenantId',
        builder: (context, state) {
          final tenantId = state.pathParameters['tenantId'] ?? '';
          return AdminDashboardScreen(tenantId: tenantId);
        },
      ),
      GoRoute(
        path: '/admin/:tenantId/scan',
        builder: (context, state) {
          final tenantId = state.pathParameters['tenantId'] ?? '';
          return AdminQrScannerScreen(tenantId: tenantId);
        },
      ),
      GoRoute(
        path: '/subscription/upgrade/:tenantId',
        builder: (context, state) {
          final tenantId = state.pathParameters['tenantId'] ?? '';
          return UpgradePlanScreen(tenantId: tenantId);
        },
      ),
      GoRoute(
        path: '/superadmin',
        builder: (context, state) => const SuperAdminDashboardScreen(),
      ),
    ],
  );
}
