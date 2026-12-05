import '../entities/subscription_plan_entity.dart';
import '../repositories/subscription_repository.dart';

class GetSubscriptionPlans {
  final SubscriptionRepository repository;

  const GetSubscriptionPlans(this.repository);

  Future<List<SubscriptionPlanEntity>> call() async {
    return await repository.getSubscriptionPlans();
  }
}
