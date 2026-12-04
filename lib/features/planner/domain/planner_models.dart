import 'dart:convert';
import 'package:pfm_budget_app/features/budget/domain/variance_calculator.dart';

class PlannedBudgetItem {
  const PlannedBudgetItem({
    required this.id,
    required this.categoryType,
    required this.name,
    required this.plannedAmount,
    this.note,
  });

  final String id;
  final BudgetCategoryType categoryType;
  final String name;
  final double plannedAmount;
  final String? note;

  bool get isAdditionalCost => note == 'Additional cost';

  PlannedBudgetItem copyWith({
    String? name,
    double? plannedAmount,
    String? note,
    bool clearNote = false,
  }) {
    return PlannedBudgetItem(
      id: id,
      categoryType: categoryType,
      name: name ?? this.name,
      plannedAmount: plannedAmount ?? this.plannedAmount,
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'categoryType': categoryType.storageKey,
        'name': name,
        'plannedAmount': plannedAmount,
        'note': note,
      };

  factory PlannedBudgetItem.fromJson(Map<String, dynamic> json) {
    return PlannedBudgetItem(
      id: json['id'] as String? ?? '',
      categoryType:
          BudgetCategoryType.fromKey(json['categoryType'] as String? ?? 'wants'),
      name: json['name'] as String? ?? '',
      plannedAmount: (json['plannedAmount'] as num?)?.toDouble() ?? 0.0,
      note: json['note'] as String?,
    );
  }
}

class NextMonthPlan {
  const NextMonthPlan({
    required this.expectedSalary,
    this.expectedExtraIncome = 0,
    required this.savingsTarget,
    required this.wantsTarget,
    required this.needsTarget,
    this.items = const [],
    this.notes = '',
    required this.updatedAt,
  });

  final double expectedSalary;
  final double expectedExtraIncome;
  final double savingsTarget;
  final double wantsTarget;
  final double needsTarget;
  final List<PlannedBudgetItem> items;
  final String notes;
  final String updatedAt;

  double get expectedTotalIncome => expectedSalary + expectedExtraIncome;
  double get totalPlanned => savingsTarget + wantsTarget + needsTarget;
  double get unallocatedBalance => expectedTotalIncome - totalPlanned;

  double targetFor(BudgetCategoryType type) => switch (type) {
        BudgetCategoryType.savings => savingsTarget,
        BudgetCategoryType.wants => wantsTarget,
        BudgetCategoryType.needs => needsTarget,
      };

  NextMonthPlan copyWith({
    double? expectedSalary,
    double? expectedExtraIncome,
    double? savingsTarget,
    double? wantsTarget,
    double? needsTarget,
    List<PlannedBudgetItem>? items,
    String? notes,
    String? updatedAt,
  }) {
    return NextMonthPlan(
      expectedSalary: expectedSalary ?? this.expectedSalary,
      expectedExtraIncome: expectedExtraIncome ?? this.expectedExtraIncome,
      savingsTarget: savingsTarget ?? this.savingsTarget,
      wantsTarget: wantsTarget ?? this.wantsTarget,
      needsTarget: needsTarget ?? this.needsTarget,
      items: items ?? this.items,
      notes: notes ?? this.notes,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  String encode() => jsonEncode({
        'expectedSalary': expectedSalary,
        'expectedExtraIncome': expectedExtraIncome,
        'savingsTarget': savingsTarget,
        'wantsTarget': wantsTarget,
        'needsTarget': needsTarget,
        'items': items.map((i) => i.toJson()).toList(),
        'notes': notes,
        'updatedAt': updatedAt,
      });

  factory NextMonthPlan.decode(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return NextMonthPlan(
      expectedSalary: (map['expectedSalary'] as num?)?.toDouble() ?? 72000.0,
      expectedExtraIncome:
          (map['expectedExtraIncome'] as num?)?.toDouble() ?? 0.0,
      savingsTarget: (map['savingsTarget'] as num?)?.toDouble() ?? 15000.0,
      wantsTarget: (map['wantsTarget'] as num?)?.toDouble() ?? 36000.0,
      needsTarget: (map['needsTarget'] as num?)?.toDouble() ?? 21000.0,
      items: (map['items'] as List<dynamic>? ?? const [])
          .map((e) => PlannedBudgetItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      notes: map['notes'] as String? ?? '',
      updatedAt: map['updatedAt'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}
