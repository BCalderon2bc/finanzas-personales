import '../../core/design_tokens.dart';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import '../../core/app_theme.dart' show appBorder, appMuted, primaryColor;
import '../../data/exchange_rate.dart';
import '../../data/payment_agenda_labels.dart';
import '../../data/period_logic.dart';
import '../../utils/money.dart';

typedef PaymentChartRecord = Map<String, dynamic>;

enum PaymentChartSource { debts, cards }

enum PaymentChartGranularity { day, week, month, year }

enum _ViewportTier { mobile, tablet, desktop }

String _formatTwoDecimals(int scaledAmount) => formatAmountCents(scaledAmount);

bool _isActiveDebt(PaymentChartRecord debt) {
  final status = debt['status']?.toString().trim().toLowerCase() ?? '';
  return !const {'paid', 'cancelled', 'pagada', 'cancelada'}.contains(status);
}

class DebtAndCardPaymentsBarChart extends StatefulWidget {
  const DebtAndCardPaymentsBarChart({
    super.key,
    required this.debts,
    required this.debtPayments,
    required this.cards,
    required this.cardMovements,
    this.generalExchangeRate,
    this.initialCurrency = 'BOTH',
    this.initialSource = PaymentChartSource.debts,
    this.title = 'Pagos realizados',
  });

  final List<PaymentChartRecord> debts;
  final List<PaymentChartRecord> debtPayments;
  final List<PaymentChartRecord> cards;
  final List<PaymentChartRecord> cardMovements;
  final ExchangeRate? generalExchangeRate;
  final String initialCurrency;
  final PaymentChartSource initialSource;
  final String title;

  @override
  State<DebtAndCardPaymentsBarChart> createState() =>
      _DebtAndCardPaymentsBarChartState();
}

