import 'api_error.dart';

/// Vietnamese message per backend `ApiResponse.code` for the order /
/// voucher / payment / shipping flow. Keyed on `code` — never on the
/// backend's English `message` — because the message is free text that can
/// change, while the code is the enum name.
const Map<String, String> _messagesByCode = {
  // Account (`CustomerErrorCode`)
  'CUSTOMER_PROFILE_NOT_FOUND': 'Không tìm thấy hồ sơ khách hàng. Vui lòng đăng xuất rồi đăng nhập lại.',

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
};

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

/// The Vietnamese message for [error]'s backend `code`, or null when the code
/// is missing or unmapped — for services that otherwise prefix their own
/// "Không thể …: " context onto the backend's message.
String? knownApiErrorMessage(Object error) => _messagesByCode[backendErrorCode(error)];

/// Message a customer can act on. Order of preference: a known `code`, then
/// the backend's own `message` (DTO-validation failures only carry that),
/// then [fallback]. Never `error.toString()` — a raw `DioException` dump
/// ("DioException [bad response]: …") means nothing to a customer.
String apiErrorMessage(Object error, {String fallback = 'Có lỗi xảy ra, vui lòng thử lại.'}) {
  final byCode = _messagesByCode[backendErrorCode(error)];
  if (byCode != null) return byCode;
  return backendErrorMessage(error, fallback: fallback) ?? fallback;
}

/// Message to show for any error a screen catches. The `core/api` services
/// rethrow failures as `Exception('Không thể … : <detail>')` — that text is
/// already Vietnamese and in context, so it is shown minus Dart's
/// `Exception: ` prefix. A raw [DioException] goes through
/// [apiErrorMessage]. Anything else (platform errors, `StateError`, a
/// detail that is itself a Dio dump) falls back to [fallback], so a stack
/// trace or `DioException [...]` string never reaches the customer.
String displayErrorMessage(Object error, {String fallback = 'Có lỗi xảy ra, vui lòng thử lại.'}) {
  if (backendErrorCode(error) != null || backendErrorMessage(error) != null) {
    return apiErrorMessage(error, fallback: fallback);
  }
  const prefix = 'Exception: ';
  final text = error.toString();
  if (error is Exception && text.startsWith(prefix)) {
    final message = text.substring(prefix.length).trim();
    if (message.isNotEmpty && !message.contains('DioException')) return message;
  }
  return fallback;
}
