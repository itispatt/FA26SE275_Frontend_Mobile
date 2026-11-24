/// Mirrors the backend's `LoyaltyTransactionType` enum exactly
/// (`loyalty/enums/LoyaltyTransactionType.java`).
enum LoyaltyTransactionType { welcome, orderEarn, aiSpend, aiRefundError, aiRefundPurchase, unknown }

/// `GET /api/v1/customers/me/loyalty` — the signed-in customer's current
/// point balance, plus the AI feature prices that balance is spent against.
class LoyaltyBalance {
  const LoyaltyBalance({required this.balance, required this.ingredientImagePrice, required this.recipeVideoPrice});

  final int balance;
  final int ingredientImagePrice;
  final int recipeVideoPrice;
}

/// One row of `GET /api/v1/customers/me/loyalty/transactions`.
class LoyaltyTransaction {
  const LoyaltyTransaction({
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

  /// Positive = credit, negative = debit.
  final int points;

  /// Balance right after this transaction.
  final int balanceAfter;
  final String? note;

  /// Only set for `orderEarn` / `aiRefundPurchase` rows.
  final String? orderId;
  final DateTime createdAt;
}
