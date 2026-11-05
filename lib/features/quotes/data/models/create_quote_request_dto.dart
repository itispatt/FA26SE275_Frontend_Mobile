/// Built from the selected products/units/quantities in the request form;
/// mirrors the backend's `RequestQuoteItemRequest`.
class CreateQuoteItemDTO {
  const CreateQuoteItemDTO({required this.productUnitId, required this.quantity});

  final String productUnitId;
  final int quantity;

  Map<String, dynamic> toJson() => {'productUnitId': productUnitId, 'quantity': quantity};
}

/// Mirrors the backend's `RequestQuoteRequest`. `contactPhone` is required;
/// `contactName`/`content` are optional.
class CreateQuoteRequestDTO {
  const CreateQuoteRequestDTO({
    required this.contactPhone,
    required this.items,
    this.contactName,
    this.content,
  });

  final String contactPhone;
  final String? contactName;
  final String? content;
  final List<CreateQuoteItemDTO> items;

  Map<String, dynamic> toJson() => {
    'contactPhone': contactPhone,
    'contactName': contactName,
    'content': content,
    'items': items.map((e) => e.toJson()).toList(),
  };
}
