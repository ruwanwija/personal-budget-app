import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pfm_budget_app/core/formatting/currency_formatter.dart';
import 'package:pfm_budget_app/core/providers/app_providers.dart';
import 'package:pfm_budget_app/app/theme.dart';
import 'package:pfm_budget_app/features/budget/data/budget_repository.dart';
import 'package:pfm_budget_app/features/budget/domain/variance_calculator.dart';
import 'package:pfm_budget_app/features/planner/domain/planner_models.dart';

class NextMonthPlannerScreen extends ConsumerStatefulWidget {
  const NextMonthPlannerScreen({super.key});

  @override
  ConsumerState<NextMonthPlannerScreen> createState() =>
      _NextMonthPlannerScreenState();
}

class _NextMonthPlannerScreenState
    extends ConsumerState<NextMonthPlannerScreen> {
  final _addPurposeCtrl = TextEditingController();
  final _addAmountCtrl = TextEditingController();
  BudgetCategoryType _addCategory = BudgetCategoryType.wants;
  final Map<BudgetCategoryType, bool> _expandedSections = {
    BudgetCategoryType.wants: false,
    BudgetCategoryType.needs: false,
    BudgetCategoryType.savings: false,
  };

  @override
  void dispose() {
    _addPurposeCtrl.dispose();
    _addAmountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshotAsync = ref.watch(activeBudgetSnapshotProvider);
    final savedPlan = ref.watch(nextMonthPlanProvider);
    final prefs = ref.watch(preferencesProvider);
    final fmt = prefs.currencyFormat;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Next Month Planner'),
      ),
      body: snapshotAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (snapshot) {
          if (snapshot == null) {
            return const Center(child: Text('No active cycle found.'));
          }

          final notifier = ref.read(nextMonthPlanProvider.notifier);
          final plan = savedPlan ?? notifier.fromSnapshot(snapshot);
          final endDate = snapshot.cycle.endDate;
          final daysRemaining = endDate
              .difference(DateTime(
                DateTime.now().year,
                DateTime.now().month,
                DateTime.now().day,
              ))
              .inDays
              .clamp(0, 365);
          final dateFmt = DateFormat('d MMM yyyy');

          final additionalItems =
              plan.items.where((i) => i.isAdditionalCost).toList();
          final additionalTotal = additionalItems.fold<double>(
            0,
            (sum, i) => sum + i.plannedAmount,
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Auto-apply countdown badge + Save Defaults (NO Copy Current Month, NO Apply to Budget Tab)
              Card(
                color: AppColors.brandMint.withValues(alpha: 0.3),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_repeat,
                        color: AppColors.brandDeepGreen,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Auto-applies after ${dateFmt.format(endDate)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.brandDeepGreen,
                                  ),
                            ),
                            Text(
                              daysRemaining == 0
                                  ? 'Cycle ends today — this plan will apply automatically on next cycle start.'
                                  : '$daysRemaining days remaining in current 30-day cycle.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await ref
                              .read(preferencesProvider.notifier)
                              .setDefaultSalary(plan.expectedSalary);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Saved expected salary as default for future cycles.',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.save_outlined, size: 16),
                        label: const Text('Save Defaults'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Expected Income Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Expected Next Month Income',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _EditableAmountTile(
                              label: 'Expected Salary',
                              amount: plan.expectedSalary,
                              currencyFormat: fmt,
                              onTap: () => _editAmountDialog(
                                context,
                                title: 'Expected Salary',
                                initialValue: plan.expectedSalary,
                                onSave: (val) => notifier.updateMeta(
                                  snapshot,
                                  expectedSalary: val,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _EditableAmountTile(
                              label: 'Expected Extra Income',
                              amount: plan.expectedExtraIncome,
                              currencyFormat: fmt,
                              onTap: () => _editAmountDialog(
                                context,
                                title: 'Expected Extra Income',
                                initialValue: plan.expectedExtraIncome,
                                onSave: (val) => notifier.updateMeta(
                                  snapshot,
                                  expectedExtraIncome: val,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Allocation Guardrail
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: plan.unallocatedBalance < 0
                              ? AppColors.negativeBgLight
                              : AppColors.brandMint.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              plan.unallocatedBalance < 0
                                  ? 'Over-allocated by'
                                  : 'Unallocated Balance',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: plan.unallocatedBalance < 0
                                    ? AppColors.negativeRed
                                    : AppColors.brandDeepGreen,
                              ),
                            ),
                            Text(
                              CurrencyFormatter.format(
                                plan.unallocatedBalance.abs(),
                                style: fmt,
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: plan.unallocatedBalance < 0
                                    ? AppColors.negativeRed
                                    : AppColors.brandDeepGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 3 Category / Bank Preview Cards
              Row(
                children: [
                  _CategoryTargetCard(
                    title: 'Wants',
                    bankHint: 'BOC Bank',
                    amount: plan.wantsTarget,
                    currencyFormat: fmt,
                    onTap: () => _editAmountDialog(
                      context,
                      title: 'Next Month Wants Target',
                      initialValue: plan.wantsTarget,
                      onSave: (val) => notifier.updateCategoryTarget(
                        snapshot,
                        BudgetCategoryType.wants,
                        val,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _CategoryTargetCard(
                    title: 'Needs',
                    bankHint: 'Sampath Bank',
                    amount: plan.needsTarget,
                    currencyFormat: fmt,
                    onTap: () => _editAmountDialog(
                      context,
                      title: 'Next Month Needs Target',
                      initialValue: plan.needsTarget,
                      onSave: (val) => notifier.updateCategoryTarget(
                        snapshot,
                        BudgetCategoryType.needs,
                        val,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _CategoryTargetCard(
                    title: 'Savings',
                    bankHint: 'Softlogic',
                    amount: plan.savingsTarget,
                    currencyFormat: fmt,
                    onTap: () => _editAmountDialog(
                      context,
                      title: 'Next Month Savings Target',
                      initialValue: plan.savingsTarget,
                      onSave: (val) => notifier.updateCategoryTarget(
                        snapshot,
                        BudgetCategoryType.savings,
                        val,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Additional Costs for Next Month
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Additional Costs for Next Month',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (additionalTotal > 0)
                            Text(
                              CurrencyFormatter.format(
                                additionalTotal,
                                style: fmt,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.brandDeepGreen,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Add any one-off or extra expenses planned for next month.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _addPurposeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Purpose (e.g., Car Service, Gift)',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _addAmountCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                NonNegativeDecimalInputFormatter(),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Amount',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<BudgetCategoryType>(
                              initialValue: _addCategory,
                              isDense: true,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Category',
                              ),
                              items: BudgetCategoryType.values
                                  .map(
                                    (t) => DropdownMenuItem(
                                      value: t,
                                      child: Text(
                                        t.defaultTitle,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _addCategory = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: () async {
                            final purpose = _addPurposeCtrl.text.trim();
                            final amt =
                                double.tryParse(_addAmountCtrl.text.trim()) ??
                                    0;
                            if (purpose.isEmpty || amt <= 0) return;
                            await notifier.addItem(
                              snapshot,
                              categoryType: _addCategory,
                              name: purpose,
                              plannedAmount: amt,
                              note: 'Additional cost',
                            );
                            _addPurposeCtrl.clear();
                            _addAmountCtrl.clear();
                          },
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add Cost'),
                        ),
                      ),
                      if (additionalItems.isNotEmpty) ...[
                        const Divider(height: 20),
                        for (final item in additionalItems)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              item.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(item.categoryType.defaultTitle),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  CurrencyFormatter.format(
                                    item.plannedAmount,
                                    style: fmt,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.brandDeepGreen,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 16),
                                  onPressed: () =>
                                      notifier.deleteItem(snapshot, item.id),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Collapsible Planned Sections
              Text(
                'Planned Budget Breakdown',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (final catType in [
                BudgetCategoryType.wants,
                BudgetCategoryType.needs,
                BudgetCategoryType.savings,
              ]) ...[
                _buildPlannedCategorySection(
                  context,
                  snapshot,
                  plan,
                  catType,
                  fmt,
                ),
                const SizedBox(height: 10),
              ],

              // Next Month Notes & Reminders
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.notes_outlined,
                    color: AppColors.brandDeepGreen,
                  ),
                  title: const Text(
                    'Next Month Notes & Reminders',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    plan.notes.trim().isEmpty
                        ? 'Tap to add reminders for next month...'
                        : plan.notes,
                  ),
                  trailing: const Icon(Icons.edit_outlined, size: 18),
                  onTap: () => _editNotesDialog(
                    context,
                    initialNotes: plan.notes,
                    onSave: (val) => notifier.updateMeta(snapshot, notes: val),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPlannedCategorySection(
    BuildContext context,
    CycleBudgetSnapshot snapshot,
    NextMonthPlan plan,
    BudgetCategoryType type,
    CurrencyFormatStyle fmt,
  ) {
    final items = plan.items.where((i) => i.categoryType == type).toList();
    final itemsTotal =
        items.fold<double>(0, (sum, i) => sum + i.plannedAmount);
    final isExpanded = _expandedSections[type] ?? false;

    return Card(
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              setState(() => _expandedSections[type] = !isExpanded);
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: AppColors.brandDeepGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          type.defaultTitle,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${items.length} planned items • Target: ${CurrencyFormatter.format(plan.targetFor(type), style: fmt)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    CurrencyFormatter.format(itemsTotal, style: fmt),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandDeepGreen,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: Column(
                children: [
                  for (final item in items)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        item.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: item.note != null ? Text(item.note!) : null,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            CurrencyFormatter.format(
                              item.plannedAmount,
                              style: fmt,
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            onPressed: () => _editAmountDialog(
                              context,
                              title: 'Edit ${item.name}',
                              initialValue: item.plannedAmount,
                              onSave: (val) => ref
                                  .read(nextMonthPlanProvider.notifier)
                                  .updateItem(
                                    snapshot,
                                    item.id,
                                    name: item.name,
                                    plannedAmount: val,
                                    note: item.note,
                                  ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: AppColors.negativeRed,
                            ),
                            onPressed: () => ref
                                .read(nextMonthPlanProvider.notifier)
                                .deleteItem(snapshot, item.id),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _editAmountDialog(
    BuildContext context, {
    required String title,
    required double initialValue,
    required Future<void> Function(double) onSave,
  }) async {
    final ctrl = TextEditingController(
      text: CurrencyFormatter.formatCompactInput(initialValue),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [NonNegativeDecimalInputFormatter()],
          decoration: const InputDecoration(labelText: 'Amount'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final val = double.tryParse(ctrl.text.trim()) ?? 0;
              await onSave(val);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _editNotesDialog(
    BuildContext context, {
    required String initialNotes,
    required Future<void> Function(String) onSave,
  }) async {
    final ctrl = TextEditingController(text: initialNotes);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Next Month Notes & Reminders'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Notes',
            hintText: 'Any reminders, bill changes, or goals...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await onSave(ctrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }
}

class _EditableAmountTile extends StatelessWidget {
  const _EditableAmountTile({
    required this.label,
    required this.amount,
    required this.currencyFormat,
    required this.onTap,
  });

  final String label;
  final double amount;
  final CurrencyFormatStyle currencyFormat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.edit_outlined, size: 14),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              CurrencyFormatter.format(amount, style: currencyFormat),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandDeepGreen,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTargetCard extends StatelessWidget {
  const _CategoryTargetCard({
    required this.title,
    required this.bankHint,
    required this.amount,
    required this.currencyFormat,
    required this.onTap,
  });

  final String title;
  final String bankHint;
  final double amount;
  final CurrencyFormatStyle currencyFormat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  bankHint,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.6),
                      ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  CurrencyFormatter.format(amount, style: currencyFormat),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandDeepGreen,
                      ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
