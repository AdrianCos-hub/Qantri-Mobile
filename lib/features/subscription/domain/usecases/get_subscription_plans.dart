import '../entities/subscription_plan_entity.dart';
import '../repositories/subscription_repository.dart';

class GetSubscriptionPlans {
  final SubscriptionRepository _repository;

  GetSubscriptionPlans(this._repository);

  Future<List<SubscriptionPlanEntity>> call() {
    return _repository.getSubscriptionPlans();
  }
}
