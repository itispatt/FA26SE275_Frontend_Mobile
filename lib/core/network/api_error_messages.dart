import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../utils/currency_utils.dart';
import 'api_error.dart';

/// Vietnamese message per backend `ApiResponse.code` for the order /
/// voucher / payment / shipping flow. Keyed on `code` — never on the
/// backend's English `message` — because the message is free text that can
/// change, while the code is the enum name.
const Map<String, String> _messagesByCode = {
  // Shared (`CommonErrorCode`)
  'VALIDATION_FAILED': 'Thông tin nhập chưa hợp lệ. Vui lòng kiểm tra lại.',
  'MALFORMED_REQUEST': 'Yêu cầu không hợp lệ. Vui lòng thử lại.',
  'CONCURRENT_MODIFICATION': 'Dữ liệu vừa được cập nhật ở nơi khác. Vui lòng tải lại rồi thử lại.',
  'UPLOAD_TOO_LARGE': 'Tệp tải lên quá lớn.',
  'INTERNAL_ERROR': 'Có lỗi hệ thống, vui lòng thử lại sau.',

  // Account (`CustomerErrorCode`)
  'CUSTOMER_PROFILE_NOT_FOUND': 'Không tìm thấy hồ sơ khách hàng. Vui lòng đăng xuất rồi đăng nhập lại.',

  'UNAUTHENTICATED': 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
  'USER_NOT_FOUND': 'Không tìm thấy tài khoản. Vui lòng đăng nhập lại.',
  'ADDRESS_NOT_FOUND': 'Không tìm thấy địa chỉ, có thể đã bị xóa.',
  'ADDRESS_LIMIT_REACHED': 'Bạn đã lưu tối đa 5 địa chỉ. Hãy xóa bớt trước khi thêm.',
  'NOTIFICATION_NOT_FOUND': 'Không tìm thấy thông báo.',

  // Allergens (`AllergenErrorCode`)
  'INVALID_ALLERGEN_SELECTION': 'Có chất gây dị ứng đã chọn không còn khả dụng. Vui lòng tải lại và chọn lại.',
  'ALLERGEN_NOT_FOUND': 'Không tìm thấy chất gây dị ứng.',

  // Recipe — a customer only reaches PUBLISHED recipes (and their own
  // PERSONAL one); a DRAFT/HIDDEN recipe answers 404 so the BE never confirms
  // it exists. Comments, ratings and bookmarks need a PUBLISHED recipe.
  'RECIPE_NOT_FOUND': 'Công thức này không còn tồn tại hoặc đã bị ẩn.',
  'RECIPE_NOT_PUBLISHED': 'Công thức này không còn tồn tại hoặc đã bị ẩn.',
  'RECIPE_ACCESS_DENIED': 'Bạn không có quyền thao tác trên công thức này.',

  // Ratings and bookmarks (`RecipeRatingErrorCode`, `RecipeBookmarkErrorCode`)
  'RATING_ALREADY_EXISTS': 'Bạn đã đánh giá công thức này rồi.',
  'RATING_NOT_FOUND': 'Không tìm thấy đánh giá của bạn, hãy tải lại trang.',
  'INVALID_RATING_SCORE': 'Hãy chọn từ 1 đến 5 sao.',
  'RATING_SCORE_REQUIRED': 'Hãy chọn từ 1 đến 5 sao.',
  'BOOKMARK_ALREADY_EXISTS': 'Công thức này đã có trong mục đã lưu.',
  'BOOKMARK_NOT_FOUND': 'Công thức này không còn trong mục đã lưu.',

  // Comments (`RecipeCommentErrorCode`)
  'COMMENT_NOT_FOUND': 'Không tìm thấy bình luận.',
  'PARENT_COMMENT_NOT_FOUND': 'Bình luận gốc không còn tồn tại.',
  'COMMENT_ACCESS_DENIED': 'Bạn chỉ có thể sửa hoặc xóa bình luận của mình.',
  'COMMENT_ALREADY_DELETED': 'Bình luận này đã bị xóa.',

  // Ingredient search
  'INVALID_SEARCH': 'Từ khóa không hợp lệ. Hãy nhập chữ hoặc số, tối đa 150 ký tự.',

  // Wholesale requests (`RequestQuoteErrorCode`)
  'REQUEST_QUOTE_NOT_FOUND': 'Không tìm thấy yêu cầu đặt sỉ.',
  'REQUEST_QUOTE_CANNOT_EDIT': 'Yêu cầu đã được nhận xử lý hoặc đã kết thúc nên không sửa được.',
  'REQUEST_QUOTE_CANNOT_CANCEL': 'Yêu cầu đã tạo đơn, bị từ chối hoặc đã hủy nên không hủy được.',
  'DUPLICATE_ITEM': 'Có sản phẩm bị lặp trong yêu cầu.',

  // Voucher (`VoucherErrorCode`) — the seven a customer can hit at
  // `/vouchers/validate`, `/orders/preview-points` and `POST /orders`.
  'VOUCHER_NOT_FOUND': 'Mã giảm giá không tồn tại.',
  'VOUCHER_NOT_ACTIVE': 'Mã giảm giá đã bị tắt.',
  'VOUCHER_NOT_STARTED': 'Mã giảm giá chưa đến thời gian áp dụng.',
  'VOUCHER_EXPIRED': 'Mã giảm giá đã hết hạn.',
  'VOUCHER_OUT_OF_STOCK': 'Mã giảm giá đã hết lượt sử dụng.',
  'VOUCHER_MIN_ORDER_NOT_MET': 'Đơn hàng chưa đạt giá trị tối thiểu để dùng mã này.',
  'VOUCHER_USAGE_LIMIT_REACHED': 'Bạn đã dùng hết số lần được phép cho mã này.',

  // Shipping / product lines
  'SHIPPING_RATE_NOT_FOUND': 'Phương thức vận chuyển đã chọn không còn khả dụng, vui lòng chọn lại.',
  'GOSHIP_UNAVAILABLE': 'Không kết nối được đơn vị vận chuyển, vui lòng thử lại sau.',
  'PRODUCT_NOT_AVAILABLE': 'Có sản phẩm trong đơn đã ngừng bán hoặc không còn khả dụng.',
  'PRODUCT_UNIT_NOT_FOUND': 'Có sản phẩm trong đơn không còn tồn tại, vui lòng xóa khỏi giỏ và thêm lại.',
  'PRODUCT_WEIGHT_MISSING': 'Có sản phẩm chưa có khối lượng nên chưa tính được phí vận chuyển.',
  'INSUFFICIENT_STOCK': 'Có sản phẩm không đủ hàng trong kho.',
  'EXPIRY_DISCOUNT_STOCK_CHANGED':
      'Số lượng hàng giảm giá sắp hết hạn đã thay đổi. Vui lòng kiểm tra giỏ hàng và đặt lại đơn.',
  'PRODUCT_DISCONTINUED': 'Có sản phẩm trong đơn đã ngừng bán.',
  'COMBO_REQUIREMENTS_INCOMPLETE': 'Có combo trong đơn tạm thời không bán được.',
  'PRODUCT_UNIT_INACTIVE': 'Đơn vị của sản phẩm không còn được sử dụng. Hãy chọn đơn vị khác.',
  'PRODUCT_BASE_UNIT_MISSING': 'Sản phẩm chưa có đơn vị gốc. Vui lòng liên hệ cửa hàng.',
  'QUANTITY_OUT_OF_RANGE': 'Số lượng quá lớn hoặc quá nhỏ.',
  'PRODUCT_NOT_FOUND': 'Không tìm thấy sản phẩm, có thể đã ngừng bán.',
  'KEYWORD_TOO_LONG': 'Từ khóa tìm kiếm không được dài quá 255 ký tự.',
  'STOCK_DATA_INCONSISTENT': 'Kho hàng đang có lỗi dữ liệu. Vui lòng liên hệ cửa hàng.',
  'FORBIDDEN': 'Bạn không có quyền thực hiện thao tác này.',
  'ORDER_RESERVATION_NOT_ACTIVE': 'Đơn không còn được giữ hàng nên không thể tạo lại liên kết thanh toán.',
  'LOT_LOCKED_BY_STOCKTAKE': 'Kho đang kiểm kê sản phẩm của đơn này. Vui lòng thử lại sau.',
  'STOCK_RESTORE_LOT_MISSING': 'Chưa hủy được đơn do lỗi dữ liệu kho. Vui lòng liên hệ cửa hàng.',

  // Cart (`CartErrorCode`)
  'CART_PRODUCT_NOT_FOUND': 'Sản phẩm đã ngừng bán hoặc không còn tồn tại.',
  'CART_UNIT_NOT_FOUND': 'Đơn vị sản phẩm không còn tồn tại.',
  'CART_UNIT_NOT_AVAILABLE': 'Đơn vị sản phẩm này hiện không được bán.',
  'CART_ITEM_NOT_FOUND': 'Sản phẩm không còn trong giỏ hàng.',
  'CART_INSUFFICIENT_STOCK': 'Sản phẩm không đủ hàng trong kho.',

  // Order
  'ORDER_NOT_FOUND': 'Không tìm thấy đơn hàng.',
  'ORDER_CANNOT_CANCEL': 'Đơn hàng đã chuyển sang bước giao hàng nên không thể hủy.',
  'ORDER_NOT_DELIVERED': 'Chỉ xác nhận đã nhận hàng được khi đơn đã giao thành công.',
  'ORDER_INVALID_STATUS_TRANSITION': 'Trạng thái đơn hàng đã thay đổi, vui lòng tải lại.',
  'CUSTOMER_NOT_FOUND': 'Không tìm thấy thông tin khách hàng.',

  // Refunds and complaints (`SupportErrorCode`)
  'REFUND_ORDER_STATUS_INVALID': 'Chỉ hoàn tiền cho đơn đã hủy hoặc đã trả hàng.',
  'REFUND_ORDER_NOT_PAID': 'Đơn này chưa thanh toán nên không có khoản cần hoàn.',
  'REFUND_ALREADY_REQUESTED': 'Đơn này đã có yêu cầu hoàn tiền.',
  'COMPLAINT_ORDER_STATUS_INVALID': 'Trạng thái đơn không cho phép khiếu nại này.',
  'COMPLAINT_REPLACEMENT_NOT_ALLOWED': 'Đơn gửi bù không báo thiếu hàng được.',
  'COMPLAINT_ITEMS_REQUIRED': 'Hãy chọn sản phẩm bị thiếu.',
  'COMPLAINT_EVIDENCE_REQUIRED': 'Hãy thêm ít nhất một ảnh.',
  'COMPLAINT_ALREADY_EXISTS': 'Đơn này đã có khiếu nại cùng lý do.',
  'COMPLAINT_ITEMS_INVALID': 'Số lượng thiếu không được lớn hơn số đã mua.',
  'FILE_REQUIRED': 'Ảnh không hợp lệ, hãy chọn ảnh khác.',
  'FILE_TOO_LARGE': 'Ảnh quá lớn (tối đa 5MB).',
  'INVALID_FILE_TYPE': 'Chỉ nhận ảnh JPG, PNG hoặc WEBP.',
  'FILE_STORAGE_FAILED': 'Không lưu được ảnh, vui lòng thử lại.',
  'INVALID_FILE_URL': 'Ảnh bằng chứng không hợp lệ, hãy xóa và tải lại ảnh.',

  // Payment (PayOS)
  'PAYMENT_NOT_FOUND': 'Không tìm thấy thông tin thanh toán của đơn hàng.',
  'PAYMENT_NOT_PAYOS': 'Đơn hàng này không thanh toán qua PayOS.',
  'PAYMENT_NOT_PENDING': 'Đơn hàng này không còn ở trạng thái chờ thanh toán.',
  'ORDER_NOT_AWAITING_PAYMENT': 'Đơn hàng không còn chờ thanh toán. Trang đơn đã được tải lại.',

  // Loyalty points (`LoyaltyErrorCode`)
  'INSUFFICIENT_POINTS': 'Bạn không đủ điểm thưởng để dùng tính năng này.',
  'PAYOS_CREATE_LINK_FAILED': 'Không tạo được liên kết thanh toán, vui lòng thử lại.',
  'SYSTEM_RECEIPT_CATEGORY_MISSING': 'Hệ thống đang gặp sự cố cấu hình. Vui lòng liên hệ cửa hàng.',
};

