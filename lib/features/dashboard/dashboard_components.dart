import 'dart:async' as dart_async;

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
import '../../data/transaction_repository.dart';
import '../../utils/total_parts.dart';
import '../../widgets/adaptive_layout.dart';
import '../../widgets/category_style.dart';
import '../../widgets/total_details.dart';
import 'dashboard_aggregation.dart';
import 'dashboard_models.dart';
import 'dashboard_overview.dart';

export 'dashboard_models.dart';

typedef _Row = Map<String, dynamic>;

Color get _blue => primaryColor;
const _green = Color(0xFF397455);
const _red = Color(0xFFB13D32);
Color get _muted => appMuted;
Color get _border => appBorder;

double? _parsePositiveRate(dynamic raw) {
  if (raw == null) return null;
  final val = switch (raw) {
    num n => n.toDouble(),
    String s => double.tryParse(s.replaceAll(',', '.').trim()),
    _ => null,
  };
  if (val == null || !val.isFinite || val <= 0) return null;
  return val;
}

int _convertCentsWithRate(
    int cents, {
      required String fromCurrency,
      required String toCurrency,
      ExchangeRate? appRate,
      double? movementRate,
    }) {
  final from = fromCurrency.trim().toUpperCase();
  final to = toCurrency.trim().toUpperCase();
  if (from.isEmpty || from == to) {
    return cents.ceil();
  }

  if (appRate != null) {
    return appRate.convert(cents, from, to).ceil();
  }

  final fallbackRate = _parsePositiveRate(movementRate);
  if (fallbackRate == null) {
    return cents.ceil();
  }

  if (from == 'USD' && to == 'NIO') {
    return (cents * fallbackRate).ceil();
  }
  if (from == 'NIO' && to == 'USD') {
    return (cents / fallbackRate).ceil();
  }
  return cents.ceil();
}

String _formatMoneyCeil2(int cents, String curr) {
  return dashboardMoney(cents.ceil(), curr);
}

class DashboardMetrics extends StatelessWidget {
  const DashboardMetrics({
    super.key,
    required this.data,
    required this.currency,
    this.exchangeRate,
    this.onEvent,
    this.onOpenAccounts,
  });

  final DashboardOverview data;
  final String currency;
  final ExchangeRate? exchangeRate;
  final ValueChanged<DashboardEvent>? onEvent;
  final VoidCallback? onOpenAccounts;

