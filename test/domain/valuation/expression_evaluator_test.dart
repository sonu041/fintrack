import 'package:fintrack/domain/valuation/expression_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const evaluator = ExpressionEvaluator();

  group('ExpressionEvaluator', () {
    test('evaluates integers, decimals, and zero accurately', () {
      expect(evaluator.evaluate('0'), const EvalValid(0.0));
      expect(evaluator.evaluate('0.00'), const EvalValid(0.0));
      expect(evaluator.evaluate('420000'), const EvalValid(420000.0));
      expect(evaluator.evaluate('420000.5'), const EvalValid(420000.5));
      expect(evaluator.evaluate('.5'), const EvalValid(0.5));
      expect(evaluator.evaluate('+420000'), const EvalValid(420000.0));
      expect(evaluator.evaluate('-0.001'), const EvalValid(0.0));
    });

    test('enforces standard * and / before + and - precedence', () {
      expect(evaluator.evaluate('100 + 50 * 2'), const EvalValid(200.0));
      expect(evaluator.evaluate('50 * 2 + 100'), const EvalValid(200.0));
      expect(evaluator.evaluate('100 - 50 / 2'), const EvalValid(75.0));
      expect(evaluator.evaluate('10 * 3 / 2 + 5'), const EvalValid(20.0));
    });

    test('rounds valid outputs to 2 decimal places via roundToPaise', () {
      expect(
        evaluator.evaluate('420000 + 25000.335'),
        const EvalValid(445000.34),
      );
      expect(evaluator.evaluate('100 / 3'), const EvalValid(33.33));
      expect(evaluator.evaluate('0.1 + 0.2'), const EvalValid(0.3));
    });

    test('handles unary signs and intermediate negative values cleanly', () {
      expect(evaluator.evaluate('100 - 200 + 300'), const EvalValid(200.0));
      expect(evaluator.evaluate('100 + -25'), const EvalValid(75.0));
      expect(evaluator.evaluate('--250'), const EvalValid(250.0));
      expect(evaluator.evaluate('-500 + 500'), const EvalValid(0.0));
    });

    test('returns empty error for blank or whitespace-only inputs', () {
      expect(
        evaluator.evaluate(''),
        const EvalError(EvalErrorReason.empty),
      );
      expect(
        evaluator.evaluate('   '),
        const EvalError(EvalErrorReason.empty),
      );
      expect(EvalErrorReason.empty.message, 'Enter an amount');
    });

    test('returns malformed error for incomplete, trailing dot, or bad syntax', () {
      for (final input in [
        '420000 +',
        '420000 -',
        '420000 *',
        '420000 /',
        '* 50',
        '/ 50',
        '+',
        '-',
        '.',
        '420000.',
        '12. + 5',
        '1.2.3',
        '1..2',
        '10 20',
        '100 + * 2',
        '10 / 0 +',
        '(100 + 20)',
        'abc',
      ]) {
        expect(
          evaluator.evaluate(input),
          const EvalError(EvalErrorReason.malformed),
          reason: 'Expected malformed for "$input"',
        );
      }
      expect(EvalErrorReason.malformed.message, 'Finish expression');
    });

    test('returns divisionByZero error when dividing by zero or near-zero', () {
      expect(
        evaluator.evaluate('420000 / 0'),
        const EvalError(EvalErrorReason.divisionByZero),
      );
      expect(
        evaluator.evaluate('420000 / 0.00'),
        const EvalError(EvalErrorReason.divisionByZero),
      );
      expect(
        evaluator.evaluate('100 / 0 + 50'),
        const EvalError(EvalErrorReason.divisionByZero),
      );
      expect(
        evaluator.evaluate('100 / 0.0000000000001'),
        const EvalError(EvalErrorReason.divisionByZero),
      );
      expect(EvalErrorReason.divisionByZero.message, 'Cannot divide by zero');
    });

    test('returns negative error when final rounded amount is below zero', () {
      expect(
        evaluator.evaluate('-500'),
        const EvalError(EvalErrorReason.negative),
      );
      expect(
        evaluator.evaluate('100 - 250'),
        const EvalError(EvalErrorReason.negative),
      );
      expect(
        evaluator.evaluate('-0.01'),
        const EvalError(EvalErrorReason.negative),
      );
      expect(EvalErrorReason.negative.message, 'Amount cannot be negative');
    });

    test('returns malformed error for finite magnitudes exceeding maxSupportedAmount', () {
      expect(
        evaluator.evaluate('90000000000000'),
        const EvalValid(90000000000000.0),
      );
      for (final oversized in [
        '100000000000000',
        '9.223372e16'.replaceAll('e16', ' * 10000000000000000'),
        '100000000 * 1000000000',
        '-100000000000000',
        '999999999999999 * 999999999999999',
      ]) {
        expect(
          evaluator.evaluate(oversized),
          const EvalError(EvalErrorReason.malformed),
          reason: 'Expected malformed for oversized "$oversized"',
        );
      }
    });
  });
}
