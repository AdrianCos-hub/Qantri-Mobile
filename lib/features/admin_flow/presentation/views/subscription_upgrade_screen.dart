import 'package:flutter/material.dart';
import '../../../subscription/presentation/views/upgrade_plan_screen.dart';

class SubscriptionUpgradeScreen extends StatelessWidget {
  final String tenantId;

  const SubscriptionUpgradeScreen({super.key, required this.tenantId});

  @override
  Widget build(BuildContext context) {
    return UpgradePlanBody(tenantId: tenantId);
  }
}
