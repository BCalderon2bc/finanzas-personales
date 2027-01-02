import '../../widgets/adaptive_layout.dart';
import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../data/quick_actions_logic.dart';
import '../accounts/accounts_page.dart';
import '../transactions/transactions_page.dart';
import '../budgets/budgets_page.dart';
import '../debts/debts_page.dart';
import '../credit_cards/credit_cards_page.dart';
import '../reports/export_reports_page.dart';
import '../categories/categories_page.dart';
import '../receivable_loans/receivable_loans_page.dart';
import '../person_accounts/person_accounts_page.dart';
import '../planning/planning_page.dart';
import '../recurring_expenses/recurring_expenses_page.dart';
import '../statistics/statistics_page.dart';
import '../notes/notes_page.dart';
import '../tools/tools_page.dart';

IconData quickActionIcon(String id) => switch (id) {
  'accounts' => Icons.account_balance_wallet_outlined,
  'movements' => Icons.swap_horiz,
  'budgets' => Icons.donut_large_outlined,
  'debts' => Icons.payments_outlined,
  'cards' => Icons.credit_card_outlined,
  'reports' => Icons.download_outlined,
  'categories' => Icons.category_outlined,
  'quick' => Icons.bolt_outlined,
  'receivables' => Icons.call_received,
  'people' => Icons.people_outline,
  'planning' => Icons.timeline,
  'goals' => Icons.savings_outlined,
  'recurring' => Icons.event_repeat_outlined,
  'statistics' => Icons.bar_chart,
  'notes' => Icons.note_alt_outlined,
  _ => Icons.wallet_outlined,
};
Widget quickActionPage(String id) => switch (id) {
  'accounts' => const AccountsPage(),
  'movements' => const TransactionsPage(),
  'budgets' => const BudgetsPage(),
  'debts' => const DebtsPage(),
  'cards' => const CreditCardsPage(),
  'reports' => const ExportReportsPage(),
  'categories' => const CategoriesPage(),
  'quick' => const TransactionsPage(initialQuick: true),
  'receivables' => const ReceivableLoansPage(),
  'people' => const PersonAccountsPage(),
  'planning' => const PlanningPage(),
  'goals' => const PlanningPage(goalsOnly: true),
  'recurring' => const RecurringExpensesPage(),
  'statistics' => const StatisticsPage(),
  'notes' => const NotesPage(),
  'envelopes' => const ToolCollectionPage(kind: 'envelope'),
  _ => throw ArgumentError('Acceso no disponible'),
};

class HomeQuickActions extends StatelessWidget {
  const HomeQuickActions({
    super.key,
    required this.preferences,
    required this.onOpen,
    required this.onCustomize,
  });
  final Map<String, dynamic> preferences;
  final Future<void> Function(Widget) onOpen;
  final VoidCallback onCustomize;
  @override
  Widget build(BuildContext context) {
    final actions = visibleQuickActions(preferences);
    if (actions.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.apps_rounded),
                const SizedBox(width: AppSpace.sm),
                const Expanded(
                  child: Text(
                    'Accesos rápidos',
                    style: TextStyle(
                      fontSize: AppType.section,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onCustomize,
                  tooltip: 'Configurar accesos rápidos',
                  icon: const Icon(Icons.tune_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            AdaptiveColumns(
              minColumnWidth: 160,
              maxColumns: compactLayout(context) ? 2 : 6,
              spacing: AppSpace.sm,
              children: [
                for (final id in actions)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 64),
                      padding: const EdgeInsets.all(AppSpace.sm),
                    ),
                    onPressed: () => onOpen(quickActionPage(id)),
                    icon: Icon(quickActionIcon(id), size: 21),
                    label: Text(
                      quickActionLabels[id]!,
                      textAlign: TextAlign.center,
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