/// Messages that name the product or the quantity left, from the response's
/// `data`. Null when `data` lacks what the sentence needs, so the caller falls
/// back to the plain text. For a combo the `productId`/`productName` are the
/// missing component, not the combo in the cart.
String? _dynamicMessage(String code, Map<String, dynamic> data) {
  final name = data['productName'];
  switch (code) {
    case 'INSUFFICIENT_STOCK':
      final available = data['available'];
      if (name is! String || available is! num || data['quantityUnit'] != 'BASE') return null;
      if (available <= 0) return '"$name" đã hết hàng.';
      final unit = data['unitName'];
      final qty = available == available.truncate() ? available.toInt().toString() : available.toString();
      return unit is String ? '"$name" chỉ còn $qty $unit.' : '"$name" chỉ còn $qty.';
    case 'PRODUCT_DISCONTINUED':
      return name is String ? '"$name" đã ngừng bán.' : null;
    case 'COMBO_REQUIREMENTS_INCOMPLETE':
      return name is String ? '"$name" tạm thời không bán được.' : null;
    case 'PRODUCT_NOT_AVAILABLE':
      return name is String ? '"$name" hiện không còn bán.' : null;
    case 'PRODUCT_WEIGHT_MISSING':
      return name is String ? '"$name" chưa có khối lượng nên chưa tính được phí vận chuyển.' : null;
    case 'VOUCHER_MIN_ORDER_NOT_MET':
      // A BigDecimal may be serialized as a number or a string.
      final raw = data['minOrderValue'];
      final min = raw is num ? raw : (raw is String ? num.tryParse(raw) : null);
      return min == null ? null : 'Đơn hàng phải đạt tối thiểu ${formatVnd(min)} để dùng mã này.';
    case 'ADDRESS_LIMIT_REACHED':
      final max = data['max'];
      return max is num ? 'Bạn đã lưu tối đa ${max.toInt()} địa chỉ. Hãy xóa bớt trước khi thêm.' : null;
    case 'INSUFFICIENT_POINTS':
      final required = data['required'];
      final balance = data['balance'];
      if (required is! num || balance is! num) return null;
      return 'Cần ${required.toInt()} điểm để dùng tính năng này, bạn đang có ${balance.toInt()} điểm.';
  }
  return null;
}

