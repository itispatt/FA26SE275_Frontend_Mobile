import '../../domain/entities/loyalty.dart';

class LoyaltyTransactionsResponse {
  const LoyaltyTransactionsResponse({required this.data, required this.hasNextPage, required this.totalCount});

  final List<LoyaltyTransaction> data;
  final bool hasNextPage;
  final int totalCount;
}
