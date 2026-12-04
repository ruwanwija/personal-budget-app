import 'dart:convert';

enum HoldingType {
  fixedDeposit('fixed_deposit', 'Fixed Deposit'),
  mutualFund('mutual_fund', 'Mutual Fund'),
  incomeFund('income_fund', 'Income Fund'),
  savingsAccount('savings_account', 'Savings Account'),
  other('other', 'Other Investment');

  const HoldingType(this.key, this.label);

  final String key;
  final String label;

  static HoldingType fromKey(String? key) {
    return HoldingType.values.firstWhere(
      (e) => e.key == key,
      orElse: () => HoldingType.fixedDeposit,
    );
  }
}

class FixedDepositEntry {
  const FixedDepositEntry({
    required this.id,
    required this.name,
    required this.amount,
    this.interestRate,
    this.maturityDate,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String name;
  final double amount;
  final double? interestRate;
  final String? maturityDate;
  final String? note;
  final String createdAt;

  FixedDepositEntry copyWith({
    String? name,
    double? amount,
    double? interestRate,
    String? maturityDate,
    String? note,
  }) {
    return FixedDepositEntry(
      id: id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      interestRate: interestRate ?? this.interestRate,
      maturityDate: maturityDate ?? this.maturityDate,
      note: note ?? this.note,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'interestRate': interestRate,
        'maturityDate': maturityDate,
        'note': note,
        'createdAt': createdAt,
      };

  factory FixedDepositEntry.fromJson(Map<String, dynamic> json) {
    return FixedDepositEntry(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      interestRate: (json['interestRate'] as num?)?.toDouble(),
      maturityDate: json['maturityDate'] as String?,
      note: json['note'] as String?,
      createdAt: json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}

class HoldingWithdrawalEntry {
  const HoldingWithdrawalEntry({
    required this.id,
    required this.amount,
    required this.purpose,
    this.depositName,
    required this.withdrawnDate,
  });

  final String id;
  final double amount;
  final String purpose;
  final String? depositName;
  final String withdrawnDate;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'purpose': purpose,
        'depositName': depositName,
        'withdrawnDate': withdrawnDate,
      };

  factory HoldingWithdrawalEntry.fromJson(Map<String, dynamic> json) {
    return HoldingWithdrawalEntry(
      id: json['id'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      purpose: json['purpose'] as String? ?? 'Withdrawal',
      depositName: json['depositName'] as String?,
      withdrawnDate: json['withdrawnDate'] as String? ?? '',
    );
  }
}

class SavingsHolding {
  const SavingsHolding({
    required this.id,
    required this.name,
    required this.institution,
    required this.holdingType,
    required this.currentAmount,
    this.interestRate,
    this.maturityDate,
    this.note,
    this.deposits = const [],
    this.withdrawals = const [],
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String institution;
  final HoldingType holdingType;
  final double currentAmount;
  final double? interestRate;
  final String? maturityDate;
  final String? note;
  final List<FixedDepositEntry> deposits;
  final List<HoldingWithdrawalEntry> withdrawals;
  final String updatedAt;

  SavingsHolding copyWith({
    String? name,
    String? institution,
    HoldingType? holdingType,
    double? currentAmount,
    double? interestRate,
    bool clearInterestRate = false,
    String? maturityDate,
    bool clearMaturityDate = false,
    String? note,
    bool clearNote = false,
    List<FixedDepositEntry>? deposits,
    List<HoldingWithdrawalEntry>? withdrawals,
    String? updatedAt,
  }) {
    return SavingsHolding(
      id: id,
      name: name ?? this.name,
      institution: institution ?? this.institution,
      holdingType: holdingType ?? this.holdingType,
      currentAmount: currentAmount ?? this.currentAmount,
      interestRate:
          clearInterestRate ? null : (interestRate ?? this.interestRate),
      maturityDate:
          clearMaturityDate ? null : (maturityDate ?? this.maturityDate),
      note: clearNote ? null : (note ?? this.note),
      deposits: deposits ?? this.deposits,
      withdrawals: withdrawals ?? this.withdrawals,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'institution': institution,
        'holdingType': holdingType.key,
        'currentAmount': currentAmount,
        'interestRate': interestRate,
        'maturityDate': maturityDate,
        'note': note,
        'deposits': deposits.map((d) => d.toJson()).toList(),
        'withdrawals': withdrawals.map((w) => w.toJson()).toList(),
        'updatedAt': updatedAt,
      };

  factory SavingsHolding.fromJson(Map<String, dynamic> json) {
    return SavingsHolding(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      institution: json['institution'] as String? ?? '',
      holdingType: HoldingType.fromKey(json['holdingType'] as String?),
      currentAmount: (json['currentAmount'] as num?)?.toDouble() ?? 0.0,
      interestRate: (json['interestRate'] as num?)?.toDouble(),
      maturityDate: json['maturityDate'] as String?,
      note: json['note'] as String?,
      deposits: (json['deposits'] as List<dynamic>? ?? const [])
          .map((e) => FixedDepositEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      withdrawals: (json['withdrawals'] as List<dynamic>? ?? const [])
          .map((e) => HoldingWithdrawalEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      updatedAt: json['updatedAt'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}

class LoanPaymentEntry {
  const LoanPaymentEntry({
    required this.id,
    required this.amount,
    required this.note,
    required this.paidDate,
  });

  final String id;
  final double amount;
  final String note;
  final String paidDate;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'note': note,
        'paidDate': paidDate,
      };

  factory LoanPaymentEntry.fromJson(Map<String, dynamic> json) {
    return LoanPaymentEntry(
      id: json['id'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      note: json['note'] as String? ?? '',
      paidDate: json['paidDate'] as String? ?? '',
    );
  }
}

class LoanItem {
  const LoanItem({
    required this.id,
    required this.name,
    required this.lender,
    this.linkedHoldingId,
    required this.principalAmount,
    required this.paidAmount,
    required this.monthlyInstallment,
    this.interestRate,
    this.dueMonths,
    this.payments = const [],
    required this.createdAt,
  });

  final String id;
  final String name;
  final String lender;
  final String? linkedHoldingId;
  final double principalAmount;
  final double paidAmount;
  final double monthlyInstallment;
  final double? interestRate;
  final int? dueMonths;
  final List<LoanPaymentEntry> payments;
  final String createdAt;

  double get remainingBalance =>
      (principalAmount - paidAmount).clamp(0.0, double.infinity);

  double get remainingAmount => remainingBalance;

  double get paidPercent => principalAmount > 0
      ? ((paidAmount / principalAmount) * 100).clamp(0.0, 100.0)
      : 0.0;

  bool get isPaidOff => principalAmount > 0 && paidAmount >= principalAmount;

  LoanItem copyWith({
    String? name,
    String? lender,
    String? linkedHoldingId,
    bool clearLinkedHolding = false,
    double? principalAmount,
    double? paidAmount,
    double? monthlyInstallment,
    double? interestRate,
    bool clearInterestRate = false,
    int? dueMonths,
    bool clearDueMonths = false,
    List<LoanPaymentEntry>? payments,
  }) {
    return LoanItem(
      id: id,
      name: name ?? this.name,
      lender: lender ?? this.lender,
      linkedHoldingId: clearLinkedHolding
          ? null
          : (linkedHoldingId ?? this.linkedHoldingId),
      principalAmount: principalAmount ?? this.principalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      monthlyInstallment: monthlyInstallment ?? this.monthlyInstallment,
      interestRate:
          clearInterestRate ? null : (interestRate ?? this.interestRate),
      dueMonths: clearDueMonths ? null : (dueMonths ?? this.dueMonths),
      payments: payments ?? this.payments,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'lender': lender,
        'linkedHoldingId': linkedHoldingId,
        'principalAmount': principalAmount,
        'paidAmount': paidAmount,
        'monthlyInstallment': monthlyInstallment,
        'interestRate': interestRate,
        'dueMonths': dueMonths,
        'payments': payments.map((p) => p.toJson()).toList(),
        'createdAt': createdAt,
      };

  factory LoanItem.fromJson(Map<String, dynamic> json) {
    return LoanItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      lender: json['lender'] as String? ?? '',
      linkedHoldingId: json['linkedHoldingId'] as String?,
      principalAmount: (json['principalAmount'] as num?)?.toDouble() ?? 0.0,
      paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0.0,
      monthlyInstallment:
          (json['monthlyInstallment'] as num?)?.toDouble() ?? 0.0,
      interestRate: (json['interestRate'] as num?)?.toDouble(),
      dueMonths: (json['dueMonths'] as num?)?.toInt(),
      payments: (json['payments'] as List<dynamic>? ?? const [])
          .map((e) => LoanPaymentEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      createdAt: json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}

enum CreditCardTxKind {
  spend('spend', 'Spend'),
  payment('payment', 'Payment'),
  claim('claim', 'Claimed');

  const CreditCardTxKind(this.key, this.label);

  final String key;
  final String label;

  static CreditCardTxKind fromKey(String? key) {
    return CreditCardTxKind.values.firstWhere(
      (e) => e.key == key,
      orElse: () => CreditCardTxKind.claim,
    );
  }
}

class CreditCardTransaction {
  const CreditCardTransaction({
    required this.id,
    required this.kind,
    required this.amount,
    this.minimumAmount,
    required this.note,
    required this.date,
  });

  final String id;
  final CreditCardTxKind kind;
  final double amount;
  final double? minimumAmount;
  final String note;
  final String date;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.key,
        'amount': amount,
        'minimumAmount': minimumAmount,
        'note': note,
        'date': date,
      };

  factory CreditCardTransaction.fromJson(Map<String, dynamic> json) {
    return CreditCardTransaction(
      id: json['id'] as String? ?? '',
      kind: CreditCardTxKind.fromKey(json['kind'] as String?),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      minimumAmount: (json['minimumAmount'] as num?)?.toDouble(),
      note: json['note'] as String? ?? '',
      date: json['date'] as String? ?? '',
    );
  }
}

class CreditCardItem {
  const CreditCardItem({
    required this.id,
    required this.name,
    required this.bank,
    required this.creditLimit,
    required this.currentBalance,
    this.statementDay,
    this.dueDay,
    this.last4,
    this.transactions = const [],
    required this.createdAt,
  });

  final String id;
  final String name;
  final String bank;
  final double creditLimit;
  final double currentBalance;
  final int? statementDay;
  final int? dueDay;
  final String? last4;
  final List<CreditCardTransaction> transactions;
  final String createdAt;

  double get availableCredit =>
      (creditLimit - currentBalance).clamp(0.0, double.infinity);

  double get utilizationPercent => creditLimit > 0
      ? ((currentBalance / creditLimit) * 100).clamp(0.0, 100.0)
      : 0.0;

  bool get isSampathBank =>
      bank.toLowerCase().contains('sampath') ||
      name.toLowerCase().contains('sampath');

  CreditCardItem copyWith({
    String? name,
    String? bank,
    double? creditLimit,
    double? currentBalance,
    int? statementDay,
    bool clearStatementDay = false,
    int? dueDay,
    bool clearDueDay = false,
    String? last4,
    bool clearLast4 = false,
    List<CreditCardTransaction>? transactions,
  }) {
    return CreditCardItem(
      id: id,
      name: name ?? this.name,
      bank: bank ?? this.bank,
      creditLimit: creditLimit ?? this.creditLimit,
      currentBalance: currentBalance ?? this.currentBalance,
      statementDay:
          clearStatementDay ? null : (statementDay ?? this.statementDay),
      dueDay: clearDueDay ? null : (dueDay ?? this.dueDay),
      last4: clearLast4 ? null : (last4 ?? this.last4),
      transactions: transactions ?? this.transactions,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'bank': bank,
        'creditLimit': creditLimit,
        'currentBalance': currentBalance,
        'statementDay': statementDay,
        'dueDay': dueDay,
        'last4': last4,
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'createdAt': createdAt,
      };

  factory CreditCardItem.fromJson(Map<String, dynamic> json) {
    return CreditCardItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      bank: json['bank'] as String? ?? '',
      creditLimit: (json['creditLimit'] as num?)?.toDouble() ?? 0.0,
      currentBalance: (json['currentBalance'] as num?)?.toDouble() ?? 0.0,
      statementDay: (json['statementDay'] as num?)?.toInt(),
      dueDay: (json['dueDay'] as num?)?.toInt(),
      last4: json['last4'] as String?,
      transactions: (json['transactions'] as List<dynamic>? ?? const [])
          .map((e) => CreditCardTransaction.fromJson(e as Map<String, dynamic>))
          .toList(),
      createdAt: json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}

class WealthState {
  const WealthState({
    required this.savingsHoldings,
    this.loans = const [],
    this.creditCards = const [],
    this.bankTransfersDone = const {},
  });

  final List<SavingsHolding> savingsHoldings;
  final List<LoanItem> loans;
  final List<CreditCardItem> creditCards;
  final Map<String, bool> bankTransfersDone;

  double get activeMonthlyLoanInstallments => loans
      .where((l) => !l.isPaidOff && l.monthlyInstallment > 0)
      .fold(0.0, (sum, l) => sum + l.monthlyInstallment);

  int get activeLoanCount =>
      loans.where((l) => !l.isPaidOff && l.monthlyInstallment > 0).length;

  double get totalCreditCardBalance =>
      creditCards.fold(0.0, (sum, c) => sum + c.currentBalance);

  int get activeCreditCardCount =>
      creditCards.where((c) => c.currentBalance > 0).length;

  WealthState copyWith({
    List<SavingsHolding>? savingsHoldings,
    List<LoanItem>? loans,
    List<CreditCardItem>? creditCards,
    Map<String, bool>? bankTransfersDone,
  }) {
    return WealthState(
      savingsHoldings: savingsHoldings ?? this.savingsHoldings,
      loans: loans ?? this.loans,
      creditCards: creditCards ?? this.creditCards,
      bankTransfersDone: bankTransfersDone ?? this.bankTransfersDone,
    );
  }

  static List<SavingsHolding> defaultHoldings() {
    final now = DateTime.now().toIso8601String();
    return [
      SavingsHolding(
        id: 'hold_dialog_fd',
        name: 'Dialog Finance Fixed Deposit',
        institution: 'Dialog Finance',
        holdingType: HoldingType.fixedDeposit,
        currentAmount: 0,
        note: 'Fixed Deposit investment',
        updatedAt: now,
      ),
      SavingsHolding(
        id: 'hold_sampath_fd',
        name: 'Sampath Bank Fixed Deposit',
        institution: 'Sampath Bank',
        holdingType: HoldingType.fixedDeposit,
        currentAmount: 0,
        note: 'Fixed Deposit investment',
        updatedAt: now,
      ),
      SavingsHolding(
        id: 'hold_softlogic_fund',
        name: 'Softlogic Mutual & Income Fund',
        institution: 'Softlogic Investment',
        holdingType: HoldingType.mutualFund,
        currentAmount: 0,
        note: 'Mutual Funds & Income Fund investment',
        updatedAt: now,
      ),
    ];
  }

  factory WealthState.initial() => WealthState(
        savingsHoldings: defaultHoldings(),
      );

  String encode() => jsonEncode({
        'savingsHoldings': savingsHoldings.map((h) => h.toJson()).toList(),
        'loans': loans.map((l) => l.toJson()).toList(),
        'creditCards': creditCards.map((c) => c.toJson()).toList(),
        'bankTransfersDone': bankTransfersDone,
      });

  factory WealthState.decode(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final holdingsRaw = map['savingsHoldings'] as List<dynamic>?;
    final holdings = holdingsRaw != null
        ? holdingsRaw
            .map((e) => SavingsHolding.fromJson(e as Map<String, dynamic>))
            .toList()
        : defaultHoldings();
    final loans = (map['loans'] as List<dynamic>? ?? const [])
        .map((e) => LoanItem.fromJson(e as Map<String, dynamic>))
        .toList();
    final cards = (map['creditCards'] as List<dynamic>? ?? const [])
        .map((e) => CreditCardItem.fromJson(e as Map<String, dynamic>))
        .toList();
    final transfers = (map['bankTransfersDone'] as Map<String, dynamic>? ?? {})
        .map((k, v) => MapEntry(k, v == true));
    return WealthState(
      savingsHoldings: holdings,
      loans: loans,
      creditCards: cards,
      bankTransfersDone: transfers,
    );
  }
}
