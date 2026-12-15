import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/admin_flow/presentation/views/admin_dashboard_screen.dart';
import '../../features/admin_flow/presentation/views/admin_qr_scanner_screen.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/auth/presentation/views/auth_gate_screen.dart';
import '../../features/auth_customer/presentation/views/customer_login_screen.dart';
import '../../features/customer_flow/presentation/views/customer_portal_screen.dart';
import '../../features/customer_flow/presentation/views/live_ticket_screen.dart';
import '../../features/customer_flow/presentation/views/merchant_detail_screen.dart';
import '../../features/customer_flow/presentation/views/qr_scanner_screen.dart';
import '../../features/subscription/presentation/views/upgrade_plan_screen.dart';
import '../../features/super_admin/presentation/views/super_admin_dashboard_screen.dart';

bool _isSafeCustomerRedirect(String? target) {
  if (target == null || target.isEmpty) return false;
  if (!target.startsWith('/') || target.startsWith('//')) return false;
  return target == '/customer' ||
      target == '/scan' ||
      target.startsWith('/toko/') ||
      target.startsWith('/ticket/');
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = ref.watch(authRefreshListenableProvider);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refreshListenable,
    redirect: (BuildContext context, GoRouterState state) {
      final authState = ref.read(authControllerProvider);
      if (authState.isInitializing) {
        return null;
      }

      final user = authState.user;
      final loc = state.matchedLocation;
      final isAuthGate = loc == '/' || loc == '/login' || loc == '/admin-login';

      // 1. Belum Login -> Wajib ke gerbang autentikasi bersih '/'
      if (user == null) {
        if (!isAuthGate) {
          final roleHint = loc.startsWith('/admin') ? '&role=admin' : '';
          return '/?redirect=${Uri.encodeComponent(state.uri.toString())}$roleHint';
        }
        return null;
      }

      // 2. Auto-routing & isolasi ketat berdasarkan role di public.profiles
      if (user.isSuperAdmin) {
        if (loc != '/superadmin') {
          return '/superadmin';
        }
        return null;
      }

      if (user.isAdmin) {
        final ownTenant =
            user.tenantId != null && user.tenantId!.isNotEmpty
                ? user.tenantId!
                : 'setup';
        final targetAdminPath = '/admin/$ownTenant';
        final requestedTenant = state.pathParameters['tenantId'];

        final isAllowedAdminRoute = (loc == '/admin/$ownTenant') ||
            (ownTenant != 'setup' &&
                ((loc.startsWith('/admin/') && requestedTenant == ownTenant) ||
                    (loc.startsWith('/subscription/upgrade/') &&
                        requestedTenant == ownTenant)));

        if (!isAllowedAdminRoute) {
          return targetAdminPath;
        }
        return null;
      }

      // 3. Role 'customer' -> Hanya boleh mengakses rute pelanggan
      if (isAuthGate) {
        final redirectParam = state.uri.queryParameters['redirect'];
        if (_isSafeCustomerRedirect(redirectParam)) {
          return redirectParam;
        }
        return '/customer';
      }

      final isAllowedCustomerRoute = loc == '/customer' ||
          loc == '/scan' ||
          loc.startsWith('/toko/') ||
          loc.startsWith('/ticket/');

      if (!isAllowedCustomerRoute) {
        return '/customer';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => AuthGateScreen(
          initialRole: state.uri.queryParameters['role'] ?? 'customer',
          redirectTo: state.uri.queryParameters['redirect'],
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => CustomerLoginScreen(
          initialRole: state.uri.queryParameters['role'] ?? 'customer',
          redirectTo: state.uri.queryParameters['redirect'],
        ),
      ),
      GoRoute(
        path: '/admin-login',
        builder: (context, state) => AuthGateScreen(
          initialRole: 'admin',
          redirectTo: state.uri.queryParameters['redirect'],
        ),
      ),
      GoRoute(
        path: '/customer',
        builder: (context, state) => const CustomerPortalScreen(),
      ),
      GoRoute(
        path: '/scan',
        builder: (context, state) => const QrScannerScreen(),
      ),
      GoRoute(
        path: '/toko/:slug',
        builder: (context, state) => MerchantDetailScreen(
          slug: state.pathParameters['slug'] ?? '',
        ),
      ),
      GoRoute(
        path: '/ticket/:queueId',
        builder: (context, state) => LiveTicketScreen(
          queueId: state.pathParameters['queueId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminDashboardScreen(tenantId: ''),
      ),
      GoRoute(
        path: '/admin/:tenantId',
        builder: (context, state) => AdminDashboardScreen(
          tenantId: state.pathParameters['tenantId'] ?? 'setup',
        ),
      ),
      GoRoute(
        path: '/admin/:tenantId/scan',
        builder: (context, state) => AdminQrScannerScreen(
          tenantId: state.pathParameters['tenantId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/subscription/upgrade/:tenantId',
        builder: (context, state) => UpgradePlanScreen(
          tenantId: state.pathParameters['tenantId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/superadmin',
        builder: (context, state) => const SuperAdminDashboardScreen(),
      ),
    ],
  );
});
