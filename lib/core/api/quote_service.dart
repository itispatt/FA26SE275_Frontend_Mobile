import 'package:dio/dio.dart';
import '../network/dio_client.dart';
import '../../features/quotes/domain/entities/quote_request.dart';
import '../../features/quotes/data/models/create_quote_request_dto.dart';
import '../../features/quotes/data/models/quote_request_model.dart';
import '../../features/quotes/data/models/quotes_response.dart';

/// Class-based service for quote requests. Mock-backed until a real backend
/// exists — each method has a `// TODO` marking the real Dio call.
class QuoteService {
  QuoteService() : _dio = DioClient.instance.dio;

  // ignore: unused_field
  final Dio _dio;

  final List<QuoteRequestModel> _quotes = [
    QuoteRequestModel(
      id: 'q1',
      content: 'Tôi cần báo giá số lượng lớn cho một tiệc cưới với 200 khách.',
      status: QuoteStatus.responded,
      createdAt: DateTime.now().subtract(const Duration(days: 14)),
      details: const [QuoteDetailModel(productId: 'p1', productName: 'Bột mì làm bánh mì 1kg', quantity: 50)],
    ),
    QuoteRequestModel(
      id: 'q2',
      content: 'Cần báo giá cung cấp hàng tháng cho một tiệm bánh nhỏ.',
      status: QuoteStatus.pending,
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
      details: const [
        QuoteDetailModel(productId: 'p3', productName: 'Đường cát 1kg', quantity: 20),
        QuoteDetailModel(productId: 'p2', productName: 'Bột làm bánh 1kg', quantity: 30),
      ],
    ),
  ];
  int _nextNumber = 3;

  Future<QuotesResponse> getAll() async {
    try {
      // TODO: replace with `final res = await _dio.get(ApiConstants.quotes);`
      await Future<void>.delayed(const Duration(milliseconds: 250));
      final data = _quotes.map((m) => m.toEntity()).toList();
      return QuotesResponse(data: data, hasNextPage: false, totalCount: data.length);
    } catch (e) {
      throw Exception('Không thể tải yêu cầu báo giá: $e');
    }
  }

  Future<QuoteRequest> create(CreateQuoteRequestDTO dto) async {
    try {
      // TODO: replace with `final res = await _dio.post(ApiConstants.quotes, data: dto.toJson());`
      await Future<void>.delayed(const Duration(milliseconds: 400));
      final details = dto.details
          .map((d) => QuoteDetailModel(productId: d.productId, productName: d.productName, quantity: d.quantity))
          .toList();
      final model = QuoteRequestModel(
        id: 'q${_nextNumber++}',
        content: dto.content,
        status: QuoteStatus.pending,
        createdAt: DateTime.now(),
        details: details,
      );
      _quotes.insert(0, model);
      return model.toEntity();
    } catch (e) {
      throw Exception('Không thể tạo yêu cầu báo giá: $e');
    }
  }
}
