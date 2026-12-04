import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pfm_budget_app/core/preferences/app_preferences.dart';
import 'package:pfm_budget_app/features/wealth/domain/wealth_models.dart';

class WealthNotifier extends StateNotifier<WealthState> {
  WealthNotifier(this._store) : super(WealthState.initial());

  final KeyValueStore _store;
  static const _storageKey = 'pfm_wealth_state_v1';

  String _makeId(String prefix) {
    final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final rand = Random().nextInt(9999).toRadixString(36);
    return '${prefix}_${ts}_$rand';
  }

  String _todayIso() => DateFormat('yyyy-MM-dd').format(DateTime.now());

  Future<void> load() async {
    try {
      final raw = await _store.read(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        state = WealthState.decode(raw);
      }
    } catch (_) {
      state = WealthState.initial();
    }
  }

  Future<void> _persist(WealthState next) async {
    state = next;
    try {
      await _store.write(_storageKey, next.encode());
    } catch (_) {
      // Ignore storage errors
    }
  }

  Future<void> toggleBankTransferDone(int cycleId, String bankId) async {
    final key = '$cycleId:$bankId';
    final nextMap = Map<String, bool>.from(state.bankTransfersDone);
    nextMap[key] = !(nextMap[key] ?? false);
    await _persist(state.copyWith(bankTransfersDone: nextMap));
  }

