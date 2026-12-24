import 'package:flutter_test/flutter_test.dart';
import 'package:ticket_master/core/format.dart';

void main() {
  group('formatMoney', () {
    test('uses the cedi symbol and two decimals', () {
      expect(formatMoney(0), 'GH₵ 0.00');
      expect(formatMoney(49.99), 'GH₵ 49.99');
    });

    test('groups thousands', () {
      expect(formatMoney(1234.5), 'GH₵ 1,234.50');
      expect(formatMoney(1000000), 'GH₵ 1,000,000.00');
    });

    test('accepts ints and doubles', () {
      expect(formatMoney(10), 'GH₵ 10.00');
      expect(formatMoney(10.5), 'GH₵ 10.50');
    });
  });
}
