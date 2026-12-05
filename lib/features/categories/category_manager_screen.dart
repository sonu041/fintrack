import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/category_repository.dart';
import 'category_form_sheet.dart';
import 'category_visuals.dart';

/// Category Manager screen for creating, editing, archiving, and unarchiving
/// dynamic asset categories offline.
class CategoryManagerScreen extends ConsumerStatefulWidget {
  const CategoryManagerScreen({super.key});

  @override
  ConsumerState<CategoryManagerScreen> createState() =>
      _CategoryManagerScreenState();
}

class _CategoryManagerScreenState extends ConsumerState<CategoryManagerScreen> {
  int? _confirmArchiveId;
  int? _collisionCategoryId;
  String? _collisionError;
  final TextEditingController _renameController = TextEditingController();
  bool _isMutating = false;

  @override
  void dispose() {
    _renameController.dispose();
    super.dispose();
  }

  Future<void> _confirmArchive(Category category) async {
    if (_isMutating) return;
    setState(() => _isMutating = true);
    try {
      await ref.read(categoryRepositoryProvider).archiveCategory(category.id);
      if (!mounted) return;
      setState(() {
        _confirmArchiveId = null;
        _isMutating = false;
      });
    } finally {
      if (mounted && _isMutating) {
        setState(() => _isMutating = false);
      }
    }
  }

  Future<void> _unarchive(Category category, {String? renamedTo}) async {
    if (_isMutating) return;
    setState(() => _isMutating = true);

    try {
      await ref.read(categoryRepositoryProvider).unarchiveCategory(
            category.id,
            renamedTo: renamedTo,
          );
      if (!mounted) return;
      setState(() {
        _collisionCategoryId = null;
        _collisionError = null;
        _renameController.clear();
        _isMutating = false;
      });
    } on CategoryUnarchiveCollisionException catch (e) {
      if (!mounted) return;
      setState(() {
        _collisionCategoryId = category.id;
        _collisionError = e.message;
        if (_renameController.text.trim().isEmpty || renamedTo == null) {
          _renameController.text = '${category.name} (Restored)';
        }
        _isMutating = false;
      });
    } on CategoryException catch (e) {
      if (!mounted) return;
      setState(() {
        _collisionCategoryId = category.id;
        _collisionError = e.message;
      });
    } finally {
      if (mounted && _isMutating) {
        setState(() => _isMutating = false);
      }
    }
  }

