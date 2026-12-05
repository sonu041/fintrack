import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_utils.dart';
import '../../core/utils/date_utils.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/valuation_repository.dart';
import '../../domain/portfolio/portfolio_aggregator.dart';
import '../../domain/valuation/expression_evaluator.dart';
import '../categories/category_visuals.dart';
import '../dashboard/dashboard_providers.dart';

/// Modal bottom sheet for fast inline arithmetic valuation check-ins (`FR-5`–`FR-8`).
class InlineCheckInSheet extends ConsumerStatefulWidget {
  const InlineCheckInSheet({
    super.key,
    required this.category,
    this.initialLatestEntry,
    this.editingEntry,
  });

  final Category category;
  final ValuationEntry? initialLatestEntry;
  final ValuationEntry? editingEntry;

  /// Presents [InlineCheckInSheet] over the current screen and returns `true`
  /// when a valuation entry was persisted or updated.
  static Future<bool?> show(
    BuildContext context, {
    required Category category,
    ValuationEntry? latestEntry,
    ValuationEntry? editingEntry,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => InlineCheckInSheet(
        category: category,
        initialLatestEntry: latestEntry,
        editingEntry: editingEntry,
      ),
    );
  }

  /// Formats a numeric amount into a clean editable expression string
  /// (`420000` or `420000.5` or `420000.34`).
  static String formatCleanNumeric(double amount) {
    if (!amount.isFinite ||
        amount.abs() > ExpressionEvaluator.maxSupportedAmount) {
      return '0';
    }
    final rounded = roundToPaise(amount);
    final totalPaise = (rounded * 100).round();
    if (totalPaise == 0) return '0';
    if (totalPaise % 100 == 0) {
      return (totalPaise ~/ 100).toString();
    }
    if (totalPaise % 10 == 0) {
      return rounded.toStringAsFixed(1);
    }
    return rounded.toStringAsFixed(2);
  }

  @override
  ConsumerState<InlineCheckInSheet> createState() => _InlineCheckInSheetState();
}

class _InlineCheckInSheetState extends ConsumerState<InlineCheckInSheet> {
  static const _evaluator = ExpressionEvaluator();

  late String _selectedDate;
  late String _expr;
  bool _userEditedExpr = false;
  bool _isSaving = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    final editing = widget.editingEntry;
    if (editing != null) {
      _selectedDate = editing.entryDate;
      _expr = InlineCheckInSheet.formatCleanNumeric(editing.amount);
      return;
    }

    _selectedDate = ref.read(todayDateProvider);

