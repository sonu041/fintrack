import 'package:fintrack/core/utils/currency_utils.dart';
import 'package:fintrack/core/utils/date_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('roundToPaise', () {
    test('rounds to 2 decimal places half-away-from-zero and normalizes -0.0', () {
      expect(roundToPaise(0), 0.0);
      expect(roundToPaise(-0.0), 0.0);
      expect(roundToPaise(-0.001).isNegative, isFalse);
      expect(roundToPaise(1250000), 1250000.0);
      expect(roundToPaise(1250000.5), 1250000.5);
      expect(roundToPaise(-25000.005), -25000.01);
      expect(roundToPaise(420000.124), 420000.12);
      expect(roundToPaise(420000.125), 420000.13);
    });

    test('rejects NaN and infinite values', () {
      expect(() => roundToPaise(double.nan), throwsArgumentError);
      expect(() => roundToPaise(double.infinity), throwsArgumentError);
      expect(() => roundToPaise(double.negativeInfinity), throwsArgumentError);
    });
  });

  group('InrFormatter', () {
    test('formats zero without sign or decimals', () {
      expect(InrFormatter.format(0), '₹0');
      expect(InrFormatter.format(-0.0), '₹0');
      expect(InrFormatter.format(0, withPlus: true), '₹0');
      expect(InrFormatter.format(0.001, withPlus: true), '₹0');
    });

    test('formats whole amounts with Indian lakh/crore grouping', () {
      expect(InrFormatter.format(1000), '₹1,000');
      expect(InrFormatter.format(1250000), '₹12,50,000');
      expect(InrFormatter.format(10000000), '₹1,00,00,000');
      expect(InrFormatter.format(1250000, withPlus: true), '+₹12,50,000');
    });

    test('retains 2 decimal places when fractional paise are non-zero', () {
      expect(InrFormatter.format(1250000.5), '₹12,50,000.50');
      expect(InrFormatter.format(1250000.05), '₹12,50,000.05');
      expect(InrFormatter.format(12500.5, withPlus: true), '+₹12,500.50');
    });

    test('formats negative amounts with leading minus sign before rupee symbol', () {
      expect(InrFormatter.format(-25000.005), '-₹25,000.01');
      expect(InrFormatter.format(-25000.005, withPlus: true), '-₹25,000.01');
    });

    test('rejects NaN and infinite values', () {
      expect(() => InrFormatter.format(double.nan), throwsArgumentError);
      expect(() => InrFormatter.format(double.infinity), throwsArgumentError);
      expect(
        () => InrFormatter.format(double.negativeInfinity),
        throwsArgumentError,
      );
    });
  });

  group('formatLocalDate', () {
    test('pads single-digit months and days as YYYY-MM-DD', () {
      expect(formatLocalDate(DateTime(2026, 2, 5)), '2026-02-05');
      expect(formatLocalDate(DateTime(2026, 12, 2)), '2026-12-02');
    });
  });
}
