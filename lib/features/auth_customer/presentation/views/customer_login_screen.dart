import 'package:flutter/material.dart';
import '../../../auth/presentation/views/auth_gate_screen.dart';

class CustomerLoginScreen extends StatelessWidget {
  final String? redirectTo;
  final String initialRole;

  const CustomerLoginScreen({
    super.key,
    this.redirectTo,
    this.initialRole = 'customer',
  });

  @override
  Widget build(BuildContext context) {
    return AuthGateScreen(
      initialRole: initialRole,
      redirectTo: redirectTo,
    );
  }
}
