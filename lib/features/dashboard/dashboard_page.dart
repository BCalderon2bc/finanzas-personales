import '../../core/design_tokens.dart';
import 'home_quick_actions.dart';
import '../settings/quick_actions_settings_page.dart';
import '../../widgets/responsive_app_bar.dart';
import '../statistics/briefs/home_highlight.dart';
import '../statistics/briefs/financial_brief.dart';
import '../statistics/insights/insight_panels.dart';
import '../statistics/insights/insight_repository.dart';
import '../reliability/money_review_page.dart';
import '../../data/productivity_repository.dart' show refreshMenuPreferences;
import '../tools/tools_repository.dart' show refreshPendingMenu;
import '../../services/web_push/web_push_service.dart';
import '../notifications/push_inbox_page.dart';
import '../notifications/web_push_settings_page.dart';
import 'dashboard_visual_panels.dart';
import '../productivity/personal_home.dart';
import 'package:flutter/material.dart';

import '../../core/app_theme.dart'
    show
        appBorder,
        appMuted,
        appPrimaryDeep,
        appSurfaceMuted,
        appSurfaceSubtle,
        appText,
        primaryColor;
import '../../core/supabase_client.dart';
import '../../data/exchange_rate.dart';
import '../../data/financial_settings_repository.dart';
import '../../utils/money.dart';
import '../../widgets/adaptive_layout.dart';
import '../../widgets/category_style.dart';
import '../../widgets/mobile_navigation.dart';
import '../accounts/accounts_page.dart';
import '../auth/change_name_page.dart' show fetchProfileName;
import '../budgets/budgets_page.dart';
import '../categories/categories_page.dart';
import '../credit_cards/card_payment_sheet_page.dart';
import '../credit_cards/credit_card_movements_page.dart';
import '../credit_cards/credit_card_statements_page.dart';
import '../credit_cards/credit_cards_page.dart';
import '../debts/debt_installments_page.dart';
import '../debts/debt_payments_page.dart';
import '../debts/debts_page.dart';
import '../help/app_help.dart';
import '../person_accounts/person_accounts_page.dart';
import '../receivable_loans/receivable_loans_dashboard.dart';
import '../receivable_loans/receivable_loans_page.dart';
import '../reports/export_reports_page.dart';
import '../reports/monthly_expenses_page.dart';
import '../settings/settings_page.dart';
import '../transactions/transactions_page.dart';
import 'dashboard_components.dart';
import 'dashboard_conversion.dart';
import 'dashboard_financial_health.dart';
import 'dashboard_header.dart';
import 'dashboard_navigation.dart';
import 'upcoming_payments_panel.dart';

