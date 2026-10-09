enum QuoteStatus { pending, responded }

QuoteStatus _statusFromJson(String? value) {
  return QuoteStatus.values.firstWhere((s) => s.name == value, orElse: () => QuoteStatus.pending);
}

class QuoteDetail {
  const QuoteDetail({required this.productId, required this.productName, required this.quantity});

  final String productId;
  final String productName;
  final int quantity;

  factory QuoteDetail.fromJson(Map<String, dynamic> json) {
    return QuoteDetail(
      productId: json['productId'] as String,
      productName: json['productName'] as String,
      quantity: (json['quantity'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => {'productId': productId, 'productName': productName, 'quantity': quantity};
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

  factory QuoteRequest.fromJson(Map<String, dynamic> json) {
    return QuoteRequest(
      id: json['id'] as String,
      content: json['content'] as String,
      status: _statusFromJson(json['status'] as String?),
      createdAt: DateTime.parse(json['createdAt'] as String),
      details: (json['details'] as List? ?? const []).map((e) => QuoteDetail.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'content': content,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'details': details.map((e) => e.toJson()).toList(),
      };
}
