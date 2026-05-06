enum SubscriptionStatus { active, paused, expired }

class VendorSubscriptionModel {
  final String id;
  final String userAlias;
  final String frequency; // 'Daily', 'Weekly', 'Weekdays'
  final DateTime nextRun;
  final SubscriptionStatus status;
  final List<String> items;
  final double dailyAmount;
  final String? pauseReason;

  VendorSubscriptionModel({
    required this.id,
    required this.userAlias,
    required this.frequency,
    required this.nextRun,
    required this.status,
    required this.items,
    required this.dailyAmount,
    this.pauseReason,
  });

  VendorSubscriptionModel copyWith({
    String? id,
    String? userAlias,
    String? frequency,
    DateTime? nextRun,
    SubscriptionStatus? status,
    List<String>? items,
    double? dailyAmount,
    String? pauseReason,
  }) {
    return VendorSubscriptionModel(
      id: id ?? this.id,
      userAlias: userAlias ?? this.userAlias,
      frequency: frequency ?? this.frequency,
      nextRun: nextRun ?? this.nextRun,
      status: status ?? this.status,
      items: items ?? this.items,
      dailyAmount: dailyAmount ?? this.dailyAmount,
      pauseReason: pauseReason ?? this.pauseReason,
    );
  }
}
