import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pfm_budget_app/core/preferences/app_preferences.dart';
import 'package:pfm_budget_app/features/budget/data/budget_repository.dart';
import 'package:pfm_budget_app/features/budget/domain/variance_calculator.dart';
import 'package:pfm_budget_app/features/planner/domain/planner_models.dart';

class NextMonthPlanNotifier extends StateNotifier<NextMonthPlan?> {
  NextMonthPlanNotifier(this._store) : super(null);

  final KeyValueStore _store;
  static const _storageKey = 'pfm_next_month_plan_v1';

  String _makeId() {
    final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final rand = Random().nextInt(9999).toRadixString(36);
    return 'plan_${ts}_$rand';
  }

  Future<void> load() async {
    try {
      final raw = await _store.read(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        state = NextMonthPlan.decode(raw);
      }
    } catch (_) {
      state = null;
    }
  }

  NextMonthPlan fromSnapshot(CycleBudgetSnapshot snapshot) {
    double savings = 15000, wants = 36000, needs = 21000;
    final items = <PlannedBudgetItem>[];
    for (final cat in snapshot.categories) {
      switch (cat.type) {
        case BudgetCategoryType.savings:
          savings = cat.allocatedAmount;
          break;
        case BudgetCategoryType.wants:
          wants = cat.allocatedAmount;
          break;
        case BudgetCategoryType.needs:
          needs = cat.allocatedAmount;
          break;
      }
      for (final node in cat.subsections) {
        items.add(
          PlannedBudgetItem(
            id: _makeId(),
            categoryType: cat.type,
            name: node.name,
            plannedAmount: node.effectiveAllocated,
          ),
        );
      }
    }
    return NextMonthPlan(
      expectedSalary: snapshot.cycle.salaryAmount,
      expectedExtraIncome: snapshot.guardrail.supplementaryIncome,
      savingsTarget: savings,
      wantsTarget: wants,
      needsTarget: needs,
      items: items,
      updatedAt: DateTime.now().toIso8601String(),
    );
  }

  Future<void> _persist(NextMonthPlan next) async {
    state = next;
    try {
      await _store.write(_storageKey, next.encode());
    } catch (_) {
      // Ignore storage errors
    }
  }

  Future<void> clearPlan() async {
    state = null;
    try {
      await _store.delete(_storageKey);
    } catch (_) {
      // Ignore
    }
  }

  Future<void> updateMeta(
    CycleBudgetSnapshot fallback, {
    double? expectedSalary,
    double? expectedExtraIncome,
    String? notes,
  }) async {
    final cur = state ?? fromSnapshot(fallback);
    await _persist(
      cur.copyWith(
        expectedSalary: expectedSalary,
        expectedExtraIncome: expectedExtraIncome,
        notes: notes,
        updatedAt: DateTime.now().toIso8601String(),
      ),
    );
  }

  Future<void> updateCategoryTarget(
    CycleBudgetSnapshot fallback,
    BudgetCategoryType type,
    double amount,
  ) async {
    final cur = state ?? fromSnapshot(fallback);
    final safe = amount < 0 ? 0.0 : amount;
    await _persist(
      cur.copyWith(
        savingsTarget: type == BudgetCategoryType.savings ? safe : null,
        wantsTarget: type == BudgetCategoryType.wants ? safe : null,
        needsTarget: type == BudgetCategoryType.needs ? safe : null,
        updatedAt: DateTime.now().toIso8601String(),
      ),
    );
  }

  Future<void> addItem(
    CycleBudgetSnapshot fallback, {
    required BudgetCategoryType categoryType,
    required String name,
    required double plannedAmount,
    String? note,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final cur = state ?? fromSnapshot(fallback);
    final item = PlannedBudgetItem(
      id: _makeId(),
      categoryType: categoryType,
      name: trimmed,
      plannedAmount: plannedAmount < 0 ? 0.0 : plannedAmount,
      note: note?.trim().isNotEmpty == true ? note!.trim() : null,
    );
    await _persist(
      cur.copyWith(
        items: [...cur.items, item],
        updatedAt: DateTime.now().toIso8601String(),
      ),
    );
  }

  Future<void> updateItem(
    CycleBudgetSnapshot fallback,
    String itemId, {
    required String name,
    required double plannedAmount,
    String? note,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final cur = state ?? fromSnapshot(fallback);
    final nextItems = cur.items.map((i) {
      if (i.id != itemId) return i;
      return i.copyWith(
        name: trimmed,
        plannedAmount: plannedAmount < 0 ? 0.0 : plannedAmount,
        note: note?.trim(),
        clearNote: note?.trim().isEmpty ?? true,
      );
    }).toList();
    await _persist(
      cur.copyWith(
        items: nextItems,
        updatedAt: DateTime.now().toIso8601String(),
      ),
    );
  }

  Future<void> deleteItem(CycleBudgetSnapshot fallback, String itemId) async {
    final cur = state ?? fromSnapshot(fallback);
    await _persist(
      cur.copyWith(
        items: cur.items.where((i) => i.id != itemId).toList(),
        updatedAt: DateTime.now().toIso8601String(),
      ),
    );
  }
}