  Future<void> addHolding({
    required String name,
    required String institution,
    required HoldingType holdingType,
    required double currentAmount,
    double? interestRate,
    String? maturityDate,
    String? note,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final holding = SavingsHolding(
      id: _makeId('hold'),
      name: trimmed,
      institution: institution.trim(),
      holdingType: holdingType,
      currentAmount: currentAmount < 0 ? 0 : currentAmount,
      interestRate: interestRate != null && interestRate >= 0
          ? interestRate
          : null,
      maturityDate:
          maturityDate?.trim().isNotEmpty == true ? maturityDate!.trim() : null,
      note: note?.trim().isNotEmpty == true ? note!.trim() : null,
      updatedAt: DateTime.now().toIso8601String(),
    );
    await _persist(
      state.copyWith(savingsHoldings: [holding, ...state.savingsHoldings]),
    );
  }

  Future<void> updateHolding({
    required String holdingId,
    required String name,
    required String institution,
    required HoldingType holdingType,
    required double currentAmount,
    double? interestRate,
    String? maturityDate,
    String? note,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final next = state.savingsHoldings.map((h) {
      if (h.id != holdingId) return h;
      return h.copyWith(
        name: trimmed,
        institution: institution.trim(),
        holdingType: holdingType,
        currentAmount: currentAmount < 0 ? 0 : currentAmount,
        interestRate: interestRate,
        clearInterestRate: interestRate == null,
        maturityDate: maturityDate?.trim(),
        clearMaturityDate: maturityDate?.trim().isEmpty ?? true,
        note: note?.trim(),
        clearNote: note?.trim().isEmpty ?? true,
        updatedAt: DateTime.now().toIso8601String(),
      );
    }).toList();
    await _persist(state.copyWith(savingsHoldings: next));
  }

  Future<void> deleteHolding(String holdingId) async {
    final nextHoldings =
        state.savingsHoldings.where((h) => h.id != holdingId).toList();
    final nextLoans = state.loans
        .map((l) => l.linkedHoldingId == holdingId
            ? l.copyWith(clearLinkedHolding: true)
            : l)
        .toList();
    await _persist(
      state.copyWith(savingsHoldings: nextHoldings, loans: nextLoans),
    );
  }

  Future<void> addDepositEntry({
    required String holdingId,
    required String name,
    required double amount,
    double? interestRate,
    String? maturityDate,
    String? note,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || amount <= 0) return;
    final entry = FixedDepositEntry(
      id: _makeId('fd'),
      name: trimmed,
      amount: amount,
      interestRate: interestRate != null && interestRate >= 0
          ? interestRate
          : null,
      maturityDate:
          maturityDate?.trim().isNotEmpty == true ? maturityDate!.trim() : null,
      note: note?.trim().isNotEmpty == true ? note!.trim() : null,
      createdAt: DateTime.now().toIso8601String(),
    );
    final next = state.savingsHoldings.map((h) {
      if (h.id != holdingId) return h;
      return h.copyWith(
        currentAmount: h.currentAmount + amount,
        deposits: [entry, ...h.deposits],
        updatedAt: DateTime.now().toIso8601String(),
      );
    }).toList();
    await _persist(state.copyWith(savingsHoldings: next));
  }

  Future<void> deleteDepositEntry(String holdingId, String entryId) async {
    final next = state.savingsHoldings.map((h) {
      if (h.id != holdingId) return h;
      final idx = h.deposits.indexWhere((d) => d.id == entryId);
      if (idx < 0) return h;
      final target = h.deposits[idx];
      final updatedDeposits = h.deposits.where((d) => d.id != entryId).toList();
      return h.copyWith(
        currentAmount:
            (h.currentAmount - target.amount).clamp(0.0, double.infinity),
        deposits: updatedDeposits,
        updatedAt: DateTime.now().toIso8601String(),
      );
    }).toList();
    await _persist(state.copyWith(savingsHoldings: next));
  }

  Future<void> withdrawFromHolding({
    required String holdingId,
    required double amount,
    required String purpose,
    String? depositId,
  }) async {
    if (amount <= 0) return;
    final next = state.savingsHoldings.map((h) {
      if (h.id != holdingId) return h;
      FixedDepositEntry? matched;
      if (depositId != null && depositId.isNotEmpty) {
        for (final d in h.deposits) {
          if (d.id == depositId) {
            matched = d;
            break;
          }
        }
      }
      final nextDeposits = matched == null
          ? h.deposits
          : h.deposits
              .map((d) => d.id == matched!.id
                  ? d.copyWith(
                      amount: (d.amount - amount).clamp(0.0, double.infinity),
                    )
                  : d)
              .where((d) => d.amount > 0.005)
              .toList();
      final withdrawal = HoldingWithdrawalEntry(
        id: _makeId('wd'),
        amount: amount,
        purpose: purpose.trim().isEmpty ? 'Withdrawal' : purpose.trim(),
        depositName: matched?.name ?? h.name,
        withdrawnDate: _todayIso(),
      );
      return h.copyWith(
        currentAmount: (h.currentAmount - amount).clamp(0.0, double.infinity),
        deposits: nextDeposits,
        withdrawals: [withdrawal, ...h.withdrawals],
        updatedAt: DateTime.now().toIso8601String(),
      );
    }).toList();
    await _persist(state.copyWith(savingsHoldings: next));
  }

  Future<void> deleteWithdrawal(String holdingId, String withdrawalId) async {
    final next = state.savingsHoldings.map((h) {
      if (h.id != holdingId) return h;
      final idx = h.withdrawals.indexWhere((w) => w.id == withdrawalId);
      if (idx < 0) return h;
      final target = h.withdrawals[idx];
      return h.copyWith(
        currentAmount: h.currentAmount + target.amount,
        withdrawals: h.withdrawals.where((w) => w.id != withdrawalId).toList(),
        updatedAt: DateTime.now().toIso8601String(),
      );
    }).toList();
    await _persist(state.copyWith(savingsHoldings: next));
  }

  static double calculateMonthlyInstallment({
    required double principal,
    required double annualInterestRate,
    required int dueMonths,
  }) {
    if (principal <= 0 || dueMonths <= 0) return 0;
    final monthlyRate = annualInterestRate / 100.0 / 12.0;
    if (monthlyRate <= 0) {
      return (principal / dueMonths).roundToDouble();
    }
    final factor = pow(1 + monthlyRate, dueMonths).toDouble();
    return ((principal * monthlyRate * factor) / (factor - 1)).roundToDouble();
  }

  Future<void> addLoan({
    required String name,
    required String lender,
    String? linkedHoldingId,
    required double principalAmount,
    required double paidAmount,
    required double monthlyInstallment,
    double? interestRate,
    int? dueMonths,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final loan = LoanItem(
      id: _makeId('loan'),
      name: trimmed,
      lender: lender.trim(),
      linkedHoldingId:
          linkedHoldingId?.isNotEmpty == true ? linkedHoldingId : null,
      principalAmount: principalAmount < 0 ? 0 : principalAmount,
      paidAmount: paidAmount < 0 ? 0 : paidAmount,
      monthlyInstallment: monthlyInstallment < 0 ? 0 : monthlyInstallment,
      interestRate: interestRate != null && interestRate >= 0
          ? interestRate
          : null,
      dueMonths: dueMonths != null && dueMonths >= 1 ? dueMonths : null,
      createdAt: DateTime.now().toIso8601String(),
    );
    await _persist(state.copyWith(loans: [loan, ...state.loans]));
  }

  Future<void> updateLoan({
    required String loanId,
    required String name,
    required String lender,
    String? linkedHoldingId,
    required double principalAmount,
    required double paidAmount,
    required double monthlyInstallment,
    double? interestRate,
    int? dueMonths,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final next = state.loans.map((l) {
      if (l.id != loanId) return l;
      return l.copyWith(
        name: trimmed,
        lender: lender.trim(),
        linkedHoldingId: linkedHoldingId,
        clearLinkedHolding: linkedHoldingId == null || linkedHoldingId.isEmpty,
        principalAmount: principalAmount < 0 ? 0 : principalAmount,
        paidAmount: paidAmount < 0 ? 0 : paidAmount,
        monthlyInstallment: monthlyInstallment < 0 ? 0 : monthlyInstallment,
        interestRate: interestRate,
        clearInterestRate: interestRate == null,
        dueMonths: dueMonths,
        clearDueMonths: dueMonths == null,
      );
    }).toList();
    await _persist(state.copyWith(loans: next));
  }

  Future<void> deleteLoan(String loanId) async {
    await _persist(
      state.copyWith(loans: state.loans.where((l) => l.id != loanId).toList()),
    );
  }

  Future<void> addCreditCard({
    required String name,
    required String bank,
    required double creditLimit,
    required double currentBalance,
    int? statementDay,
    int? dueDay,
    String? last4,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final cleanLast4 = last4?.replaceAll(RegExp(r'\D'), '');
    final card = CreditCardItem(
      id: _makeId('cc'),
      name: trimmed,
      bank: bank.trim(),
      creditLimit: creditLimit < 0 ? 0 : creditLimit,
      currentBalance: currentBalance < 0 ? 0 : currentBalance,
      statementDay: statementDay?.clamp(1, 31),
      dueDay: dueDay?.clamp(1, 31),
      last4: cleanLast4 != null && cleanLast4.isNotEmpty
          ? cleanLast4.substring(max(0, cleanLast4.length - 4))
          : null,
      createdAt: DateTime.now().toIso8601String(),
    );
    await _persist(state.copyWith(creditCards: [card, ...state.creditCards]));
  }

  Future<void> updateCreditCard({
    required String cardId,
    required String name,
    required String bank,
    required double creditLimit,
    required double currentBalance,
    int? statementDay,
    int? dueDay,
    String? last4,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final cleanLast4 = last4?.replaceAll(RegExp(r'\D'), '');
    final next = state.creditCards.map((c) {
      if (c.id != cardId) return c;
      return c.copyWith(
        name: trimmed,
        bank: bank.trim(),
        creditLimit: creditLimit < 0 ? 0 : creditLimit,
        currentBalance: currentBalance < 0 ? 0 : currentBalance,
        statementDay: statementDay?.clamp(1, 31),
        clearStatementDay: statementDay == null,
        dueDay: dueDay?.clamp(1, 31),
        clearDueDay: dueDay == null,
        last4: cleanLast4 != null && cleanLast4.isNotEmpty
            ? cleanLast4.substring(max(0, cleanLast4.length - 4))
            : null,
        clearLast4: cleanLast4 == null || cleanLast4.isEmpty,
      );
    }).toList();
    await _persist(state.copyWith(creditCards: next));
  }

  Future<void> deleteCreditCard(String cardId) async {
    await _persist(
      state.copyWith(
        creditCards: state.creditCards.where((c) => c.id != cardId).toList(),
      ),
    );
  }

  Future<void> addCreditCardTransaction({
    required String cardId,
    required CreditCardTxKind kind,
    required double amount,
    required String note,
    double? minimumAmount,
  }) async {
    if (amount <= 0) return;
    final tx = CreditCardTransaction(
      id: _makeId('cctx'),
      kind: kind,
      amount: amount,
      minimumAmount:
          minimumAmount != null && minimumAmount > 0 ? minimumAmount : null,
      note: note.trim().isNotEmpty ? note.trim() : kind.label,
      date: _todayIso(),
    );
    final next = state.creditCards.map((c) {
      if (c.id != cardId) return c;
      final nextBal = kind == CreditCardTxKind.payment
          ? (c.currentBalance - amount).clamp(0.0, double.infinity)
          : c.currentBalance + amount;
      return c.copyWith(
        currentBalance: nextBal,
        transactions: [tx, ...c.transactions],
      );
    }).toList();
    await _persist(state.copyWith(creditCards: next));
  }

  Future<void> deleteCreditCardTransaction(String cardId, String txId) async {
    final next = state.creditCards.map((c) {
      if (c.id != cardId) return c;
      final idx = c.transactions.indexWhere((t) => t.id == txId);
      if (idx < 0) return c;
      final target = c.transactions[idx];
      final nextBal = target.kind == CreditCardTxKind.payment
          ? c.currentBalance + target.amount
          : (c.currentBalance - target.amount).clamp(0.0, double.infinity);
      return c.copyWith(
        currentBalance: nextBal,
        transactions: c.transactions.where((t) => t.id != txId).toList(),
      );
    }).toList();
    await _persist(state.copyWith(creditCards: next));
  }
}
