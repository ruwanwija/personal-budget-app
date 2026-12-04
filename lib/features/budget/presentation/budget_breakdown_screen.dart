import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pfm_budget_app/app/theme.dart';
import 'package:pfm_budget_app/core/formatting/currency_formatter.dart';
import 'package:pfm_budget_app/core/providers/app_providers.dart';
import 'package:pfm_budget_app/features/budget/data/budget_repository.dart';
import 'package:pfm_budget_app/features/budget/domain/variance_calculator.dart';
import 'package:pfm_budget_app/features/budget/presentation/widgets/shortfall_reason_box.dart';
import 'package:pfm_budget_app/features/budget/presentation/widgets/subsection_row.dart';

class BudgetBreakdownScreen extends ConsumerStatefulWidget {
  const BudgetBreakdownScreen({
    super.key,
    this.cycleIdOverride,
    this.categoryFilter,
  });

  final int? cycleIdOverride;
  final BudgetCategoryType? categoryFilter;

  @override
  ConsumerState<BudgetBreakdownScreen> createState() =>
      _BudgetBreakdownScreenState();
}

class _BudgetBreakdownScreenState extends ConsumerState<BudgetBreakdownScreen> {
  final Map<int, bool> _expandedCategories = {};

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesProvider);
    final snapshotAsync = widget.cycleIdOverride != null
        ? ref.watch(cycleBudgetSnapshotProvider(widget.cycleIdOverride!))
        : ref.watch(activeBudgetSnapshotProvider);
    final filter = widget.categoryFilter;

    return Scaffold(
      appBar: AppBar(
        leading: widget.cycleIdOverride == null
            ? IconButton(
                tooltip: 'Back to Dashboard',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.go('/dashboard'),
              )
            : null,
        title: Text(
          widget.cycleIdOverride != null
              ? 'Archived Breakdown'
              : filter != null
                  ? switch (filter) {
                      BudgetCategoryType.savings => 'Savings and Investments',
                      BudgetCategoryType.wants => 'Wants',
                      BudgetCategoryType.needs => 'Needs',
                    }
                  : 'Budget Breakdown',
        ),
        actions: [
          if (widget.cycleIdOverride == null && filter != null)
            TextButton.icon(
              onPressed: () => context.go('/budget'),
              icon: const Icon(Icons.grid_view_rounded, size: 18),
              label: const Text('Show All'),
            ),
        ],
      ),
      body: snapshotAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading budget: $err')),
        data: (snapshot) {
          if (snapshot == null) {
            return const Center(child: Text('No active budget cycle found.'));
          }

          final readOnly = snapshot.cycle.isClosed;
          final visibleCategories = filter != null
              ? snapshot.categories.where((c) => c.type == filter).toList()
              : snapshot.categories;
          final allExpanded = visibleCategories.every(
            (c) => filter != null || (_expandedCategories[c.id] ?? false),
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              // Category Progress Tabs
              if (widget.cycleIdOverride == null) ...[
                for (final cat in snapshot.categories) ...[
                  _CategoryTabCard(
                    category: cat,
                    currencyFormat: prefs.currencyFormat,
                    isActive: filter == cat.type,
                    onTap: () {
                      if (filter == cat.type) {
                        context.go('/budget');
                      } else {
                        context.go('/budget?category=${cat.type.storageKey}');
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 6),
              ],
              _AllocationSummaryBanner(
                snapshot: snapshot,
                currencyFormat: prefs.currencyFormat,
              ),
              if (filter == null && visibleCategories.length > 1) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Showing ${visibleCategories.length} budget sections',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          for (final c in visibleCategories) {
                            _expandedCategories[c.id] = !allExpanded;
                          }
                        });
                      },
                      child: Text(
                        allExpanded ? 'Collapse All' : 'Expand All',
                      ),
                    ),
                  ],
                ),
              ] else
                const SizedBox(height: 12),
              for (final cat in visibleCategories) ...[
                _CategoryCard(
                  category: cat,
                  snapshot: snapshot,
                  currencyFormat: prefs.currencyFormat,
                  readOnly: readOnly,
                  isExpanded:
                      filter != null || (_expandedCategories[cat.id] ?? false),
                  collapsible: filter == null,
                  onToggleExpand: () {
                    setState(() {
                      _expandedCategories[cat.id] =
                          !(_expandedCategories[cat.id] ?? false);
                    });
                  },
                ),
                const SizedBox(height: 14),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _CategoryTabCard extends StatelessWidget {
  const _CategoryTabCard({
    required this.category,
    required this.currencyFormat,
    required this.isActive,
    required this.onTap,
  });

  final CategoryBudgetSummary category;
  final CurrencyFormatStyle currencyFormat;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = category.variance;
    final pct = v.utilizationRatio.clamp(0.0, 1.0);
    final diffColor = AppTheme.varianceColor(context, v.difference);
    final barColor = v.isOverspent
        ? AppColors.negativeRed
        : category.type == BudgetCategoryType.savings
            ? AppColors.positiveGreen
            : AppColors.brandDeepGreen;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isActive
              ? AppColors.brandDeepGreen
              : Colors.grey.withValues(alpha: 0.2),
          width: isActive ? 2 : 1,
        ),
      ),
      color: isActive ? AppColors.brandMint.withValues(alpha: 0.35) : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    category.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppColors.brandDeepGreen
                          : Colors.grey.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      CurrencyFormatter.formatPercent(category.shareOfIncome),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isActive ? Colors.white : null,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 6,
                  backgroundColor: Colors.grey.withValues(alpha: 0.18),
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${category.actualTotal == 0 ? '-' : CurrencyFormatter.format(category.actualTotal, style: currencyFormat)} / ${CurrencyFormatter.format(category.allocatedAmount, style: currencyFormat)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    CurrencyFormatter.format(
                      v.difference,
                      style: currencyFormat,
                      showPlusSign: true,
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: diffColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllocationSummaryBanner extends StatelessWidget {
  const _AllocationSummaryBanner({
    required this.snapshot,
    required this.currencyFormat,
  });

  final CycleBudgetSnapshot snapshot;
  final CurrencyFormatStyle currencyFormat;

  @override
  Widget build(BuildContext context) {
    final g = snapshot.guardrail;
    final Color bg;
    final Color fg;
    final IconData icon;
    final String message;

    if (g.isOverAllocated) {
      bg = AppTheme.varianceBackground(context, -1);
      fg = AppColors.negativeRed;
      icon = Icons.error_outline;
      message =
          'Category allocations exceed income by ${CurrencyFormatter.format(g.unallocatedBalance.abs(), style: currencyFormat)}';
    } else if (g.hasUnallocatedBalance) {
      bg = AppColors.warningBgLight;
      fg = AppColors.warningAmber;
      icon = Icons.info_outline;
      message =
          'Unallocated balance remaining: ${CurrencyFormatter.format(g.unallocatedBalance, style: currencyFormat)}';
    } else {
      bg = AppTheme.varianceBackground(context, 1);
      fg = AppColors.positiveGreen;
      icon = Icons.check_circle_outline;
      message =
          '100% of ${CurrencyFormatter.format(g.totalIncome, style: currencyFormat)} income allocated';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends ConsumerWidget {
  const _CategoryCard({
    required this.category,
    required this.snapshot,
    required this.currencyFormat,
    required this.readOnly,
    required this.isExpanded,
    required this.collapsible,
    required this.onToggleExpand,
  });

  final CategoryBudgetSummary category;
  final CycleBudgetSnapshot snapshot;
  final CurrencyFormatStyle currencyFormat;
  final bool readOnly;
  final bool isExpanded;
  final bool collapsible;
  final VoidCallback onToggleExpand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = category.variance;
    final diffColor = AppTheme.varianceColor(context, v.difference);
    final diffBg = AppTheme.varianceBackground(context, v.difference);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            color: AppColors.brandDeepGreen.withValues(alpha: 0.06),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: collapsible ? onToggleExpand : null,
                        child: Row(
                          children: [
                            if (collapsible) ...[
                              Icon(
                                isExpanded
                                    ? Icons.keyboard_arrow_down
                                    : Icons.keyboard_arrow_right,
                                size: 20,
                              ),
                              const SizedBox(width: 4),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    category.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    '${CurrencyFormatter.formatPercent(category.shareOfIncome)} of monthly income • ${category.subsections.length} items',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!readOnly)
                      IconButton(
                        tooltip: 'Edit category budget',
                        icon: const Icon(Icons.edit_outlined, size: 19),
                        onPressed: () => _showEditCategoryAllocationDialog(
                          context,
                          ref,
                          category,
                        ),
                      ),
                    if (!readOnly)
                      FilledButton.tonalIcon(
                        onPressed: () => _showAddSubsectionDialog(
                          context,
                          ref,
                          categoryId: category.id,
                          title: 'Add Item to ${category.name}',
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add'),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _MiniStat(
                      label: 'Allocated',
                      value: CurrencyFormatter.format(
                        category.allocatedAmount,
                        style: currencyFormat,
                      ),
                    ),
                    _MiniStat(
                      label: 'Actual',
                      value: category.actualTotal == 0
                          ? '-'
                          : CurrencyFormatter.format(
                              category.actualTotal,
                              style: currencyFormat,
                            ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: diffBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Difference',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: diffColor.withValues(alpha: 0.85),
                                ),
                              ),
                              Text(
                                CurrencyFormatter.format(
                                  v.difference,
                                  style: currencyFormat,
                                  showPlusSign: true,
                                ),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: diffColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (category.subsectionAllocationDelta.abs() > 0.01) ...[
                  const SizedBox(height: 8),
                  Text(
                    category.subsectionAllocationDelta < 0
                        ? 'Note: Subsections total ${CurrencyFormatter.format(category.subsectionAllocatedTotal, style: currencyFormat)} (${CurrencyFormatter.format(category.subsectionAllocationDelta.abs(), style: currencyFormat)} over category allocation).'
                        : 'Unassigned within category: ${CurrencyFormatter.format(category.subsectionAllocationDelta, style: currencyFormat)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: category.subsectionAllocationDelta < 0
                              ? AppColors.warningAmber
                              : Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ],
                if (isExpanded &&
                    category.type == BudgetCategoryType.savings &&
                    snapshot.shortfall.isShortfallActive &&
                    category.actualTotal > 0)
                  ShortfallReasonBox(
                    shortfall: snapshot.shortfall,
                    currencyFormat: currencyFormat,
                    readOnly: readOnly,
                    onReasonChanged: (text) {
                      ref.read(budgetRepositoryProvider).saveShortfallReason(
                            cycleId: snapshot.cycle.id,
                            shortfallAmount: snapshot.shortfall.shortfallAmount,
                            reasonText: text,
                          );
                    },
                  ),
              ],
            ),
          ),
          if (isExpanded) ...[
            if (category.subsections.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No subsections yet. Tap "Add" to create one.'),
              )
            else
              for (final node in category.subsections)
                if (node.isParent)
                  NestedSubsectionTile(
                    parentNode: node,
                    currencyFormat: currencyFormat,
                    readOnly: readOnly,
                    onAddChild: () => _showAddSubsectionDialog(
                      context,
                      ref,
                      categoryId: category.id,
                      parentId: node.id,
                      title: 'Add Sub-item under ${node.name}',
                    ),
                    onRenameParent: () => _showRenameDialog(context, ref, node),
                    onDeleteParent: () => _confirmDelete(context, ref, node),
                    childBuilder: (child) => _buildLeafRow(
                      context,
                      ref,
                      child,
                      indent: true,
                    ),
                  )
                else
                  _buildLeafRow(context, ref, node, indent: false),
          ],
        ],
      ),
    );
  }

  Widget _buildLeafRow(
    BuildContext context,
    WidgetRef ref,
    SubsectionNode node, {
    required bool indent,
  }) {
    final isMonthlySavings = category.type == BudgetCategoryType.savings &&
        node.name.trim().toLowerCase() == 'monthly savings';
    return SubsectionRow(
      key: ValueKey('sub_${node.id}'),
      node: node,
      currencyFormat: currencyFormat,
      readOnly: readOnly,
      indent: indent,
      actualPresetOptions:
          isMonthlySavings ? const [5000.0, 10000.0, 15000.0] : null,
      onOpenMeals: () => context.go('/meals'),
      onOpenEntries: () => _showEntriesSheet(context, ref, node),
      onAddChild: indent
          ? null
          : () => _showAddSubsectionDialog(
                context,
                ref,
                categoryId: node.categoryId,
                parentId: node.id,
                title: 'Add Sub-item under ${node.name}',
              ),
      onRename: () => _showRenameDialog(context, ref, node),
      onDelete: () => _confirmDelete(context, ref, node),
      onValuesChanged: (alloc, actual) async {
        final result = await ref
            .read(budgetRepositoryProvider)
            .updateSubsectionValues(
              subsectionId: node.id,
              allocatedAmount: alloc,
              actualAmount: actual,
            );
        await ref.read(notificationServiceProvider).checkAndNotifyThreshold(
              cycleId: snapshot.cycle.id,
              subsectionId: node.id,
              subsectionName: result.subsectionName,
              variance: result.variance,
              prefs: ref.read(preferencesProvider),
            );
      },
      onEditFinished: category.type == BudgetCategoryType.savings && !readOnly
          ? (alloc, actual) async {
              await ref.read(budgetRepositoryProvider).updateSubsectionValues(
                    subsectionId: node.id,
                    allocatedAmount: alloc,
                    actualAmount: actual,
                  );
              if (!context.mounted) return;
              await _promptShortfallReasonIfNeeded(
                context: context,
                ref: ref,
                cycleId: snapshot.cycle.id,
                currencyFormat: currencyFormat,
              );
            }
          : null,
    );
  }

  Future<void> _showEditCategoryAllocationDialog(
    BuildContext context,
    WidgetRef ref,
    CategoryBudgetSummary cat,
  ) async {
    final ctrl = TextEditingController(
      text: CurrencyFormatter.formatCompactInput(cat.allocatedAmount),
    );
    final confirmed = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Allocate ${cat.name}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [NonNegativeDecimalInputFormatter()],
          decoration: const InputDecoration(labelText: 'Allocated Budget'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, double.tryParse(ctrl.text.trim()) ?? 0.0),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (confirmed != null) {
      await ref.read(budgetRepositoryProvider).updateCategoryAllocation(
            categoryId: cat.id,
            allocatedAmount: confirmed,
          );
      if (cat.type == BudgetCategoryType.savings && context.mounted) {
        await _promptShortfallReasonIfNeeded(
          context: context,
          ref: ref,
          cycleId: snapshot.cycle.id,
          currencyFormat: currencyFormat,
        );
      }
    }
  }

  Future<void> _showAddSubsectionDialog(
    BuildContext context,
    WidgetRef ref, {
    required int categoryId,
    int? parentId,
    required String title,
  }) async {
    final nameCtrl = TextEditingController();
    final allocCtrl = TextEditingController(text: '0');

    final result = await showDialog<(String, double)>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Item Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: allocCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [NonNegativeDecimalInputFormatter()],
              decoration: const InputDecoration(labelText: 'Allocated Budget'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final alloc = double.tryParse(allocCtrl.text.trim()) ?? 0.0;
              Navigator.pop(ctx, (name, alloc));
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    allocCtrl.dispose();

    if (result != null) {
      await ref.read(budgetRepositoryProvider).addSubsection(
            categoryId: categoryId,
            parentId: parentId,
            name: result.$1,
            allocatedAmount: result.$2,
          );
    }
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    WidgetRef ref,
    SubsectionNode node,
  ) async {
    final ctrl = TextEditingController(text: node.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Item'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newName != null && newName.isNotEmpty) {
      await ref
          .read(budgetRepositoryProvider)
          .renameSubsection(node.id, newName);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    SubsectionNode node,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${node.name}"?'),
        content: Text(
          node.isParent
              ? 'This will remove the group and all ${node.children.length} nested sub-items.'
              : 'This item will be removed from the active cycle.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.negativeRed,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(budgetRepositoryProvider).deleteSubsection(node.id);
    }
  }

  void _showEntriesSheet(
    BuildContext context,
    WidgetRef ref,
    SubsectionNode node,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _SubsectionEntriesSheet(
        node: node,
        cycleId: snapshot.cycle.id,
        currencyFormat: currencyFormat,
        isSavings: category.type == BudgetCategoryType.savings,
      ),
    );
  }
}

Future<void> _promptShortfallReasonIfNeeded({
  required BuildContext context,
  required WidgetRef ref,
  required int cycleId,
  required CurrencyFormatStyle currencyFormat,
}) async {
  final latest =
      await ref.read(budgetRepositoryProvider).getCycleBudgetSnapshot(cycleId);
  if (latest == null ||
      !latest.shortfall.isShortfallActive ||
      !context.mounted) {
    return;
  }
  final reason = await showShortfallReasonDialog(
    context: context,
    shortfall: latest.shortfall,
    currencyFormat: currencyFormat,
  );
  if (reason != null) {
    await ref.read(budgetRepositoryProvider).saveShortfallReason(
          cycleId: latest.cycle.id,
          shortfallAmount: latest.shortfall.shortfallAmount,
          reasonText: reason,
        );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: Colors.grey.shade600),
          ),
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _SubsectionEntriesSheet extends ConsumerStatefulWidget {
  const _SubsectionEntriesSheet({
    required this.node,
    required this.cycleId,
    required this.currencyFormat,
    required this.isSavings,
  });

  final SubsectionNode node;
  final int cycleId;
  final CurrencyFormatStyle currencyFormat;
  final bool isSavings;

  @override
  ConsumerState<_SubsectionEntriesSheet> createState() =>
      _SubsectionEntriesSheetState();
}

class _SubsectionEntriesSheetState
    extends ConsumerState<_SubsectionEntriesSheet> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _addEntry() async {
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount <= 0) return;
    final res = await ref.read(budgetRepositoryProvider).addSubsectionEntry(
          subsectionId: widget.node.id,
          amount: amount,
          note: _noteCtrl.text.trim(),
        );
    await ref.read(notificationServiceProvider).checkAndNotifyThreshold(
          cycleId: widget.cycleId,
          subsectionId: widget.node.id,
          subsectionName: res.subsectionName,
          variance: res.variance,
          prefs: ref.read(preferencesProvider),
        );
    _amountCtrl.clear();
    _noteCtrl.clear();
    if (widget.isSavings && mounted) {
      await _promptShortfallReasonIfNeeded(
        context: context,
        ref: ref,
        cycleId: widget.cycleId,
        currencyFormat: widget.currencyFormat,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(subsectionEntriesProvider(widget.node.id));
    final dateFmt = DateFormat('MMM d, h:mm a');

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${widget.node.name} — Expense Entries',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Logged entries automatically sum into the Actual Amount.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [NonNegativeDecimalInputFormatter()],
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(labelText: 'Note (optional)'),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _addEntry,
                child: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: entriesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text('Error: $e'),
              data: (entries) {
                if (entries.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text('No itemized entries logged yet.'),
                    ),
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        CurrencyFormatter.format(
                          e.amount,
                          style: widget.currencyFormat,
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${e.note.isEmpty ? 'Expense' : e.note} • ${dateFmt.format(e.entryDate)}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.negativeRed,
                        ),
                        onPressed: () async {
                          await ref
                              .read(budgetRepositoryProvider)
                              .deleteSubsectionEntry(
                                entryId: e.id,
                                subsectionId: widget.node.id,
                              );
                          if (widget.isSavings && context.mounted) {
                            await _promptShortfallReasonIfNeeded(
                              context: context,
                              ref: ref,
                              cycleId: widget.cycleId,
                              currencyFormat: widget.currencyFormat,
                            );
                          }
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