  String _formatEntryCount(int count) {
    return count == 1 ? '1 entry' : '$count entries';
  }

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final activeAsync = ref.watch(activeCategoriesProvider);
    final archivedAsync = ref.watch(archivedCategoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Category Manager'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: () => CategoryFormSheet.show(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _SectionHeader(
            title: 'Active Categories',
            count: activeAsync.asData?.value.length,
          ),
          const SizedBox(height: 8),
          activeAsync.when(
            data: (items) {
              if (items.isEmpty) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No active categories',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Add a new category or unarchive an existing one below.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => CategoryFormSheet.show(context),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('New Category'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  for (final item in items) ...[
                    _ActiveCategoryCard(
                      item: item,
                      entryCountLabel: _formatEntryCount(item.entryCount),
                      isConfirmingArchive:
                          _confirmArchiveId == item.category.id,
                      isMutating: _isMutating,
                      onEdit: () => CategoryFormSheet.show(
                        context,
                        existing: item.category,
                      ),
                      onRequestArchive: () => setState(() {
                        _confirmArchiveId =
                            _confirmArchiveId == item.category.id
                                ? null
                                : item.category.id;
                      }),
                      onCancelArchive: () =>
                          setState(() => _confirmArchiveId = null),
                      onConfirmArchive: () => _confirmArchive(item.category),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Failed to load categories: $err',
                  style: TextStyle(color: colors.accentDanger),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeader(
            title: 'Archived Categories',
            count: archivedAsync.asData?.value.length,
          ),
          const SizedBox(height: 8),
          archivedAsync.when(
            data: (items) {
              if (items.isEmpty) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Archived categories keep their historical valuations safe '
                      'and can be restored anytime.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  for (final item in items) ...[
                    _ArchivedCategoryCard(
                      item: item,
                      entryCountLabel: _formatEntryCount(item.entryCount),
                      hasCollision: _collisionCategoryId == item.category.id,
                      collisionError: _collisionCategoryId == item.category.id
                          ? _collisionError
                          : null,
                      renameController: _renameController,
                      isMutating: _isMutating,
                      onUnarchive: () => _unarchive(item.category),
                      onRenameAndUnarchive: () => _unarchive(
                        item.category,
                        renamedTo: _renameController.text,
                      ),
                      onCancelRename: () => setState(() {
                        _collisionCategoryId = null;
                        _collisionError = null;
                        _renameController.clear();
                      }),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (err, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Failed to load archived categories: $err',
                  style: TextStyle(color: colors.accentDanger),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    return Row(
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (count != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: colors.surfaceSubtle,
              borderRadius: BorderRadius.circular(9999),
            ),
            child: Text(
              '$count',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.inkSecondary,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ActiveCategoryCard extends StatelessWidget {
  const _ActiveCategoryCard({
    required this.item,
    required this.entryCountLabel,
    required this.isConfirmingArchive,
    required this.isMutating,
    required this.onEdit,
    required this.onRequestArchive,
    required this.onCancelArchive,
    required this.onConfirmArchive,
  });

  final CategoryWithEntryCount item;
  final String entryCountLabel;
  final bool isConfirmingArchive;
  final bool isMutating;
  final VoidCallback onEdit;
  final VoidCallback onRequestArchive;
  final VoidCallback onCancelArchive;
  final VoidCallback onConfirmArchive;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final category = item.category;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CategoryBadge(
                  colorHex: category.colorHex,
                  iconKey: category.iconKey,
                  fallbackColor: colors.accentPrimary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              category.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(width: 8),
                          LiquidityPill(liquidity: category.liquidity),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        entryCountLabel,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit ${category.name}',
                  onPressed: isMutating ? null : onEdit,
                  icon: Icon(
                    Icons.edit_outlined,
                    color: colors.inkSecondary,
                  ),
                ),
                IconButton(
                  tooltip: 'Archive ${category.name}',
                  onPressed: isMutating ? null : onRequestArchive,
                  icon: Icon(
                    Icons.archive_outlined,
                    color: colors.inkSecondary,
                  ),
                ),
              ],
            ),
            if (isConfirmingArchive) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  border: Border.all(color: colors.borderHairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Archive removes it from Dashboard; history stays safe.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.inkPrimary,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: isMutating ? null : onCancelArchive,
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: isMutating ? null : onConfirmArchive,
                          child: const Text('Archive'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ArchivedCategoryCard extends StatelessWidget {
  const _ArchivedCategoryCard({
    required this.item,
    required this.entryCountLabel,
    required this.hasCollision,
    required this.collisionError,
    required this.renameController,
    required this.isMutating,
    required this.onUnarchive,
    required this.onRenameAndUnarchive,
    required this.onCancelRename,
  });

  final CategoryWithEntryCount item;
  final String entryCountLabel;
  final bool hasCollision;
  final String? collisionError;
  final TextEditingController renameController;
  final bool isMutating;
  final VoidCallback onUnarchive;
  final VoidCallback onRenameAndUnarchive;
  final VoidCallback onCancelRename;

  @override
  Widget build(BuildContext context) {
    final colors = FinTrackColors.of(context);
    final category = item.category;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Opacity(
                  opacity: 0.72,
                  child: CategoryBadge(
                    colorHex: category.colorHex,
                    iconKey: category.iconKey,
                    fallbackColor: colors.inkMuted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              category.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(color: colors.inkSecondary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          LiquidityPill(liquidity: category.liquidity),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Archived ${category.archivedDate ?? ''} · $entryCountLabel',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: isMutating ? null : onUnarchive,
                  child: const Text('Unarchive'),
                ),
              ],
            ),
            if (hasCollision) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  border: Border.all(
                    color: colors.accentDanger.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (collisionError != null)
                      Text(
                        collisionError!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colors.accentDanger,
                            ),
                      ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: renameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'New category name',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: isMutating ? null : onCancelRename,
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: isMutating ? null : onRenameAndUnarchive,
                          child: const Text('Rename & Unarchive'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