  @override
  Widget build(BuildContext context) {
    final c = data.currencies[currency]!;
    final compact = compactLayout(context);

    final startDay = DateTime(
      data.period.start.year,
      data.period.start.month,
      data.period.start.day,
    );
    final endDay = DateTime(
      data.period.end.year,
      data.period.end.month,
      data.period.end.day,
      23,
      59,
      59,
      999,
    );

    bool inPeriod(DashboardEvent e) =>
        !e.date.isBefore(startDay) && !e.date.isAfter(endDay);

    bool isIncomeEvent(DashboardEvent e) {
      if (!inPeriod(e)) return false;
      final detailLower = e.detail.toLowerCase();
      return e.flow > 0 &&
          (e.target == DashboardTarget.transactions ||
              detailLower.startsWith('devolución'));
    }

    bool isExpenseEvent(DashboardEvent e) {
      if (!inPeriod(e)) return false;
      return e.flow < 0 ||
          (e.target == DashboardTarget.debts && e.categoryId == 'debt_costs');
    }

    // Busca tasa de conversión en el evento si existe, o en las transacciones de tarjeta
    // del dashboard como respaldo cuando la app no tiene tasa configurada.
    double? movementRateForEvent(DashboardEvent e) {
      if (e.entityId != null && e.target == DashboardTarget.cards) {
        for (final tx in data.creditCardTransactions) {
          if ('${tx['id'] ?? ''}' == e.entityId) {
            final r = _parsePositiveRate(
              tx['payment_exchange_rate'] ??
                  tx['exchange_rate'] ??
                  tx['conversion_rate'],
            );
            if (r != null) return r;
          }
        }
      }
      return null;
    }

    int convertedCents(DashboardEvent e) {
      final evCurr = e.currency.isEmpty ? currency : e.currency;
      return _convertCentsWithRate(
        e.cents,
        fromCurrency: evCurr,
        toCurrency: currency,
        appRate: exchangeRate,
        movementRate: movementRateForEvent(e),
      );
    }

    List<DashboardEvent> movementsFor(String kind, {String? partLabel}) {
      final list = data.events.where((e) {
        final evCurr = e.currency.isEmpty ? currency : e.currency;

        if (!inPeriod(e)) return false;

        if (kind == 'income') {
          return isIncomeEvent(e);
        }

        if (kind == 'expense') {
          return isExpenseEvent(e);
        }

        if (kind == 'net') {
          return isIncomeEvent(e) || isExpenseEvent(e);
        }

        return evCurr == currency;
      }).where((e) {
        if (partLabel == null || partLabel.trim().isEmpty) return true;
        final needle = partLabel.trim().toLowerCase();
        final catName = e.categoryId == null
            ? ''
            : (data.categoryNames[e.categoryId!] ?? '').toLowerCase();
        return e.title.toLowerCase().contains(needle) ||
            e.detail.toLowerCase().contains(needle) ||
            catName.contains(needle);
      }).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

      return list;
    }

    final incomeEventsAllCurrencies = movementsFor('income');
    final totalIncomeConvertedCents = incomeEventsAllCurrencies.isNotEmpty
        ? incomeEventsAllCurrencies.fold<int>(
      0,
          (sum, e) => sum + convertedCents(e),
    )
        : c.income.ceil();

    final expenseEventsAllCurrencies = movementsFor('expense');
    final totalExpenseConvertedCents = expenseEventsAllCurrencies.isNotEmpty
        ? expenseEventsAllCurrencies.fold<int>(
      0,
          (sum, e) => sum + convertedCents(e),
    )
        : c.expense.ceil();

    final totalNetConvertedCents =
        totalIncomeConvertedCents - totalExpenseConvertedCents;

    String delta(int amount) =>
        '${amount > 0 ? '+' : ''}${_formatMoneyCeil2(amount, currency)} vs período anterior';

    List<TotalPart> partsFor(String key) => (data.totalParts[key] ?? [])
        .where((part) => part.currency == currency)
        .toList();

    void openCashAccountsDialog() {
      const accountTypeLabels = {
        'cash': 'Efectivo',
        'savings': 'Ahorro',
        'checking': 'Cuenta corriente',
        'wallet': 'Billetera digital',
        'investment': 'Inversión',
        'other': 'Otra cuenta',
      };

      final fundedAccounts = data.accounts.where((a) {
        if (a['is_active'] == false) return false;
        final accCurr =
        '${a['currency'] ?? a['original_currency'] ?? currency}'
            .trim()
            .toUpperCase();
        if (accCurr != currency.toUpperCase()) return false;
        final cents = (a['balance_cents'] as int?) ?? 0;
        return cents != 0;
      }).toList()
        ..sort(
              (a, b) => ((b['balance_cents'] as int?) ?? 0)
              .compareTo((a['balance_cents'] as int?) ?? 0),
        );

      final totalCents = fundedAccounts.fold<int>(
        0,
            (sum, a) => sum + (((a['balance_cents'] as int?) ?? 0).ceil()),
      );

      final scopeText =
          'Cuentas con saldo en $currency · todas las fechas${data.rateNote}';

      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _blue.withAlpha(18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  color: _blue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Saldo registrado',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Total: ${_formatMoneyCeil2(totalCents, currency)} · ${fundedAccounts.length} ${fundedAccounts.length == 1 ? 'cuenta' : 'cuentas'}',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      scopeText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 520,
            height: MediaQuery.sizeOf(ctx).height * 0.5,
            child: fundedAccounts.isEmpty
                ? Center(
              child: Text(
                'No hay cuentas con saldo en $currency.',
                style: TextStyle(color: _muted),
                textAlign: TextAlign.center,
              ),
            )
                : ListView.separated(
              itemCount: fundedAccounts.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: _border),
              itemBuilder: (_, idx) {
                final acc = fundedAccounts[idx];
                final cents = ((acc['balance_cents'] as int?) ?? 0).ceil();
                final typeKey =
                '${acc['account_type'] ?? ''}'.toLowerCase();
                final typeLabel =
                    accountTypeLabels[typeKey] ?? 'Cuenta activa';
                final accCurr =
                '${acc['currency'] ?? currency}'.toUpperCase();
                final origCurr =
                '${acc['original_currency'] ?? ''}'.toUpperCase();
                final origCents = acc['original_balance_cents'] as int?;
                final showOrig = origCurr.isNotEmpty &&
                    origCurr != accCurr &&
                    origCents != null;

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: _blue.withAlpha(14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      typeKey == 'cash'
                          ? Icons.payments_outlined
                          : Icons.account_balance_outlined,
                      color: _blue,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    '${acc['name'] ?? 'Cuenta'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    showOrig
                        ? '$typeLabel · Original: ${_formatMoneyCeil2(origCents.ceil(), origCurr)}'
                        : typeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatMoneyCeil2(cents, accCurr),
                        style: TextStyle(
                          color: cents < 0 ? _red : _green,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (onOpenAccounts != null) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: _muted,
                          size: 18,
                        ),
                      ],
                    ],
                  ),
                  onTap: onOpenAccounts == null
                      ? null
                      : () {
                    Navigator.pop(ctx);
                    onOpenAccounts!();
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                showTotalDetails(
                  context,
                  title: 'Desglose · Saldo registrado',
                  currency: currency,
                  total: totalCents,
                  scope: scopeText,
                  parts: partsFor('cash'),
                );
              },
              child: const Text('Ver desglose por partida'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    }

    void openMovementsDialog(
        String kind,
        String title,
        int total, {
          String? partLabel,
        }) {
      final filtered = movementsFor(kind, partLabel: partLabel);
      final includesAllCurrencies =
          kind == 'income' || kind == 'expense' || kind == 'net';
      final scopeText =
          '${data.period.start.toIso8601String().split('T').first} a ${data.period.end.toIso8601String().split('T').first} · '
          '${includesAllCurrencies ? 'Todas las monedas → $currency' : currency}'
          '${partLabel != null ? ' · $partLabel' : ''}'
          '${data.rateNote}';

      final accent = kind == 'income'
          ? _green
          : kind == 'expense'
          ? _red
          : _blue;

      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accent.withAlpha(18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  kind == 'income'
                      ? Icons.south_west
                      : kind == 'expense'
                      ? Icons.north_east
                      : Icons.receipt_long_outlined,
                  color: accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Total ($currency): ${_formatMoneyCeil2(total, currency)} · ${filtered.length} ${filtered.length == 1 ? 'movimiento' : 'movimientos'}',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      scopeText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 560,
            height: MediaQuery.sizeOf(ctx).height * 0.58,
            child: filtered.isEmpty
                ? Center(
              child: Text(
                'No hay movimientos registrados para este detalle.',
                style: TextStyle(color: _muted),
                textAlign: TextAlign.center,
              ),
            )
                : ListView.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: _border),
              itemBuilder: (_, idx) {
                final e = filtered[idx];
                final evCurrency =
                e.currency.isEmpty ? currency : e.currency;
                final flowColor = e.flow > 0
                    ? _green
                    : e.flow < 0
                    ? _red
                    : _blue;
                final prefix = e.flow > 0
                    ? '+'
                    : e.flow < 0
                    ? '−'
                    : '';
                final originalText =
                    '$prefix${_formatMoneyCeil2(e.cents, evCurrency)}';
                final convCents = convertedCents(e);
                final showConvertedSubtitle =
                    evCurrency.toUpperCase() != currency.toUpperCase();

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  onTap: onEvent == null
                      ? null
                      : () {
                    Navigator.pop(ctx);
                    onEvent!(e);
                  },
                  title: Text(
                    e.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${e.date.day.toString().padLeft(2, '0')}/${e.date.month.toString().padLeft(2, '0')}/${e.date.year} · ${e.detail}'
                        '${showConvertedSubtitle ? ' · Conv: $prefix${_formatMoneyCeil2(convCents, currency)}' : ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        originalText,
                        style: TextStyle(
                          color: flowColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (onEvent != null) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: _muted,
                          size: 18,
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                final parts = kind == 'net'
                    ? [
                  ...partsFor('income'),
                  for (final part in partsFor('expense'))
                    (
                    label: part.label,
                    cents: -part.cents,
                    currency: currency,
                    ),
                ]
                    : partsFor(kind);
                Navigator.pop(ctx);
                showTotalDetails(
                  context,
                  title: 'Desglose · $title',
                  currency: currency,
                  total: total,
                  scope: scopeText,
                  parts: parts,
                );
              },
              child: const Text('Ver desglose por partida'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    }

    final cards = [
      _Metric(
        title: 'Saldo registrado',
        onDetails: openCashAccountsDialog,
        amount: _formatMoneyCeil2(c.cash, currency),
        footer: '${c.activeAccounts} cuentas activas',
        icon: Icons.account_balance_wallet_outlined,
        hero: true,
        compact: compact,
      ),
      _Metric(
        title: compact ? 'Ingresos' : 'Ingresos del período',
        onDetails: () => openMovementsDialog(
          'income',
          'Ingresos del período',
          totalIncomeConvertedCents,
        ),
        amount: _formatMoneyCeil2(totalIncomeConvertedCents, currency),
        footer: delta(c.income.ceil() - c.previousIncome.ceil()),
        icon: Icons.south_west,
        iconColor: _green,
        footerColor: c.income >= c.previousIncome ? _green : _red,
        compact: compact,
      ),
      _Metric(
        title: compact ? 'Gastos' : 'Gastos del período',
        onDetails: () => openMovementsDialog(
          'expense',
          'Gastos del período',
          totalExpenseConvertedCents,
        ),
        amount: _formatMoneyCeil2(totalExpenseConvertedCents, currency),
        footer: delta(c.expense.ceil() - c.previousExpense.ceil()),
        icon: Icons.north_east,
        iconColor: const Color(0xFFA45F48),
        footerColor: c.expense <= c.previousExpense ? _green : _red,
        compact: compact,
      ),
      _Metric(
        title: 'Ingresos − gastos',
        onDetails: () => openMovementsDialog(
          'net',
          'Ingresos − gastos',
          totalNetConvertedCents,
        ),
        amount: _formatMoneyCeil2(totalNetConvertedCents, currency),
        footer: delta(c.net.ceil() - c.previousNet.ceil()),
        icon: Icons.insights_outlined,
        footerColor: c.net >= c.previousNet ? _green : _red,
        compact: compact,
      ),
    ];

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          cards[0],
          const SizedBox(height: 8),
          AdaptiveColumns(
            minColumnWidth: 136,
            spacing: 8,
            children: [cards[1], cards[2]],
          ),
          const SizedBox(height: 8),
          cards[3],
        ],
      );
    }

    return AdaptiveColumns(
      minColumnWidth: 230,
      maxColumns: 4,
      spacing: 14,
      children: cards,
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.title,
    required this.amount,
    required this.footer,
    required this.icon,
    this.hero = false,
    this.footerColor,
    required this.onDetails,
    this.iconColor,
    required this.compact,
  });

  final String title, amount, footer;
  final IconData icon;
  final VoidCallback onDetails;
  final bool hero, compact;
  final Color? footerColor, iconColor;

  @override
  Widget build(BuildContext context) {
    final accent = iconColor ?? _blue;
    final comparisonColor = footerColor ?? _blue;
    final radius = BorderRadius.circular(compact ? 16 : 22);

    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onDetails,
        borderRadius: radius,
        child: Container(
          constraints: BoxConstraints(minHeight: compact ? 0 : 150),
          padding: EdgeInsets.all(compact ? 12 : 16),
          decoration: BoxDecoration(
            color: hero ? null : Colors.white,
            gradient: hero
                ? LinearGradient(
              colors: [appPrimaryDeep, primaryColor],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
                : null,
            borderRadius: radius,
            border: hero ? null : Border.all(color: _border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(8),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: hero ? Colors.white.withAlpha(225) : _muted,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: EdgeInsets.all(compact ? 5 : 9),
                    decoration: BoxDecoration(
                      color: hero
                          ? Colors.white.withAlpha(25)
                          : accent.withAlpha(15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      size: compact ? 16 : 20,
                      color: hero ? Colors.white : accent,
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 6 : 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  amount,
                  style: TextStyle(
                    fontSize: compact && !hero ? 23 : 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: hero ? Colors.white : appText,
                  ),
                ),
              ),
              SizedBox(height: compact ? 6 : 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 6 : 10,
                    vertical: compact ? 3 : 7,
                  ),
                  decoration: BoxDecoration(
                    color: hero
                        ? Colors.white.withAlpha(22)
                        : comparisonColor.withAlpha(12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    footer,
                    style: TextStyle(
                      fontSize: compact ? 11 : 12,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: hero ? Colors.white : comparisonColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DashboardQuickActions extends StatelessWidget {
  const DashboardQuickActions({super.key, required this.onOpen});
  final ValueChanged<DashboardTarget> onOpen;

  @override
  Widget build(BuildContext context) {
    const items = [
      (
      DashboardTarget.accounts,
      Icons.account_balance_wallet_outlined,
      'Cuentas',
      ),
      (DashboardTarget.transactions, Icons.swap_horiz, 'Movimientos'),
      (DashboardTarget.budgets, Icons.donut_large_outlined, 'Presupuestos'),
      (DashboardTarget.debts, Icons.payments_outlined, 'Deudas'),
      (DashboardTarget.cards, Icons.credit_card_outlined, 'Tarjetas'),
      (DashboardTarget.reports, Icons.bar_chart, 'Reportes'),
      (DashboardTarget.categories, Icons.category_outlined, 'Categorías'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items
          .map(
            (item) => ActionChip(
          avatar: Icon(item.$2, color: _blue, size: 19),
          label: Text(item.$3),
          backgroundColor: Colors.white,
          side: BorderSide(color: _border),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          onPressed: () => onOpen(item.$1),
        ),
      )
          .toList(),
    );
  }
}

class DashboardPanels extends StatelessWidget {
  const DashboardPanels({
    super.key,
    required this.data,
    required this.currency,
    required this.onOpen,
    required this.onEvent,
    this.receivablesPanel,
  });

  final Widget? receivablesPanel;
  final DashboardOverview data;
  final String currency;
  final ValueChanged<DashboardTarget> onOpen;
  final ValueChanged<DashboardEvent> onEvent;

  DashboardCurrency get c => data.currencies[currency]!;
  String money(int? value) => dashboardMoney(value, currency);

  void openCategoryMovements(
      BuildContext context, {
        required String categoryId,
        required String categoryName,
        required int netCents,
        required int positiveTotalCents,
        required Color accentColor,
        required IconData icon,
      }) {
    final startDay = DateTime(
      data.period.start.year,
      data.period.start.month,
      data.period.start.day,
    );
    final endDay = DateTime(
      data.period.end.year,
      data.period.end.month,
      data.period.end.day,
      23,
      59,
      59,
      999,
    );

    bool inPeriod(DashboardEvent e) =>
        !e.date.isBefore(startDay) && !e.date.isAfter(endDay);

    bool matchesCategory(DashboardEvent e) {
      if (categoryId == 'none') {
        return e.categoryId == null ||
            e.categoryId!.isEmpty ||
            e.categoryId == 'none';
      }
      if (e.categoryId == categoryId) return true;

      final resolvedEventCatName = e.categoryId == null
          ? ''
          : (data.categoryNames[e.categoryId!] ?? '').trim().toLowerCase();
      final targetName = categoryName.trim().toLowerCase();
      if (resolvedEventCatName.isNotEmpty &&
          resolvedEventCatName == targetName) {
        return true;
      }

      if (targetName == 'abonos de deuda' &&
          e.target == DashboardTarget.debts) {
        return true;
      }

      return false;
    }

    var filtered = data.events
        .where(
          (e) =>
      matchesCategory(e) &&
          (e.currency.isEmpty || e.currency == currency) &&
          inPeriod(e),
    )
        .toList();

    if (filtered.isEmpty) {
      filtered = data.events
          .where((e) => matchesCategory(e) && inPeriod(e))
          .toList();
    }

    if (filtered.isEmpty) {
      final targetName = categoryName.trim().toLowerCase();
      filtered = data.events
          .where(
            (e) =>
        inPeriod(e) &&
            (e.title.toLowerCase().contains(targetName) ||
                e.detail.toLowerCase().contains(targetName)),
      )
          .toList();
    }

    filtered.sort((a, b) => b.date.compareTo(a.date));

    final shareLabel = netCents > 0 && positiveTotalCents > 0
        ? '${((netCents / positiveTotalCents) * 100).toStringAsFixed(1)}% del gasto positivo'
        : netCents < 0
        ? 'Devoluciones netas'
        : '0.0%';

    final rangeLabel =
        '${startDay.day.toString().padLeft(2, '0')}/${startDay.month.toString().padLeft(2, '0')}/${startDay.year} – '
        '${endDay.day.toString().padLeft(2, '0')}/${endDay.month.toString().padLeft(2, '0')}/${endDay.year}';

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accentColor.withAlpha(16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: accentColor, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    categoryName,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Neto: ${money(netCents)} · $shareLabel',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    '$rangeLabel · ${filtered.length} ${filtered.length == 1 ? 'movimiento' : 'movimientos'}',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 540,
          height: MediaQuery.sizeOf(ctx).height * 0.55,
          child: filtered.isEmpty
              ? Center(
            child: Text(
              'No hay movimientos en este rango y moneda.',
              style: TextStyle(color: _muted),
            ),
          )
              : ListView.separated(
            itemCount: filtered.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: _border),
            itemBuilder: (_, idx) {
              final e = filtered[idx];
              final evCurrency = e.currency.isEmpty ? currency : e.currency;
              final flowColor = e.flow > 0
                  ? _green
                  : e.flow < 0
                  ? _red
                  : _blue;
              final prefix = e.flow > 0
                  ? '+'
                  : e.flow < 0
                  ? '−'
                  : '';
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 6,
                  horizontal: 4,
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  onEvent(e);
                },
                title: Text(
                  e.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${e.date.day.toString().padLeft(2, '0')}/${e.date.month.toString().padLeft(2, '0')}/${e.date.year} · ${e.detail}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$prefix${dashboardMoney(e.cents, evCurrency)}',
                      style: TextStyle(
                        color: flowColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: _muted,
                      size: 18,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Widget amountRow(
      String label,
      int? amount, {
        Color? color,
        bool bold = false,
      }) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: LayoutBuilder(
          builder: (context, box) {
            final caption = Text(label, style: const TextStyle(fontSize: 14));
            final value = Text(
              money(amount),
              style: TextStyle(
                fontSize: 15,
                color: color,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              ),
            );
            if (box.maxWidth < 300 ||
                MediaQuery.textScalerOf(context).scale(14) > 17.5) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [caption, const SizedBox(height: 4), value],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: caption),
                const SizedBox(width: 12),
                Flexible(
                  child: Align(alignment: Alignment.centerRight, child: value),
                ),
              ],
            );
          },
        ),
      );

  Widget categoriesPanel() {
    final entries = c.categories.entries.toList()
      ..sort((a, b) {
        final byAmount = b.value.compareTo(a.value);
        return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
      });
    final positiveTotal = entries.fold<int>(
      0,
          (sum, entry) => sum + (entry.value > 0 ? entry.value : 0),
    );

    return _Panel(
      title: 'Gasto neto por categoría',
      icon: Icons.bar_chart_rounded,
      action: 'Ver reporte',
      onAction: () => onOpen(DashboardTarget.reports),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'Todavía no hay gastos en este rango y moneda.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted),
              ),
            ),
          ...entries.take(10).map((entry) {
            final style = data.categoryStyles[entry.key];
            final uncategorized = entry.key == 'none';
            final color =
            uncategorized ? _muted : categoryColor(style?['color']);
            final icon = uncategorized
                ? Icons.help_outline_rounded
                : categoryIcon(style?['icon']);
            final name = uncategorized
                ? 'Sin categoría'
                : data.categoryNames[entry.key] ?? 'Categoría no disponible';
            final ratio = entry.value > 0 && positiveTotal > 0
                ? entry.value / positiveTotal
                : 0.0;

            return Builder(
              builder: (ctx) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => openCategoryMovements(
                    ctx,
                    categoryId: entry.key,
                    categoryName: name,
                    netCents: entry.value,
                    positiveTotalCents: positiveTotal,
                    accentColor: color,
                    icon: icon,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 4,
                      horizontal: 4,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: color.withAlpha(15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(icon, color: color, size: 21),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    money(entry.value),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: entry.value < 0 ? _green : appText,
                                    ),
                                  ),
                                  Text(
                                    entry.value < 0
                                        ? 'Devoluciones netas'
                                        : '${(ratio * 100).toStringAsFixed(1)}%',
                                    style: TextStyle(
                                      color: entry.value < 0 ? _green : _muted,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: ratio.clamp(0.0, 1.0).toDouble(),
                                  minHeight: 7,
                                  color: color,
                                  backgroundColor: appSurfaceMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color: _muted,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          if (entries.isNotEmpty)
            Text(
              'Porcentajes entre categorías con gasto neto positivo.',
              style: TextStyle(color: _muted, fontSize: 14),
            ),
          if (entries.length > 10)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${entries.length - 10} categorías más en el reporte.',
                style: TextStyle(color: _muted, fontSize: 14),
              ),
            ),
          if (entries.any((entry) => entry.value < 0))
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Hay categorías con devoluciones netas.',
                style: TextStyle(color: _green, fontSize: 14),
              ),
            ),
        ],
      ),
    );
  }

  Widget budgetsPanel() {
    final budgets =
    data.budgets.where((b) => b['currency'] == currency).toList();
    double score(_Row b) =>
        (b['spent_cents'] as int) /
            ((b['limit_cents'] as int) > 0 ? b['limit_cents'] as int : 1);
    budgets.sort((a, b) => score(b).compareTo(score(a)));

    return _Panel(
      title: 'Presupuestos del período',
      icon: Icons.donut_large_outlined,
      action: 'Administrar',
      onAction: () => onOpen(DashboardTarget.budgets),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Límites mensuales completos, sin prorratear. El gasto incluye solo las fechas seleccionadas.',
              style: TextStyle(fontSize: 14, color: _muted),
            ),
          ),
          if (budgets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                children: [
                  Icon(Icons.savings_outlined, color: _muted, size: 36),
                  const SizedBox(height: 10),
                  Text(
                    'Sin presupuestos para este rango y moneda.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted),
                  ),
                ],
              ),
            ),
          if (c.exceededBudgets > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                '${c.exceededBudgets} presupuestos excedidos',
                style: const TextStyle(
                  color: _red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ...budgets.take(4).map((b) {
            final spent = b['spent_cents'] as int;
            final limit = b['limit_cents'] as int;
            final exceeded = spent > limit;
            final ratio = limit > 0 ? spent / limit : 0.0;
            final nearLimit = !exceeded && limit > 0 && ratio >= 0.8;
            final color = exceeded
                ? _red
                : nearLimit
                ? const Color(0xFF946200)
                : _green;
            final style = data.categoryStyles[b['category_id'].toString()];
            final categoryAccent = categoryColor(style?['color']);
            final status = exceeded
                ? 'Excedido'
                : nearLimit
                ? 'Cerca del límite'
                : spent < 0
                ? 'Devoluciones netas'
                : limit == 0
                ? 'Sin margen asignado'
                : 'Dentro del límite';
            final percentage =
            limit > 0 ? '${(ratio * 100).toStringAsFixed(0)}%' : '—';
            final progress = limit > 0
                ? ratio.clamp(0.0, 1.0).toDouble()
                : spent > 0
                ? 1.0
                : 0.0;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: appSurfaceSubtle,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: exceeded ? color.withAlpha(65) : _border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: categoryAccent.withAlpha(15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            categoryIcon(style?['icon']),
                            color: categoryAccent,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            b['name'].toString(),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          percentage,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${money(spent)} de ${money(limit)}',
                      style: TextStyle(color: _muted, fontSize: 14),
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        color: color,
                        backgroundColor: _border,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: color.withAlpha(15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              color: color,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            exceeded
                                ? 'Exceso: ${money(spent - limit)}'
                                : 'Disponible: ${money(limit - spent)}',
                            style: TextStyle(fontSize: 14, color: color),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          if (budgets.length > 4)
            Text(
              '${budgets.length - 4} presupuestos más en Administrar.',
              style: TextStyle(color: _muted, fontSize: 14),
            ),
        ],
      ),
    );
  }

  Widget debtsPanel() => _Panel(
    title: 'Deudas y compromisos',
    icon: Icons.payments_outlined,
    action: 'Ver deudas',
    onAction: () => onOpen(DashboardTarget.debts),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        amountRow('Capital de préstamos', c.loans),
        amountRow('Deuda de tarjetas', c.cardKnown ? c.cardDebt : null),
        const Divider(),
        amountRow('Total registrado', c.liabilities, bold: true),
        if (c.liabilities != null)
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showTotalDetails(
                context,
                title: 'Deuda registrada',
                currency: currency,
                total: c.liabilities!,
                scope:
                'Capital pendiente de préstamos y deuda de tarjetas · todas las fechas${data.rateNote}',
                parts: [
                  ...?data.totalParts['loans'],
                  ...?data.totalParts['cardDebt'],
                ].where((part) => part.currency == currency).toList(),
              ),
              child: const Text('Ver desglose de deuda'),
            ),
          ),
        if (c.cardKnown && c.cardCredit > 0)
          amountRow(
            'Saldo a favor en tarjetas',
            c.cardCredit,
            color: _green,
          ),
        amountRow(
          'Disponible en tarjetas activas',
          c.cardKnown ? c.cardAvailable : null,
        ),
        if (!c.cardKnown)
          const Text(
            'Hay ajustes de tarjeta que requieren revisión.',
            style: TextStyle(color: _red, fontSize: 14),
          ),
        const Divider(height: 24),
        amountRow('Saldo menos deuda registrada', c.position, bold: true),
        Text(
          'Considera cuentas activas y saldos a favor de tarjetas. '
              'No incluye bienes ni intereses futuros.',
          style: TextStyle(color: _muted, fontSize: 14),
        ),
        if (c.overdueCount > 0 || c.todayCount > 0) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _red.withAlpha(12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Vencimientos al día de hoy',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                if (c.overdueCount > 0)
                  Text(
                    '${c.overdueCount} deudas con capital vencido: ${money(c.overdue)}',
                    style: const TextStyle(color: _red),
                  ),
                if (c.todayCount > 0)
                  Text(
                    '${c.todayCount} deudas vencen hoy: ${money(c.dueToday)}',
                  ),
              ],
            ),
          ),
        ],
      ],
    ),
  );

  Widget accountsPanel() {
    final accounts =
    data.accounts.where((a) => a['currency'] == currency).take(5);
    const types = {
      'cash': 'Efectivo',
      'savings': 'Ahorro',
      'checking': 'Cuenta corriente',
      'wallet': 'Billetera digital',
      'investment': 'Inversión',
      'other': 'Otra cuenta',
    };
    return _Panel(
      title: 'Tus cuentas activas',
      icon: Icons.account_balance_wallet_outlined,
      action: 'Ver todas',
      onAction: () => onOpen(DashboardTarget.accounts),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (accounts.isEmpty)
            Text(
              'No hay cuentas activas en esta moneda.',
              style: TextStyle(color: _muted),
            ),
          ...accounts.map(
                (a) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _blue.withAlpha(15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      a['account_type'] == 'cash'
                          ? Icons.payments_outlined
                          : Icons.account_balance_outlined,
                      color: _blue,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a['name'].toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          types[a['account_type']] ?? 'Cuenta',
                          style: TextStyle(color: _muted, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      money(a['balance_cents'] as int),
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget recentPanel() {
    final indexed = data.events.asMap().entries.toList()
      ..sort((a, b) {
        final byDate = b.value.date.compareTo(a.value.date);
        return byDate != 0 ? byDate : b.key.compareTo(a.key);
      });
    final events = indexed.map((entry) => entry.value).take(10).toList();
    return _Panel(
      title: 'Actividad reciente del período',
      icon: Icons.history_rounded,
      action: 'Ver movimientos',
      onAction: () => onOpen(DashboardTarget.transactions),
      child: events.isEmpty
          ? Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            Icon(Icons.receipt_long_outlined, size: 36, color: _muted),
            const SizedBox(height: 10),
            Text(
              'Sin actividad para este rango.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted),
            ),
          ],
        ),
      )
          : Column(
        children: List.generate(events.length, (index) {
          final e = events[index];
          final eventCurrency = e.currency.isEmpty ? currency : e.currency;
          final color = e.flow > 0
              ? _green
              : e.flow < 0
              ? _red
              : _blue;
          final fallbackIcon = e.target == DashboardTarget.cards
              ? Icons.credit_card_outlined
              : e.target == DashboardTarget.debts
              ? Icons.payments_outlined
              : e.flow > 0
              ? Icons.south_west_rounded
              : e.flow < 0
              ? Icons.north_east_rounded
              : Icons.swap_horiz_rounded;
          final style = data.categoryStyles[e.categoryId];
          final icon = style == null
              ? fallbackIcon
              : categoryIcon(style['icon']);
          final visualColor = style == null
              ? color
              : categoryColor(style['color'], income: e.flow > 0);
          final amount = Text(
            '${e.flow > 0 ? '+' : e.flow < 0 ? '−' : ''}${dashboardMoney(e.cents, eventCurrency)}',
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          );

          return Column(
            children: [
              InkWell(
                onTap: () => onEvent(e),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 4,
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final compact = box.maxWidth < 480;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: visualColor.withAlpha(16),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              icon,
                              color: visualColor,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${e.date.day.toString().padLeft(2, '0')}/'
                                      '${e.date.month.toString().padLeft(2, '0')} · ${e.detail}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _muted,
                                    fontSize: 14,
                                  ),
                                ),
                                if (style != null)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 4,
                                    ),
                                    child: Text(
                                      style['name'].toString(),
                                      style: TextStyle(
                                        color: visualColor,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                if (compact) ...[
                                  const SizedBox(height: 8),
                                  amount,
                                ],
                              ],
                            ),
                          ),
                          if (!compact) ...[
                            const SizedBox(width: 16),
                            Flexible(
                              child: Align(
                                alignment: Alignment.topRight,
                                child: amount,
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: _muted,
                            size: 18,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              if (index < events.length - 1)
                Divider(height: 1, color: _border),
            ],
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdaptiveColumns(
        minColumnWidth: 380,
        maxColumns: 3,
        spacing: 16,
        children: [
          accountsPanel(),
          debtsPanel(),
          if (receivablesPanel != null) receivablesPanel!,
        ],
      ),
      const SizedBox(height: 16),
      AdaptiveColumns(
        minColumnWidth: 480,
        maxColumns: 2,
        spacing: 16,
        children: [categoriesPanel(), recentPanel()],
      ),
    ],
  );
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.icon,
    required this.action,
    required this.onAction,
    required this.child,
  });

  final String title, action;
  final IconData icon;
  final VoidCallback onAction;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: BorderSide(color: _border),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final heading = Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: appSurfaceSubtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: _blue, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              );
              final button = box.maxWidth < 360
                  ? IconButton(
                tooltip: action,
                onPressed: onAction,
                icon: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 21,
                ),
              )
                  : TextButton(onPressed: onAction, child: Text(action));
              return Row(
                children: [
                  Expanded(child: heading),
                  const SizedBox(width: 8),
                  button,
                ],
              );
            },
          ),
          Divider(height: 22, color: _border),
          child,
        ],
      ),
    ),
  );
}

