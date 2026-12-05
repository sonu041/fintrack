import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../data/db/app_database.dart';
import '../../data/db/tables.dart';
import '../../data/repositories/category_repository.dart';
import 'category_visuals.dart';

/// Modal bottom sheet for creating or editing a dynamic asset category.
class CategoryFormSheet extends ConsumerStatefulWidget {
  const CategoryFormSheet({
    super.key,
    this.existing,
  });

  final Category? existing;

  /// Opens the create/edit sheet and returns `true` if a category was saved.
  static Future<bool?> show(
    BuildContext context, {
    Category? existing,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => CategoryFormSheet(existing: existing),
    );
  }

  @override
  ConsumerState<CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends ConsumerState<CategoryFormSheet> {
  late final TextEditingController _nameController;
  late LiquidityType _liquidity;
  late String _colorHex;
  String? _iconKey;
  String? _nameError;
  bool _isSaving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _liquidity = existing?.liquidity ?? LiquidityType.liquid;
    _colorHex = existing?.colorHex ?? kCategorySwatches.first;
    _iconKey = existing?.iconKey;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;

    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _nameError = 'Category name cannot be empty.';
      });
      return;
    }

    setState(() {
      _nameError = null;
      _isSaving = true;
    });

    final repo = ref.read(categoryRepositoryProvider);
    try {
      if (_isEditing) {
        await repo.updateCategory(
          id: widget.existing!.id,
          name: trimmed,
          liquidity: _liquidity,
          iconKey: _iconKey,
          colorHex: _colorHex,
        );
      } else {
        await repo.createCategory(
          name: trimmed,
          liquidity: _liquidity,
          iconKey: _iconKey,
          colorHex: _colorHex,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on CategoryException catch (e) {
      if (!mounted) return;
      setState(() {
        _nameError = e.message;
        _isSaving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _nameError = 'Could not save category locally. Please try again.';
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isEditing ? 'Edit Category' : 'New Category',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed:
                      _isSaving ? null : () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Name',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colors.inkSecondary,
                  ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              autofocus: !_isEditing,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_nameError != null) {
                  setState(() => _nameError = null);
                }
              },
              decoration: InputDecoration(
                hintText: 'e.g., Sovereign Gold',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Liquidity',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colors.inkSecondary,
                  ),
            ),
            const SizedBox(height: 8),
            _LiquiditySegmentedToggle(
              selected: _liquidity,
              onChanged: (value) => setState(() => _liquidity = value),
            ),
            const SizedBox(height: 20),
            Text(
              'Color',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colors.inkSecondary,
                  ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final hex in kCategorySwatches)
                  _ColorSwatchButton(
                    hex: hex,
                    selected: _colorHex.toUpperCase() == hex.toUpperCase(),
                    onTap: () => setState(() => _colorHex = hex),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Icon (optional)',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colors.inkSecondary,
                  ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _IconOptionButton(
                  label: 'None',
                  icon: null,
                  selected: _iconKey == null,
                  accentColor: parseCategoryColor(_colorHex, colors.accentPrimary),
                  onTap: () => setState(() => _iconKey = null),
                ),
                for (final entry in kCategoryIcons.entries)
                  _IconOptionButton(
                    label: entry.key,
                    icon: entry.value,
                    selected: _iconKey == entry.key,
                    accentColor:
                        parseCategoryColor(_colorHex, colors.accentPrimary),
                    onTap: () => setState(() => _iconKey = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _isSaving ? null : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _isSaving ? null : _submit,
                    child: Text(_isEditing ? 'Save Changes' : 'Create Category'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LiquiditySegmentedToggle extends StatelessWidget {
  const _LiquiditySegmentedToggle({
    required this.selected,
    required this.onChanged,
  });

  final LiquidityType selected;
  final ValueChanged<LiquidityType> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: colors.borderHairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              label: 'Liquid',
              selected: selected == LiquidityType.liquid,
              accent: colors.accentLiquid,
              onTap: () => onChanged(LiquidityType.liquid),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentButton(
              label: 'Locked',
              selected: selected == LiquidityType.locked,
              accent: colors.accentLocked,
              onTap: () => onChanged(LiquidityType.locked),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusSm + 2),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTheme.minTapTarget),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? colors.surfaceRaised : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm + 2),
            border: selected ? Border.all(color: accent) : null,
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: selected ? accent : colors.inkSecondary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
          ),
        ),
      ),
    );
  }
}

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.hex,
    required this.selected,
    required this.onTap,
  });

  final String hex;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final raw = parseCategoryColor(hex, colors.accentPrimary);
    final displayColor = adaptiveSwatchColor(raw, Theme.of(context).brightness);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Color $hex',
      child: InkWell(
        borderRadius: BorderRadius.circular(9999),
        onTap: onTap,
        child: SizedBox(
          width: AppTheme.minTapTarget,
          height: AppTheme.minTapTarget,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: displayColor,
                shape: BoxShape.circle,
                border: selected
                    ? Border.all(color: colors.inkPrimary, width: 2.5)
                    : Border.all(color: colors.borderHairline),
              ),
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: Colors.white,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _IconOptionButton extends StatelessWidget {
  const _IconOptionButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final effectiveAccent =
        adaptiveSwatchColor(accentColor, Theme.of(context).brightness);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Icon $label',
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minWidth: AppTheme.minTapTarget,
            minHeight: AppTheme.minTapTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: selected
                ? effectiveAccent.withValues(alpha: 0.14)
                : colors.surfaceSubtle,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(
              color: selected ? effectiveAccent : colors.borderHairline,
            ),
          ),
          child: Center(
            widthFactor: 1,
            child: icon != null
                ? Icon(
                    icon,
                    size: 20,
                    color: selected ? effectiveAccent : colors.inkSecondary,
                  )
                : Text(
                    'Dot',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: selected
                              ? effectiveAccent
                              : colors.inkSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
          ),
        ),
      ),
    );
  }
}
