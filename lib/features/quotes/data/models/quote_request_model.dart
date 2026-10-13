import '../../domain/entities/quote_request.dart';

QuoteStatus _statusFromJson(String? value) {
  return QuoteStatus.values.firstWhere((s) => s.name == value, orElse: () => QuoteStatus.pending);
}

class QuoteDetailModel {
  const QuoteDetailModel({required this.productId, required this.productName, required this.quantity});

  final String productId;
  final String productName;
  final int quantity;

  factory QuoteDetailModel.fromJson(Map<String, dynamic> json) {
    return QuoteDetailModel(
      productId: json['productId'] as String,
      productName: json['productName'] as String,
      quantity: (json['quantity'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => {'productId': productId, 'productName': productName, 'quantity': quantity};

  QuoteDetail toEntity() => QuoteDetail(productId: productId, productName: productName, quantity: quantity);
}

class QuoteRequestModel {
  const QuoteRequestModel({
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
  final List<QuoteDetailModel> details;

  factory QuoteRequestModel.fromJson(Map<String, dynamic> json) {
    return QuoteRequestModel(
      id: json['id'] as String,
      content: json['content'] as String,
      status: _statusFromJson(json['status'] as String?),
      createdAt: DateTime.parse(json['createdAt'] as String),
      details: (json['details'] as List? ?? const [])
          .map((e) => QuoteDetailModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'content': content,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'details': details.map((e) => e.toJson()).toList(),
  };

  QuoteRequest toEntity() {
    return QuoteRequest(
      id: id,
      content: content,
      status: status,
      createdAt: createdAt,
      details: details.map((e) => e.toEntity()).toList(),
    );
  }
}