/// Voucher error codes — lets callers drop the selected voucher (and keep the
/// rest of the form) when a voucher is what made `POST /orders` fail.
const Set<String> voucherErrorCodes = {
  'VOUCHER_NOT_FOUND',
  'VOUCHER_NOT_ACTIVE',
  'VOUCHER_NOT_STARTED',
  'VOUCHER_EXPIRED',
  'VOUCHER_OUT_OF_STOCK',
  'VOUCHER_MIN_ORDER_NOT_MET',
  'VOUCHER_USAGE_LIMIT_REACHED',
};

bool isVoucherError(Object error) => voucherErrorCodes.contains(backendErrorCode(error));

/// The Vietnamese message for [error], from its `code`. Null when there is
/// none yet (an error without a `code` is never matched on the backend's text).
String? knownApiErrorMessage(Object error) {
  final code = backendErrorCode(error);
  if (code == null) return null;
  return _dynamicMessage(code, backendErrorData(error)) ?? _messagesByCode[code];
}

/// Logs an error response that has no Vietnamese text yet, so it can be added.
void logUnmappedApiError(Object error) {
  if (error is! DioException || error.response == null) return;
  debugPrint(
    '[apiError] unmapped ${error.requestOptions.method} ${error.requestOptions.path} '
    'status=${error.response?.statusCode} code=${backendErrorCode(error)} message=${backendErrorMessage(error)}',
  );
}

