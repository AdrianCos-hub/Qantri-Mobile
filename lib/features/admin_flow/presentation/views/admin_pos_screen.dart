import 'package:flutter/material.dart';
import 'admin_dashboard_screen.dart';

class AdminPosScreen extends StatelessWidget {
  final String tenantId;

  const AdminPosScreen({super.key, required this.tenantId});

  @override
  Widget build(BuildContext context) {
    return AdminDashboardScreen(tenantId: tenantId);
  }
}