    final initialEntry = widget.initialLatestEntry ??
        _resolveInitialEntry(
          entries: ref.read(allValuationEntriesProvider).asData?.value ?? const [],
          asOfDate: _selectedDate,
        );
    _expr = initialEntry != null
        ? InlineCheckInSheet.formatCleanNumeric(initialEntry.amount)
        : '';
  }

  ValuationEntry? _resolveInitialEntry({
    required List<ValuationEntry> entries,
    required String asOfDate,
  }) {
    return PortfolioAggregator.resolveEffectiveEntry(
      categoryId: widget.category.id,
      entries: entries,
      asOfDate: asOfDate,
    );
  }

  void _onDigit(String digit) {
    setState(() {
      _userEditedExpr = true;
      _submitError = null;
      final token = _trailingNumberToken(_expr);
      if (token == '0') {
        _expr = '${_expr.substring(0, _expr.length - 1)}$digit';
      } else {
        _expr = '$_expr$digit';
      }
    });
  }

  void _onDot() {
    setState(() {
      _userEditedExpr = true;
      _submitError = null;
      final token = _trailingNumberToken(_expr);
      if (token.contains('.')) {
        return;
      }
      if (token.isEmpty) {
        _expr = '${_expr}0.';
      } else {
        _expr = '$_expr.';
      }
    });
  }

  void _onOperator(String op) {
    setState(() {
      _userEditedExpr = true;
      _submitError = null;
      final trimmed = _expr.trimRight();
      if (trimmed.isEmpty) {
        if (op == '-' || op == '+') {
          _expr = op;
        }
        return;
      }

      final lastChar = trimmed[trimmed.length - 1];
      if (_isOperatorChar(lastChar)) {
        if (op == '-' && lastChar != '-' && trimmed.length > 1) {
          // Allow unary minus after a binary operator (e.g. `100 * -`).
          _expr = '$trimmed -';
        } else if (trimmed.length > 1 && _expr.endsWith(' ')) {
          // Replace the trailing binary operator cleanly.
          _expr = '${trimmed.substring(0, trimmed.length - 1)}$op ';
        }
        return;
      }

      _expr = '$trimmed $op ';
    });
  }

  void _onBackspace() {
    setState(() {
      _userEditedExpr = true;
      _submitError = null;
      if (_expr.isEmpty) return;
      if (_expr.endsWith(' ')) {
        final trimmed = _expr.trimRight();
        if (trimmed.isEmpty) {
          _expr = '';
        } else {
          _expr = trimmed.substring(0, trimmed.length - 1).trimRight();
        }
      } else {
        _expr = _expr.substring(0, _expr.length - 1);
      }
    });
  }

  void _onClear() {
    setState(() {
      _userEditedExpr = true;
      _submitError = null;
      _expr = '';
    });
  }

  void _onEquals() {
    _userEditedExpr = true;
    final result = _evaluator.evaluate(_expr);
    if (result is EvalValid) {
      setState(() {
        _submitError = null;
        _expr = InlineCheckInSheet.formatCleanNumeric(result.value);
      });
    }
  }

  Future<void> _pickDate(String today) async {
    final todayDt = parseLocalDate(today);
    final initialDt = parseLocalDate(_selectedDate);
    final firstDt = DateTime(1970, 1, 1);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDt.isAfter(todayDt) ? todayDt : initialDt,
      firstDate: firstDt,
      lastDate: todayDt,
    );

    if (picked != null && mounted) {
      setState(() {
        _submitError = null;
        _selectedDate = formatLocalDate(picked);
      });
    }
  }

  Future<void> _save({
    required double amount,
    required String today,
  }) async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
      _submitError = null;
    });

    try {
      unawaited(HapticFeedback.lightImpact().catchError((_) {}));
    } catch (_) {
      // Safe no-op on platforms/test harnesses without haptic channel support.
    }

    try {
      final repo = ref.read(valuationRepositoryProvider);
      final editing = widget.editingEntry;
      if (editing != null) {
        await repo.updateEntry(
          editing.id,
          amount,
          _selectedDate,
          todayDate: today,
        );
      } else {
        await repo.addEntry(
          widget.category.id,
          amount,
          _selectedDate,
          todayDate: today,
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on ValuationValidationException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitError = e.message;
        });
      }
    } on ValuationNotFoundException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitError = e.toString();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _submitError = 'Unable to save valuation: $e';
        });
      }
    }
  }

  static bool _isOperatorChar(String ch) =>
      ch == '+' || ch == '-' || ch == '*' || ch == '/';

  static String _trailingNumberToken(String expr) {
    var i = expr.length - 1;
    while (i >= 0) {
      final ch = expr[i];
      if ((ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) || ch == '.') {
        i--;
      } else {
        break;
      }
    }
    return expr.substring(i + 1);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<ValuationEntry>>>(
      allValuationEntriesProvider,
      (_, next) {
        if (_userEditedExpr ||
            _expr.isNotEmpty ||
            widget.initialLatestEntry != null ||
            widget.editingEntry != null) {
          return;
        }
        final entries = next.asData?.value;
        if (entries == null) return;
        final resolved = _resolveInitialEntry(
          entries: entries,
          asOfDate: _selectedDate,
        );
        if (resolved != null && mounted) {
          setState(() {
            _expr = InlineCheckInSheet.formatCleanNumeric(resolved.amount);
          });
        }
      },
    );

    final colors = FinTrackColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final today = ref.watch(todayDateProvider);
    final aggregator = ref.watch(portfolioAggregatorProvider);
    final entries =
        ref.watch(allValuationEntriesProvider).asData?.value ?? const [];

    final evalResult = _evaluator.evaluate(_expr);
    final editing = widget.editingEntry;
    final isEditing = editing != null;
    final referenceCreatedAt =
        editing?.createdAt ?? DateTime.now().toUtc().millisecondsSinceEpoch + 1;
    final referenceId = editing?.id;
    final excludeEntryId = editing?.id;

    final DeltaPreview? deltaPreview = switch (evalResult) {
      EvalValid(:final value) => aggregator.computeDeltaPreview(
          categoryId: widget.category.id,
          entries: entries,
          targetDate: _selectedDate,
          candidateAmount: value,
          referenceCreatedAt: referenceCreatedAt,
          referenceId: referenceId,
          excludeEntryId: excludeEntryId,
        ),
      EvalError() => null,
    };

    final ValuationEntry? priorContextEntry = deltaPreview != null
        ? deltaPreview.priorEntry
        : aggregator
            .computeDeltaPreview(
              categoryId: widget.category.id,
              entries: entries,
              targetDate: _selectedDate,
              candidateAmount: 0.0,
              referenceCreatedAt: referenceCreatedAt,
              referenceId: referenceId,
              excludeEntryId: excludeEntryId,
            )
            .priorEntry;

    final isFutureDate = _selectedDate.compareTo(today) > 0;
    final canSave =
        evalResult is EvalValid && !isFutureDate && !_isSaving;

    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.borderHairline,
                borderRadius: BorderRadius.circular(9999),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              CategoryBadge(
                colorHex: widget.category.colorHex,
                iconKey: widget.category.iconKey,
                fallbackColor: colors.accentPrimary,
                size: 36,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      widget.category.name,
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.inkPrimary,
                      ),
                    ),
                    LiquidityPill(liquidity: widget.category.liquidity),
                  ],
                ),
              ),
              IconButton(
                key: const Key('check-in-close-button'),
                tooltip: 'Close',
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: colors.inkSecondary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            priorContextEntry != null
                ? 'Last: ${InrFormatter.format(priorContextEntry.amount)} · ${formatShortDate(priorContextEntry.entryDate)}'
                : 'No prior valuation',
            style: textTheme.bodySmall?.copyWith(
              color: colors.inkSecondary,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: colors.surfaceSubtle,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                color: evalResult is EvalError &&
                        evalResult.reason != EvalErrorReason.empty
                    ? colors.accentDanger
                    : colors.borderHairline,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _expr.isEmpty ? '0' : _expr,
                  key: const Key('check-in-expression-text'),
                  textAlign: TextAlign.right,
                  style: textTheme.titleMedium?.copyWith(
                    color: _expr.isEmpty
                        ? colors.inkMuted
                        : colors.inkSecondary,
                    fontFeatures: AppTheme.tabularFigures,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  switch (evalResult) {
                    EvalValid(:final value) =>
                      '= ${InrFormatter.format(value)}',
                    EvalError() => '= —',
                  },
                  key: const Key('check-in-evaluated-text'),
                  textAlign: TextAlign.right,
                  style: textTheme.headlineSmall?.copyWith(
                    color: evalResult is EvalValid
                        ? colors.inkPrimary
                        : colors.inkMuted,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _PreviewStatusLine(
            evalResult: evalResult,
            deltaPreview: deltaPreview,
            submitError: _submitError,
            isFutureDate: isFutureDate,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _DatePickerChip(
                selectedDate: _selectedDate,
                todayDate: today,
                onTap: _isSaving ? null : () => _pickDate(today),
              ),
              if (_selectedDate != today)
                TextButton(
                  key: const Key('check-in-today-reset'),
                  onPressed: _isSaving
                      ? null
                      : () => setState(() {
                            _submitError = null;
                            _selectedDate = today;
                          }),
                  child: const Text('Today'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _MathKeypad(
            onDigit: _onDigit,
            onDot: _onDot,
            onOperator: _onOperator,
            onBackspace: _onBackspace,
            onClear: _onClear,
            onEquals: _onEquals,
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('check-in-save-button'),
            onPressed: canSave
                ? () => _save(
                      amount: evalResult.value,
                      today: today,
                    )
                : null,
            child: Text(isEditing ? 'Update Valuation' : 'Save Valuation'),
          ),
        ],
      ),
    );
  }
}

class _PreviewStatusLine extends StatelessWidget {
  const _PreviewStatusLine({
    required this.evalResult,
    required this.deltaPreview,
    required this.submitError,
    required this.isFutureDate,
  });

  final EvalResult evalResult;
  final DeltaPreview? deltaPreview;
  final String? submitError;
  final bool isFutureDate;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    if (submitError != null) {
      return _StatusPill(
        key: const Key('check-in-status-pill'),
        text: submitError!,
        color: colors.accentDanger,
        backgroundColor: colors.accentDanger.withValues(alpha: 0.10),
      );
    }

    if (isFutureDate) {
      return _StatusPill(
        key: const Key('check-in-status-pill'),
        text: 'Entry date cannot be in the future',
        color: colors.accentDanger,
        backgroundColor: colors.accentDanger.withValues(alpha: 0.10),
      );
    }

    switch (evalResult) {
      case EvalError(:final reason, :final message):
        final isEmpty = reason == EvalErrorReason.empty;
        final textColor = isEmpty ? colors.inkSecondary : colors.accentDanger;
        final bgColor = isEmpty
            ? colors.surfaceSubtle
            : colors.accentDanger.withValues(alpha: 0.10);
        return _StatusPill(
          key: const Key('check-in-status-pill'),
          text: message,
          color: textColor,
          backgroundColor: bgColor,
        );
      case EvalValid():
        final preview = deltaPreview!;
        final delta = preview.deltaAmount;
        final isGain = delta != null && delta > 0;
        final color = isGain ? colors.accentPrimary : colors.inkSecondary;
        final bg = isGain
            ? colors.accentPrimary.withValues(alpha: 0.12)
            : colors.surfaceSubtle;
        return Text(
          preview.formatLabel(),
          key: const Key('check-in-status-pill'),
          style: textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
            fontFeatures: AppTheme.tabularFigures,
          ),
        )._wrapInPill(bg);
    }
  }
}