class _DebtAndCardPaymentsBarChartState
    extends State<DebtAndCardPaymentsBarChart> {
  static final Color _usdBarColor = primaryColor;
  static const Color _nioBarColor = Color(0xFF277354);

  late DateTimeRange _range;
  late String _currency; // 'BOTH' | 'USD' | 'NIO'
  late PaymentChartSource _source;
  String? _selectedEntityId;
  PaymentChartGranularity _granularity = PaymentChartGranularity.month;

  List<PaymentChartRecord> get _activeDebts =>
      widget.debts.where(_isActiveDebt).toList();

  @override
  void initState() {
    super.initState();
    _currency = {'BOTH', 'USD', 'NIO'}.contains(widget.initialCurrency)
        ? widget.initialCurrency
        : 'BOTH';
    _source = widget.initialSource;
    _range = _currentYearRange();
  }

  DateTimeRange _currentYearRange() {
    final now = DateTime.now();
    return DateTimeRange(
      start: DateTime(now.year, 1, 1),
      end: DateTime(now.year, 12, 31),
    );
  }

  DateTimeRange _currentMonthRange() {
    final now = DateTime.now();
    return DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month + 1, 0),
    );
  }

  DateTime? _latestPaymentDate() {
    DateTime? latest;
    if (_source == PaymentChartSource.debts) {
      final activeIds = {for (final d in _activeDebts) '${d['id']}'};
      for (final p in widget.debtPayments) {
        if (p['is_voided'] == true) continue;
        final debtId = '${p['debt_id']}';
        if (!activeIds.contains(debtId)) continue;
        if (_selectedEntityId != null && debtId != _selectedEntityId) {
          continue;
        }
        final total = _debtPaymentCents(p);
        if (total <= 0) continue;
        final d = DateTime.tryParse('${p['payment_date']}')?.toLocal();
        if (d != null && (latest == null || d.isAfter(latest))) {
          latest = d;
        }
      }
    } else {
      for (final m in widget.cardMovements) {
        if (m['is_voided'] == true) continue;
        if ('${m['transaction_type']}'.trim().toLowerCase() != 'payment') {
          continue;
        }
        if (_selectedEntityId != null &&
            '${m['credit_card_id']}' != _selectedEntityId) {
          continue;
        }
        final amount = moneyCents(m['amount']);
        if (amount <= 0) continue;
        final d = DateTime.tryParse('${m['transaction_date']}')?.toLocal();
        if (d != null && (latest == null || d.isAfter(latest))) {
          latest = d;
        }
      }
    }
    return latest;
  }

  int _debtPaymentCents(PaymentChartRecord p) {
    return moneyCents(p['principal_amount']) +
        moneyCents(p['interest_amount']) +
        moneyCents(p['fee_amount']) +
        moneyCents(p['insurance_amount']);
  }

  _ViewportTier _tierForWidth(double width) {
    if (width < 650) return _ViewportTier.mobile;
    if (width < 1024) return _ViewportTier.tablet;
    return _ViewportTier.desktop;
  }

  String _cardLabel(PaymentChartRecord card) =>
      agendaCardLabel(card, includeName: false);

  String _debtLabel(PaymentChartRecord debt) {
    final desc = debt['description']?.toString().trim() ?? '';
    return desc.isEmpty ? 'Deuda' : desc;
  }

  Future<void> _pickDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      helpText: isStart ? 'Fecha inicial' : 'Fecha final',
      initialDate: isStart ? _range.start : _range.end,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _range = isStart
          ? DateTimeRange(
              start: picked,
              end: picked.isAfter(_range.end) ? picked : _range.end,
            )
          : DateTimeRange(
              start: picked.isBefore(_range.start) ? picked : _range.start,
              end: picked,
            );
    });
  }

  void _showBucketPayments(BuildContext ctx, _PaymentBarBucket bucket) {
    final filtered = _currency == 'BOTH'
        ? bucket.items
        : bucket.items.where((m) => m.effectiveCurrency == _currency).toList();

    showModalBottomSheet<void>(
      context: ctx,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) {
        final maxSheetHeight = MediaQuery.of(sheetCtx).size.height * 0.72;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxSheetHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.micro,
                AppSpace.lg,
                AppSpace.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Pagos · ${bucket.label}',
                    style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpace.micro),
                  Text(
                    _currency == 'BOTH'
                        ? 'USD: ${_formatTwoDecimals(bucket.usdCents)} · NIO: ${_formatTwoDecimals(bucket.nioCents)}'
                        : 'Total ($_currency): ${_formatTwoDecimals(bucket.singleCents)}',
                    style: TextStyle(
                      color: appMuted,
                      fontSize: AppType.caption,
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpace.lg,
                      ),
                      child: Text(
                        'No hay pagos en este período.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: appMuted),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, index) {
                          final item = filtered[index];
                          final amountColor = item.effectiveCurrency == 'USD'
                              ? _usdBarColor
                              : _nioBarColor;

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: AppSpace.micro,
                            ),
                            title: Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${isoDay(item.date)} · ${item.subtitle}'
                              '${item.wasConverted ? ' · Orig: ${formatMoneyCents(item.originalCents, item.originalCurrency)}' : ''}',
                              style: TextStyle(
                                color: appMuted,
                                fontSize: AppType.caption,
                              ),
                            ),
                            trailing: Text(
                              formatMoneyCents(
                                item.effectiveCents,
                                item.effectiveCurrency,
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: amountColor,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openFullScreenChart(_PaymentSeriesResult computed) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              _source == PaymentChartSource.debts
                  ? 'Pagos a deudas vigentes'
                  : 'Pagos a tarjetas de crédito',
            ),
            leading: IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildLegend(),
                  const SizedBox(height: AppSpace.md),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => _ResponsivePaymentBarCanvas(
                        buckets: computed.buckets,
                        currencyMode: _currency,
                        usdColor: _usdBarColor,
                        nioColor: _nioBarColor,
                        tier: _tierForWidth(box.maxWidth),
                        forcedHeight: math.max(340, box.maxHeight - 48),
                        onBucketTap: (bucket) =>
                            _showBucketPayments(context, bucket),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeDebts = _activeDebts;
    final computed = _computeSeries(activeDebts);
    final isBoth = _currency == 'BOTH';
    final hasAnyPayments = computed.buckets.any(
      (b) => isBoth ? (b.usdCents > 0 || b.nioCents > 0) : b.singleCents > 0,
    );
    final latestDate = hasAnyPayments ? null : _latestPaymentDate();
    final isDebts = _source == PaymentChartSource.debts;

    return LayoutBuilder(
      builder: (context, constraints) {
        final tier = _tierForWidth(constraints.maxWidth);
        final cardPadding = switch (tier) {
          _ViewportTier.mobile => 16.0,
          _ViewportTier.tablet => 20.0,
          _ViewportTier.desktop => 24.0,
        };

        return Card(
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: appBorder),
          ),
          child: Padding(
            padding: EdgeInsets.all(cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context, computed, tier, hasAnyPayments),
                const SizedBox(height: AppSpace.md),
                _buildSourceSelector(tier),
                const SizedBox(height: AppSpace.md),
                _buildFilters(context, tier, activeDebts),
                const SizedBox(height: AppSpace.md),
                _buildGranularitySelector(tier),
                const SizedBox(height: AppSpace.md),
                _buildLegend(),
                const SizedBox(height: AppSpace.md),
                if (isDebts && activeDebts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
                    child: Text(
                      'No tienes deudas vigentes registradas.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: appMuted),
                    ),
                  )
                else if (!isDebts && widget.cards.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
                    child: Text(
                      'Aún no tienes tarjetas de crédito registradas.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: appMuted),
                    ),
                  )
                else if (!hasAnyPayments)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
                    child: Column(
                      children: [
                        Text(
                          isDebts
                              ? 'No hay abonos de deudas vigentes en el rango ${isoDay(_range.start)} al ${isoDay(_range.end)}.'
                              : 'No hay pagos de tarjeta en el rango ${isoDay(_range.start)} al ${isoDay(_range.end)}.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: appMuted),
                        ),
                        if (latestDate != null) ...[
                          const SizedBox(height: AppSpace.md),
                          OutlinedButton.icon(
                            onPressed: () {
                              setState(() {
                                _range = DateTimeRange(
                                  start: DateTime(
                                    latestDate.year,
                                    latestDate.month,
                                    1,
                                  ),
                                  end: DateTime(
                                    latestDate.year,
                                    latestDate.month + 1,
                                    0,
                                  ),
                                );
                                _granularity = PaymentChartGranularity.day;
                              });
                            },
                            icon: const Icon(Icons.history_rounded, size: 18),
                            label: Text(
                              'Ver último mes con pagos (${latestDate.month.toString().padLeft(2, '0')}/${latestDate.year})',
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                else
                  _ResponsivePaymentBarCanvas(
                    buckets: computed.buckets,
                    currencyMode: _currency,
                    usdColor: _usdBarColor,
                    nioColor: _nioBarColor,
                    tier: tier,
                    onBucketTap: (bucket) =>
                        _showBucketPayments(context, bucket),
                  ),
                const SizedBox(height: AppSpace.md),
                _buildFooterNote(computed),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSourceSelector(_ViewportTier tier) {
    final selector = SegmentedButton<PaymentChartSource>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: PaymentChartSource.debts,
          icon: Icon(Icons.receipt_long_rounded, size: 18),
          label: Text('Deudas vigentes'),
        ),
        ButtonSegment(
          value: PaymentChartSource.cards,
          icon: Icon(Icons.credit_card_rounded, size: 18),
          label: Text('Tarjetas de crédito'),
        ),
      ],
      selected: {_source},
      onSelectionChanged: (selection) {
        if (selection.isNotEmpty) {
          setState(() {
            _source = selection.first;
            _selectedEntityId = null;
          });
        }
      },
    );

    if (tier == _ViewportTier.desktop) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox(width: 440, child: selector),
      );
    }
    return selector;
  }

  Widget _buildLegend() {
    if (_currency == 'BOTH') {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.sm,
        ),
        decoration: BoxDecoration(
          color: primaryColor.withAlpha(10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: appBorder),
        ),
        child: Wrap(
          spacing: AppSpace.lg,
          runSpacing: AppSpace.sm,
          children: [
            _legendItem(
              color: _usdBarColor,
              code: 'USD',
              description: 'Dólares pagados',
            ),
            _legendItem(
              color: _nioBarColor,
              code: 'NIO',
              description: 'Córdobas pagados',
            ),
          ],
        ),
      );
    }

    final isUsd = _currency == 'USD';
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.sm,
      ),
      decoration: BoxDecoration(
        color: (isUsd ? _usdBarColor : _nioBarColor).withAlpha(12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: appBorder),
      ),
      child: _legendItem(
        color: isUsd ? _usdBarColor : _nioBarColor,
        code: isUsd ? 'USD' : 'NIO',
        description: isUsd ? 'Dólares pagados' : 'Córdobas pagados',
      ),
    );
  }

  Widget _legendItem({
    required Color color,
    required String code,
    required String description,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color.withAlpha(225),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.sm,
            vertical: AppSpace.micro,
          ),
          decoration: BoxDecoration(
            color: color.withAlpha(24),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            code,
            style: TextStyle(
              color: color,
              fontSize: AppType.caption,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Flexible(
          child: Text(
            description,
            style: TextStyle(
              color: appMuted,
              fontSize: AppType.caption,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    _PaymentSeriesResult computed,
    _ViewportTier tier,
    bool hasAnyPayments,
  ) {
    final isMobile = tier == _ViewportTier.mobile;
    final isBoth = _currency == 'BOTH';
    final subtitle = _source == PaymentChartSource.debts
        ? 'Deudas vigentes · ${isoDay(_range.start)} al ${isoDay(_range.end)}'
        : 'Tarjetas de crédito · ${isoDay(_range.start)} al ${isoDay(_range.end)}';

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.md,
      runSpacing: AppSpace.sm,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(
                color: _nioBarColor.withAlpha(18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.payments_rounded,
                color: _nioBarColor,
                size: isMobile ? 22 : 24,
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style:
                        (isMobile
                                ? Theme.of(context).textTheme.titleMedium
                                : Theme.of(context).textTheme.titleLarge)
                            ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: appMuted,
                      fontSize: AppType.caption,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isBoth)
              Wrap(
                spacing: AppSpace.md,
                runSpacing: AppSpace.sm,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Pagado USD',
                        style: TextStyle(
                          color: appMuted,
                          fontSize: AppType.caption,
                        ),
                      ),
                      Text(
                        _formatTwoDecimals(computed.totalUsdCents),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: _usdBarColor,
                            ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Pagado NIO',
                        style: TextStyle(
                          color: appMuted,
                          fontSize: AppType.caption,
                        ),
                      ),
                      Text(
                        _formatTwoDecimals(computed.totalNioCents),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: _nioBarColor,
                            ),
                      ),
                    ],
                  ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Total pagado ($_currency)',
                    style: TextStyle(
                      color: appMuted,
                      fontSize: AppType.caption,
                    ),
                  ),
                  Text(
                    _formatTwoDecimals(computed.totalSingleCents),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: _currency == 'USD' ? _usdBarColor : _nioBarColor,
                    ),
                  ),
                ],
              ),
            if (hasAnyPayments) ...[
              const SizedBox(width: AppSpace.sm),
              IconButton(
                tooltip: 'Ampliar gráfico',
                onPressed: () => _openFullScreenChart(computed),
                icon: const Icon(Icons.open_in_full_rounded, size: 20),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildFilters(
    BuildContext context,
    _ViewportTier tier,
    List<PaymentChartRecord> activeDebts,
  ) {
    final isDebts = _source == PaymentChartSource.debts;
    final entities = isDebts ? activeDebts : widget.cards;
    final validSelectedId =
        entities.any((e) => '${e['id']}' == _selectedEntityId)
        ? _selectedEntityId
        : null;

    final entityDropdown = DropdownButtonFormField<String?>(
      initialValue: validSelectedId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: isDebts ? 'Deuda vigente' : 'Tarjeta de crédito',
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.sm,
        ),
      ),
      items: [
        DropdownMenuItem<String?>(
          value: null,
          child: Text(
            isDebts ? 'Todas las deudas vigentes' : 'Todas las tarjetas',
            overflow: TextOverflow.ellipsis,
          ),
        ),
        for (final item in entities)
          DropdownMenuItem<String?>(
            value: '${item['id']}',
            child: Text(
              isDebts ? _debtLabel(item) : _cardLabel(item),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) => setState(() => _selectedEntityId = value),
    );

    final currencyDropdown = DropdownButtonFormField<String>(
      initialValue: _currency,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Moneda',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.sm,
        ),
      ),
      items: const [
        DropdownMenuItem(value: 'BOTH', child: Text('Ambos · USD y NIO')),
        DropdownMenuItem(value: 'USD', child: Text('Dólares · USD')),
        DropdownMenuItem(value: 'NIO', child: Text('Córdobas · NIO')),
      ],
      onChanged: (value) {
        if (value != null) setState(() => _currency = value);
      },
    );

    final startBtn = OutlinedButton.icon(
      onPressed: () => _pickDate(true),
      icon: const Icon(Icons.calendar_today_outlined, size: 16),
      label: Text('Desde: ${isoDay(_range.start)}'),
    );

    final endBtn = OutlinedButton.icon(
      onPressed: () => _pickDate(false),
      icon: const Icon(Icons.event_outlined, size: 16),
      label: Text('Hasta: ${isoDay(_range.end)}'),
    );

    final yearBtn = TextButton.icon(
      onPressed: () => setState(() {
        _range = _currentYearRange();
        _granularity = PaymentChartGranularity.month;
      }),
      icon: const Icon(Icons.date_range_rounded, size: 16),
      label: const Text('Este año'),
    );

    final monthBtn = TextButton.icon(
      onPressed: () => setState(() {
        _range = _currentMonthRange();
        _granularity = PaymentChartGranularity.day;
      }),
      icon: const Icon(Icons.today_rounded, size: 16),
      label: const Text('Mes actual'),
    );

    switch (tier) {
      case _ViewportTier.desktop:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(flex: 3, child: entityDropdown),
            const SizedBox(width: AppSpace.sm),
            Expanded(flex: 2, child: currencyDropdown),
            const SizedBox(width: AppSpace.sm),
            startBtn,
            const SizedBox(width: AppSpace.sm),
            endBtn,
            const SizedBox(width: AppSpace.micro),
            monthBtn,
            yearBtn,
          ],
        );

      case _ViewportTier.tablet:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(flex: 3, child: entityDropdown),
                const SizedBox(width: AppSpace.sm),
                Expanded(flex: 2, child: currencyDropdown),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [startBtn, endBtn, monthBtn, yearBtn],
            ),
          ],
        );

      case _ViewportTier.mobile:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            entityDropdown,
            const SizedBox(height: AppSpace.sm),
            currencyDropdown,
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                Expanded(child: startBtn),
                const SizedBox(width: AppSpace.sm),
                Expanded(child: endBtn),
              ],
            ),
            Wrap(spacing: AppSpace.sm, children: [monthBtn, yearBtn]),
          ],
        );
    }
  }

  Widget _buildGranularitySelector(_ViewportTier tier) {
    final selector = SegmentedButton<PaymentChartGranularity>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: PaymentChartGranularity.day, label: Text('Día')),
        ButtonSegment(
          value: PaymentChartGranularity.week,
          label: Text('Semana'),
        ),
        ButtonSegment(value: PaymentChartGranularity.month, label: Text('Mes')),
        ButtonSegment(value: PaymentChartGranularity.year, label: Text('Año')),
      ],
      selected: {_granularity},
      onSelectionChanged: (selection) {
        if (selection.isNotEmpty) {
          setState(() => _granularity = selection.first);
        }
      },
    );

    if (tier == _ViewportTier.desktop) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox(width: 440, child: selector),
      );
    }
    return selector;
  }

  Widget _buildFooterNote(_PaymentSeriesResult computed) {
    final isBoth = _currency == 'BOTH';
    final isDebts = _source == PaymentChartSource.debts;
    final notes = <String>[
      isDebts
          ? 'Muestra solo deudas vigentes (capital, intereses, comisiones y seguro pagados).'
          : 'Incluye los abonos/pagos aplicados a tus tarjetas de crédito.',
      'Toca una barra para ver el detalle de los pagos.',
      if (isBoth)
        'En modo Ambos cada moneda se muestra en su valor original.'
      else if (computed.omittedForeign)
        'Algunos pagos en otra moneda sin tasa configurada fueron omitidos.',
    ];
    return Text(
      notes.join(' '),
      style: TextStyle(color: appMuted, fontSize: AppType.caption, height: 1.4),
    );
  }

  _PaymentSeriesResult _computeSeries(List<PaymentChartRecord> activeDebts) {
    final start = dayOnly(_range.start);
    final end = dayOnly(_range.end);

    final bucketOrder = <String>[];
    final bucketLabels = <String, String>{};
    final usdTotals = <String, int>{};
    final nioTotals = <String, int>{};
    final singleTotals = <String, int>{};
    final bucketItems = <String, List<_PaymentDetailItem>>{};

    _seedBuckets(
      start,
      end,
      bucketOrder,
      bucketLabels,
      usdTotals,
      nioTotals,
      singleTotals,
      bucketItems,
    );

    var totalUsdCents = 0;
    var totalNioCents = 0;
    var totalSingleCents = 0;
    var omittedForeign = false;
    final isBoth = _currency == 'BOTH';

    void addPayment({
      required DateTime date,
      required String txCurrency,
      required int amountCents,
      required String title,
      required String subtitle,
    }) {
      final key = _bucketKey(dayOnly(date));
      if (!bucketLabels.containsKey(key)) {
        bucketOrder.add(key);
        bucketLabels[key] = key;
        usdTotals[key] = 0;
        nioTotals[key] = 0;
        singleTotals[key] = 0;
        bucketItems[key] = [];
      }

      if (isBoth) {
        if (txCurrency == 'USD') {
          usdTotals[key] = (usdTotals[key] ?? 0) + amountCents;
          totalUsdCents += amountCents;
        } else {
          nioTotals[key] = (nioTotals[key] ?? 0) + amountCents;
          totalNioCents += amountCents;
        }
        bucketItems[key]!.add(
          _PaymentDetailItem(
            title: title,
            subtitle: subtitle,
            date: date,
            effectiveCurrency: txCurrency,
            effectiveCents: amountCents,
            originalCurrency: txCurrency,
            originalCents: amountCents,
            wasConverted: false,
          ),
        );
      } else {
        var convertedCents = amountCents;
        var wasConverted = false;
        if (txCurrency != _currency) {
          final rate = widget.generalExchangeRate;
          if (rate == null) {
            omittedForeign = true;
            return;
          }
          convertedCents = rate.convert(amountCents, txCurrency, _currency);
          wasConverted = true;
        }
        singleTotals[key] = (singleTotals[key] ?? 0) + convertedCents;
        totalSingleCents += convertedCents;
        bucketItems[key]!.add(
          _PaymentDetailItem(
            title: title,
            subtitle: subtitle,
            date: date,
            effectiveCurrency: _currency,
            effectiveCents: convertedCents,
            originalCurrency: txCurrency,
            originalCents: amountCents,
            wasConverted: wasConverted,
          ),
        );
      }
    }

    if (_source == PaymentChartSource.debts) {
      final debtMap = <String, PaymentChartRecord>{
        for (final debt in activeDebts) '${debt['id']}': debt,
      };
      for (final payment in widget.debtPayments) {
        if (payment['is_voided'] == true) continue;
        final debtId = payment['debt_id']?.toString();
        if (debtId == null || !debtMap.containsKey(debtId)) continue;
        if (_selectedEntityId != null && debtId != _selectedEntityId) continue;

        final rawDate = DateTime.tryParse(
          '${payment['payment_date']}',
        )?.toLocal();
        if (rawDate == null || !includesDay(rawDate, start, end)) continue;

        final totalCents = _debtPaymentCents(payment);
        if (totalCents <= 0) continue;

        final txCurrency =
            payment['currency']?.toString().trim().toUpperCase() ?? '';
        if (txCurrency != 'USD' && txCurrency != 'NIO') continue;

        final debt = debtMap[debtId]!;
        final title = _debtLabel(debt);
        final principal = moneyCents(payment['principal_amount']);
        final interest = moneyCents(payment['interest_amount']);
        final extra =
            moneyCents(payment['fee_amount']) +
            moneyCents(payment['insurance_amount']);
        final parts = <String>[
          if (principal > 0) 'Cap: ${formatMoneyCents(principal, txCurrency)}',
          if (interest > 0) 'Int: ${formatMoneyCents(interest, txCurrency)}',
          if (extra > 0) 'Cargos: ${formatMoneyCents(extra, txCurrency)}',
        ];

        addPayment(
          date: rawDate,
          txCurrency: txCurrency,
          amountCents: totalCents,
          title: title,
          subtitle: parts.isEmpty ? 'Abono de deuda' : parts.join(' · '),
        );
      }
    } else {
      final cardMap = <String, PaymentChartRecord>{
        for (final card in widget.cards) '${card['id']}': card,
      };
      for (final movement in widget.cardMovements) {
        if (movement['is_voided'] == true) continue;
        final type =
            movement['transaction_type']?.toString().trim().toLowerCase() ?? '';
        if (type != 'payment') continue;

        final cardId = movement['credit_card_id']?.toString();
        if (cardId == null) continue;
        if (_selectedEntityId != null && cardId != _selectedEntityId) continue;

        final rawDate = DateTime.tryParse(
          '${movement['transaction_date']}',
        )?.toLocal();
        if (rawDate == null || !includesDay(rawDate, start, end)) continue;

        final amountCents = moneyCents(movement['amount']);
        if (amountCents <= 0) continue;

        final txCurrency =
            movement['currency']?.toString().trim().toUpperCase() ?? '';
        if (txCurrency != 'USD' && txCurrency != 'NIO') continue;

        final card = cardMap[cardId];
        final cardLabel = card == null ? 'Tarjeta' : _cardLabel(card);
        final desc = movement['description']?.toString().trim() ?? '';

        addPayment(
          date: rawDate,
          txCurrency: txCurrency,
          amountCents: amountCents,
          title: desc.isEmpty ? 'Pago de tarjeta' : desc,
          subtitle: cardLabel,
        );
      }
    }

    final buckets = [
      for (final key in bucketOrder)
        _PaymentBarBucket(
          label: bucketLabels[key] ?? key,
          usdCents: math.max(0, usdTotals[key] ?? 0),
          nioCents: math.max(0, nioTotals[key] ?? 0),
          singleCents: math.max(0, singleTotals[key] ?? 0),
          items: bucketItems[key] ?? const [],
        ),
    ];

    return _PaymentSeriesResult(
      buckets: buckets,
      totalUsdCents: totalUsdCents,
      totalNioCents: totalNioCents,
      totalSingleCents: totalSingleCents,
      omittedForeign: omittedForeign,
    );
  }

  void _seedBuckets(
    DateTime start,
    DateTime end,
    List<String> order,
    Map<String, String> labels,
    Map<String, int> usdTotals,
    Map<String, int> nioTotals,
    Map<String, int> singleTotals,
    Map<String, List<_PaymentDetailItem>> bucketItems,
  ) {
    const monthNames = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];

    void addBucket(String key, String label) {
      order.add(key);
      labels[key] = label;
      usdTotals[key] = 0;
      nioTotals[key] = 0;
      singleTotals[key] = 0;
      bucketItems[key] = [];
    }

    switch (_granularity) {
      case PaymentChartGranularity.day:
        final totalDays = end.difference(start).inDays + 1;
        if (totalDays > 120) return;
        for (
          var d = start;
          !d.isAfter(end);
          d = d.add(const Duration(days: 1))
        ) {
          addBucket(_bucketKey(d), '${d.day}/${d.month}');
        }
      case PaymentChartGranularity.week:
        final totalDays = end.difference(start).inDays + 1;
        if (totalDays > 730) return;
        var cursor = _weekStart(start);
        while (!cursor.isAfter(end)) {
          final k = _bucketKey(cursor);
          if (!labels.containsKey(k)) {
            addBucket(k, '${cursor.day} ${monthNames[cursor.month - 1]}');
          }
          cursor = cursor.add(const Duration(days: 7));
        }
      case PaymentChartGranularity.month:
        var cursor = DateTime(start.year, start.month);
        final last = DateTime(end.year, end.month);
        while (!cursor.isAfter(last)) {
          final label = start.year == end.year
              ? monthNames[cursor.month - 1]
              : '${monthNames[cursor.month - 1]} ${cursor.year % 100}';
          addBucket(_bucketKey(cursor), label);
          cursor = DateTime(cursor.year, cursor.month + 1);
        }
      case PaymentChartGranularity.year:
        for (var y = start.year; y <= end.year; y++) {
          addBucket('$y', '$y');
        }
    }
  }

  DateTime _weekStart(DateTime d) =>
      d.subtract(Duration(days: d.weekday - DateTime.monday));

  String _bucketKey(DateTime d) {
    return switch (_granularity) {
      PaymentChartGranularity.day => isoDay(d),
      PaymentChartGranularity.week => isoDay(_weekStart(d)),
      PaymentChartGranularity.month =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}',
      PaymentChartGranularity.year => '${d.year}',
    };
  }
}

