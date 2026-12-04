import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pfm_budget_app/app/theme.dart';
import 'package:pfm_budget_app/core/database/app_database.dart';
import 'package:pfm_budget_app/core/formatting/currency_formatter.dart';
import 'package:pfm_budget_app/core/preferences/app_preferences.dart';
import 'package:pfm_budget_app/core/providers/app_providers.dart';
import 'package:pfm_budget_app/features/cycles/domain/cycle_date_calculator.dart';
import 'package:pfm_budget_app/features/meals/data/meal_repository.dart';
import 'package:pfm_budget_app/features/meals/domain/meal_calculator.dart';

class MealPlannerScreen extends ConsumerStatefulWidget {
  const MealPlannerScreen({super.key});

  @override
  ConsumerState<MealPlannerScreen> createState() => _MealPlannerScreenState();
}

class _MealPlannerScreenState extends ConsumerState<MealPlannerScreen> {
  final Map<int, bool> _expandedWeeks = {};

  List<DateTime> _daysInSpan(DateTime start, DateTime end) {
    final days = <DateTime>[];
    var cur = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!cur.isAfter(last) && days.length < 14) {
      days.add(cur);
      cur = cur.add(const Duration(days: 1));
    }
    return days;
  }

  double _computeWeekDailyTotal(
    WeeklyMealPlanSummary week,
    List<DateTime> days,
  ) {
    return days.fold(
      0.0,
      (sum, d) =>
          sum + MealCalculator.computeDayTotal(week.effectiveCells, d.weekday),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesProvider);
    final cycleAsync = ref.watch(activeCycleProvider);
    final mealPlanAsync = ref.watch(activeMealPlanProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly Meal Planner'),
        actions: [
          if (mealPlanAsync.valueOrNull != null)
            IconButton(
              tooltip: 'Create custom meal mode',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () =>
                  _showCreateModeDialog(context, mealPlanAsync.valueOrNull!),
            ),
        ],
      ),
      body: mealPlanAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading meals: $err')),
        data: (snapshot) {
          final activeCycle = cycleAsync.valueOrNull;
          if (snapshot == null || activeCycle == null || snapshot.modes.isEmpty) {
            return const Center(child: Text('No active meal schedule found.'));
          }

          final window = CycleWindow(
            startDate: activeCycle.startDate,
            endDate: activeCycle.endDate,
            configuredStartDay: activeCycle.configuredStartDay,
          );
          final weekSpans = CycleDateCalculator.splitIntoWeeks(window);
          final spanFmt = DateFormat('MMM d');

          final weekDaysList = <List<DateTime>>[];
          final weekDailyTotals = <double>[];
          double monthlyDailyTotal = 0.0;
          for (var i = 0; i < snapshot.weeks.length; i++) {
            final days = i < weekSpans.length
                ? _daysInSpan(weekSpans[i].startDate, weekSpans[i].endDate)
                : List.generate(
                    7, (d) => DateTime(2026, 1, 5 + d)); // Mon..Sun fallback
            weekDaysList.add(days);
            final wt = _computeWeekDailyTotal(snapshot.weeks[i], days);
            weekDailyTotals.add(wt);
            monthlyDailyTotal += wt;
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
            children: [
              // Monthly Food Rollup Card
              Card(
                color: AppColors.brandDeepGreen,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Colors.white24,
                        child: Icon(Icons.restaurant_menu, color: Colors.white),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'MONTHLY FOOD ROLLUP',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                letterSpacing: 0.6,
                              ),
                            ),
                            Text(
                              CurrencyFormatter.format(
                                monthlyDailyTotal,
                                style: prefs.currencyFormat,
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Daily meals • Auto-synced to ${prefs.mealSyncTarget.label}',
                              style: const TextStyle(
                                color: AppColors.brandMint,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Mode Template Buttons (Tables open as Popup)
              Text(
                'Mode Templates (Tap to View Schedule)',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mode in snapshot.modes)
                    OutlinedButton.icon(
                      onPressed: () => _showModeTablePopup(
                        context: context,
                        mode: mode,
                        cycleId: snapshot.cycleId,
                        currencyFormat: prefs.currencyFormat,
                        syncTarget: prefs.mealSyncTarget,
                      ),
                      icon: const Icon(Icons.table_chart_outlined, size: 17),
                      label: Text(
                        '${mode.name} (${CurrencyFormatter.format(MealCalculator.computeTemplateWeeklyTotal(snapshot.templateByMode[mode.id] ?? const {}), style: prefs.currencyFormat)})',
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),

              // Weekly Cycle Mode Assignments (with Days & Separate Meal-Wise)
              Text(
                'Cycle Weekly Assignments',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Assign a mode to each week and expand to view daily meal-wise costs.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < snapshot.weeks.length; i++) ...[
                _ExpandableWeekCard(
                  week: snapshot.weeks[i],
                  days: weekDaysList[i],
                  weekDailyTotal: weekDailyTotals[i],
                  spanLabel: i < weekSpans.length
                      ? '${spanFmt.format(weekSpans[i].startDate)} – ${spanFmt.format(weekSpans[i].endDate)} (${weekSpans[i].dayCount}d)'
                      : 'Week ${snapshot.weeks[i].weekIndex}',
                  modes: snapshot.modes,
                  currencyFormat: prefs.currencyFormat,
                  isExpanded:
                      _expandedWeeks[snapshot.weeks[i].assignmentId] ?? false,
                  onToggleExpand: () {
                    setState(() {
                      final id = snapshot.weeks[i].assignmentId;
                      _expandedWeeks[id] = !(_expandedWeeks[id] ?? false);
                    });
                  },
                  onModeChanged: (newModeId) {
                    ref.read(mealRepositoryProvider).assignWeekMode(
                          assignmentId: snapshot.weeks[i].assignmentId,
                          modeId: newModeId,
                          cycleId: snapshot.cycleId,
                          syncTarget: prefs.mealSyncTarget,
                        );
                  },
                  onTapMealCell: (dayOfWeek, slot, currentAmt, isOverridden) async {
                    final res = await _showMealCellModal(
                      context: context,
                      title:
                          'Week ${snapshot.weeks[i].weekIndex} • ${MealCalculator.fullDayNames[dayOfWeek - 1]} ${slot.label}',
                      subtitle:
                          'Overrides Week ${snapshot.weeks[i].weekIndex} only without changing ${snapshot.weeks[i].modeName}.',
                      initialAmount: currentAmt,
                      allowResetToTemplate: isOverridden,
                    );
                    if (res == null) return;
                    if (res.resetToTemplate) {
                      await ref
                          .read(mealRepositoryProvider)
                          .clearWeekMealOverride(
                            assignmentId: snapshot.weeks[i].assignmentId,
                            dayOfWeek: dayOfWeek,
                            slot: slot,
                            cycleId: snapshot.cycleId,
                            syncTarget: prefs.mealSyncTarget,
                          );
                    } else {
                      await ref.read(mealRepositoryProvider).setWeekMealOverride(
                            assignmentId: snapshot.weeks[i].assignmentId,
                            dayOfWeek: dayOfWeek,
                            slot: slot,
                            amount: res.isSkipped ? null : res.amount,
                            isSkipped: res.isSkipped,
                            cycleId: snapshot.cycleId,
                            syncTarget: prefs.mealSyncTarget,
                          );
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _showModeTablePopup({
    required BuildContext context,
    required MealMode mode,
    required int cycleId,
    required CurrencyFormatStyle currencyFormat,
    required MealSyncTarget syncTarget,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => Dialog(
        insetPadding: const EdgeInsets.all(14),
        child: Consumer(
          builder: (ctx, dialogRef, _) {
            final live = dialogRef.watch(cycleMealPlanProvider(cycleId)).valueOrNull;
            final matrix = live?.templateByMode[mode.id] ?? const {};
            final weeklyTotal = MealCalculator.computeTemplateWeeklyTotal(matrix);
            final modeCount = live?.modes.length ?? 2;

            return ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720, maxHeight: 540),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${mode.name} Meal Schedule',
                                style: Theme.of(ctx)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Weekly Total: ${CurrencyFormatter.format(weeklyTotal, style: currencyFormat)} • Tap any cell to edit',
                                style: Theme.of(ctx).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (!mode.isDefault && modeCount > 2)
                          IconButton(
                            tooltip: 'Delete custom mode',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.negativeRed,
                            ),
                            onPressed: () async {
                              Navigator.pop(dialogCtx);
                              await _confirmDeleteMode(
                                context,
                                mode,
                                cycleId,
                                syncTarget,
                              );
                            },
                          ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(dialogCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Flexible(
                      child: SingleChildScrollView(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(
                              AppColors.brandDeepGreen.withValues(alpha: 0.08),
                            ),
                            columnSpacing: 16,
                            columns: [
                              const DataColumn(
                                label: Text(
                                  'Meal',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                              for (final day in MealCalculator.shortDayNames)
                                DataColumn(
                                  numeric: true,
                                  label: Text(
                                    day,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              const DataColumn(
                                numeric: true,
                                label: Text(
                                  'Total',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                            rows: [
                              for (final slot in MealSlot.values)
                                DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        slot.label,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    for (var day = 1; day <= 7; day++)
                                      DataCell(
                                        _MealCellChip(
                                          amount:
                                              matrix[MealCellKey(day, slot)],
                                          currencyFormat: currencyFormat,
                                        ),
                                        onTap: () => _editTemplateCell(
                                          context: ctx,
                                          mode: mode,
                                          dayOfWeek: day,
                                          slot: slot,
                                          currentAmount:
                                              matrix[MealCellKey(day, slot)],
                                          cycleId: cycleId,
                                          syncTarget: syncTarget,
                                        ),
                                      ),
                                    DataCell(
                                      Text(
                                        CurrencyFormatter.format(
                                          MealCalculator.computeSlotWeeklyTotal(
                                            matrix,
                                            slot,
                                          ),
                                          style: currencyFormat,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              DataRow(
                                color: WidgetStateProperty.all(
                                  AppColors.brandMint.withValues(alpha: 0.35),
                                ),
                                cells: [
                                  const DataCell(
                                    Text(
                                      'Daily',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  for (var day = 1; day <= 7; day++)
                                    DataCell(
                                      Text(
                                        CurrencyFormatter.format(
                                          MealCalculator.computeDayTotal(
                                            matrix,
                                            day,
                                          ),
                                          style: currencyFormat,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  DataCell(
                                    Text(
                                      CurrencyFormatter.format(
                                        weeklyTotal,
                                        style: currencyFormat,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.brandDeepGreen,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _editTemplateCell({
    required BuildContext context,
    required MealMode mode,
    required int dayOfWeek,
    required MealSlot slot,
    required double? currentAmount,
    required int cycleId,
    required MealSyncTarget syncTarget,
  }) async {
    final result = await _showMealCellModal(
      context: context,
      title:
          '${mode.name} • ${MealCalculator.fullDayNames[dayOfWeek - 1]} ${slot.label}',
      subtitle: 'Updates the base template and recalculates monthly Food total.',
      initialAmount: currentAmount,
    );
    if (result == null) return;

    await ref.read(mealRepositoryProvider).updateTemplateCell(
          modeId: mode.id,
          dayOfWeek: dayOfWeek,
          slot: slot,
          amount: result.isSkipped ? null : result.amount,
          activeCycleId: cycleId,
          syncTarget: syncTarget,
        );
  }

  Future<_MealCellEditResult?> _showMealCellModal({
    required BuildContext context,
    required String title,
    required String subtitle,
    required double? initialAmount,
    bool allowResetToTemplate = false,
  }) async {
    final ctrl = TextEditingController(
      text: initialAmount == null
          ? ''
          : CurrencyFormatter.formatCompactInput(initialAmount),
    );

    final result = await showModalBottomSheet<_MealCellEditResult>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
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
              title,
              style: Theme.of(ctx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [NonNegativeDecimalInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Meal Cost (leave blank or tap Skip for —)',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(
                    ctx,
                    const _MealCellEditResult(isSkipped: true),
                  ),
                  child: const Text('Skip (—)'),
                ),
                if (allowResetToTemplate) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(
                      ctx,
                      const _MealCellEditResult(resetToTemplate: true),
                    ),
                    child: const Text('Reset'),
                  ),
                ],
                const Spacer(),
                FilledButton(
                  onPressed: () {
                    final raw = ctrl.text.trim();
                    if (raw.isEmpty) {
                      Navigator.pop(
                        ctx,
                        const _MealCellEditResult(isSkipped: true),
                      );
                      return;
                    }
                    final val = double.tryParse(raw) ?? 0.0;
                    Navigator.pop(
                      ctx,
                      _MealCellEditResult(amount: val, isSkipped: false),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    return result;
  }

  Future<void> _showCreateModeDialog(
    BuildContext context,
    CycleMealPlanSnapshot snapshot,
  ) async {
    final nameCtrl = TextEditingController();
    int? copyFromId = snapshot.modes.first.id;

    final created = await showDialog<(String, int?)>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('New Lifestyle Meal Mode'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Mode Name (e.g., Office Week, Travel)',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                initialValue: copyFromId,
                decoration: const InputDecoration(
                  labelText: 'Start From Template',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Blank (all skipped)'),
                  ),
                  for (final m in snapshot.modes)
                    DropdownMenuItem<int?>(
                      value: m.id,
                      child: Text('Copy from ${m.name}'),
                    ),
                ],
                onChanged: (v) => setModalState(() => copyFromId = v),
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
                Navigator.pop(ctx, (name, copyFromId));
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();

    if (created != null) {
      await ref.read(mealRepositoryProvider).createMealMode(
            name: created.$1,
            copyFromModeId: created.$2,
          );
    }
  }

  Future<void> _confirmDeleteMode(
    BuildContext context,
    MealMode mode,
    int activeCycleId,
    MealSyncTarget syncTarget,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${mode.name}"?'),
        content: const Text(
          'Any weeks assigned to this mode will revert to the default mode.',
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
      await ref.read(mealRepositoryProvider).deleteMealMode(
            modeId: mode.id,
            activeCycleId: activeCycleId,
            syncTarget: syncTarget,
          );
    }
  }
}

class _MealCellEditResult {
  const _MealCellEditResult({
    this.amount,
    this.isSkipped = false,
    this.resetToTemplate = false,
  });

  final double? amount;
  final bool isSkipped;
  final bool resetToTemplate;
}

class _MealCellChip extends StatelessWidget {
  const _MealCellChip({
    required this.amount,
    required this.currencyFormat,
    this.highlighted = false,
  });

  final double? amount;
  final CurrencyFormatStyle currencyFormat;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final text = amount == null
        ? '—'
        : CurrencyFormatter.format(amount!, style: currencyFormat);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted
            ? AppColors.warningBgLight
            : (amount == null
                ? Colors.grey.withValues(alpha: 0.1)
                : AppColors.brandMint.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: amount == null ? FontWeight.w400 : FontWeight.w600,
          color: amount == null
              ? Colors.grey.shade600
              : (highlighted
                  ? AppColors.warningAmber
                  : AppColors.brandDeepGreen),
        ),
      ),
    );
  }
}

class _ExpandableWeekCard extends StatelessWidget {
  const _ExpandableWeekCard({
    required this.week,
    required this.days,
    required this.weekDailyTotal,
    required this.spanLabel,
    required this.modes,
    required this.currencyFormat,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.onModeChanged,
    required this.onTapMealCell,
  });

  final WeeklyMealPlanSummary week;
  final List<DateTime> days;
  final double weekDailyTotal;
  final String spanLabel;
  final List<MealMode> modes;
  final CurrencyFormatStyle currencyFormat;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final ValueChanged<int> onModeChanged;
  final Future<void> Function(
    int dayOfWeek,
    MealSlot slot,
    double? currentAmount,
    bool isOverridden,
  ) onTapMealCell;

  @override
  Widget build(BuildContext context) {
    final dayDateFmt = DateFormat('EEE, d MMM');
    double slotSum(MealSlot slot) {
      var sum = 0.0;
      for (final d in days) {
        sum += week.effectiveCells[MealCellKey(d.weekday, slot)] ?? 0;
      }
      return sum;
    }

    final breakfastTotal = slotSum(MealSlot.breakfast);
    final lunchTotal = slotSum(MealSlot.lunch);
    final dinnerTotal = slotSum(MealSlot.dinner);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Week ${week.weekIndex}',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (week.overrideKeys.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.warningBgLight,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${week.overrideKeys.length} edited',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.warningAmber,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        spanLabel,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  CurrencyFormatter.format(
                    weekDailyTotal,
                    style: currencyFormat,
                  ),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandDeepGreen,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: week.modeId,
                    isDense: true,
                    decoration: const InputDecoration(
                      labelText: 'Assigned Mode',
                    ),
                    items: modes
                        .map(
                          (m) => DropdownMenuItem<int>(
                            value: m.id,
                            child: Text(m.name),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      if (id != null && id != week.modeId) {
                        onModeChanged(id);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onToggleExpand,
                  icon: Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                  ),
                  label: Text(isExpanded ? 'Hide Days' : 'Show Days'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _SlotMiniSummary(
                  label: 'Breakfast',
                  amount: breakfastTotal,
                  currencyFormat: currencyFormat,
                ),
                const SizedBox(width: 8),
                _SlotMiniSummary(
                  label: 'Lunch',
                  amount: lunchTotal,
                  currencyFormat: currencyFormat,
                ),
                const SizedBox(width: 8),
                _SlotMiniSummary(
                  label: 'Dinner',
                  amount: dinnerTotal,
                  currencyFormat: currencyFormat,
                ),
              ],
            ),
            if (isExpanded) ...[
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 14,
                  headingRowHeight: 36,
                  dataRowMinHeight: 40,
                  dataRowMaxHeight: 44,
                  headingRowColor: WidgetStateProperty.all(
                    AppColors.brandDeepGreen.withValues(alpha: 0.08),
                  ),
                  columns: const [
                    DataColumn(
                      label: Text(
                        'Day',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    DataColumn(
                      numeric: true,
                      label: Text(
                        'Breakfast',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    DataColumn(
                      numeric: true,
                      label: Text(
                        'Lunch',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    DataColumn(
                      numeric: true,
                      label: Text(
                        'Dinner',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    DataColumn(
                      numeric: true,
                      label: Text(
                        'Day Total',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  rows: [
                    for (final dayDate in days) ...[
                      () {
                        final dow = dayDate.weekday;
                        final bKey = MealCellKey(dow, MealSlot.breakfast);
                        final lKey = MealCellKey(dow, MealSlot.lunch);
                        final dKey = MealCellKey(dow, MealSlot.dinner);
                        final bAmt = week.effectiveCells[bKey];
                        final lAmt = week.effectiveCells[lKey];
                        final dAmt = week.effectiveCells[dKey];
                        final daySum = (bAmt ?? 0) + (lAmt ?? 0) + (dAmt ?? 0);
                        return DataRow(
                          cells: [
                            DataCell(
                              Text(
                                dayDateFmt.format(dayDate),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(
                              _MealCellChip(
                                amount: bAmt,
                                currencyFormat: currencyFormat,
                                highlighted: week.overrideKeys.contains(bKey),
                              ),
                              onTap: () => onTapMealCell(
                                dow,
                                MealSlot.breakfast,
                                bAmt,
                                week.overrideKeys.contains(bKey),
                              ),
                            ),
                            DataCell(
                              _MealCellChip(
                                amount: lAmt,
                                currencyFormat: currencyFormat,
                                highlighted: week.overrideKeys.contains(lKey),
                              ),
                              onTap: () => onTapMealCell(
                                dow,
                                MealSlot.lunch,
                                lAmt,
                                week.overrideKeys.contains(lKey),
                              ),
                            ),
                            DataCell(
                              _MealCellChip(
                                amount: dAmt,
                                currencyFormat: currencyFormat,
                                highlighted: week.overrideKeys.contains(dKey),
                              ),
                              onTap: () => onTapMealCell(
                                dow,
                                MealSlot.dinner,
                                dAmt,
                                week.overrideKeys.contains(dKey),
                              ),
                            ),
                            DataCell(
                              Text(
                                CurrencyFormatter.format(
                                  daySum,
                                  style: currencyFormat,
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.brandDeepGreen,
                                ),
                              ),
                            ),
                          ],
                        );
                      }(),
                    ],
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

class _SlotMiniSummary extends StatelessWidget {
  const _SlotMiniSummary({
    required this.label,
    required this.amount,
    required this.currencyFormat,
  });

  final String label;
  final double amount;
  final CurrencyFormatStyle currencyFormat;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest
              .withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.65),
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              CurrencyFormatter.format(amount, style: currencyFormat),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
