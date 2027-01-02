import '../../core/design_tokens.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../reliability/money_review_page.dart';
import '../reliability/audit_page.dart';
import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../widgets/app_version_footer.dart';
import '../tools/tools_page.dart' show ToolCollectionPage;
import '../tools/tools_repository.dart'
    show pendingMenuChanges, pendingMovementCount;
import '../tools/import_page.dart';
import '../tools/queue_page.dart';
import '../tools/networth_page.dart';
import '../planning/planning_page.dart';
import '../planning/movement_review_page.dart';
import '../notes/notes_page.dart';
import '../statistics/statistics_page.dart';
import '../recurring_expenses/recurring_expenses_page.dart';
import '../transactions/transactions_page.dart';
import '../settings/settings_page.dart';
import '../human_resources/hr_page.dart';
import 'dashboard_overview.dart';
import 'menu_structure.dart';

class DashboardNavigation extends StatefulWidget {
  const DashboardNavigation({
    super.key,
    required this.onOpen,
    required this.activeEmail,
    this.activeName,
    this.onOpenReceivables,
    this.onSettings,
    this.onExport,
    this.onPersonAccounts,
    this.onReturn,
  });
  final ValueChanged<DashboardTarget> onOpen;
  final String activeEmail;
  final String? activeName;
  final VoidCallback? onOpenReceivables, onSettings, onExport, onPersonAccounts;
  final VoidCallback? onReturn;
  @override
  State<DashboardNavigation> createState() => _DashboardNavigationState();
}