class _PaymentDetailItem {
  const _PaymentDetailItem({
    required this.title,
    required this.subtitle,
    required this.date,
    required this.effectiveCurrency,
    required this.effectiveCents,
    required this.originalCurrency,
    required this.originalCents,
    required this.wasConverted,
  });

  final String title;
  final String subtitle;
  final DateTime date;
  final String effectiveCurrency;
  final int effectiveCents;
  final String originalCurrency;
  final int originalCents;
  final bool wasConverted;
}

class _PaymentBarBucket {
  const _PaymentBarBucket({
    required this.label,
    required this.usdCents,
    required this.nioCents,
    required this.singleCents,
    required this.items,
  });

  final String label;
  final int usdCents;
  final int nioCents;
  final int singleCents;
  final List<_PaymentDetailItem> items;
}

class _PaymentSeriesResult {
  const _PaymentSeriesResult({
    required this.buckets,
    required this.totalUsdCents,
    required this.totalNioCents,
    required this.totalSingleCents,
    required this.omittedForeign,
  });

  final List<_PaymentBarBucket> buckets;
  final int totalUsdCents;
  final int totalNioCents;
  final int totalSingleCents;
  final bool omittedForeign;
}

class _DragScrollBehavior extends MaterialScrollBehavior {
  const _DragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class _ResponsivePaymentBarCanvas extends StatefulWidget {
  const _ResponsivePaymentBarCanvas({
    required this.buckets,
    required this.currencyMode,
    required this.usdColor,
    required this.nioColor,
    required this.tier,
    required this.onBucketTap,
    this.forcedHeight,
  });

  final List<_PaymentBarBucket> buckets;
  final String currencyMode;
  final Color usdColor;
  final Color nioColor;
  final _ViewportTier tier;
  final ValueChanged<_PaymentBarBucket> onBucketTap;
  final double? forcedHeight;

  @override
  State<_ResponsivePaymentBarCanvas> createState() =>
      _ResponsivePaymentBarCanvasState();
}

class _ResponsivePaymentBarCanvasState
    extends State<_ResponsivePaymentBarCanvas> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, Rect> _barHitRects = {};

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final target = (pos.pixels + delta).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleTapUp(TapUpDetails details) {
    final pos = details.localPosition;
    for (final entry in _barHitRects.entries) {
      if (entry.value.contains(pos)) {
        widget.onBucketTap(widget.buckets[entry.key]);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBoth = widget.currencyMode == 'BOTH';
    return LayoutBuilder(
      builder: (context, constraints) {
        final chartHeight =
            widget.forcedHeight ??
            switch (widget.tier) {
              _ViewportTier.mobile => 320.0,
              _ViewportTier.tablet => 370.0,
              _ViewportTier.desktop => 430.0,
            };
        final minSlotWidth = switch (widget.tier) {
          _ViewportTier.mobile => isBoth ? 148.0 : 84.0,
          _ViewportTier.tablet => isBoth ? 160.0 : 92.0,
          _ViewportTier.desktop => isBoth ? 172.0 : 100.0,
        };
        final maxBarWidth = switch (widget.tier) {
          _ViewportTier.mobile => isBoth ? 28.0 : 38.0,
          _ViewportTier.tablet => isBoth ? 34.0 : 48.0,
          _ViewportTier.desktop => isBoth ? 40.0 : 56.0,
        };

        final sideAxes = isBoth ? 164.0 : 92.0;
        final desiredWidth = math.max(
          constraints.maxWidth,
          sideAxes + widget.buckets.length * minSlotWidth,
        );
        final canScroll = desiredWidth > constraints.maxWidth + 1;

        final canvasWidget = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: _handleTapUp,
          child: SizedBox(
            width: desiredWidth,
            height: chartHeight,
            child: CustomPaint(
              painter: _PaymentBarsPainter(
                buckets: widget.buckets,
                currencyMode: widget.currencyMode,
                usdColor: widget.usdColor,
                nioColor: widget.nioColor,
                maxBarWidth: maxBarWidth,
                textColor: Theme.of(context).colorScheme.onSurfaceVariant,
                gridColor: Theme.of(context).dividerColor,
                hitRectsOut: _barHitRects,
              ),
            ),
          ),
        );

        if (!canScroll) return canvasWidget;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'Desliza o usa las flechas para ver más',
                  style: TextStyle(color: appMuted, fontSize: AppType.caption),
                ),
                const SizedBox(width: AppSpace.sm),
                IconButton.outlined(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Desplazar a la izquierda',
                  onPressed: () => _scrollBy(-constraints.maxWidth * 0.7),
                  icon: const Icon(Icons.chevron_left_rounded, size: 18),
                ),
                const SizedBox(width: AppSpace.micro),
                IconButton.outlined(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Desplazar a la derecha',
                  onPressed: () => _scrollBy(constraints.maxWidth * 0.7),
                  icon: const Icon(Icons.chevron_right_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            ScrollConfiguration(
              behavior: const _DragScrollBehavior(),
              child: Scrollbar(
                controller: _scrollController,
                thumbVisibility: true,
                trackVisibility: true,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.md),
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    scrollDirection: Axis.horizontal,
                    child: canvasWidget,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PaymentBarsPainter extends CustomPainter {
  const _PaymentBarsPainter({
    required this.buckets,
    required this.currencyMode,
    required this.usdColor,
    required this.nioColor,
    required this.maxBarWidth,
    required this.textColor,
    required this.gridColor,
    required this.hitRectsOut,
  });

  final List<_PaymentBarBucket> buckets;
  final String currencyMode;
  final Color usdColor;
  final Color nioColor;
  final double maxBarWidth;
  final Color textColor;
  final Color gridColor;
  final Map<int, Rect> hitRectsOut;

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    TextStyle style, {
    double? maxWidth,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxWidth ?? double.infinity);
    painter.paint(canvas, offset);
  }

  @override
  void paint(Canvas canvas, Size size) {
    hitRectsOut.clear();
    if (buckets.isEmpty) return;

    final isBoth = currencyMode == 'BOTH';
    const left = 78.0;
    final right = isBoth ? 82.0 : 16.0;
    const top = 30.0;
    const bottom = 38.0;

    final chartWidth = math.max(1.0, size.width - left - right);
    final chartHeight = math.max(1.0, size.height - top - bottom);

    final maxUsd = buckets.fold<int>(1, (m, b) => math.max(m, b.usdCents));
    final maxNio = buckets.fold<int>(1, (m, b) => math.max(m, b.nioCents));
    final maxSingle = buckets.fold<int>(
      1,
      (m, b) => math.max(m, b.singleCents),
    );

    final gridPaint = Paint()
      ..color = gridColor.withAlpha(115)
      ..strokeWidth = 1;
    final axisStyle = TextStyle(
      color: textColor,
      fontSize: AppType.caption,
      fontWeight: FontWeight.w500,
    );

    const gridSteps = 4;
    for (var i = 0; i <= gridSteps; i++) {
      final y = top + chartHeight * i / gridSteps;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width - right, y),
        gridPaint,
      );

      if (isBoth) {
        final usdVal = (maxUsd * (gridSteps - i) / gridSteps).round();
        _drawText(
          canvas,
          _formatTwoDecimals(usdVal),
          Offset(0, y - 7),
          axisStyle.copyWith(color: usdColor),
          maxWidth: left - 6,
        );
        final nioVal = (maxNio * (gridSteps - i) / gridSteps).round();
        _drawText(
          canvas,
          _formatTwoDecimals(nioVal),
          Offset(size.width - right + 6, y - 7),
          axisStyle.copyWith(color: nioColor),
          maxWidth: right - 6,
        );
      } else {
        final val = (maxSingle * (gridSteps - i) / gridSteps).round();
        _drawText(
          canvas,
          _formatTwoDecimals(val),
          Offset(0, y - 7),
          axisStyle,
          maxWidth: left - 6,
        );
      }
    }

    final slot = chartWidth / buckets.length;
    final valueStyle = TextStyle(
      color: textColor,
      fontSize: AppType.caption,
      fontWeight: FontWeight.w700,
    );

    if (isBoth) {
      const gap = 10.0;
      final barWidth = math.min(maxBarWidth, (slot * 0.72 - gap) / 2);
      final groupWidth = barWidth * 2 + gap;
      final usdPaint = Paint()..color = usdColor.withAlpha(220);
      final nioPaint = Paint()..color = nioColor.withAlpha(220);

      for (var i = 0; i < buckets.length; i++) {
        final bucket = buckets[i];
        final slotX = left + slot * i;
        final groupStart = slotX + (slot - groupWidth) / 2;
        Rect? bucketHit;

        if (bucket.usdCents > 0) {
          final h = chartHeight * bucket.usdCents / maxUsd;
          final x = groupStart;
          final y = top + chartHeight - h;
          final rect = Rect.fromLTWH(x, y, barWidth, math.max(4.0, h));
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(5)),
            usdPaint,
          );
          bucketHit = rect.inflate(6);

          final label = _formatTwoDecimals(bucket.usdCents);
          final tp = TextPainter(
            text: TextSpan(
              text: label,
              style: valueStyle.copyWith(color: usdColor),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          tp.paint(
            canvas,
            Offset(x + (barWidth - tp.width) / 2, math.max(2.0, y - 16)),
          );
        }

        if (bucket.nioCents > 0) {
          final h = chartHeight * bucket.nioCents / maxNio;
          final x = groupStart + barWidth + gap;
          final y = top + chartHeight - h;
          final rect = Rect.fromLTWH(x, y, barWidth, math.max(4.0, h));
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(5)),
            nioPaint,
          );
          final inflated = rect.inflate(6);
          bucketHit = bucketHit == null
              ? inflated
              : bucketHit.expandToInclude(inflated);

          final label = _formatTwoDecimals(bucket.nioCents);
          final tp = TextPainter(
            text: TextSpan(
              text: label,
              style: valueStyle.copyWith(color: nioColor),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          tp.paint(
            canvas,
            Offset(x + (barWidth - tp.width) / 2, math.max(2.0, y - 16)),
          );
        }

        if (bucketHit != null) {
          hitRectsOut[i] = bucketHit;
        }

        final labelPainter = TextPainter(
          text: TextSpan(text: bucket.label, style: axisStyle),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        labelPainter.paint(
          canvas,
          Offset(
            slotX + (slot - labelPainter.width) / 2,
            size.height - bottom + 10,
          ),
        );
      }
    } else {
      final barWidth = math.min(maxBarWidth, slot * 0.62);
      final activeColor = currencyMode == 'USD' ? usdColor : nioColor;
      final barPaint = Paint()..color = activeColor.withAlpha(215);

      for (var i = 0; i < buckets.length; i++) {
        final bucket = buckets[i];
        final barHeight = chartHeight * bucket.singleCents / maxSingle;
        final slotX = left + slot * i;
        final x = slotX + (slot - barWidth) / 2;
        final y = top + chartHeight - barHeight;

        if (bucket.singleCents > 0) {
          final rect = Rect.fromLTWH(x, y, barWidth, math.max(4.0, barHeight));
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(6)),
            barPaint,
          );
          hitRectsOut[i] = rect.inflate(6);

          final valText = _formatTwoDecimals(bucket.singleCents);
          final valPainter = TextPainter(
            text: TextSpan(
              text: valText,
              style: valueStyle.copyWith(color: activeColor),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          valPainter.paint(
            canvas,
            Offset(
              slotX + (slot - valPainter.width) / 2,
              math.max(2.0, y - 16),
            ),
          );
        }

        final labelPainter = TextPainter(
          text: TextSpan(text: bucket.label, style: axisStyle),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        labelPainter.paint(
          canvas,
          Offset(
            slotX + (slot - labelPainter.width) / 2,
            size.height - bottom + 10,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaymentBarsPainter oldDelegate) =>
      oldDelegate.buckets != buckets ||
      oldDelegate.currencyMode != currencyMode ||
      oldDelegate.usdColor != usdColor ||
      oldDelegate.nioColor != nioColor ||
      oldDelegate.maxBarWidth != maxBarWidth ||
      oldDelegate.textColor != textColor ||
      oldDelegate.gridColor != gridColor;
}
