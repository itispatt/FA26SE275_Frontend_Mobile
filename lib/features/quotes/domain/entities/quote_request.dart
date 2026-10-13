enum QuoteStatus { pending, responded }

/// Never fetched/paginated independently of its parent [QuoteRequest], so
/// this stays a bare class rather than a separate top-level DTO.
class QuoteDetail {
  const QuoteDetail({required this.productId, required this.productName, required this.quantity});

  final String productId;
  final String productName;
  final int quantity;
}

class QuoteRequest {
  const QuoteRequest({
    required this.id,
    required this.content,
    required this.status,
    required this.createdAt,
    required this.details,
  });

  final String id;
  final String content;
  final QuoteStatus status;
  final DateTime createdAt;
  final List<QuoteDetail> details;
}
