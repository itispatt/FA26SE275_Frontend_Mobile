import '../../domain/entities/loyalty.dart';

LoyaltyTransactionType _typeFromJson(String? value) {
  switch (value) {
    case 'WELCOME':
      return LoyaltyTransactionType.welcome;
    case 'ORDER_EARN':
      return LoyaltyTransactionType.orderEarn;
    case 'AI_SPEND':
      return LoyaltyTransactionType.aiSpend;
    case 'AI_REFUND_ERROR':
      return LoyaltyTransactionType.aiRefundError;
    case 'AI_REFUND_PURCHASE':
      return LoyaltyTransactionType.aiRefundPurchase;
    default:
      return LoyaltyTransactionType.unknown;
  }
}

class LoyaltyBalanceModel {
  const LoyaltyBalanceModel({required this.balance, required this.ingredientImagePrice, required this.recipeVideoPrice});

  final int balance;
  final int ingredientImagePrice;
  final int recipeVideoPrice;

  factory LoyaltyBalanceModel.fromJson(Map<String, dynamic> json) {
    return LoyaltyBalanceModel(
      balance: (json['balance'] as num?)?.toInt() ?? 0,
      ingredientImagePrice: (json['ingredientImagePrice'] as num?)?.toInt() ?? 0,
      recipeVideoPrice: (json['recipeVideoPrice'] as num?)?.toInt() ?? 0,
    );
  }

  LoyaltyBalance toEntity() =>
      LoyaltyBalance(balance: balance, ingredientImagePrice: ingredientImagePrice, recipeVideoPrice: recipeVideoPrice);
}

class LoyaltyTransactionModel {
  const LoyaltyTransactionModel({
    required this.id,
    required this.type,
    required this.points,
    required this.balanceAfter,
    required this.createdAt,
    this.note,
    this.orderId,
  });

  final String id;
  final LoyaltyTransactionType type;
  final int points;
  final int balanceAfter;
  final String? note;
  final String? orderId;
  final DateTime createdAt;

  factory LoyaltyTransactionModel.fromJson(Map<String, dynamic> json) {
    return LoyaltyTransactionModel(
      id: json['id'] as String,
      type: _typeFromJson(json['type'] as String?),
      points: (json['points'] as num?)?.toInt() ?? 0,
      balanceAfter: (json['balanceAfter'] as num?)?.toInt() ?? 0,
      note: json['note'] as String?,
      orderId: json['orderId'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  LoyaltyTransaction toEntity() => LoyaltyTransaction(
    id: id,
    type: type,
    points: points,
    balanceAfter: balanceAfter,
    note: note,
    orderId: orderId,
    createdAt: createdAt,
  );
}
