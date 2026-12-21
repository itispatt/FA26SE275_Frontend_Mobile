import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_error.dart';

/// Vietnamese message per backend `ApiResponse.code` for the order /
/// voucher / payment / shipping flow. Keyed on `code` — never on the
/// backend's English `message` — because the message is free text that can
/// change, while the code is the enum name.
const Map<String, String> _messagesByCode = {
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
  'REFUND_NOT_ALLOWED': 'Đơn này không còn đủ điều kiện hoàn tiền, hoặc đã có yêu cầu đang xử lý.',
  // One code for several causes; the app's own checks leave these two.
  'INVALID_REQUEST_STATE': 'Đơn đã đổi trạng thái hoặc đã có yêu cầu đang xử lý, nên không gửi thêm được.',
  'FILE_REQUIRED': 'Ảnh không hợp lệ, hãy chọn ảnh khác.',
  'FILE_TOO_LARGE': 'Ảnh quá lớn (tối đa 5MB).',
  'INVALID_FILE_TYPE': 'Chỉ nhận ảnh JPG, PNG hoặc WEBP.',
  'FILE_STORAGE_FAILED': 'Không lưu được ảnh, vui lòng thử lại.',
  'INVALID_FILE_URL': 'Ảnh bằng chứng không hợp lệ, hãy xóa và tải lại ảnh.',

  // Payment (PayOS)
  'PAYMENT_NOT_FOUND': 'Không tìm thấy thông tin thanh toán của đơn hàng.',
  'PAYMENT_NOT_PAYOS': 'Đơn hàng này không thanh toán qua PayOS.',
  'PAYMENT_NOT_PENDING': 'Đơn hàng này không còn ở trạng thái chờ thanh toán.',
  'PAYOS_CREATE_LINK_FAILED': 'Không tạo được liên kết thanh toán, vui lòng thử lại.',
  'SYSTEM_RECEIPT_CATEGORY_MISSING': 'Hệ thống đang gặp sự cố cấu hình. Vui lòng liên hệ cửa hàng.',
};

/// Product and Warehouse use these codes for many different cases, so only
/// the backend's `message` tells them apart (see [_messagesByBackendText]).
const Set<String> _sharedCodes = {'CONFLICT', 'NOT_FOUND', 'INVALID_REQUEST'};

/// Vietnamese text for errors with a [_sharedCodes] code or no code at all,
/// keyed on the backend's exact message, so an entry stops working if the
/// backend rewords it. Temporary: move a case to [_messagesByCode] once it
/// has its own code. Only cases a customer can reach; the web app's
/// `apiErrorPhrases.ts` has the staff ones (`FE/ERROR_CLASSIFICATION.csv`).
const Map<String, String> _messagesByBackendText = {
  // Product
  'Active unit was not found for this product': 'Đơn vị của sản phẩm không còn được sử dụng. Hãy chọn đơn vị khác.',
  'Product has no active base unit': 'Có sản phẩm hiện chưa bán được. Vui lòng chọn sản phẩm khác.',
  'Product or category was not found': 'Không tìm thấy sản phẩm, có thể đã ngừng bán.',
  'Brand filter cannot exceed 255 characters': 'Từ khóa tìm kiếm không được dài quá 255 ký tự.',
  'Product name search cannot exceed 255 characters': 'Từ khóa tìm kiếm không được dài quá 255 ký tự.',
  'Product search cannot exceed 255 characters': 'Từ khóa tìm kiếm không được dài quá 255 ký tự.',
  'Product or combo component is discontinued or incomplete': 'Có sản phẩm trong đơn đã ngừng bán.',

  // Stock
  'Converted stock quantity exceeds the database precision limit': 'Số lượng quá lớn. Hãy giảm số lượng.',
  'Order reservation is no longer active': 'Đơn không còn được giữ hàng nên không thể tạo lại liên kết thanh toán.',
  'Số lượng hàng giảm giá sắp hết hạn đã thay đổi. Vui lòng kiểm tra giỏ hàng và đặt lại đơn.':
      'Số lượng hàng giảm giá sắp hết hạn đã thay đổi. Vui lòng kiểm tra giỏ hàng và đặt lại đơn.',
  'A stock-out lot is missing; inventory cannot be restored safely':
      'Chưa hủy được đơn do lỗi dữ liệu kho. Vui lòng liên hệ cửa hàng.',

  // Framework errors, no code
  'Authentication is required or the access token is invalid or expired':
      'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
  'Access denied': 'Bạn không có quyền thực hiện thao tác này.',
  'Media was modified by another request. Please retry.': 'Dữ liệu vừa được thay đổi. Hãy tải lại và thử lại.',
  'Uploaded file or request exceeds the allowed size': 'Tệp tải lên quá lớn.',

  // Refund form `@Valid` messages, already Vietnamese
  'Vui lòng chọn ngân hàng': 'Vui lòng chọn ngân hàng.',
  'Vui lòng nhập số tài khoản': 'Vui lòng nhập số tài khoản.',
  'Số tài khoản gồm 6-20 chữ số': 'Số tài khoản gồm 6-20 chữ số.',
  'Vui lòng nhập tên chủ tài khoản': 'Vui lòng nhập tên chủ tài khoản.',
};

/// Same as [_messagesByBackendText], for messages that end with an id.
const Map<String, String> _messagesByBackendPrefix = {
  'Inventory adjustment would make stock negative for product: ':
      'Kho hàng đang có lỗi dữ liệu. Vui lòng liên hệ cửa hàng.',
  'Product is discontinued: ': 'Có sản phẩm trong đơn đã ngừng bán.',
  'Lot is locked by an active stocktake: ': 'Kho đang kiểm kê sản phẩm của đơn này. Vui lòng thử lại sau.',
};

String? _translateBackendText(String? text) {
  if (text == null) return null;
  final exact = _messagesByBackendText[text];
  if (exact != null) return exact;
  for (final entry in _messagesByBackendPrefix.entries) {
    if (text.startsWith(entry.key)) return entry.value;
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

/// The Vietnamese message for [error], from its `code`, or from the backend's
/// text when the code is shared or missing. Null when there is none yet.
String? knownApiErrorMessage(Object error) {
  final code = backendErrorCode(error);
  if (code != null && !_sharedCodes.contains(code)) return _messagesByCode[code];
  return _translateBackendText(backendErrorMessage(error));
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