extension on Widget {
  Widget _wrapInPill(Color backgroundColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      ),
      child: this,
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    super.key,
    required this.text,
    required this.color,
    required this.backgroundColor,
  });

  final String text;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _DatePickerChip extends StatelessWidget {
  const _DatePickerChip({
    required this.selectedDate,
    required this.todayDate,
    required this.onTap,
  });

  final String selectedDate;
  final String todayDate;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final label = selectedDate == todayDate
        ? 'Today, ${formatShortDate(selectedDate)}'
        : formatDisplayDate(selectedDate);

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: AppTheme.minTapTarget,
        minHeight: AppTheme.minTapTarget,
      ),
      child: Material(
        color: colors.surfaceSubtle,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          side: BorderSide(color: colors.borderHairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('check-in-date-chip'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: colors.accentPrimary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.expand_more_rounded,
                  size: 18,
                  color: colors.inkSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MathKeypad extends StatelessWidget {
  const _MathKeypad({
    required this.onDigit,
    required this.onDot,
    required this.onOperator,
    required this.onBackspace,
    required this.onClear,
    required this.onEquals,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onDot;
  final ValueChanged<String> onOperator;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final VoidCallback onEquals;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(width: 8);
    const vGap = SizedBox(height: 8);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            _KeypadButton(
              key: const Key('keypad-clear'),
              label: 'Clear',
              flex: 2,
              tone: _KeypadTone.utility,
              onPressed: onClear,
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-backspace'),
              icon: Icons.backspace_outlined,
              semanticsLabel: 'Backspace',
              tooltip: 'Backspace',
              tone: _KeypadTone.utility,
              onPressed: onBackspace,
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-divide'),
              label: '/',
              tone: _KeypadTone.operator,
              onPressed: () => onOperator('/'),
            ),
          ],
        ),
        vGap,
        Row(
          children: [
            _KeypadButton(
              key: const Key('keypad-7'),
              label: '7',
              onPressed: () => onDigit('7'),
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-8'),
              label: '8',
              onPressed: () => onDigit('8'),
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-9'),
              label: '9',
              onPressed: () => onDigit('9'),
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-multiply'),
              label: '*',
              tone: _KeypadTone.operator,
              onPressed: () => onOperator('*'),
            ),
          ],
        ),
        vGap,
        Row(
          children: [
            _KeypadButton(
              key: const Key('keypad-4'),
              label: '4',
              onPressed: () => onDigit('4'),
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-5'),
              label: '5',
              onPressed: () => onDigit('5'),
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-6'),
              label: '6',
              onPressed: () => onDigit('6'),
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-minus'),
              label: '-',
              tone: _KeypadTone.operator,
              onPressed: () => onOperator('-'),
            ),
          ],
        ),
        vGap,
        Row(
          children: [
            _KeypadButton(
              key: const Key('keypad-1'),
              label: '1',
              onPressed: () => onDigit('1'),
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-2'),
              label: '2',
              onPressed: () => onDigit('2'),
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-3'),
              label: '3',
              onPressed: () => onDigit('3'),
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-plus'),
              label: '+',
              tone: _KeypadTone.operator,
              onPressed: () => onOperator('+'),
            ),
          ],
        ),
        vGap,
        Row(
          children: [
            _KeypadButton(
              key: const Key('keypad-0'),
              label: '0',
              flex: 2,
              onPressed: () => onDigit('0'),
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-dot'),
              label: '.',
              onPressed: onDot,
            ),
            gap,
            _KeypadButton(
              key: const Key('keypad-equals'),
              label: '=',
              tone: _KeypadTone.equals,
              onPressed: onEquals,
            ),
          ],
        ),
      ],
    );
  }
}