dart_async.Future<List<_Row>> _dashboardRows(
    String table,
    String columns,
    String userId,
    ) async {
  final rows = <_Row>[];

  for (var offset = 0; ; offset += 500) {
    final result = await supabase
        .from(table)
        .select(columns)
        .eq('user_id', userId)
        .order('id')
        .range(offset, offset + 499);

    final page = List<_Row>.from(result);
    rows.addAll(page);

    if (page.length < 500) {
      break;
    }
  }

  return rows;
}

dart_async.Future<DashboardOverview> loadDashboardOverview(
    DateTime month, {
      DateTime? until,
    }) async {
  final period = until == null
      ? DashboardPeriod.forMonth(month)
      : DashboardPeriod(month, until);
  final user = supabase.auth.currentUser;

  if (user == null) {
    throw StateError('Debes iniciar sesión nuevamente.');
  }

  final rows = await dart_async.Future.wait([
    _dashboardRows(
      'accounts',
      'id, name, account_type, currency, opening_balance, is_active',
      user.id,
    ),
    loadUserTransactions(user.id),
    _dashboardRows('categories', 'id, name, icon, color', user.id),
    _dashboardRows(
      'budgets',
      'id, category_id, currency, budget_amount, month, start_date, end_date',
      user.id,
    ),
    _dashboardRows(
      'debts',
      'id, description, currency, original_amount, status, due_date',
      user.id,
    ),
    _dashboardRows(
      'debt_payments',
      'id, debt_id, account_id, principal_amount, interest_amount, '
          'fee_amount, insurance_amount, currency, payment_date, is_voided',
      user.id,
    ),
    _dashboardRows(
      'credit_cards',
      'id, name, currency, credit_limit, opening_balance, '
          'opening_balance_nio, opening_balance_usd, '
          'limit_exchange_rate, is_active, card_reference, card_tier, card_product, financial_institutions(name)',
      user.id,
    ),
    _dashboardRows(
      'credit_card_transactions',
      'id, credit_card_id, account_id, category_id, '
          'transaction_type, amount, currency, transaction_date, '
          'charge_kind, cash_advance_fee, excludes_from_limit, '
          'description, is_voided, is_receivable_funding, account_debit_amount, account_debit_currency, payment_exchange_rate',
      user.id,
    ),
  ]);

  if (supabase.auth.currentUser?.id != user.id) {
    throw StateError('La sesión cambió. Actualiza el panel.');
  }

  return buildDashboardOverview(
    period,
    rows: [
      for (final r in rows) List<_Row>.from(r as Iterable),
    ],
    today: DateTime.now(),
  );
}

