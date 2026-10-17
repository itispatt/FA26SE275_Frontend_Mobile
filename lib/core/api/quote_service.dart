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
      content: 'I need a bulk quote for a wedding event with 200 guests.',
      status: QuoteStatus.responded,
      createdAt: DateTime.now().subtract(const Duration(days: 14)),
      details: const [QuoteDetailModel(productId: 'p1', productName: 'Bread Flour 1kg', quantity: 50)],
    ),
    QuoteRequestModel(
      id: 'q2',
      content: 'Need a monthly supply quote for a small bakery.',
      status: QuoteStatus.pending,
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
      details: const [
        QuoteDetailModel(productId: 'p3', productName: 'Caster Sugar 1kg', quantity: 20),
        QuoteDetailModel(productId: 'p2', productName: 'Cake Flour 1kg', quantity: 30),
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
      throw Exception('Failed to load quote requests: $e');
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
      throw Exception('Failed to create quote request: $e');
    }
  }
}
