import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pfm_budget_app/core/formatting/currency_formatter.dart';
import 'package:pfm_budget_app/core/providers/app_providers.dart';
import 'package:pfm_budget_app/app/theme.dart';
import 'package:pfm_budget_app/features/budget/data/budget_repository.dart';
import 'package:pfm_budget_app/features/budget/domain/variance_calculator.dart';
import 'package:pfm_budget_app/features/wealth/data/wealth_repository.dart';
import 'package:pfm_budget_app/features/wealth/domain/wealth_models.dart';

enum _WealthSubTab { banks, savings, cards, loans }

class AccountsWealthScreen extends ConsumerStatefulWidget {
  const AccountsWealthScreen({super.key});

  @override
  ConsumerState<AccountsWealthScreen> createState() =>
      _AccountsWealthScreenState();
}

class _AccountsWealthScreenState extends ConsumerState<AccountsWealthScreen> {
  _WealthSubTab _activeTab = _WealthSubTab.banks;
  final Map<String, bool> _expandedHoldings = {};

  @override
  Widget build(BuildContext context) {
    final wealth = ref.watch(wealthProvider);
    final budgetSnap = ref.watch(activeBudgetSnapshotProvider).valueOrNull;
    final prefs = ref.watch(preferencesProvider);
    final fmt = prefs.currencyFormat;

    final totalSavings = wealth.savingsHoldings
        .fold<double>(0, (sum, h) => sum + h.currentAmount);
    final totalLoanRemaining =
        wealth.loans.fold<double>(0, (sum, l) => sum + l.remainingAmount);
    final totalMonthlyInstallments = wealth.loans.fold<double>(
      0,
      (sum, l) => sum + (l.remainingAmount > 0 ? l.monthlyInstallment : 0),
    );
    final totalCardBalance = wealth.creditCards
        .fold<double>(0, (sum, c) => sum + c.currentBalance);
    final netWorth = totalSavings - totalLoanRemaining - totalCardBalance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounts & Wealth'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Top Summary Strip
          GridView(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.of(context).size.width > 700 ? 4 : 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 96,
            ),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _WealthMetricCard(
                label: 'Total Savings & FDs',
                value: CurrencyFormatter.format(totalSavings, style: fmt),
                color: AppColors.brandDeepGreen,
              ),
              _WealthMetricCard(
                label: 'Loan Balance',
                value: CurrencyFormatter.format(totalLoanRemaining, style: fmt),
                subLabel:
                    '${CurrencyFormatter.format(totalMonthlyInstallments, style: fmt)}/mo',
                color: AppColors.warningAmber,
              ),
              _WealthMetricCard(
                label: 'Credit Cards',
                value: CurrencyFormatter.format(totalCardBalance, style: fmt),
                color: totalCardBalance > 0
                    ? AppColors.negativeRed
                    : AppColors.brandDeepGreen,
              ),
              _WealthMetricCard(
                label: 'Net Position',
                value: CurrencyFormatter.format(netWorth, style: fmt),
                color: netWorth >= 0
                    ? AppColors.brandDeepGreen
                    : AppColors.negativeRed,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Sub-tab switcher (no count badges on Savings & Investments, Credit Cards, or Loans)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<_WealthSubTab>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: _WealthSubTab.banks,
                  label: Text('Bank Separation'),
                  icon: Icon(Icons.account_balance_outlined, size: 16),
                ),
                ButtonSegment(
                  value: _WealthSubTab.savings,
                  label: Text('Savings & Investments'),
                  icon: Icon(Icons.savings_outlined, size: 16),
                ),
                ButtonSegment(
                  value: _WealthSubTab.cards,
                  label: Text('Credit Cards'),
                  icon: Icon(Icons.credit_card_outlined, size: 16),
                ),
                ButtonSegment(
                  value: _WealthSubTab.loans,
                  label: Text('Loans'),
                  icon: Icon(Icons.request_quote_outlined, size: 16),
                ),
              ],
              selected: {_activeTab},
              onSelectionChanged: (sel) {
                setState(() => _activeTab = sel.first);
              },
            ),
          ),
          const SizedBox(height: 16),

          if (_activeTab == _WealthSubTab.banks)
            _buildBankSeparationTab(context, wealth, budgetSnap, fmt),
          if (_activeTab == _WealthSubTab.savings)
            _buildSavingsTab(context, wealth, fmt),
          if (_activeTab == _WealthSubTab.cards)
            _buildCreditCardsTab(context, wealth, fmt),
          if (_activeTab == _WealthSubTab.loans)
            _buildLoansTab(context, wealth, fmt),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: BANK SEPARATION
  // ---------------------------------------------------------------------------
  Widget _buildBankSeparationTab(
    BuildContext context,
    WealthState wealth,
    CycleBudgetSnapshot? budgetSnap,
    CurrencyFormatStyle fmt,
  ) {
    final cycleId = budgetSnap?.cycle.id ?? 0;
    final totalIncome = budgetSnap?.guardrail.totalIncome ?? 0;
    double targetFor(BudgetCategoryType type) {
      if (budgetSnap == null) return 0;
      for (final c in budgetSnap.categories) {
        if (c.type == type) return c.allocatedAmount;
      }
      return 0;
    }

    final wantsTarget = targetFor(BudgetCategoryType.wants);
    final needsTarget = targetFor(BudgetCategoryType.needs);
    final savingsTarget = targetFor(BudgetCategoryType.savings);

    final sampathDone = wealth.bankTransfersDone['$cycleId:sampath'] ?? false;
    final softlogicDone =
        wealth.bankTransfersDone['$cycleId:softlogic'] ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Primary Bank (BOC Bank)
        Card(
          color: AppColors.brandDeepGreen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.account_balance, color: Colors.white),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'BOC Bank',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Primary Income Bank',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Receives Monthly Income: ${CurrencyFormatter.format(totalIncome, style: fmt)}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Keep in BOC Bank (Wants): ${CurrencyFormatter.format(wantsTarget, style: fmt)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Monthly Transfer Out Checklist',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Transfer out from BOC Bank on payday to separate Needs and Savings.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        _BankTransferTile(
          bankName: 'Sampath Bank',
          role: 'Needs Account',
          amount: needsTarget,
          isDone: sampathDone,
          currencyFormat: fmt,
          onToggle: () => ref
              .read(wealthProvider.notifier)
              .toggleBankTransferDone(cycleId, 'sampath'),
        ),
        const SizedBox(height: 10),
        _BankTransferTile(
          bankName: 'Softlogic Investment — Mutual Funds & Income Fund',
          role: 'Savings & Investments',
          amount: savingsTarget,
          isDone: softlogicDone,
          currencyFormat: fmt,
          onToggle: () => ref
              .read(wealthProvider.notifier)
              .toggleBankTransferDone(cycleId, 'softlogic'),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 2: SAVINGS & INVESTMENTS
  // ---------------------------------------------------------------------------
  Widget _buildSavingsTab(
    BuildContext context,
    WealthState wealth,
    CurrencyFormatStyle fmt,
  ) {
    final holdings = wealth.savingsHoldings;
    final allExpanded = holdings.isNotEmpty &&
        holdings.every((h) => _expandedHoldings[h.id] == true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Deposits & Investment Accounts',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (holdings.isNotEmpty)
              TextButton(
                onPressed: () {
                  setState(() {
                    for (final h in holdings) {
                      _expandedHoldings[h.id] = !allExpanded;
                    }
                  });
                },
                child: Text(allExpanded ? 'Collapse All' : 'Expand All'),
              ),
            const SizedBox(width: 6),
            FilledButton.icon(
              onPressed: () => _showHoldingFormDialog(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Deposit'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (holdings.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No savings or deposits yet.')),
            ),
          ),
        for (final holding in holdings) ...[
          _buildHoldingCard(context, holding, fmt),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildHoldingCard(
    BuildContext context,
    SavingsHolding holding,
    CurrencyFormatStyle fmt,
  ) {
    final isExpanded = _expandedHoldings[holding.id] ?? false;

    return Card(
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              setState(() {
                _expandedHoldings[holding.id] = !isExpanded;
              });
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
                          holding.name,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${holding.institution} • ${holding.holdingType.label}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    CurrencyFormatter.format(holding.currentAmount, style: fmt),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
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
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (holding.interestRate != null ||
                      holding.maturityDate != null ||
                      holding.note != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          if (holding.interestRate != null)
                            Text(
                              'Rate: ${holding.interestRate!.toStringAsFixed(2)}%',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          if (holding.maturityDate != null)
                            Text(
                              'Maturity: ${holding.maturityDate}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          if (holding.note != null)
                            Text(
                              holding.note!,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),

                  // Action buttons (NO + Add Loan button here; always labeled Edit)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            _showAddDepositEntryDialog(context, holding),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('+ Add Amount'),
                      ),
                      OutlinedButton.icon(
                        onPressed: holding.deposits.isEmpty
                            ? null
                            : () => _showWithdrawDialog(context, holding, fmt),
                        icon: const Icon(Icons.remove, size: 16),
                        label: const Text('- Withdraw'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _showHoldingFormDialog(context, existing: holding),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit'),
                      ),
                      IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.negativeRed,
                        ),
                        onPressed: () => ref
                            .read(wealthProvider.notifier)
                            .deleteHolding(holding.id),
                      ),
                    ],
                  ),

                  // Deposits List
                  if (holding.deposits.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Deposits (${holding.deposits.length})',
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    for (final dep in holding.deposits)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          dep.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          [
                            if (dep.interestRate != null)
                              '${dep.interestRate!.toStringAsFixed(2)}%',
                            if (dep.maturityDate != null)
                              'Mat: ${dep.maturityDate}',
                            if (dep.note != null) dep.note!,
                          ].join(' • '),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              CurrencyFormatter.format(dep.amount, style: fmt),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.brandDeepGreen,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () => ref
                                  .read(wealthProvider.notifier)
                                  .deleteDepositEntry(holding.id, dep.id),
                            ),
                          ],
                        ),
                      ),
                  ],

                  // Withdrawals History
                  if (holding.withdrawals.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Withdrawals (${holding.withdrawals.length})',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.negativeRed,
                          ),
                    ),
                    const SizedBox(height: 6),
                    for (final wd in holding.withdrawals)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${wd.depositName ?? holding.name} — ${wd.purpose}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(wd.withdrawnDate),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '-${CurrencyFormatter.format(wd.amount, style: fmt)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.negativeRed,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () => ref
                                  .read(wealthProvider.notifier)
                                  .deleteWithdrawal(holding.id, wd.id),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 3: CREDIT CARDS
  // ---------------------------------------------------------------------------
  Widget _buildCreditCardsTab(
    BuildContext context,
    WealthState wealth,
    CurrencyFormatStyle fmt,
  ) {
    final cards = wealth.creditCards;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Credit Cards',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _showCreditCardFormDialog(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Card'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (cards.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No credit cards tracked yet.')),
            ),
          ),
        for (final card in cards) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            // Bank Name first in larger bold font
                            Text(
                              card.bank.isNotEmpty ? card.bank : card.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            // Card Name in smaller badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.brandDeepGreen
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                card.last4 != null
                                    ? '${card.name} •••• ${card.last4}'
                                    : card.name,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.brandDeepGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        CurrencyFormatter.format(card.currentBalance, style: fmt),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: card.currentBalance > 0
                                  ? AppColors.negativeRed
                                  : AppColors.brandDeepGreen,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Limit: ${CurrencyFormatter.format(card.creditLimit, style: fmt)} • Available: ${CurrencyFormatter.format(card.availableCredit, style: fmt)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (card.statementDay != null || card.dueDay != null)
                    Text(
                      [
                        if (card.statementDay != null)
                          'Statement: Day ${card.statementDay}',
                        if (card.dueDay != null) 'Due: Day ${card.dueDay}',
                      ].join(' • '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (card.utilizationPercent / 100).clamp(0.0, 1.0),
                      minHeight: 7,
                      color: card.utilizationPercent > 70
                          ? AppColors.negativeRed
                          : AppColors.brandDeepGreen,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Actions: Claim, Pay Card, Edit, Delete (NO Log Spend)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () => _showCardTxDialog(
                          context,
                          card,
                          CreditCardTxKind.claim,
                          fmt,
                        ),
                        icon: const Icon(Icons.receipt_long_outlined, size: 16),
                        label: const Text('Claim'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _showCardTxDialog(
                          context,
                          card,
                          CreditCardTxKind.payment,
                          fmt,
                        ),
                        icon: const Icon(Icons.payments_outlined, size: 16),
                        label: const Text('Pay Card'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _showCreditCardFormDialog(
                          context,
                          existing: card,
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit'),
                      ),
                      IconButton(
                        tooltip: 'Delete Card',
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.negativeRed,
                        ),
                        onPressed: () => ref
                            .read(wealthProvider.notifier)
                            .deleteCreditCard(card.id),
                      ),
                    ],
                  ),
                  if (card.transactions.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Divider(height: 1),
                    const SizedBox(height: 6),
                    Text(
                      'Recent Activity',
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    for (final tx in card.transactions.take(8))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${tx.kind.label} • ${tx.note}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          tx.minimumAmount != null
                              ? '${tx.date} • Min: ${CurrencyFormatter.format(tx.minimumAmount!, style: fmt)}'
                              : tx.date,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${tx.kind == CreditCardTxKind.payment ? '-' : '+'}${CurrencyFormatter.format(tx.amount, style: fmt)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: tx.kind == CreditCardTxKind.payment
                                    ? AppColors.brandDeepGreen
                                    : AppColors.negativeRed,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () => ref
                                  .read(wealthProvider.notifier)
                                  .deleteCreditCardTransaction(card.id, tx.id),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 4: LOANS
  // ---------------------------------------------------------------------------
  Widget _buildLoansTab(
    BuildContext context,
    WealthState wealth,
    CurrencyFormatStyle fmt,
  ) {
    final loans = wealth.loans;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Active & Fixed Deposit Loans',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _showLoanFormDialog(context, wealth, fmt),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Loan'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (loans.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No loans tracked yet.')),
            ),
          ),
        for (final loan in loans) ...[
          Card(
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
                            Text(
                              loan.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              [
                                loan.lender,
                                if (loan.interestRate != null)
                                  '${loan.interestRate!.toStringAsFixed(2)}%',
                                if (loan.dueMonths != null)
                                  '${loan.dueMonths} months',
                              ].join(' • '),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            CurrencyFormatter.format(
                              loan.remainingAmount,
                              style: fmt,
                            ),
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.warningAmber,
                                ),
                          ),
                          Text(
                            '${CurrencyFormatter.format(loan.monthlyInstallment, style: fmt)}/mo',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (loan.paidPercent / 100).clamp(0.0, 1.0),
                      minHeight: 7,
                      color: AppColors.brandDeepGreen,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Paid ${CurrencyFormatter.format(loan.paidAmount, style: fmt)} of ${CurrencyFormatter.format(loan.principalAmount, style: fmt)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  // Actions: Edit, Delete (NO Log Payment button)
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _showLoanFormDialog(
                          context,
                          wealth,
                          fmt,
                          existing: loan,
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit'),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Delete Loan',
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.negativeRed,
                        ),
                        onPressed: () => ref
                            .read(wealthProvider.notifier)
                            .deleteLoan(loan.id),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // DIALOGS & MODALS
  // ---------------------------------------------------------------------------
  Future<void> _showHoldingFormDialog(
    BuildContext context, {
    SavingsHolding? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final instCtrl = TextEditingController(text: existing?.institution ?? '');
    final amtCtrl = TextEditingController(
      text: existing != null
          ? CurrencyFormatter.formatCompactInput(existing.currentAmount)
          : '',
    );
    final rateCtrl = TextEditingController(
      text: existing?.interestRate?.toString() ?? '',
    );
    final matCtrl = TextEditingController(text: existing?.maturityDate ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    var type = existing?.holdingType ?? HoldingType.fixedDeposit;

    // Suggestions exclude BOC Bank
    const suggestedInstitutions = [
      'Dialog Finance',
      'Sampath Bank',
      'Softlogic Investment',
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(existing == null ? 'Add Deposit / Investment' : 'Edit Deposit'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Account / Deposit Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: instCtrl,
                  decoration: const InputDecoration(labelText: 'Institution'),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final s in suggestedInstitutions)
                      ActionChip(
                        label: Text(s, style: const TextStyle(fontSize: 11)),
                        onPressed: () => instCtrl.text = s,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<HoldingType>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: HoldingType.values
                      .map(
                        (t) => DropdownMenuItem(value: t, child: Text(t.label)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => type = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amtCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [NonNegativeDecimalInputFormatter()],
                  decoration: const InputDecoration(labelText: 'Current Amount'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: rateCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [NonNegativeDecimalInputFormatter()],
                  decoration: const InputDecoration(labelText: 'Interest Rate (%)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: matCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Maturity Date (YYYY-MM-DD)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Note (optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                final rate = double.tryParse(rateCtrl.text.trim());
                if (existing == null) {
                  await ref.read(wealthProvider.notifier).addHolding(
                        name: name,
                        institution: instCtrl.text.trim(),
                        holdingType: type,
                        currentAmount: amt,
                        interestRate: rate,
                        maturityDate: matCtrl.text.trim(),
                        note: noteCtrl.text.trim(),
                      );
                } else {
                  await ref.read(wealthProvider.notifier).updateHolding(
                        holdingId: existing.id,
                        name: name,
                        institution: instCtrl.text.trim(),
                        holdingType: type,
                        currentAmount: amt,
                        interestRate: rate,
                        maturityDate: matCtrl.text.trim(),
                        note: noteCtrl.text.trim(),
                      );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    instCtrl.dispose();
    amtCtrl.dispose();
    rateCtrl.dispose();
    matCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showAddDepositEntryDialog(
    BuildContext context,
    SavingsHolding holding,
  ) async {
    final nameCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final rateCtrl = TextEditingController(
      text: holding.interestRate?.toString() ?? '',
    );
    final matCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add Deposit • ${holding.name}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Deposit Name (e.g., FD #1, Jan Top-Up)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amtCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [NonNegativeDecimalInputFormatter()],
                decoration: const InputDecoration(labelText: 'Amount'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: rateCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [NonNegativeDecimalInputFormatter()],
                decoration: const InputDecoration(labelText: 'Interest Rate (%)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: matCtrl,
                decoration: const InputDecoration(
                  labelText: 'Maturity Date (YYYY-MM-DD)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
              if (nameCtrl.text.trim().isEmpty || amt <= 0) return;
              await ref.read(wealthProvider.notifier).addDepositEntry(
                    holdingId: holding.id,
                    name: nameCtrl.text.trim(),
                    amount: amt,
                    interestRate: double.tryParse(rateCtrl.text.trim()),
                    maturityDate: matCtrl.text.trim(),
                    note: noteCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Add Deposit'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    amtCtrl.dispose();
    rateCtrl.dispose();
    matCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showWithdrawDialog(
    BuildContext context,
    SavingsHolding holding,
    CurrencyFormatStyle fmt,
  ) async {
    if (holding.deposits.isEmpty) return;
    String selectedDepId = holding.deposits.first.id;
    final amtCtrl = TextEditingController();
    final purposeCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final dep = holding.deposits.firstWhere(
            (d) => d.id == selectedDepId,
            orElse: () => holding.deposits.first,
          );
          return AlertDialog(
            title: Text('Withdraw • ${holding.name}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedDepId,
                    decoration: const InputDecoration(labelText: 'Deposit Name'),
                    items: holding.deposits
                        .map(
                          (d) => DropdownMenuItem(
                            value: d.id,
                            child: Text(
                              '${d.name} (${CurrencyFormatter.format(d.amount, style: fmt)})',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => selectedDepId = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amtCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [NonNegativeDecimalInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'Withdrawal Amount',
                      helperText:
                          'Max: ${CurrencyFormatter.format(dep.amount, style: fmt)}',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: purposeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Purpose of Withdrawal (required)',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  final purpose = purposeCtrl.text.trim();
                  if (amt <= 0 || purpose.isEmpty) return;
                  await ref.read(wealthProvider.notifier).withdrawFromHolding(
                        holdingId: holding.id,
                        amount: amt,
                        purpose: purpose,
                        depositId: selectedDepId,
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Withdraw'),
              ),
            ],
          );
        },
      ),
    );
    amtCtrl.dispose();
    purposeCtrl.dispose();
  }

  Future<void> _showCreditCardFormDialog(
    BuildContext context, {
    CreditCardItem? existing,
  }) async {
    final bankCtrl = TextEditingController(text: existing?.bank ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final limitCtrl = TextEditingController(
      text: existing != null
          ? CurrencyFormatter.formatCompactInput(existing.creditLimit)
          : '',
    );
    final balCtrl = TextEditingController(
      text: existing != null
          ? CurrencyFormatter.formatCompactInput(existing.currentBalance)
          : '0',
    );
    final stmtCtrl =
        TextEditingController(text: existing?.statementDay?.toString() ?? '');
    final dueCtrl =
        TextEditingController(text: existing?.dueDay?.toString() ?? '');
    final last4Ctrl = TextEditingController(text: existing?.last4 ?? '');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Credit Card' : 'Edit Credit Card'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: bankCtrl,
                decoration: const InputDecoration(
                  labelText: 'Bank Name (e.g., Sampath Bank)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Card Name (e.g., Visa, Mastercard)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: limitCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [NonNegativeDecimalInputFormatter()],
                decoration: const InputDecoration(labelText: 'Credit Limit'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: balCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [NonNegativeDecimalInputFormatter()],
                decoration: const InputDecoration(labelText: 'Current Balance'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: stmtCtrl,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Statement Day'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: dueCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Due Day'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: last4Ctrl,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration:
                    const InputDecoration(labelText: 'Last 4 Digits (optional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final limit = double.tryParse(limitCtrl.text.trim()) ?? 0;
              final bal = double.tryParse(balCtrl.text.trim()) ?? 0;
              final stmt = int.tryParse(stmtCtrl.text.trim());
              final due = int.tryParse(dueCtrl.text.trim());
              if (existing == null) {
                await ref.read(wealthProvider.notifier).addCreditCard(
                      name: nameCtrl.text.trim(),
                      bank: bankCtrl.text.trim(),
                      creditLimit: limit,
                      currentBalance: bal,
                      statementDay: stmt,
                      dueDay: due,
                      last4: last4Ctrl.text.trim(),
                    );
              } else {
                await ref.read(wealthProvider.notifier).updateCreditCard(
                      cardId: existing.id,
                      name: nameCtrl.text.trim(),
                      bank: bankCtrl.text.trim(),
                      creditLimit: limit,
                      currentBalance: bal,
                      statementDay: stmt,
                      dueDay: due,
                      last4: last4Ctrl.text.trim(),
                    );
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    bankCtrl.dispose();
    nameCtrl.dispose();
    limitCtrl.dispose();
    balCtrl.dispose();
    stmtCtrl.dispose();
    dueCtrl.dispose();
    last4Ctrl.dispose();
  }

  Future<void> _showCardTxDialog(
    BuildContext context,
    CreditCardItem card,
    CreditCardTxKind kind,
    CurrencyFormatStyle fmt,
  ) async {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final isSampathClaim = kind == CreditCardTxKind.claim &&
        card.bank.toLowerCase().contains('sampath');

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final parsedAmt = double.tryParse(amtCtrl.text.trim()) ?? 0;
          final autoMin = isSampathClaim ? (parsedAmt * 0.05) : null;

          return AlertDialog(
            title: Text(
              '${kind == CreditCardTxKind.claim ? 'Claim' : 'Pay Card'} • ${card.bank} (${card.name})',
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: amtCtrl,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [NonNegativeDecimalInputFormatter()],
                  decoration: const InputDecoration(labelText: 'Amount'),
                  onChanged: (_) => setModalState(() {}),
                ),
                if (isSampathClaim) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.brandMint.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Minimum Amount (5% Auto)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          CurrencyFormatter.format(autoMin ?? 0, style: fmt),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandDeepGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Note (optional)'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                  if (amt <= 0) return;
                  await ref
                      .read(wealthProvider.notifier)
                      .addCreditCardTransaction(
                        cardId: card.id,
                        kind: kind,
                        amount: amt,
                        note: noteCtrl.text.trim(),
                        minimumAmount: isSampathClaim ? (amt * 0.05) : null,
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(kind == CreditCardTxKind.claim ? 'Claim' : 'Pay'),
              ),
            ],
          );
        },
      ),
    );
    amtCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showLoanFormDialog(
    BuildContext context,
    WealthState wealth,
    CurrencyFormatStyle fmt, {
    LoanItem? existing,
  }) async {
    // Only Fixed Deposit provider banks
    final fdHoldings = wealth.savingsHoldings
        .where((h) => h.holdingType == HoldingType.fixedDeposit)
        .toList();
    final banks = fdHoldings
        .map((h) => h.institution.trim())
        .where((b) => b.isNotEmpty)
        .toSet()
        .toList();

    if (banks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add a Fixed Deposit with at least one deposit first to create a loan.',
          ),
        ),
      );
      return;
    }

    String selectedBank = existing != null && banks.contains(existing.lender)
        ? existing.lender
        : banks.first;

    List<({SavingsHolding holding, FixedDepositEntry deposit})> depositsForBank(
      String bank,
    ) {
      final list = <({SavingsHolding holding, FixedDepositEntry deposit})>[];
      for (final h in fdHoldings) {
        if (h.institution.trim() == bank) {
          for (final d in h.deposits) {
            list.add((holding: h, deposit: d));
          }
        }
      }
      return list;
    }

    var bankDeposits = depositsForBank(selectedBank);
    String? selectedDepositKey =
        bankDeposits.isNotEmpty ? bankDeposits.first.deposit.id : null;

    final principalCtrl = TextEditingController(
      text: existing != null
          ? CurrencyFormatter.formatCompactInput(existing.principalAmount)
          : '',
    );
    final paidCtrl = TextEditingController(
      text: existing != null
          ? CurrencyFormatter.formatCompactInput(existing.paidAmount)
          : '0',
    );
    final rateCtrl = TextEditingController(
      text: existing?.interestRate?.toString() ?? '12',
    );
    final monthsCtrl = TextEditingController(
      text: existing?.dueMonths?.toString() ?? '12',
    );
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          bankDeposits = depositsForBank(selectedBank);
          if (selectedDepositKey != null &&
              !bankDeposits.any((e) => e.deposit.id == selectedDepositKey)) {
            selectedDepositKey =
                bankDeposits.isNotEmpty ? bankDeposits.first.deposit.id : null;
          }
          final matchedDep = selectedDepositKey == null
              ? null
              : bankDeposits
                  .where((e) => e.deposit.id == selectedDepositKey)
                  .firstOrNull;
          final maxLoanAllowed =
              matchedDep != null ? matchedDep.deposit.amount * 0.90 : 0.0;

          final principal = double.tryParse(principalCtrl.text.trim()) ?? 0;
          final rate = double.tryParse(rateCtrl.text.trim()) ?? 0;
          final months = int.tryParse(monthsCtrl.text.trim()) ?? 0;
          final autoEmi = WealthNotifier.calculateMonthlyInstallment(
            principal: principal,
            annualInterestRate: rate,
            dueMonths: months,
          );

          return AlertDialog(
            title: Text(existing == null ? 'Add Loan' : 'Edit Loan'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Bank dropdown (FD provider banks only)
                  DropdownButtonFormField<String>(
                    initialValue: selectedBank,
                    decoration: const InputDecoration(labelText: '1. Bank'),
                    items: banks
                        .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setModalState(() {
                          selectedBank = v;
                          final nextDeps = depositsForBank(v);
                          selectedDepositKey = nextDeps.isNotEmpty
                              ? nextDeps.first.deposit.id
                              : null;
                          errorMsg = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  // 2. Deposit Name dropdown (currently deposited FDs in that bank only)
                  if (bankDeposits.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.warningBgLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'No active deposits in this bank. Add a deposit first under Savings & Investments.',
                        style: TextStyle(fontSize: 12),
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: selectedDepositKey,
                      decoration:
                          const InputDecoration(labelText: '2. Deposit Name'),
                      items: bankDeposits
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.deposit.id,
                              child: Text(
                                '${e.deposit.name} (${CurrencyFormatter.format(e.deposit.amount, style: fmt)})',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setModalState(() {
                        selectedDepositKey = v;
                        errorMsg = null;
                      }),
                    ),
                  if (matchedDep != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Max Loan (90%): ${CurrencyFormatter.format(maxLoanAllowed, style: fmt)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.brandDeepGreen,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: principalCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [NonNegativeDecimalInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Total Loan Amount',
                    ),
                    onChanged: (_) => setModalState(() => errorMsg = null),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: rateCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [NonNegativeDecimalInputFormatter()],
                          decoration:
                              const InputDecoration(labelText: 'Interest (%)'),
                          onChanged: (_) => setModalState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: monthsCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: 'Due Months'),
                          onChanged: (_) => setModalState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: paidCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [NonNegativeDecimalInputFormatter()],
                    decoration:
                        const InputDecoration(labelText: 'Already Paid Amount'),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.brandMint.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Monthly Installment (Auto)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          CurrencyFormatter.format(autoEmi, style: fmt),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandDeepGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorMsg!,
                      style: const TextStyle(
                        color: AppColors.negativeRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: matchedDep == null
                    ? null
                    : () async {
                        if (principal <= 0 || months <= 0) {
                          setModalState(() {
                            errorMsg = 'Enter a valid loan amount and due months.';
                          });
                          return;
                        }
                        if (principal > maxLoanAllowed + 0.01) {
                          setModalState(() {
                            errorMsg =
                                'Loan exceeds 90% limit (${CurrencyFormatter.format(maxLoanAllowed, style: fmt)}).';
                          });
                          return;
                        }
                        final paid = double.tryParse(paidCtrl.text.trim()) ?? 0;
                        final loanName = '${matchedDep.deposit.name} Loan';
                        if (existing == null) {
                          await ref.read(wealthProvider.notifier).addLoan(
                                name: loanName,
                                lender: selectedBank,
                                linkedHoldingId: matchedDep.holding.id,
                                principalAmount: principal,
                                paidAmount: paid,
                                monthlyInstallment: autoEmi,
                                interestRate: rate,
                                dueMonths: months,
                              );
                        } else {
                          await ref.read(wealthProvider.notifier).updateLoan(
                                loanId: existing.id,
                                name: loanName,
                                lender: selectedBank,
                                linkedHoldingId: matchedDep.holding.id,
                                principalAmount: principal,
                                paidAmount: paid,
                                monthlyInstallment: autoEmi,
                                interestRate: rate,
                                dueMonths: months,
                              );
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                child: const Text('Save Loan'),
              ),
            ],
          );
        },
      ),
    );
    principalCtrl.dispose();
    paidCtrl.dispose();
    rateCtrl.dispose();
    monthsCtrl.dispose();
  }
}

class _WealthMetricCard extends StatelessWidget {
  const _WealthMetricCard({
    required this.label,
    required this.value,
    required this.color,
    this.subLabel,
  });

  final String label;
  final String value;
  final Color color;
  final String? subLabel;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.65),
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (subLabel != null)
              Text(
                subLabel!,
                style: Theme.of(context).textTheme.labelSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    );
  }
}

class _BankTransferTile extends StatelessWidget {
  const _BankTransferTile({
    required this.bankName,
    required this.role,
    required this.amount,
    required this.isDone,
    required this.currencyFormat,
    required this.onToggle,
  });

  final String bankName;
  final String role;
  final double amount;
  final bool isDone;
  final CurrencyFormatStyle currencyFormat;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: CheckboxListTile(
        value: isDone,
        onChanged: (_) => onToggle(),
        activeColor: AppColors.brandDeepGreen,
        title: Text(
          bankName,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            decoration: isDone ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(role),
        secondary: Text(
          CurrencyFormatter.format(amount, style: currencyFormat),
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.brandDeepGreen,
          ),
        ),
      ),
    );
  }
}
