import 'package:flutter/foundation.dart' show immutable;

import '../../core/utils/currency_utils.dart';

/// Categorized failure reasons returned by [ExpressionEvaluator.evaluate].
enum EvalErrorReason {
  empty('Enter an amount'),
  malformed('Finish expression'),
  divisionByZero('Cannot divide by zero'),
  negative('Amount cannot be negative');

  const EvalErrorReason(this.message);

  /// Plain inline hint displayed in the check-in sheet (`C5`).
  final String message;
}

/// Result of evaluating an inline check-in arithmetic expression.
@immutable
sealed class EvalResult {
  const EvalResult();
}

/// Successful evaluation yielding a finite, non-negative amount rounded to
/// paise (`AD-2`).
final class EvalValid extends EvalResult {
  const EvalValid(this.value);

  final double value;

  @override
  bool operator ==(Object other) => other is EvalValid && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'EvalValid($value)';
}

/// Failed evaluation carrying a typed [EvalErrorReason] and inline message.
final class EvalError extends EvalResult {
  const EvalError(this.reason);

  final EvalErrorReason reason;

  String get message => reason.message;

  @override
  bool operator ==(Object other) =>
      other is EvalError && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;

  @override
  String toString() => 'EvalError($reason)';
}

/// Pure-Dart deterministic recursive-descent arithmetic evaluator (`AD-5`, `FR-5`).
///
/// Supports `+`, `-`, `*`, `/`, decimal numbers, and unary `+`/`-` with
/// standard `*`/`/` before `+`/`-` precedence, rounding valid outputs via
/// [roundToPaise].
class ExpressionEvaluator {
  const ExpressionEvaluator();

  static const double _zeroEpsilon = 1e-12;

  /// Safe upper magnitude (`< 2^53 / 100`) guaranteeing exact paise rounding
  /// without saturating 64-bit `double.round()` (`AD-2`).
  static const double maxSupportedAmount = 9e13;

  /// Evaluates [input] and returns either [EvalValid] or [EvalError].
  EvalResult evaluate(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const EvalError(EvalErrorReason.empty);
    }

    final tokens = _tokenize(trimmed);
    if (tokens == null || tokens.isEmpty) {
      return const EvalError(EvalErrorReason.malformed);
    }

    final parser = _Parser(tokens);
    final ast = parser.parse();
    if (ast == null) {
      return const EvalError(EvalErrorReason.malformed);
    }

    try {
      final raw = _evalNode(ast);
      if (!raw.isFinite || raw.abs() > maxSupportedAmount) {
        return const EvalError(EvalErrorReason.malformed);
      }
      final rounded = roundToPaise(raw);
      if (rounded < 0.0) {
        return const EvalError(EvalErrorReason.negative);
      }
      return EvalValid(rounded);
    } on _DivisionByZeroSignal {
      return const EvalError(EvalErrorReason.divisionByZero);
    }
  }

  List<_Token>? _tokenize(String source) {
    final tokens = <_Token>[];
    var i = 0;

    while (i < source.length) {
      final ch = source[i];
      if (_isWhitespace(ch)) {
        i++;
        continue;
      }

      switch (ch) {
        case '+':
          tokens.add(const _Token(_TokenType.plus));
          i++;
        case '-':
          tokens.add(const _Token(_TokenType.minus));
          i++;
        case '*':
          tokens.add(const _Token(_TokenType.multiply));
          i++;
        case '/':
          tokens.add(const _Token(_TokenType.divide));
          i++;
        default:
          if (_isDigit(ch) || ch == '.') {
            final start = i;
            var sawDot = false;
            var digitsBeforeDot = 0;
            var digitsAfterDot = 0;

            while (i < source.length) {
              final c = source[i];
              if (_isDigit(c)) {
                if (sawDot) {
                  digitsAfterDot++;
                } else {
                  digitsBeforeDot++;
                }
                i++;
              } else if (c == '.') {
                if (sawDot) {
                  // Multiple dots in a single number (e.g. `1.2.3`).
                  return null;
                }
                sawDot = true;
                i++;
              } else {
                break;
              }
            }

            if (sawDot && digitsAfterDot == 0) {
              // Trailing or standalone dot (e.g. `420000.` or `.`).
              return null;
            }
            if (digitsBeforeDot == 0 && digitsAfterDot == 0) {
              return null;
            }

            final lexeme = source.substring(start, i);
            final parsed = double.tryParse(lexeme);
            if (parsed == null || !parsed.isFinite) {
              return null;
            }
            tokens.add(_Token(_TokenType.number, numberValue: parsed));
          } else {
            return null;
          }
      }
    }

    return tokens;
  }

  double _evalNode(_Expr node) {
    return switch (node) {
      _NumberExpr(:final value) => value,
      _UnaryExpr(:final isNegated, :final operand) =>
        isNegated ? -_evalNode(operand) : _evalNode(operand),
      _BinaryExpr(:final op, :final left, :final right) => () {
          final lhs = _evalNode(left);
          final rhs = _evalNode(right);
          return switch (op) {
            _TokenType.plus => lhs + rhs,
            _TokenType.minus => lhs - rhs,
            _TokenType.multiply => lhs * rhs,
            _TokenType.divide => () {
                if (rhs.abs() < _zeroEpsilon) {
                  throw const _DivisionByZeroSignal();
                }
                return lhs / rhs;
              }(),
            _ => throw StateError('Unexpected binary operator: $op'),
          };
        }(),
    };
  }

  static bool _isWhitespace(String ch) =>
      ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r';

  static bool _isDigit(String ch) {
    final code = ch.codeUnitAt(0);
    return code >= 48 && code <= 57;
  }
}