enum _KeypadTone { digit, utility, operator, equals }

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({
    super.key,
    this.label,
    this.icon,
    this.semanticsLabel,
    this.tooltip,
    this.flex = 1,
    this.tone = _KeypadTone.digit,
    required this.onPressed,
  }) : assert(label != null || icon != null);

  final String? label;
  final IconData? icon;
  final String? semanticsLabel;
  final String? tooltip;
  final int flex;
  final _KeypadTone tone;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);

    final Color bg;
    final Color fg;
    final Color border;
    switch (tone) {
      case _KeypadTone.digit:
        bg = colors.surfaceRaised;
        fg = colors.inkPrimary;
        border = colors.borderHairline;
      case _KeypadTone.utility:
        bg = colors.surfaceSubtle;
        fg = colors.inkSecondary;
        border = colors.borderHairline;
      case _KeypadTone.operator:
        bg = colors.surfaceSubtle;
        fg = colors.accentPrimary;
        border = colors.borderHairline;
      case _KeypadTone.equals:
        bg = colors.accentPrimary.withValues(alpha: 0.14);
        fg = colors.accentPrimary;
        border = colors.accentPrimary.withValues(alpha: 0.35);
    }

    Widget child = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTheme.minTapTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: icon != null
              ? Icon(icon, size: 20, color: fg)
              : Text(
                  label!,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                ),
        ),
      ),
    );

    if (tooltip != null) {
      child = Tooltip(message: tooltip!, child: child);
    }

    return Expanded(
      flex: flex,
      child: Semantics(
        button: true,
        label: semanticsLabel ?? label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppTheme.minTapTarget,
            minHeight: AppTheme.minTapTarget,
          ),
          child: Material(
            color: bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              side: BorderSide(color: border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
