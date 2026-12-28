import '../settings/quick_actions_settings_page.dart';
import '../onboarding/initial_setup_page.dart';
import '../attachments/attachments_page.dart';
import '../settings/username_login_page.dart';
import '../settings/appearance_page.dart';
import '../settings/cash_denominations_page.dart';
import '../reliability/money_review_page.dart';
import '../reliability/audit_page.dart';
import '../reliability/menu_preferences_page.dart';
import '../planning/planning_page.dart';
import '../tools/tools_page.dart';
import '../tools/import_page.dart';
import '../tools/queue_page.dart';
import '../tools/backup_page.dart';
import '../tools/networth_page.dart';
import '../credit_cards/card_payment_sheet_page.dart';
import '../notifications/push_inbox_page.dart';
import '../notifications/web_push_settings_page.dart';
import '../productivity/personal_preferences_page.dart';
import '../statistics/statistics_page.dart';
import '../notes/notes_page.dart';
import '../categories/categories_page.dart';
import '../recurring_expenses/recurring_expenses_page.dart';
import 'package:flutter/material.dart';
import '../accounts/accounts_page.dart';
import '../transactions/transactions_page.dart';
import '../credit_cards/credit_cards_page.dart';
import '../person_accounts/person_accounts_page.dart';
import '../reports/export_reports_page.dart';
import '../debts/debts_page.dart';
import '../receivable_loans/receivable_loans_page.dart';
import '../budgets/budgets_page.dart';
import '../settings/settings_page.dart';
import 'interactive_guide.dart';

bool hasGuideDestination(String topic) => const {
  'quick_actions',
  'initial_setup',
  'attachments',
  'username_login',
  'appearance',
  'cash_denominations',
  'money_review',
  'financial_audit',
  'menu_preferences',
  "planning_cash",
  "planning_goals",
  "settings_profile",
  "settings_rate",
  "quick_templates",
  "tools_import",
  "tools_rule",
  "tools_split",
  "tools_backup",
  "tools_networth",
  "tools_asset",
  "tools_envelope",
  "tools_favorite",
  "tools_offline",
  'recurring',
  'categories',
  'notes',
  'statistics',
  'personal_home',
  'notifications',
  'reminders',
  'card_payments',
  'accounts',
  'movements',
  'cards',
  'people',
  'reports',
  'debts',
  'receivables',
  'budgets',
  'settings',
}.contains(topic);
Future<void> openGuideDestination(BuildContext context, String topic) async {
  final Widget page = switch (topic) {
    'quick_actions' => const QuickActionsSettingsPage(),
    'initial_setup' => const InitialSetupPage(),
    'attachments' => const AttachmentsPage(),
    'username_login' => const UsernameLoginPage(),
    'appearance' => const AppearancePage(),
    'cash_denominations' => const CashDenominationsPage(),
    'money_review' => const MoneyReviewPage(),
    'financial_audit' => const FinancialAuditPage(),
    'menu_preferences' => const MenuPreferencesPage(),
    "planning_cash" => const PlanningPage(),
    "planning_goals" => const PlanningPage(goalsOnly: true),
    "settings_profile" => const SettingsPage(profileOnly: true),
    "settings_rate" => const SettingsPage(financeOnly: true),
    "quick_templates" => const TransactionsPage(initialQuick: true),
    "tools_import" => const BankImportPage(),
    "tools_split" => const TransactionsPage(initialSplit: true),
    "tools_backup" => const FinanceBackupPage(),
    "tools_networth" => const NetworthPage(),
    "tools_offline" => const PendingQueuePage(),
    "tools_rule" => const ToolCollectionPage(kind: 'rule'),
    "tools_asset" => const ToolCollectionPage(kind: 'asset'),
    "tools_envelope" => const ToolCollectionPage(kind: 'envelope'),
    "tools_favorite" => const ToolCollectionPage(kind: 'favorite'),
    'recurring' => const RecurringExpensesPage(),
    'categories' => const CategoriesPage(),
    'notes' => const NotesPage(),
    'statistics' => const StatisticsPage(),
    'personal_home' => const PersonalPreferencesPage(),
    'notifications' => const WebPushSettingsPage(),
    'reminders' => const PushInboxPage(),
    'card_payments' => const CardPaymentSheetPage(),
    'accounts' => const AccountsPage(),
    'movements' => const TransactionsPage(),
    'cards' => const CreditCardsPage(),
    'people' => const PersonAccountsPage(),
    'reports' => const ExportReportsPage(),
    'debts' => const DebtsPage(),
    'receivables' => const ReceivableLoansPage(),
    'budgets' => const BudgetsPage(),
    'settings' => const SettingsPage(),
    _ => throw ArgumentError(
      'Abre la pantalla correspondiente antes de iniciar este recorrido.',
    ),
  };
  await Navigator.push<void>(
    context,
    MaterialPageRoute<void>(
      builder: (_) => GuideLaunch(topic: topic, child: page),
    ),
  );
}