enum _TokenType { number, plus, minus, multiply, divide }

class _Token {
  const _Token(this.type, {this.numberValue});

  final _TokenType type;
  final double? numberValue;
}

sealed class _Expr {
  const _Expr();
}

final class _NumberExpr extends _Expr {
  const _NumberExpr(this.value);
  final double value;
}

final class _UnaryExpr extends _Expr {
  const _UnaryExpr({required this.isNegated, required this.operand});
  final bool isNegated;
  final _Expr operand;
}

final class _BinaryExpr extends _Expr {
  const _BinaryExpr({
    required this.op,
    required this.left,
    required this.right,
  });

  final _TokenType op;
  final _Expr left;
  final _Expr right;
}

class _DivisionByZeroSignal implements Exception {
  const _DivisionByZeroSignal();
}

class _Parser {
  _Parser(this._tokens);

  final List<_Token> _tokens;
  int _pos = 0;

  bool get _isAtEnd => _pos >= _tokens.length;

  _Token get _current => _tokens[_pos];

  _Expr? parse() {
    final expr = _parseExpr();
    if (expr == null || !_isAtEnd) {
      return null;
    }
    return expr;
  }

  // expr -> term (('+' | '-') term)*
  _Expr? _parseExpr() {
    final first = _parseTerm();
    if (first == null) return null;
    var left = first;

    while (!_isAtEnd &&
        (_current.type == _TokenType.plus ||
            _current.type == _TokenType.minus)) {
      final op = _current.type;
      _pos++;
      final right = _parseTerm();
      if (right == null) return null;
      left = _BinaryExpr(op: op, left: left, right: right);
    }

    return left;
  }

  // term -> unary (('*' | '/') unary)*
  _Expr? _parseTerm() {
    final first = _parseUnary();
    if (first == null) return null;
    var left = first;

    while (!_isAtEnd &&
        (_current.type == _TokenType.multiply ||
            _current.type == _TokenType.divide)) {
      final op = _current.type;
      _pos++;
      final right = _parseUnary();
      if (right == null) return null;
      left = _BinaryExpr(op: op, left: left, right: right);
    }

    return left;
  }

  // unary -> ('+' | '-') unary | number
  _Expr? _parseUnary() {
    if (_isAtEnd) return null;

    if (_current.type == _TokenType.plus || _current.type == _TokenType.minus) {
      final isNegated = _current.type == _TokenType.minus;
      _pos++;
      final operand = _parseUnary();
      if (operand == null) return null;
      return _UnaryExpr(isNegated: isNegated, operand: operand);
    }

    if (_current.type == _TokenType.number) {
      final value = _current.numberValue!;
      _pos++;
      return _NumberExpr(value);
    }

    return null;
  }
}
