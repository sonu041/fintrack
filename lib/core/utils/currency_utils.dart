import 'package:intl/intl.dart';

/// Rounds a monetary amount to 2 decimal places (paise precision, AD-2).
///
/// Rejects non-finite values ([double.nan], [double.infinity],
/// [double.negativeInfinity]) with an [ArgumentError].
double roundToPaise(double value) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, 'value', 'Amount must be finite.');
  }
  final rounded = (value * 100).round() / 100.0;
  return rounded == 0 ? 0.0 : rounded;
}

/// Formats Indian Rupee (INR) amounts using `en_IN` lakh/crore grouping.
///
/// Whole rupee amounts omit trailing `.00` (`₹12,50,000`), while amounts with
/// non-zero fractional paise retain 2 decimal places (`₹12,50,000.50`).
class InrFormatter {
  InrFormatter._();

  static final NumberFormat _wholeFormat = NumberFormat.decimalPatternDigits(
    locale: 'en_IN',
    decimalDigits: 0,
  );

  static final NumberFormat _paiseFormat = NumberFormat.decimalPatternDigits(
    locale: 'en_IN',
    decimalDigits: 2,
  );

  /// Formats [amount] in INR (`₹`) with Indian grouping up to 2 decimal places.
  ///
  /// When [withPlus] is `true`, strictly positive rounded amounts are prefixed
  /// with `+₹`. Zero always formats as `₹0`, and negative amounts format as
  /// `-₹...`. Throws [ArgumentError] if [amount] is NaN or infinite.
  static String format(double amount, {bool withPlus = false}) {
    final rounded = roundToPaise(amount);
    final totalPaise = (rounded.abs() * 100).round();

    if (totalPaise == 0) {
      return '₹0';
    }

    final hasPaise = totalPaise % 100 != 0;
    final formattedNumber = hasPaise
        ? _paiseFormat.format(rounded.abs())
        : _wholeFormat.format(rounded.abs());

    final String prefix;
    if (rounded < 0) {
      prefix = '-';
    } else if (withPlus) {
      prefix = '+';
    } else {
      prefix = '';
    }

    return '$prefix₹$formattedNumber';
  }
}