/// Message a customer can act on: a known one, else [fallback] (and the error
/// is logged). Never the backend's own `message`, which is mostly English,
/// nor `error.toString()`.
String apiErrorMessage(Object error, {String fallback = 'Có lỗi xảy ra, vui lòng thử lại.'}) {
  final known = knownApiErrorMessage(error);
  if (known != null) return known;
  logUnmappedApiError(error);
  return fallback;
}

/// [apiErrorMessage] for a service that names the failed [action]
/// ("Không thể tải đơn hàng") instead of taking a whole fallback sentence.
String apiFailureMessage(String action, Object error) =>
    apiErrorMessage(error, fallback: '$action, vui lòng thử lại.');

/// Message to show for any error a screen catches. The `core/api` services
/// rethrow failures as `Exception('Không thể … : <detail>')` — that text is
/// already Vietnamese and in context, so it is shown minus Dart's
/// `Exception: ` prefix. A raw [DioException] goes through
/// [apiErrorMessage]. Anything else (platform errors, `StateError`, a
/// detail that is itself a Dio dump) falls back to [fallback], so a stack
/// trace or `DioException [...]` string never reaches the customer.
String displayErrorMessage(Object error, {String fallback = 'Có lỗi xảy ra, vui lòng thử lại.'}) {
  if (error is DioException) return apiErrorMessage(error, fallback: fallback);
  const prefix = 'Exception: ';
  final text = error.toString();
  if (error is Exception && text.startsWith(prefix)) {
    final message = text.substring(prefix.length).trim();
    if (message.isNotEmpty && !message.contains('DioException')) return message;
  }
  return fallback;
}