typedef _JsonMap = Map<String, dynamic>;

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, this.initialCurrency = 'NIO'});
  final String initialCurrency;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final insightRepository = InsightRepository();
  DashboardOverview? data;
  DashboardPeriod period = DashboardPeriod.forMonth(DateTime.now());
  String currency = 'NIO';
  FinancialSettings? financialSettings;
  String? settingsError;
  String? error;
  bool loading = true;
  bool signingOut = false;
  String? activeName;
  int profileRequestId = 0;
  int requestId = 0;

  final scrollController = ScrollController();
  bool showBackToTop = false;

  @override
  void initState() {
    super.initState();
    currency = widget.initialCurrency == 'USD' ? 'USD' : 'NIO';
    scrollController.addListener(updateScrollButton);
    loadData();
    loadProfileName();
    WebPushService.instance.pending.addListener(handlePush);
    handlePush();
  }

  @override
  void dispose() {
    WebPushService.instance.pending.removeListener(handlePush);
    scrollController.removeListener(updateScrollButton);
    scrollController.dispose();
    insightRepository.dispose();
    super.dispose();
  }

  void handlePush() {
    if (!mounted || loading || WebPushService.instance.pending.value == null)
      return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || loading) return;
      final tap = WebPushService.instance.pending.value;
      if (tap == null) return;
      WebPushService.instance.pending.value = null;
      if (tap['owner_id'] != supabase.auth.currentUser?.id) return;
      pushPage(
        tap['kind'] == 'test'
            ? const WebPushSettingsPage()
            : const PushInboxPage(),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> loadData() async {
    if (!mounted) {
      return;
    }

    final request = ++requestId;
    final selectedPeriod = period;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final userId = supabase.auth.currentUser?.id;
      final results = await Future.wait<Object?>([
        loadDashboardOverview(selectedPeriod.start, until: selectedPeriod.end),
        readSettings(),
      ]);
      final result = results[0] as DashboardOverview;
      final settingsResult = results[1] as (FinancialSettings?, String?);
      if (supabase.auth.currentUser?.id != userId) {
        return;
      }

      if (!mounted || request != requestId) {
        return;
      }

      setState(() {
        data = result;
        financialSettings = settingsResult.$1;
        settingsError = settingsResult.$2;
        loading = false;
      });
      handlePush();
    } catch (e) {
      if (mounted && request == requestId) {
        setState(() {
          error = e.toString();
          loading = false;
        });
      }
    }
  }

  Future<(FinancialSettings?, String?)> readSettings() async {
    try {
      return (await loadFinancialSettings(), null);
    } catch (e) {
      return (null, '$e');
    }
  }

  Future<void> openSettings() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const SettingsPage()),
    );
    if (mounted) await Future.wait([loadData(), loadProfileName()]);
  }

  Future<void> chooseDate(bool from) async {
    if (loading) return;
    final selected = await showDatePicker(
      context: context,
      helpText: from ? 'Desde' : 'Hasta',
      initialDate: from ? period.start : period.end,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (selected == null || !mounted) return;
    setState(() {
      period = from
          ? DashboardPeriod(
              selected,
              selected.isAfter(period.end) ? selected : period.end,
            )
          : DashboardPeriod(
              selected.isBefore(period.start) ? selected : period.start,
              selected,
            );
    });
    await loadData();
  }

  Future<void> pushPage(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );

    if (mounted) {
      await loadData();
    }
  }

  Future<void> openReceivableLoans() => pushPage(const ReceivableLoansPage());

  Future<void> openTarget(DashboardTarget target) {
    final Widget page = switch (target) {
      DashboardTarget.accounts => const AccountsPage(),
      DashboardTarget.transactions => const TransactionsPage(),
      DashboardTarget.categories => const CategoriesPage(),
      DashboardTarget.budgets => const BudgetsPage(),
      DashboardTarget.debts => const DebtsPage(),
      DashboardTarget.cards => const CreditCardsPage(),
      DashboardTarget.reports => const MonthlyExpensesPage(),
    };

    return pushPage(page);
  }

  Future<void> openFloatingHold({String? cardId, String? holdId}) {
    return pushPage(
      CreditCardsPage(
        initialCardId: cardId,
        initialShowPending: true,
        highlightedHoldId: holdId,
      ),
    );
  }

  Future<void> openEvent(DashboardEvent event) {
    if (event.entityId != null && event.target == DashboardTarget.cards) {
      return pushPage(CreditCardMovementsPage(cardId: event.entityId!));
    }

    if (event.entityId != null && event.target == DashboardTarget.debts) {
      return pushPage(DebtPaymentsPage(debtId: event.entityId!));
    }

    return openTarget(event.target);
  }

  Future<void> logout() async {
    if (signingOut) return;
    setState(() => signingOut = true);
    try {
      try {
        await WebPushService.instance.detach();
      } catch (_) {}
      await supabase.auth.signOut();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo cerrar sesión: $e')));
      }
    } finally {
      if (mounted) setState(() => signingOut = false);
    }
  }

  Future<void> loadProfileName() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;
    final request = ++profileRequestId;
    try {
      final name = await fetchProfileName(userId);
      if (mounted &&
          request == profileRequestId &&
          supabase.auth.currentUser?.id == userId &&
          activeName != name) {
        setState(() => activeName = name);
      }
    } catch (_) {
      // El correo sigue identificando la cuenta si el perfil no está disponible.
    }
  }

  void updateScrollButton() {
    if (!mounted || scrollController.positions.length != 1) {
      return;
    }

    final visible = scrollController.offset > 500;

    if (visible != showBackToTop) {
      setState(() => showBackToTop = visible);
    }
  }

  void backToTop() {
    if (scrollController.positions.length != 1) {
      return;
    }

    scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = data;
    final rate = financialSettings?.rate;
    final presented = current == null || rate == null
        ? current
        : convertDashboard(current, currency, rate);

    final email = supabase.auth.currentUser?.email?.trim();
    final activeEmail = email == null || email.isEmpty
        ? 'Correo no disponible'
        : email;
    final gutter = pageGutter(context);
    final compact = compactLayout(context);
    return GuideScope(
      topic: 'dashboard',
      ready: !loading && error == null,
      welcome: true,
      scrollController: scrollController,
      child: Scaffold(
        key: dashboardScaffoldKey,
        bottomNavigationBar: compact
            ? MobileNavigation(index: 0, onReturn: loadData)
            : null,
        onDrawerChanged: (open) {
          if (open) {
            loadProfileName();
            refreshPendingMenu();
            refreshMenuPreferences();
          }
        },
        drawer: DashboardNavigation(
          activeEmail: activeEmail,
          onReturn: loadData,
          activeName: activeName,
          onOpen: openTarget,
          onSettings: openSettings,
          onExport: () => pushPage(const ExportReportsPage()),
          onPersonAccounts: () => pushPage(const PersonAccountsPage()),
          onOpenReceivables: () {
            openReceivableLoans();
          },
        ),
        appBar: responsiveAppBar(
          context,
          leading: GuideAnchor(
            id: 'menu',
            child: Builder(
              builder: (ctx) => IconButton(
                tooltip: 'Abrir menú',
                onPressed: () => Scaffold.of(ctx).openDrawer(),
                icon: const Icon(Icons.menu),
              ),
            ),
          ),
          title: GuideAnchor(id: 'title', child: const Text('Mi Billete')),
          actions: [
            const AppHelpButton(topic: 'dashboard'),
            IconButton(
              tooltip: 'Cerrar sesión',
              onPressed: signingOut ? null : logout,
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
        ),
        floatingActionButton: showBackToTop && !compact
            ? FloatingActionButton.small(
                tooltip: 'Volver arriba',
                onPressed: backToTop,
                child: const Icon(Icons.keyboard_arrow_up_rounded),
              )
            : null,
        body: SafeArea(
          top: false,
          child: RefreshIndicator(
            onRefresh: loadData,
            child: SingleChildScrollView(
              controller: scrollController,
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                gutter,
                AppSpace.md,
                gutter,
                compact ? AppSpace.lg : 80,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: widePageMaxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GuideAnchor(
                        id: 'period',
                        child: DashboardHeader(
                          period: period,
                          currency: currency,
                          loading: loading,
                          onFrom: () => chooseDate(true),
                          onUntil: () => chooseDate(false),
                          onCurrent: () {
                            final now = DateTime.now();
                            setState(
                              () => period = DashboardPeriod.forMonth(now),
                            );
                            loadData();
                          },
                          onCurrencyChanged: (value) =>
                              setState(() => currency = value),
                        ),
                      ),
                      if (loading)
                        const Padding(
                          padding: EdgeInsets.all(AppSpace.xl),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (error != null)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpace.lg),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  size: 38,
                                ),
                                const SizedBox(height: AppSpace.md),
                                const Text('No pudimos cargar el resumen.'),
                                const SizedBox(height: AppSpace.sm),
                                SelectableText(error!),
                                TextButton(
                                  onPressed: loadData,
                                  child: const Text('Reintentar'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (!loading &&
                          error == null &&
                          current != null &&
                          presented != null)
                        PersonalHome(
                          quickActions: (prefs) => GuideAnchor(
                            id: 'quick_actions',
                            child: HomeQuickActions(
                              preferences: prefs,
                              onOpen: pushPage,
                              onCustomize: () =>
                                  pushPage(const QuickActionsSettingsPage()),
                            ),
                          ),
                          refreshToken: current.loadedAt,
                          sections: {
                            for (final kind in [
                              'priority',
                              'purchases',
                              'incoming',
                              'fixed',
                              'attention',
                            ])
                              'highlight_$kind': () => HomeHighlight(
                                kind: kind,
                                repository: insightRepository,
                                revision: current.loadedAt,
                              ),
                            for (final kind in [
                              'until_income',
                              'changes',
                              'review',
                            ])
                              'brief_$kind': () => FinancialBrief(
                                kind: kind,
                                repository: insightRepository,
                                revision: current.loadedAt,
                                initialCurrency: 'USD',
                              ),
                            for (final kind in [
                              'comparison',
                              'wealth',
                              'calendar',
                            ])
                              'insight_$kind': () => InsightPanel(
                                kind: kind,
                                repository: insightRepository,
                                revision: current.loadedAt,
                                initialCurrency: 'USD',
                                initialMonth: current.period.start,
                              ),
                            'metrics': () => Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const _DashboardSectionHeading(
                                  title: 'Resumen general',
                                  subtitle:
                                      'Los análisis del período usan las fechas de arriba. Los saldos muestran la situación actual.',
                                ),
                                const SizedBox(height: AppSpace.md),
                                GuideAnchor(
                                  id: 'metrics',
                                  child: DashboardMetrics(
                                    data: presented,
                                    currency: currency,
                                    exchangeRate: rate,
                                    onEvent: openEvent,
                                  ),
                                ),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: () => pushPage(
                                      MoneyReviewPage(
                                        initialMonth: current.period.start,
                                      ),
                                    ),
                                    icon: const Icon(Icons.fact_check_outlined),
                                    label: const Text(
                                      'Cómo se calculan estas cifras',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            'financial_status': () => GuideAnchor(
                              id: 'financial_status',
                              child: DashboardFinancialHealth(
                                data: presented,
                                currency: currency,
                                onEvent: openEvent,
                                showCharts: false,
                              ),
                            ),
                            'health': () => DashboardFinancialHealth(
                              showSummary: false,
                              data: presented,
                              currency: currency,
                              onEvent: openEvent,
                              trailingChart: CreditCardSpendingChart(
                                spending: current.cardSpending,
                                currency: currency,
                                exchangeRate: rate,
                                movements: current.creditCardTransactions,
                                cards: current.creditCards,
                                period: current.period,
                                onEvent: openEvent,
                              ),
                            ),
                            'panels': () => DashboardPanels(
                              data: presented,
                              currency: currency,
                              onOpen: openTarget,
                              onEvent: openEvent,
                              receivablesPanel: ReceivableLoansDashboard(
                                refreshToken: current.loadedAt,
                                displayCurrency: rate == null ? null : currency,
                                exchangeRate: rate,
                                onChanged: loadData,
                              ),
                            ),
                            'extras': () => _DashboardScrollFeedExtras(
                              current: current,
                              presented: presented,
                              currency: currency,
                              exchangeRate: rate,
                              refreshToken: current.loadedAt,
                              onOpenTarget: openTarget,
                              onOpenFloating: openFloatingHold,
                            ),
                            'weekly': () => GuideAnchor(
                              id: 'weekly',
                              child: WeeklyAccountsPanel(
                                data: current,
                                currency: currency,
                              ),
                            ),
                            'payments': () => GuideAnchor(
                              id: 'payments',
                              child: WeeklyAccountsPanel(
                                data: current,
                                currency: currency,
                                paymentsOnly: true,
                              ),
                            ),
                            'cards': () => GuideAnchor(
                              id: 'cards',
                              child: CardComparisonPanel(
                                data: current,
                                onOpen: () => openTarget(DashboardTarget.cards),
                              ),
                            ),
                            'upcoming': () => Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        pushPage(const CardPaymentSheetPage()),
                                    icon: const Icon(
                                      Icons.table_chart_outlined,
                                    ),
                                    label: const Text(
                                      'Hoja de pagos de tarjetas',
                                    ),
                                  ),
                                ),
                                GuideAnchor(
                                  id: 'upcoming',
                                  child: UpcomingPaymentsPanel(
                                    refreshToken: current.loadedAt,
                                    onInstallments: (debt) => pushPage(
                                      DebtInstallmentsPage(debt: debt),
                                    ),
                                    onCard: (card) => pushPage(
                                      CreditCardStatementsPage(card: card),
                                    ),
                                    onDebt: (debt) => pushPage(
                                      DebtsPage(
                                        initialSearch:
                                            debt['description']?.toString() ??
                                            '',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardScrollFeedExtras extends StatefulWidget {
  const _DashboardScrollFeedExtras({
    required this.current,
    required this.presented,
    required this.currency,
    this.exchangeRate,
    required this.refreshToken,
    required this.onOpenTarget,
    required this.onOpenFloating,
  });

  final DashboardOverview current;
  final DashboardOverview presented;
  final String currency;
  final ExchangeRate? exchangeRate;
  final DateTime refreshToken;
  final ValueChanged<DashboardTarget> onOpenTarget;
  final void Function({String? cardId, String? holdId}) onOpenFloating;

  @override
  State<_DashboardScrollFeedExtras> createState() =>
      _DashboardScrollFeedExtrasState();
}

class _DashboardScrollFeedExtrasState
    extends State<_DashboardScrollFeedExtras> {
  List<_JsonMap> activeHolds = [];
  bool loadingHolds = true;
  String? holdsError;

  @override
  void initState() {
    super.initState();
    _loadHolds();
  }

  @override
  void didUpdateWidget(covariant _DashboardScrollFeedExtras oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _loadHolds();
    }
  }

  int _parseAmountToScaledUnits(Object? raw) {
    if (raw == null) return 0;
    try {
      return moneyCents(raw);
    } catch (_) {
      return 0;
    }
  }

  String _formatHoldAmount(int scaledUnits, String curr) {
    return dashboardMoney(scaledUnits, curr);
  }

  String _moneyCeil2Decimals(int cents, String curr) {
    return dashboardMoney(cents.ceil(), curr);
  }

  int _convertToTargetCents(
    int cents,
    String fromCurrency,
    String targetCurrency,
  ) {
    return _convertCentsCeil(
      cents,
      fromCurrency: fromCurrency,
      toCurrency: targetCurrency,
      rate: widget.exchangeRate,
    );
  }

  Future<void> _loadHolds() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) {
      if (mounted) setState(() => loadingHolds = false);
      return;
    }

    if (mounted) {
      setState(() {
        loadingHolds = true;
        holdsError = null;
      });
    }

    try {
      final rows = <_JsonMap>[];
      for (var offset = 0; ; offset += 500) {
        final page = await supabase
            .from('credit_card_holds')
            .select(
              'id, credit_card_id, amount, currency, description, hold_date, status',
            )
            .eq('user_id', uid)
            .eq('status', 'active')
            .order('hold_date', ascending: false)
            .range(offset, offset + 499);
        rows.addAll(List<_JsonMap>.from(page));
        if (page.length < 500) break;
      }
      if (!mounted) return;
      setState(() {
        activeHolds = rows;
        loadingHolds = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          loadingHolds = false;
          holdsError = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.presented.currencies[widget.currency]!;
    final nioSummary = widget.current.currencies['NIO'];
    final usdSummary = widget.current.currencies['USD'];

    final start = DateTime(
      widget.presented.period.start.year,
      widget.presented.period.start.month,
      widget.presented.period.start.day,
    );
    final end = DateTime(
      widget.presented.period.end.year,
      widget.presented.period.end.month,
      widget.presented.period.end.day,
    );
    final nowRaw = DateTime.now();
    final today = DateTime(nowRaw.year, nowRaw.month, nowRaw.day);

    final totalDays = (end.difference(start).inDays + 1).clamp(1, 3660);
    final elapsedDays = today.isBefore(start)
        ? 1
        : today.isAfter(end)
        ? totalDays
        : (today.difference(start).inDays + 1).clamp(1, totalDays);
    final remainingDays = today.isAfter(end)
        ? 0
        : today.isBefore(start)
        ? totalDays
        : end.difference(today).inDays;

    final dailyExpenseCents = (c.expense / elapsedDays).ceil();
    final expenseDelta = c.expense - c.previousExpense;

    var holdsNioScaled = 0;
    var holdsUsdScaled = 0;
    for (final h in activeHolds) {
      final curr = '${h['currency'] ?? 'NIO'}'.trim().toUpperCase();
      final scaled = _parseAmountToScaledUnits(h['amount']);
      if (curr == 'USD') {
        holdsUsdScaled += scaled;
      } else {
        holdsNioScaled += scaled;
      }
    }

    final attentionBudgets =
        widget.presented.budgets.where((b) {
          if (b['currency'] != widget.currency) return false;
          final spent = b['spent_cents'] as int;
          final limit = b['limit_cents'] as int;
          if (limit <= 0) return spent > 0;
          return spent > limit || (spent / limit) >= 0.8;
        }).toList()..sort((a, b) {
          final la = (a['limit_cents'] as int) > 0
              ? a['limit_cents'] as int
              : 1;
          final lb = (b['limit_cents'] as int) > 0
              ? b['limit_cents'] as int
              : 1;
          return ((b['spent_cents'] as int) / lb).compareTo(
            (a['spent_cents'] as int) / la,
          );
        });

    var periodDebtPaymentsCents = 0;
    for (final p in widget.current.debtPayments) {
      if (p['is_voided'] == true) continue;
      final rawDate = DateTime.tryParse('${p['payment_date']}')?.toLocal();
      if (rawDate == null || !widget.presented.period.contains(rawDate)) {
        continue;
      }
      final pCurr = '${p['currency'] ?? widget.currency}';
      final rawAmount = p['amount'] != null
          ? moneyCents(p['amount'])
          : debtPaymentTotalCents(p); // fee_amount ya incluye el seguro.

      periodDebtPaymentsCents += _convertToTargetCents(
        rawAmount,
        pCurr,
        widget.currency,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdaptiveColumns(
          minColumnWidth: 340,
          maxColumns: 2,
          spacing: AppSpace.md,
          children: [
            _FeedCard(
              title: 'Radar de flotantes en tarjetas',
              icon: Icons.pending_actions_rounded,
              actionLabel: 'Ir a tarjetas',
              onAction: () => widget.onOpenTarget(DashboardTarget.cards),
              child: loadingHolds
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                      child: LinearProgressIndicator(),
                    )
                  : holdsError != null
                  ? Text(
                      'No se pudieron cargar los flotantes.',
                      style: TextStyle(color: appMuted, fontSize: AppType.body),
                    )
                  : activeHolds.isEmpty
                  ? Text(
                      'No tienes compras flotantes activas reteniendo disponible.',
                      style: TextStyle(color: appMuted, fontSize: AppType.body),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _StatRowGrid(
                          boxes: [
                            _MiniStatBox(
                              label: 'Flotantes activos',
                              value: '${activeHolds.length}',
                              accent: primaryColor,
                            ),
                            if (holdsNioScaled > 0)
                              _MiniStatBox(
                                label: 'Retenido C\$',
                                value: _formatHoldAmount(holdsNioScaled, 'NIO'),
                                accent: appPrimaryDeep,
                              ),
                            if (holdsUsdScaled > 0)
                              _MiniStatBox(
                                label: 'Retenido US\$',
                                value: _formatHoldAmount(holdsUsdScaled, 'USD'),
                                accent: appPrimaryDeep,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.md),
                        for (final h in activeHolds.take(3))
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpace.sm),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => widget.onOpenFloating(
                                cardId: h['credit_card_id']?.toString(),
                                holdId: h['id']?.toString(),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpace.sm,
                                  horizontal: AppSpace.sm,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${h['description'] ?? 'Compra en proceso'}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: AppType.body,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpace.sm),
                                    Text(
                                      _formatHoldAmount(
                                        _parseAmountToScaledUnits(h['amount']),
                                        '${h['currency'] ?? 'NIO'}',
                                      ),
                                      style: const TextStyle(
                                        fontSize: AppType.body,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpace.micro),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: appMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            _FeedCard(
              title: 'Ritmo de gasto del período',
              icon: Icons.speed_rounded,
              actionLabel: 'Ver reporte',
              onAction: () => widget.onOpenTarget(DashboardTarget.reports),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StatRowGrid(
                    boxes: [
                      _MiniStatBox(
                        label: 'Promedio diario',
                        value: _moneyCeil2Decimals(
                          dailyExpenseCents,
                          widget.currency,
                        ),
                        accent: primaryColor,
                      ),
                      _MiniStatBox(
                        label: 'Avance del rango',
                        value: '$elapsedDays de $totalDays días',
                        accent: appText,
                      ),
                      _MiniStatBox(
                        label: 'Días restantes',
                        value: '$remainingDays',
                        accent: remainingDays <= 5
                            ? const Color(0xFF946200)
                            : const Color(0xFF397455),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    expenseDelta == 0
                        ? 'Mismo nivel de gasto que el período anterior.'
                        : expenseDelta < 0
                        ? 'Vas ${_moneyCeil2Decimals(expenseDelta.abs(), widget.currency)} por debajo del período anterior.'
                        : 'Vas ${_moneyCeil2Decimals(expenseDelta, widget.currency)} por encima del período anterior.',
                    style: TextStyle(
                      color: expenseDelta <= 0
                          ? const Color(0xFF397455)
                          : const Color(0xFFB13D32),
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        AdaptiveColumns(
          minColumnWidth: 340,
          maxColumns: 2,
          spacing: AppSpace.md,
          children: [
            _FeedCard(
              title: 'Liquidez y saldos NIO / USD',
              icon: Icons.account_balance_wallet_outlined,
              actionLabel: 'Ver cuentas',
              onAction: () => widget.onOpenTarget(DashboardTarget.accounts),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StatRowGrid(
                    boxes: [
                      _MiniStatBox(
                        label: 'Saldo en C\$',
                        value: _moneyCeil2Decimals(
                          nioSummary?.cash ?? 0,
                          'NIO',
                        ),
                        accent: const Color(0xFF397455),
                      ),
                      _MiniStatBox(
                        label: 'Saldo en US\$',
                        value: _moneyCeil2Decimals(
                          usdSummary?.cash ?? 0,
                          'USD',
                        ),
                        accent: primaryColor,
                      ),
                      _MiniStatBox(
                        label: 'Cuentas activas',
                        value: '${c.activeAccounts}',
                        accent: appText,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    c.overdue > 0 || c.dueToday > 0
                        ? 'Compromisos hoy/vencidos (${widget.currency}): ${_moneyCeil2Decimals(c.overdue + c.dueToday, widget.currency)}'
                        : 'Sin vencimientos críticos hoy en ${widget.currency}.',
                    style: TextStyle(
                      color: c.overdue > 0 || c.dueToday > 0
                          ? const Color(0xFFB13D32)
                          : appMuted,
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            _FeedCard(
              title: 'Tarjetas, deudas y abonos',
              icon: Icons.credit_score_rounded,
              actionLabel: 'Ver deudas',
              onAction: () => widget.onOpenTarget(DashboardTarget.debts),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StatRowGrid(
                    boxes: [
                      _MiniStatBox(
                        label: 'Disponible tarjetas',
                        value: c.cardKnown
                            ? _moneyCeil2Decimals(
                                c.cardAvailable ?? 0,
                                widget.currency,
                              )
                            : 'Revisar',
                        accent: primaryColor,
                      ),
                      _MiniStatBox(
                        label: 'Deuda tarjetas',
                        value: c.cardKnown
                            ? _moneyCeil2Decimals(c.cardDebt, widget.currency)
                            : 'Revisar',
                        accent: const Color(0xFFB13D32),
                      ),
                      _MiniStatBox(
                        label: 'Abonos período',
                        value: _moneyCeil2Decimals(
                          periodDebtPaymentsCents,
                          widget.currency,
                        ),
                        accent: const Color(0xFF397455),
                      ),
                    ],
                  ),
                  if (c.cardKnown && c.cardCredit > 0) ...[
                    const SizedBox(height: AppSpace.md),
                    Text(
                      'Saldo a favor en tarjetas: ${_moneyCeil2Decimals(c.cardCredit, widget.currency)}',
                      style: const TextStyle(
                        color: Color(0xFF397455),
                        fontSize: AppType.body,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (attentionBudgets.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          _FeedCard(
            title: 'Presupuestos que requieren atención',
            icon: Icons.warning_amber_rounded,
            actionLabel: 'Presupuestos',
            onAction: () => widget.onOpenTarget(DashboardTarget.budgets),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final b in attentionBudgets.take(3)) ...[
                  Builder(
                    builder: (context) {
                      final spent = b['spent_cents'] as int;
                      final limit = b['limit_cents'] as int;
                      final exceeded = spent > limit;
                      final ratio = limit > 0 ? spent / limit : 1.0;
                      final barColor = exceeded
                          ? const Color(0xFFB13D32)
                          : const Color(0xFF946200);
                      final style = widget
                          .presented
                          .categoryStyles['${b['category_id']}'];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  categoryIcon(style?['icon']),
                                  size: 20,
                                  color: barColor,
                                ),
                                const SizedBox(width: AppSpace.sm),
                                Expanded(
                                  child: Text(
                                    '${b['name']}',
                                    style: const TextStyle(
                                      fontSize: AppType.body,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${_moneyCeil2Decimals(spent, widget.currency)} / ${_moneyCeil2Decimals(limit, widget.currency)}',
                                  style: TextStyle(
                                    color: barColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: AppType.caption,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpace.sm),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: ratio.clamp(0.0, 1.0).toDouble(),
                                minHeight: 8,
                                color: barColor,
                                backgroundColor: appSurfaceMuted,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  int _convertCentsCeil(
    int cents, {
    required String fromCurrency,
    required String toCurrency,
    ExchangeRate? rate,
  }) {
    final from = fromCurrency.trim().toUpperCase();
    final to = toCurrency.trim().toUpperCase();
    if (from.isEmpty || from == to || rate == null) {
      return cents.ceil();
    }
    return rate.convert(cents, from, to).ceil();
  }
}

class _StatRowGrid extends StatelessWidget {
  const _StatRowGrid({required this.boxes});

  final List<Widget> boxes;

  @override
  Widget build(BuildContext context) {
    if (boxes.isEmpty) return const SizedBox.shrink();
    return AdaptiveColumns(
      minColumnWidth: 145,
      maxColumns: boxes.length,
      spacing: AppSpace.md,
      children: boxes,
    );
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({
    required this.title,
    required this.icon,
    required this.actionLabel,
    required this.onAction,
    required this.child,
  });

  final String title;
  final IconData icon;
  final String actionLabel;
  final VoidCallback onAction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: appBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpace.sm),
                  decoration: BoxDecoration(
                    color: appSurfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: primaryColor, size: 22),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onAction,
                  child: Text(
                    actionLabel,
                    style: const TextStyle(
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Divider(height: 24, color: appBorder),
            child,
          ],
        ),
      ),
    );
  }
}

class _MiniStatBox extends StatelessWidget {
  const _MiniStatBox({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.md,
      ),
      decoration: BoxDecoration(
        color: appSurfaceSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: appBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: appMuted,
              fontSize: AppType.caption,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: AppSpace.micro),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w800,
                fontSize: AppType.section,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardSectionHeading extends StatelessWidget {
  const _DashboardSectionHeading({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: AppSpace.sm),
      Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
    ],
  );
}
