/// `POST /api/v1/orders/preview-points` (`ExpectedPointsResponse`).
///
/// Both numbers come straight from the backend: [pointBase] is the goods
/// total after the voucher (shipping excluded) and [expectedPoints] is
/// derived from it (per-10.000₫, doubled for a first delivered order,
/// capped per order). Never recompute either on the client — and these are
/// only *expected* points: they are credited when the order reaches
/// `DELIVERED`.
class ExpectedPoints {
  const ExpectedPoints({required this.expectedPoints, required this.pointBase});

  final int expectedPoints;
  final double pointBase;
}
