import '../../domain/entities/support_request.dart';

/// Backend `SupportRequestResponse`. `claimedBy` is always null for customers
/// and not read here.
SupportRequest supportRequestFromJson(Map<String, dynamic> json) {
  final createdAt = json['createdAt'] as String?;
  final status = _statusFromJson(json['status'] as String?);
  final replacementOrderId = json['replacementOrderId'] as String?;
  return SupportRequest(
    id: json['id'] as String? ?? '',
    isRefund: json['type'] == 'REFUND',
    reason: _reasonFromJson(json['reason'] as String?),
    status: status,
    createdAt: (createdAt == null ? null : DateTime.tryParse(createdAt)) ?? DateTime.now(),
    bankName: json['bankName'] as String?,
    accountNumber: json['accountNumber'] as String?,
    accountHolder: json['accountHolder'] as String?,
    refundAmount: (json['refundAmount'] as num?)?.toDouble(),
    proofImageUrl: json['proofImageUrl'] as String?,
    description: json['description'] as String?,
    items: [
      for (final e in (json['items'] as List? ?? const []).cast<Map<String, dynamic>>())
        MissingItem(
          orderItemId: e['orderItemId'] as String? ?? '',
          quantity: (e['quantity'] as num?)?.toInt() ?? 0,
        ),
    ],
    evidenceUrls: (json['evidenceUrls'] as List? ?? const []).cast<String>(),
    responseText: json['responseText'] as String?,
    replacementOrderId: replacementOrderId,
    // `cause` is set with the first replacement order and outlives it.
    isReplacementCancelled:
        status == SupportRequestStatus.inProgress && json['cause'] != null && replacementOrderId == null,
    rejectReason: json['rejectReason'] as String?,
  );
}

SupportRequestReason _reasonFromJson(String? value) => switch (value) {
  'CANCELLED_PAID' => SupportRequestReason.cancelledPaid,
  'DELIVERY_RETURNED' => SupportRequestReason.deliveryReturned,
  'LATE_DELIVERY' => SupportRequestReason.lateDelivery,
  'MISSING_ITEM' => SupportRequestReason.missingItem,
  _ => SupportRequestReason.unknown,
};

SupportRequestStatus _statusFromJson(String? value) => switch (value) {
  'PENDING' => SupportRequestStatus.pending,
  'COMPLETED' => SupportRequestStatus.completed,
  'REJECTED' => SupportRequestStatus.rejected,
  // Also any status this build doesn't know: the shop has it, no outcome yet.
  _ => SupportRequestStatus.inProgress,
};
