import 'package:flutter/foundation.dart';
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
import 'package:pfm_budget_app/features/cycles/domain/cycle_date_calculator.dart';
import 'package:pfm_budget_app/features/updates/presentation/update_dialog.dart';
import 'package:pfm_budget_app/features/wealth/domain/wealth_models.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool _checkedUpdateOnLaunch = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_checkedUpdateOnLaunch || kIsWeb) return;
      _checkedUpdateOnLaunch = true;
      final prefs = ref.read(preferencesProvider);
      if (prefs.autoCheckUpdates && prefs.githubUpdateRepo.contains('/')) {
        ref.read(updateCheckProvider.notifier).checkNow();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesProvider);
    final snapshotAsync = ref.watch(activeBudgetSnapshotProvider);
    final updateResult = ref.watch(updateCheckProvider).valueOrNull;
    final wealth = ref.watch(wealthProvider);

    return Scaffold(
      body: snapshotAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Failed to load dashboard: $err')),
        data: (snapshot) {
          if (snapshot == null) {
            return const Center(child: Text('Initializing your budget cycle...'));
          }

          final window = CycleWindow(
            startDate: snapshot.cycle.startDate,
            endDate: snapshot.cycle.endDate,
            configuredStartDay: snapshot.cycle.configuredStartDay,
          );
          final remainingDays =
              CycleDateCalculator.daysRemaining(window, DateTime.now());
          final elapsedFraction =
              ((window.totalDays - remainingDays) / window.totalDays)
                  .clamp(0.0, 1.0);
          final dateFmt = DateFormat('MMM d, yyyy');

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 165,
                pinned: true,
                title: const Text('Personal Budget'),
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppColors.brandDeepGreen,
                          AppColors.brandTeal,
                        ],
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 86, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${dateFmt.format(window.startDate)} – ${dateFmt.format(window.endDate)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '$remainingDays days left',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: elapsedFraction,
                            minHeight: 6,
                            backgroundColor: Colors.white24,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.brandMint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                sliver: SliverList.list(
                  children: [
                    if (updateResult != null && updateResult.hasUpdate) ...[
                      Card(
                        color: AppColors.brandMint,
                        child: ListTile(
                          leading: const Icon(
                            Icons.system_update_rounded,
                            color: AppColors.brandDeepGreen,
                          ),
                          title: Text(
                            'Update ${updateResult.updateInfo!.latestVersion.displayLabel} Available',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.brandDeepGreen,
                            ),
                          ),
                          subtitle: const Text(
                            'Tap to download and install the latest version.',
                          ),
                          trailing: FilledButton(
                            onPressed: () {
                              showDialog<void>(
                                context: context,
                                barrierDismissible: false,
                                builder: (_) => UpdateAvailableDialog(
                                  info: updateResult.updateInfo!,
                                ),
                              );
                            },
                            child: const Text('Update'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _MonthlyExpensesCard(
                      snapshot: snapshot,
                      wealth: wealth,
                      currencyFormat: prefs.currencyFormat,
                      onOpenBudget: () => context.go('/budget'),
                      onOpenAccounts: () => context.go('/wealth'),
                    ),
                    const SizedBox(height: 12),
                    _SalarySummaryCard(
                      snapshot: snapshot,
                      currencyFormat: prefs.currencyFormat,
                      onEditSalary: () =>
                          _showEditSalaryDialog(context, ref, snapshot),
                    ),
                    if (snapshot.guardrail.isOverAllocated ||
                        snapshot.guardrail.hasUnallocatedBalance) ...[
                      const SizedBox(height: 12),
                      _GuardrailCard(
                        guardrail: snapshot.guardrail,
                        currencyFormat: prefs.currencyFormat,
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Category Progress',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        TextButton(
                          onPressed: () => context.go('/budget'),
                          child: const Text('Full Breakdown'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final cat in snapshot.categories) ...[
                      _CategoryProgressCard(
                        category: cat,
                        currencyFormat: prefs.currencyFormat,
                        onTap: () => context
                            .go('/budget?category=${cat.type.storageKey}'),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: snapshotAsync.valueOrNull == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showQuickEntrySheet(
                context,
                ref,
                snapshotAsync.valueOrNull!,
              ),
              icon: const Icon(Icons.add),
              label: const Text('Quick Entry'),
            ),
    );
  }

  Future<void> _showEditSalaryDialog(
    BuildContext context,
    WidgetRef ref,
    CycleBudgetSnapshot snapshot,
  ) async {
    final ctrl = TextEditingController(
      text: CurrencyFormatter.formatCompactInput(snapshot.cycle.salaryAmount),
    );
    final newSalary = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Monthly Salary'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [NonNegativeDecimalInputFormatter()],
          decoration: const InputDecoration(
            labelText: 'Salary Amount for Active Cycle',
          ),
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
    if (newSalary != null) {
      await ref
          .read(cycleRepositoryProvider)
          .updateSalary(snapshot.cycle.id, newSalary);
    }
  }

  Future<void> _showQuickEntrySheet(
    BuildContext context,
    WidgetRef ref,
    CycleBudgetSnapshot snapshot,
  ) async {
    final leaves = <(String, SubsectionNode, BudgetCategoryType)>[];
    for (final cat in snapshot.categories) {
      for (final node in cat.subsections) {
        if (node.isParent) {
          for (final child in node.children) {
            leaves.add(
              ('${cat.name} › ${node.name} › ${child.name}', child, cat.type),
            );
          }
        } else {
          leaves.add(('${cat.name} › ${node.name}', node, cat.type));
        }
      }
    }
    if (leaves.isEmpty) return;

    var selected = leaves.first.$2;
    var selectedCategoryType = leaves.first.$3;
    var loggedEntry = false;
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Quick Expense / Savings Entry',
                style: Theme.of(ctx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: selected.id,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Subsection'),
                items: leaves
                    .map(
                      (item) => DropdownMenuItem<int>(
                        value: item.$2.id,
                        child: Text(
                          item.$1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  if (id == null) return;
                  setState(() {
                    final match = leaves.firstWhere((p) => p.$2.id == id);
                    selected = match.$2;
                    selectedCategoryType = match.$3;
                  });
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [NonNegativeDecimalInputFormatter()],
                decoration: const InputDecoration(labelText: 'Amount'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () async {
                  final amt = double.tryParse(amountCtrl.text.trim());
                  if (amt == null || amt <= 0) return;
                  final res = await ref
                      .read(budgetRepositoryProvider)
                      .addSubsectionEntry(
                        subsectionId: selected.id,
                        amount: amt,
                        note: noteCtrl.text.trim(),
                      );
                  await ref
                      .read(notificationServiceProvider)
                      .checkAndNotifyThreshold(
                        cycleId: snapshot.cycle.id,
                        subsectionId: selected.id,
                        subsectionName: res.subsectionName,
                        variance: res.variance,
                        prefs: ref.read(preferencesProvider),
                      );
                  loggedEntry = true;
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                icon: const Icon(Icons.check),
                label: const Text('Log Entry'),
              ),
            ],
          ),
        ),
      ),
    );
    amountCtrl.dispose();
    noteCtrl.dispose();

    if (loggedEntry &&
        selectedCategoryType == BudgetCategoryType.savings &&
        context.mounted) {
      final latest = await ref
          .read(budgetRepositoryProvider)
          .getCycleBudgetSnapshot(snapshot.cycle.id);
      if (latest != null &&
          latest.shortfall.isShortfallActive &&
          context.mounted) {
        final reason = await showShortfallReasonDialog(
          context: context,
          shortfall: latest.shortfall,
          currencyFormat: ref.read(preferencesProvider).currencyFormat,
        );
        if (reason != null) {
          await ref.read(budgetRepositoryProvider).saveShortfallReason(
                cycleId: latest.cycle.id,
                shortfallAmount: latest.shortfall.shortfallAmount,
                reasonText: reason,
              );
        }
      }
    }
  }
}

class _MonthlyExpensesCard extends StatelessWidget {
  const _MonthlyExpensesCard({
    required this.snapshot,
    required this.wealth,
    required this.currencyFormat,
    required this.onOpenBudget,
    required this.onOpenAccounts,
  });

  final CycleBudgetSnapshot snapshot;
  final WealthState wealth;
  final CurrencyFormatStyle currencyFormat;
  final VoidCallback onOpenBudget;
  final VoidCallback onOpenAccounts;

  @override
  Widget build(BuildContext context) {
    final budgetActuals = snapshot.categories
        .where((c) => c.type != BudgetCategoryType.savings)
        .fold(0.0, (sum, c) => sum + c.actualTotal);
    final loanInstallments = wealth.activeMonthlyLoanInstallments;
    final cardDue = wealth.totalCreditCardBalance;
    final totalExpenses = budgetActuals + loanInstallments + cardDue;
    final remaining = snapshot.totalIncome - totalExpenses;
    final ratio = snapshot.totalIncome > 0
        ? (totalExpenses / snapshot.totalIncome).clamp(0.0, 1.0)
        : 0.0;
    final isOver = remaining < 0;
    final dateFmt = DateFormat('MMM d');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TOTAL MONTHLY EXPENSES • ${dateFmt.format(snapshot.cycle.startDate)} – ${dateFmt.format(snapshot.cycle.endDate)}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              letterSpacing: 0.6,
                              color: Colors.grey.shade600,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.format(
                          totalExpenses,
                          style: currencyFormat,
                        ),
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: isOver
                                  ? AppColors.negativeRed
                                  : Theme.of(context).colorScheme.onSurface,
                            ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isOver
                        ? AppTheme.varianceBackground(context, -1)
                        : AppTheme.varianceBackground(context, 1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        isOver ? 'Over Income' : 'Remaining',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: isOver
                              ? AppColors.negativeRed
                              : AppColors.positiveGreen,
                        ),
                      ),
                      Text(
                        CurrencyFormatter.format(
                          remaining.abs(),
                          style: currencyFormat,
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: isOver
                              ? AppColors.negativeRed
                              : AppColors.positiveGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                backgroundColor: Colors.grey.withValues(alpha: 0.18),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isOver
                      ? AppColors.negativeRed
                      : ratio > 0.8
                          ? AppColors.warningAmber
                          : AppColors.brandDeepGreen,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onOpenBudget,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Budget',
                              style:
                                  TextStyle(fontSize: 10, color: Colors.grey)),
                          const SizedBox(height: 2),
                          Text(
                            CurrencyFormatter.format(budgetActuals,
                                style: currencyFormat),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: onOpenAccounts,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Loans (${wealth.activeLoanCount})',
                            style: const TextStyle(
                                fontSize: 10, color: Colors.grey),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            CurrencyFormatter.format(loanInstallments,
                                style: currencyFormat),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.warningAmber,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: onOpenAccounts,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cards (${wealth.activeCreditCardCount})',
                            style: const TextStyle(
                                fontSize: 10, color: Colors.grey),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            CurrencyFormatter.format(cardDue,
                                style: currencyFormat),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.deepPurple,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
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

class _SalarySummaryCard extends StatelessWidget {
  const _SalarySummaryCard({
    required this.snapshot,
    required this.currencyFormat,
    required this.onEditSalary,
  });

  final CycleBudgetSnapshot snapshot;
  final CurrencyFormatStyle currencyFormat;
  final VoidCallback onEditSalary;

  @override
  Widget build(BuildContext context) {
    final diffColor = AppTheme.varianceColor(context, snapshot.totalDifference);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TOTAL MONTHLY INCOME',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              letterSpacing: 0.7,
                              color: Colors.grey.shade600,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.format(
                          snapshot.totalIncome,
                          style: currencyFormat,
                        ),
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.brandDeepGreen,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit base salary',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: onEditSalary,
                ),
              ],
            ),
            if (snapshot.guardrail.supplementaryIncome > 0)
              Text(
                'Salary ${CurrencyFormatter.format(snapshot.cycle.salaryAmount, style: currencyFormat)} + Extra ${CurrencyFormatter.format(snapshot.guardrail.supplementaryIncome, style: currencyFormat)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const Divider(height: 22),
            Row(
              children: [
                _MetricColumn(
                  label: 'Allocated',
                  value: CurrencyFormatter.format(
                    snapshot.totalCategoryAllocated,
                    style: currencyFormat,
                  ),
                ),
                _MetricColumn(
                  label: 'Actual Spend',
                  value: CurrencyFormatter.format(
                    snapshot.totalActualSpend,
                    style: currencyFormat,
                  ),
                ),
                _MetricColumn(
                  label: 'Difference',
                  value: CurrencyFormatter.format(
                    snapshot.totalDifference,
                    style: currencyFormat,
                    showPlusSign: true,
                  ),
                  valueColor: diffColor,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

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
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
          ),
        ],
      ),
    );
  }
}

class _GuardrailCard extends StatelessWidget {
  const _GuardrailCard({
    required this.guardrail,
    required this.currencyFormat,
  });

  final AllocationGuardrail guardrail;
  final CurrencyFormatStyle currencyFormat;

  @override
  Widget build(BuildContext context) {
    final isOver = guardrail.isOverAllocated;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isOver
            ? AppTheme.varianceBackground(context, -1)
            : AppColors.warningBgLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            isOver ? Icons.error_outline : Icons.account_balance_wallet_outlined,
            color: isOver ? AppColors.negativeRed : AppColors.warningAmber,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isOver
                  ? 'Over-allocated by ${CurrencyFormatter.format(guardrail.unallocatedBalance.abs(), style: currencyFormat)} above monthly income.'
                  : 'Unallocated balance: ${CurrencyFormatter.format(guardrail.unallocatedBalance, style: currencyFormat)} available to assign.',
              style: TextStyle(
                color: isOver ? AppColors.negativeRed : AppColors.warningAmber,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryProgressCard extends StatelessWidget {
  const _CategoryProgressCard({
    required this.category,
    required this.currencyFormat,
    required this.onTap,
  });

  final CategoryBudgetSummary category;
  final CurrencyFormatStyle currencyFormat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = category.variance;
    final progress = v.utilizationRatio.clamp(0.0, 1.0);
    final diffColor = AppTheme.varianceColor(context, v.difference);
    final barColor = v.isOverspent
        ? AppColors.negativeRed
        : (category.type == BudgetCategoryType.savings
            ? AppColors.positiveGreen
            : AppColors.brandTeal);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      category.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    CurrencyFormatter.formatPercent(category.shareOfIncome),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: Colors.grey.withValues(alpha: 0.18),
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Actual ${CurrencyFormatter.format(category.actualTotal, style: currencyFormat)} / ${CurrencyFormatter.format(category.allocatedAmount, style: currencyFormat)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    CurrencyFormatter.format(
                      v.difference,
                      style: currencyFormat,
                      showPlusSign: true,
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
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
