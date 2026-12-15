import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

final customerAuthControllerProvider = Provider<AuthController>((ref) {
  return ref.read(authControllerProvider.notifier);
});
