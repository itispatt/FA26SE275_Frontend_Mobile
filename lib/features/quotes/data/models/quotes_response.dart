import '../../domain/entities/quote_request.dart';

class QuotesResponse {
  const QuotesResponse({required this.data, required this.hasNextPage, required this.totalCount});

  final List<QuoteRequest> data;
  final bool hasNextPage;
  final int totalCount;
}