class _DashboardNavigationState extends State<DashboardNavigation>
    with WidgetsBindingObserver {
  final controllers = {
    for (final g in mainMenuGroups) g.id: ExpansibleController(),
  };
  Set<String> hiddenModules = {};
  int? pending;
  int request = 0, modulesRequest = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    pendingMenuChanges.addListener(loadPending);
    loadPending();
    loadModules();
    menuPreferencesChanges.addListener(loadModules);
  }

  Future<void> loadModules() async {
    final token = ++modulesRequest;
    final uid = supabase.auth.currentUser?.id;
    try {
      final p = await loadPersonalPreferences();
      if (mounted &&
          token == modulesRequest &&
          supabase.auth.currentUser?.id == uid)
        setState(
          () => hiddenModules = {
            for (final x in p['menu_hidden'] as List? ?? []) '$x',
          },
        );
    } catch (_) {
      if (mounted &&
          token == modulesRequest &&
          supabase.auth.currentUser?.id == uid)
        setState(() => hiddenModules = {});
    }
  }

  @override
  void didUpdateWidget(covariant DashboardNavigation old) {
    super.didUpdateWidget(old);
    if (old.activeEmail != widget.activeEmail) {
      hiddenModules = {};
      loadModules();
      pending = null;
      loadPending();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      loadPending();
      loadModules();
    }
  }

  @override
  void dispose() {
    request++;
    modulesRequest++;
    menuPreferencesChanges.removeListener(loadModules);
    WidgetsBinding.instance.removeObserver(this);
    pendingMenuChanges.removeListener(loadPending);
    for (final c in controllers.values) c.dispose();
    super.dispose();
  }

  Future<void> loadPending() async {
    final token = ++request;
    try {
      final n = await pendingMovementCount();
      if (mounted && token == request) setState(() => pending = n);
    } catch (_) {
      if (mounted && token == request) setState(() => pending = null);
    }
  }

  IconData icon(MenuDestination d) => switch (d) {
    MenuDestination.humanResources => Icons.badge_outlined,
    MenuDestination.accounts => Icons.account_balance_outlined,
    MenuDestination.cards => Icons.credit_card_outlined,
    MenuDestination.debts => Icons.money_off_outlined,
    MenuDestination.receivables => Icons.payments_outlined,
    MenuDestination.people => Icons.people_alt_outlined,
    MenuDestination.movements => Icons.swap_horiz,
    MenuDestination.quick => Icons.bolt,
    MenuDestination.bankImport => Icons.upload_file_outlined,
    MenuDestination.review => Icons.fact_check_outlined,
    MenuDestination.pending => Icons.cloud_upload_outlined,
    MenuDestination.cash => Icons.account_balance_wallet_outlined,
    MenuDestination.goals => Icons.flag_outlined,
    MenuDestination.budgets => Icons.savings_outlined,
    MenuDestination.envelopes => Icons.wallet_outlined,
    MenuDestination.recurring => Icons.event_repeat_outlined,
    MenuDestination.statistics => Icons.analytics_outlined,
    MenuDestination.networth => Icons.show_chart,
    MenuDestination.categoryExpenses => Icons.pie_chart_outline,
    MenuDestination.reports => Icons.file_download_outlined,
    MenuDestination.favorites => Icons.bookmark_outline,
    MenuDestination.notes => Icons.note_alt_outlined,
    MenuDestination.categories => Icons.category_outlined,
    MenuDestination.rules => Icons.rule,
    MenuDestination.settings => Icons.settings_outlined,
    MenuDestination.reliability => Icons.fact_check_outlined,
    MenuDestination.audit => Icons.history_outlined,
  };
  void open(MenuDestination d) {
    // Capture the root navigator before closing the drawer; routes inherit the app theme.
    final nav = Navigator.of(context);
    nav.pop();
    switch (d) {
      case MenuDestination.accounts:
        widget.onOpen(DashboardTarget.accounts);
        return;
      case MenuDestination.cards:
        widget.onOpen(DashboardTarget.cards);
        return;
      case MenuDestination.debts:
        widget.onOpen(DashboardTarget.debts);
        return;
      case MenuDestination.receivables:
        widget.onOpenReceivables?.call();
        return;
      case MenuDestination.people:
        widget.onPersonAccounts?.call();
        return;
      case MenuDestination.movements:
        widget.onOpen(DashboardTarget.transactions);
        return;
      case MenuDestination.budgets:
        widget.onOpen(DashboardTarget.budgets);
        return;
      case MenuDestination.categoryExpenses:
        widget.onOpen(DashboardTarget.reports);
        return;
      case MenuDestination.categories:
        widget.onOpen(DashboardTarget.categories);
        return;
      case MenuDestination.reports:
        widget.onExport?.call();
        return;
      case MenuDestination.settings:
        if (widget.onSettings != null) {
          widget.onSettings!();
          return;
        }
        break;
      default:
        break;
    }
    final Widget page = switch (d) {
      MenuDestination.humanResources => const HumanResourcesPage(),
      MenuDestination.quick => const TransactionsPage(initialQuick: true),
      MenuDestination.bankImport => const BankImportPage(),
      MenuDestination.review => const MovementReviewPage(),
      MenuDestination.pending => const PendingQueuePage(),
      MenuDestination.cash => const PlanningPage(),
      MenuDestination.goals => const PlanningPage(goalsOnly: true),
      MenuDestination.envelopes => const ToolCollectionPage(kind: 'envelope'),
      MenuDestination.recurring => const RecurringExpensesPage(),
      MenuDestination.statistics => const StatisticsPage(),
      MenuDestination.networth => const NetworthPage(),
      MenuDestination.favorites => const ToolCollectionPage(kind: 'favorite'),
      MenuDestination.notes => const NotesPage(),
      MenuDestination.rules => const ToolCollectionPage(kind: 'rule'),
      MenuDestination.settings => const SettingsPage(),
      MenuDestination.reliability => const MoneyReviewPage(),
      MenuDestination.audit => const FinancialAuditPage(),
      _ => throw StateError('Destino de menú no disponible.'),
    };
    nav.push<void>(MaterialPageRoute(builder: (_) => page)).then((_) {
      if (mounted) {
        loadPending();
        if (menuRefreshesDashboard.contains(d)) widget.onReturn?.call();
      }
    });
  }

  bool enabled(MenuDestination d) => switch (d) {
    MenuDestination.receivables => widget.onOpenReceivables != null,
    MenuDestination.people => widget.onPersonAccounts != null,
    MenuDestination.reports => widget.onExport != null,
    _ => true,
  };
  Widget menuGroup(MenuGroup group) {
    final destinations = group.destinations
        .where((d) => !hiddenModules.contains(d.name))
        .toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Material(
        color: Colors.white.withValues(alpha: .035),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey('main-menu-v2-${group.id}'),
            controller: controllers[group.id],
            initiallyExpanded: group.id == 'money',
            backgroundColor: Colors.transparent,
            collapsedBackgroundColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            collapsedShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md,
              vertical: AppSpace.micro,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(
              AppSpace.lg,
              0,
              AppSpace.sm,
              AppSpace.sm,
            ),
            iconColor: appNavigationText,
            collapsedIconColor: appNavigationText,
            leading: Icon(
              switch (group.id) {
                'money' => Icons.account_balance_wallet_outlined,
                'movements' => Icons.swap_horiz,
                'planning' => Icons.event_repeat_outlined,
                'analysis' => Icons.analytics_outlined,
                _ => Icons.folder_outlined,
              },
              size: 20,
              color: appNavigationText,
            ),
            title: Text(
              group.title.toUpperCase(),
              style: TextStyle(
                color: appNavigationText,
                fontSize: AppType.caption,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
            subtitle: Text(
              '${destinations.length} opciones',
              style: TextStyle(
                color: appNavigationText.withValues(alpha: .65),
                fontSize: AppType.caption,
              ),
            ),
            onExpansionChanged: (expanded) {
              if (expanded) {
                for (final entry in controllers.entries) {
                  if (entry.key != group.id && entry.value.isExpanded)
                    entry.value.collapse();
                }
              }
            },
            children: [
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: appNavigationText.withValues(alpha: .2),
                      width: 2,
                    ),
                  ),
                ),
                padding: const EdgeInsets.only(left: AppSpace.sm),
                child: Column(
                  children: [
                    for (final destination in destinations)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpace.micro,
                        ),
                        child: ListTile(
                          minTileHeight: 48,
                          minLeadingWidth: 18,
                          horizontalTitleGap: 12,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.md,
                            vertical: AppSpace.micro,
                          ),
                          leading: Icon(
                            icon(destination),
                            size: 19,
                            color: appNavigationText.withValues(alpha: .8),
                          ),
                          title: Text(
                            menuLabels[destination]!,
                            style: TextStyle(
                              fontSize: AppType.caption,
                              fontWeight: FontWeight.w400,
                              height: 1.3,
                              color: appNavigationText.withValues(
                                alpha: enabled(destination) ? 1 : .5,
                              ),
                            ),
                          ),
                          enabled: enabled(destination),
                          onTap: enabled(destination)
                              ? () => open(destination)
                              : null,
                          trailing:
                              destination == MenuDestination.pending &&
                                  pending != null &&
                                  pending! > 0
                              ? Badge(label: Text('$pending'))
                              : Icon(
                                  Icons.chevron_right_rounded,
                                  size: 17,
                                  color: appNavigationText.withValues(
                                    alpha: .55,
                                  ),
                                ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ListTile(
      dense: false,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.micro,
      ),
      leading: const Icon(Icons.account_circle_outlined),
      title: Text(
        widget.activeName?.trim().isNotEmpty == true
            ? widget.activeName!
            : 'Usuario activo',
        style: TextStyle(color: appNavigationText),
      ),
      subtitle: Text(
        widget.activeEmail,
        style: TextStyle(color: appNavigationText),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final list = ListView(
      primary: false,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      children: [
        profile,
        const Divider(),
        for (final g in mainMenuGroups)
          if (g.id == 'settings')
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: ListTile(
                tileColor: Colors.white.withValues(alpha: .035),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: Icon(
                  Icons.settings_outlined,
                  color: appNavigationText,
                ),
                title: Text(
                  'Configuración',
                  style: TextStyle(color: appNavigationText),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: appNavigationText,
                ),
                onTap: () => open(MenuDestination.settings),
              ),
            )
          else if (g.destinations.length == 1 &&
              !hiddenModules.contains(g.destinations.single.name))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: ListTile(
                tileColor: Colors.white.withValues(alpha: .035),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: Icon(
                  icon(g.destinations.single),
                  color: appNavigationText,
                ),
                title: Text(
                  menuLabels[g.destinations.single]!,
                  style: TextStyle(color: appNavigationText),
                ),
                trailing: Icon(Icons.chevron_right, color: appNavigationText),
                onTap: () => open(g.destinations.single),
              ),
            )
          else if (g.destinations.any((d) => !hiddenModules.contains(d.name)))
            menuGroup(g),
      ],
    );
    final drawer = Drawer(
      child: PrimaryScrollController.none(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(child: list),
              const Divider(height: 1),
              const AppVersionFooter(),
            ],
          ),
        ),
      ),
    );
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          onSurface: Colors.white,
          onSurfaceVariant: appNavigationText,
        ),
        textTheme: theme.textTheme.apply(
          bodyColor: appNavigationText,
          displayColor: appNavigationText,
        ),
        listTileTheme: theme.listTileTheme.copyWith(
          iconColor: appNavigationText,
          textColor: appNavigationText,
          tileColor: Colors.transparent,
          selectedColor: Colors.white,
          selectedTileColor: appNavigationSelection,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        expansionTileTheme: ExpansionTileThemeData(
          textColor: Colors.white,
          iconColor: Colors.white,
          collapsedTextColor: appNavigationText,
          collapsedIconColor: appNavigationText,
        ),
        iconTheme: IconThemeData(color: appNavigationText),
      ),
      child: drawer,
    );
  }
}
