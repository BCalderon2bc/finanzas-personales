import 'package:flutter/material.dart';
import '../../core/design_tokens.dart';
import '../../core/supabase_client.dart';
import '../../data/finance_read_repository.dart';
import '../../utils/money.dart';
import '../../widgets/adaptive_layout.dart';
import '../../widgets/single_line_amount.dart';
import '../transactions/transaction_details_dialog.dart';
import '../transactions/transaction_tile.dart';
import 'account_month_logic.dart';
import 'account_month_repository.dart';

class AccountMonthPanel extends StatefulWidget {
  const AccountMonthPanel({
    super.key,
    required this.account,
    required this.accounts,
    required this.revision,
    required this.onHistory,
    this.initialMonth,
    this.onMonthChanged,
  });
  final Map<String, dynamic> account;
  final List<Map<String, dynamic>> accounts;
  final int revision;
  final VoidCallback onHistory;
  final DateTime? initialMonth;
  final ValueChanged<DateTime>? onMonthChanged;
  @override
  State<AccountMonthPanel> createState() => _AccountMonthPanelState();
}

class _AccountMonthPanelState extends State<AccountMonthPanel>
    with AutomaticKeepAliveClientMixin<AccountMonthPanel> {
  late DateTime month = accountMonthStart(
    widget.initialMonth ?? DateTime.now(),
  );
  AccountMonthSnapshot? data;
  final rows = <Map<String, dynamic>>[];
  Map<String, dynamic>? cursor;
  bool busy = true, moreBusy = false, hasMore = false;
  String? error, moreError, owner;
  int request = 0;
  String get accountId => '${widget.account['id']}';
  String get currency => '${widget.account['currency']}';
  @override
  bool get wantKeepAlive => true;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant AccountMonthPanel old) {
    super.didUpdateWidget(old);
    if (old.account['id'] != widget.account['id'] ||
        old.account['currency'] != widget.account['currency'] ||
        old.revision != widget.revision)
      load();
  }

  @override
  void dispose() {
    ++request;
    super.dispose();
  }

  Future<void> load() async {
    final token = ++request;
    final uid = supabase.auth.currentUser?.id;
    setState(() {
      busy = true;
      moreBusy = false;
      error = null;
      moreError = null;
      data = null;
      rows.clear();
      cursor = null;
      hasMore = false;
      owner = uid;
    });
    try {
      if (uid == null) throw StateError('Inicia sesión nuevamente.');
      final result = await loadAccountMonth(uid, accountId, currency, month);
      if (!mounted || token != request) return;
      if (supabase.auth.currentUser?.id != uid)
        throw StateError('La sesión cambió. Actualiza la pantalla.');
      setState(() {
        data = result;
        rows.addAll(result.page.rows);
        cursor = result.page.cursor;
        hasMore = result.page.hasMore;
        busy = false;
      });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          error = '$e';
          busy = false;
        });
    }
  }

  Future<void> loadMore() async {
    if (busy || moreBusy || !hasMore || cursor == null) return;
    final token = request, uid = owner, previous = cursor;
    setState(() {
      moreBusy = true;
      moreError = null;
    });
    try {
      if (uid == null || supabase.auth.currentUser?.id != uid)
        throw StateError('La sesión cambió.');
      final page = await loadMovementPage(
        uid,
        accountId: accountId,
        pageSize: 25,
        from: accountMonthStart(month),
        until: accountMonthEnd(month),
        cursor: previous,
      );
      if (!mounted || token != request) return;
      if (supabase.auth.currentUser?.id != uid)
        throw StateError('La sesión cambió. Actualiza la pantalla.');
      for (final row in page.rows) {
        accountMovementEffect(row, accountId, currency);
      }
      final next = page.cursor;
      if (page.hasMore &&
          (next == null || sameAccountMonthCursor(next, previous!))) {
        throw StateError(
          'No se pudo avanzar en la lista. Actualiza los movimientos.',
        );
      }
      setState(() {
        final keys = rows.map(accountMovementKey).toSet();
        rows.addAll(
          page.rows.where((row) => keys.add(accountMovementKey(row))),
        );
        cursor = next;
        hasMore = page.hasMore;
        moreBusy = false;
      });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          moreBusy = false;
          moreError = '$e';
        });
    }
  }

  void selectMonth(DateTime value) {
    final next = accountMonthStart(value);
    if (next == month || next.year < 1900 || next.year > 2100) return;
    setState(() => month = next);
    widget.onMonthChanged?.call(next);
    load();
  }

  Future<void> chooseMonth() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: month,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Selecciona el mes y año',
    );
    if (selected != null && mounted) selectMonth(selected);
  }

  String accountName(dynamic id) =>
      widget.accounts
          .where((a) => '${a['id']}' == '$id')
          .firstOrNull?['name']
          ?.toString() ??
      'Cuenta';
  String label(Map<String, dynamic> row) => switch (row['transaction_type']) {
    'income' => 'Ingreso',
    'expense' => 'Gasto',
    'transfer' => 'Transferencia',
    'deposit' => 'Depósito',
    'withdrawal' => 'Retiro',
    'card_payment' => 'Pago de tarjeta',
    'debt_payment' => 'Abono de deuda',
    'adjustment' => 'Ajuste',
    _ => 'Movimiento',
  };
  Widget movement(Map<String, dynamic> row) {
    final effect = accountMovementEffect(row, accountId, currency);
    return TransactionTile(
      transaction: row,
      label: label(row),
      account: accountName(row['account_id']),
      destination: accountName(row['destination_account_id']),
      category: '',
      displayAmount: effect?.units.abs(),
      displayCurrency: effect?.currency,
      displayIncoming: effect == null ? null : effect.units >= 0,
      receiptCount: (row['receipt_count'] as num?)?.toInt() ?? 0,
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => TransactionDetailsDialog(
          transaction: row,
          account: accountName(row['account_id']),
          destination: accountName(row['destination_account_id']),
          category: '',
        ),
      ),
    );
  }

  Widget total(String title, int amount, Color color) => Container(
    padding: const EdgeInsets.all(AppSpace.md),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .06),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: AppSpace.sm),
        SingleLineAmount(
          text: formatMoneyCents(amount, currency),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final validSession =
        owner != null && owner == supabase.auth.currentUser?.id;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Movimientos de esta cuenta',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar movimientos del mes',
                  onPressed: busy ? null : load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            Text('${widget.account['name']}', style: theme.textTheme.bodySmall),
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Mes anterior',
                  onPressed: () =>
                      selectMonth(DateTime(month.year, month.month - 1)),
                  icon: const Icon(Icons.chevron_left),
                ),
                OutlinedButton.icon(
                  onPressed: chooseMonth,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(accountMonthLabel(month)),
                ),
                IconButton(
                  tooltip: 'Mes siguiente',
                  onPressed: () =>
                      selectMonth(DateTime(month.year, month.month + 1)),
                  icon: const Icon(Icons.chevron_right),
                ),
                TextButton(
                  onPressed: () => selectMonth(DateTime.now()),
                  child: const Text('Mes actual'),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            if (busy)
              const LinearProgressIndicator()
            else if (error != null || !validSession) ...[
              Text(error ?? 'La sesión cambió. Actualiza la pantalla.'),
              TextButton(onPressed: load, child: const Text('Reintentar')),
            ] else if (data != null) ...[
              Text(
                'Totales del mes completo · $currency',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpace.sm),
              AdaptiveColumns(
                minColumnWidth: 280,
                maxColumns: 3,
                children: [
                  total(
                    'Entradas del mes',
                    data!.incoming,
                    const Color(0xFF397455),
                  ),
                  total(
                    'Salidas del mes',
                    data!.outgoing,
                    theme.colorScheme.error,
                  ),
                  total(
                    'Diferencia del mes',
                    data!.net,
                    data!.net < 0
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary,
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                'Incluye transferencias, depósitos, retiros y pagos en la moneda de esta cuenta. '
                'El saldo actual se muestra arriba.',
                style: theme.textTheme.bodySmall,
              ),
              const Divider(height: AppSpace.xl),
              Text(
                '${rows.length} movimientos cargados${hasMore ? ' · hay más' : ''}',
                style: theme.textTheme.bodySmall,
              ),
              const Text('Movimientos más recientes primero'),
              const SizedBox(height: AppSpace.md),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(AppSpace.md),
                  child: Text('No hay movimientos en este mes.'),
                ),
              for (final row in rows) movement(row),
              if (moreError != null)
                Text(
                  moreError!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              if (hasMore)
                OutlinedButton.icon(
                  onPressed: moreBusy ? null : loadMore,
                  icon: moreBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.expand_more),
                  label: Text(
                    moreBusy ? 'Cargando…' : 'Cargar más movimientos',
                  ),
                ),
            ],
            const SizedBox(height: AppSpace.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: widget.onHistory,
                icon: const Icon(Icons.history),
                label: const Text('Ver historial completo'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
