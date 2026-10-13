/// Built from the selected products/quantities in the request form;
/// `QuoteService.create` turns this into a persisted [QuoteRequest].
class CreateQuoteDetailDTO {
  const CreateQuoteDetailDTO({required this.productId, required this.productName, required this.quantity});

  final String productId;
  final String productName;
  final int quantity;

  Map<String, dynamic> toJson() => {'productId': productId, 'productName': productName, 'quantity': quantity};
}

class CreateQuoteRequestDTO {
  const CreateQuoteRequestDTO({required this.content, required this.details});

  final String content;
  final List<CreateQuoteDetailDTO> details;

  Map<String, dynamic> toJson() => {'content': content, 'details': details.map((e) => e.toJson()).toList()};
}
