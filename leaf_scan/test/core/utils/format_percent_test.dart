// test/core/utils/format_percent_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/utils/format_percent.dart';

void main() {
  test('نسب صحيحة من غير كسور', () {
    expect(formatPercent(0.87), '87%');
    expect(formatPercent(0.5), '50%');
    expect(formatPercent(1), '100%');
    expect(formatPercent(0), '0%');
  });

  test('نسب بكسر عشري واحد', () {
    expect(formatPercent(0.082), '8.2%');
  });

  test('قيم برا النطاق بتتقص', () {
    expect(formatPercent(1.5), '100%');
    expect(formatPercent(-0.2), '0%');
  });
}
