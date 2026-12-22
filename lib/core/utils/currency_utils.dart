/// A whole number with `.`-grouped thousands, e.g. `9905` → `9.905`. Use it for points and counts so
/// they group the same way as prices.
String formatThousands(num value) {
  final negative = value < 0;
  final digits = value.abs().round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '${negative ? '-' : ''}$buffer';
}

/// Formats a VND amount with `.`-grouped thousands and the `đ` suffix, e.g.
/// `50.000đ`. The single price format for the customer app — use this rather
/// than `toStringAsFixed(0)` so a price reads the same on every screen.
String formatVnd(num value) => '${formatThousands(value)}đ';
