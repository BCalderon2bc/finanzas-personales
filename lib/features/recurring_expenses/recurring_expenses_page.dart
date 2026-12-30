import '../../core/design_tokens.dart';
import '../../data/recurring_share_logic.dart';
import '../../core/status_colors.dart';
import '../../widgets/collapsible_filters.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';

import '../../core/supabase_client.dart';
import '../../data/period_logic.dart';
import '../../data/financial_settings_repository.dart';
import '../../data/exchange_rate.dart';
import '../../data/person_account_repository.dart';
import '../../utils/money.dart';
import '../../widgets/adaptive_layout.dart';
import '../credit_cards/zero_plan_form.dart';

class RecurringExpensesPage extends StatefulWidget {
  const RecurringExpensesPage({super.key});
  @override
  State<RecurringExpensesPage> createState() => _RecurringExpensesPageState();
}

enum _ExpenseAction { adjustment, edit, delete }

class _RecurringExpensesPageState extends State<RecurringExpensesPage> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  List<Map<String, dynamic>> expenses = [], categories = [];
  Set<(String, String)> checkedMonths = {};
  Map<(String, String), Map<String, dynamic>> monthlyExtras = {};
  Map<(String, String), ({int cents, String currency})> monthlyTotals = {};
  bool loading = true, saving = false, showInactive = false;
  String? error;
  int requestId = 0;
  FinancialSettings? financialSettings;

  @override
  void initState() {
    super.initState();
    load();
  }

  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> load() async {
    final request = ++requestId;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final uid = personUserId();
      final rows = await Future.wait([
        personRows('recurring_expenses', uid),
        personRows('recurring_expense_checks', uid),
        personRows('categories', uid),
        personRows('recurring_expense_monthly_totals', uid),
        personRows('recurring_expense_fixed_extras', uid),
      ]);
      final settings = await loadFinancialSettings();
      checkPersonSession(uid);
      if (!mounted || request != requestId) return;
      rows[0].sort(
        (a, b) => '${a['name']}'.toLowerCase().compareTo(
          '${b['name']}'.toLowerCase(),
        ),
      );
      setState(() {
        expenses = rows[0];
        financialSettings = settings;
        checkedMonths = {
          for (final row in rows[1])
            ('${row['recurring_expense_id']}', '${row['period']}'),
        };
        categories = rows[2];
        monthlyTotals = {
          for (final row in rows[3])
            ('${row['recurring_expense_id']}', '${row['period']}'): (
              cents: moneyCents(row['amount']),
              currency: '${row['currency']}',
            ),
        };
        monthlyExtras = {
          for (final row in rows[4])
            ('${row['recurring_expense_id']}', '${row['period']}'): row,
        };
        loading = false;
      });
    } catch (e) {
      if (mounted && request == requestId)
        setState(() {
          error = '$e';
          loading = false;
        });
    }
  }

  Future<void> run(Future<void> Function(String) action) async {
    if (saving || loading) return;
    setState(() => saving = true);
    try {
      await action(personUserId());
      if (mounted) await load();
    } catch (e) {
      message('No se pudo completar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  bool isVariable(Map<String, dynamic> expense) =>
      expense['tracking_type'] == 'variable';

  bool isChecked(Map<String, dynamic> expense) =>
      checkedMonths.contains(('${expense['id']}', isoDay(month)));

  Future<void> setChecked(Map<String, dynamic> expense, bool checked) async {
    if (saving ||
        loading ||
        error != null ||
        isVariable(expense) ||
        !recurringInMonth(expense, month)) {
      return;
    }
    final id = '${expense['id']}', period = isoDay(month);
    setState(() => saving = true);
    try {
      final uid = personUserId();
      final table = supabase.from('recurring_expense_checks');
      if (checked) {
        await table.upsert(
          {'user_id': uid, 'recurring_expense_id': id, 'period': period},
          onConflict: 'recurring_expense_id,period',
          ignoreDuplicates: true,
        );
      } else {
        await table
            .delete()
            .eq('user_id', uid)
            .eq('recurring_expense_id', id)
            .eq('period', period);
      }
      checkPersonSession(uid);
      if (!mounted) return;
      setState(() {
        if (checked) {
          checkedMonths.add((id, period));
        } else {
          checkedMonths.remove((id, period));
        }
      });
    } catch (e) {
      message('No se pudo guardar la marca del mes: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> edit([Map<String, dynamic>? expense]) => run((uid) async {
    final type = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(
          expense == null
              ? 'Tipo de gasto mensual'
              : 'Editar ${expense['name']}',
        ),
        children: [
          ListTile(
            leading: const Icon(Icons.checklist),
            title: const Text('Fijo'),
            subtitle: const Text('Monto previsto y casilla de pagado'),
            selected: expense != null && !isVariable(expense),
            onTap: () => Navigator.pop(dialogContext, 'fixed'),
          ),
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: const Text('Variable'),
            subtitle: const Text('Acumulado mensual ingresado a mano'),
            selected: expense != null && isVariable(expense),
            onTap: () => Navigator.pop(dialogContext, 'variable'),
          ),
        ],
      ),
    );
    if (type == null || !mounted) return;
    checkPersonSession(uid);
    final variable = type == 'variable';
    final choices = {
      for (final c in categories.where(
        (c) =>
            c['category_type'] == 'expense' &&
            (c['is_active'] == true || c['id'] == expense?['category_id']),
      ))
        '${c['id']}': '${c['name']}',
    };
    if (!variable && choices.isEmpty)
      throw StateError('Primero crea una categoría activa de gasto.');
    final values = await zeroForm(
      context,
      expense == null ? 'Nuevo gasto mensual' : 'Editar gasto mensual',
      [
        const ZeroField('name', 'Nombre del gasto'),
        if (!variable) ...[
          const ZeroField('amount', 'Monto total mensual', type: 'money'),
          const ZeroField(
            'discount_amount',
            'Descuento (opcional)',
            type: 'money',
            zero: true,
            required: false,
          ),
        ],
        const ZeroField(
          'currency',
          'Moneda',
          type: 'choice',
          options: {'NIO': 'Córdobas · NIO', 'USD': 'Dólares · USD'},
        ),
        if (!variable)
          ZeroField(
            'category_id',
            'Categoría de gasto',
            type: 'choice',
            options: choices,
          ),
        if (!variable)
          ZeroField(
            'due_day',
            'Día de vencimiento',
            type: 'choice',
            options: {for (var day = 1; day <= 31; day++) '$day': '$day'},
          ),
        const ZeroField('starts_on', 'Desde', type: 'date'),
        if (!variable)
          const ZeroField(
            'ends_on',
            'Hasta (opcional)',
            type: 'date',
            required: false,
          ),
        const ZeroField('is_active', 'Activo', type: 'bool'),
        const ZeroField('notes', 'Notas (opcional)', required: false),
      ],
      initial: {
        'currency': 'NIO',
        'starts_on': isoDay(variable ? month : DateTime.now()),
        'is_active': true,
        ...?expense,
        'due_day': '${expense?['due_day'] ?? 1}',
        'amount': expense != null && (expense['split_count'] as num? ?? 1) > 1
            ? (moneyCents(expense['amount']) +
                      moneyCents(expense['discount_amount'] ?? 0)) /
                  moneyScale
            : expense?['gross_amount'] ?? expense?['amount'] ?? '',
        'discount_amount': expense?['discount_amount'] ?? 0,
      },
      info: variable
          ? 'Es un control informativo. Después podrás editar el acumulado del mes en la tarjeta.'
          : 'Monto mensual previsto = monto total − descuento. Es una previsión; registra tu gasto real en Movimientos. El ajuste del mes se aplica después.',
    );
    if (values == null || !mounted) return;
    checkPersonSession(uid);
    final total = variable ? 0 : moneyCents(values['amount']);
    final discount = variable ? 0 : moneyCents(values['discount_amount'] ?? 0);
    const people = 1;
    final own = variable ? 0 : recurringOwnShare(total, discount, people);
    final data = {
      ...values,
      'gross_amount': variable ? null : total / moneyScale,
      'discount_amount': discount / moneyScale,
      'split_count': people,
      if (!variable) 'amount': own / moneyScale,
      'tracking_type': type,
      'due_day': variable ? null : int.parse('${values['due_day']}'),
      if (variable) ...{'amount': null, 'category_id': null, 'ends_on': null},
      'notes': values['notes'] ?? '',
    };
    if (expense != null &&
        values['currency'] != expense['currency'] &&
        monthlyExtras.values.any(
          (extra) =>
              extra['recurring_expense_id'] == expense['id'] &&
              moneyCents(extra['amount']) != 0,
        )) {
      throw StateError(
        'Este gasto tiene extras mensuales en su moneda actual. Crea otro gasto para usar otra moneda.',
      );
    }
    if (expense == null) {
      await supabase.from('recurring_expenses').insert({
        ...data,
        'user_id': uid,
      });
    } else {
      await supabase
          .from('recurring_expenses')
          .update(data)
          .eq('id', expense['id'])
          .eq('user_id', uid)
          .select('id')
          .single();
    }
  });

  Future<void> deleteExpense(Map<String, dynamic> expense) async {
    if (saving || loading || error != null) return;
    final owner = supabase.auth.currentUser?.id;
    if (owner == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Eliminar ${expense['name']}'),
        content: const Text(
          'Se eliminará el gasto de la lista junto con sus marcas y acumulados de todos los meses. Los registros de Movimientos se conservan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar gasto'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || error != null) return;
    await run((uid) async {
      checkPersonSession(owner);
      final deleted = await supabase
          .from('recurring_expenses')
          .delete()
          .eq('id', expense['id'])
          .eq('user_id', uid)
          .select('id')
          .maybeSingle();
      checkPersonSession(uid);
      message(
        deleted == null
            ? 'El gasto ya no está disponible.'
            : 'Gasto eliminado.',
      );
    });
  }

  Widget expenseMenu(Map<String, dynamic> expense) =>
      PopupMenuButton<_ExpenseAction>(
        tooltip: 'Opciones de ${expense['name']}',
        enabled: !saving,
        onSelected: (action) async {
          switch (action) {
            case _ExpenseAction.adjustment:
              await editExtra(expense);
            case _ExpenseAction.edit:
              await edit(expense);
            case _ExpenseAction.delete:
              await deleteExpense(expense);
          }
        },
        itemBuilder: (_) => [
          if (recurringInMonth(expense, month))
            PopupMenuItem(
              value: _ExpenseAction.adjustment,
              child: Text(
                extraCents(expense) != 0
                    ? 'Editar ajuste del mes'
                    : 'Agregar ajuste del mes',
              ),
            ),
          const PopupMenuItem(
            value: _ExpenseAction.edit,
            child: Text('Editar gasto'),
          ),
          const PopupMenuItem(
            value: _ExpenseAction.delete,
            child: Text('Eliminar gasto'),
          ),
        ],
      );

  Future<void> editMonthlyTotal(Map<String, dynamic> expense) async {
    if (saving || loading || error != null) return;
    final id = '${expense['id']}', period = isoDay(month);
    final saved = monthlyTotals[(id, period)];
    final currency = saved?.currency ?? '${expense['currency']}';
    setState(() => saving = true);
    try {
      final uid = personUserId();
      final values = await zeroForm(
        context,
        'Acumulado de ${expense['name']}',
        [
          ZeroField(
            'amount',
            'Acumulado base del mes ($currency)',
            type: 'money',
            zero: true,
          ),
        ],
        initial: {
          'amount': (((saved?.cents ?? 0) - extraCents(expense)) / moneyScale)
              .toStringAsFixed(6),
        },
        info:
            'Escribe el acumulado base. Reemplaza al anterior; el ajuste del mes se aplica por separado al total mostrado.',
      );
      if (values == null || !mounted) return;
      checkPersonSession(uid);
      final cents = moneyCents(values['amount']) + extraCents(expense);
      if (cents < 0)
        throw StateError('El ajuste deja el total por debajo de cero.');
      await supabase.rpc(
        'set_recurring_variable_total',
        params: {
          'p_expense': id,
          'p_period': period,
          'p_amount': cents / moneyScale,
          'p_currency': currency,
        },
      );
      checkPersonSession(uid);
      if (mounted)
        setState(
          () =>
              monthlyTotals[(id, period)] = (cents: cents, currency: currency),
        );
    } catch (e) {
      message('No se pudo guardar el acumulado: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget variableCard(Map<String, dynamic> expense, {required bool inMonth}) {
    final theme = Theme.of(context);
    final total = monthlyTotals[('${expense['id']}', isoDay(month))];
    final amount = formatMoneyCents(
      total?.cents ?? 0,
      total?.currency ?? '${expense['currency']}',
    );
    final notes = '${expense['notes'] ?? ''}'.trim();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.md,
          AppSpace.sm,
          AppSpace.sm,
          AppSpace.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${expense['name']}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                expenseMenu(expense),
              ],
            ),
            const Text('Gastado este mes'),
            Text(amount, style: theme.textTheme.titleLarge),
            if (extraCents(expense) != 0)
              Text(
                'Ajuste del mes: ${formatMoneyCents(extraCents(expense), total?.currency ?? '${expense['currency']}')}',
              ),
            if (notes.isNotEmpty) Text(notes),
            if (inMonth)
              TextButton.icon(
                onPressed: saving ? null : () => editMonthlyTotal(expense),
                icon: const Icon(Icons.edit_note),
                label: const Text('Actualizar acumulado'),
              )
            else
              Text(expense['is_active'] == true ? 'Fuera del mes' : 'Pausado'),
          ],
        ),
      ),
    );
  }

  Future<void> configureRate() => run((uid) async {
    final values = await zeroForm(
      context,
      'Tasa de cambio del sistema',
      const [ZeroField('rate', 'Córdobas por un dólar')],
      initial: {'rate': financialSettings?.rate.decimal ?? ''},
    );
    if (values == null || !mounted) return;
    final rate = ExchangeRate.tryParse('${values['rate']}');
    if (rate == null)
      throw StateError('Ingresa una tasa positiva con hasta seis decimales.');
    await saveFinancialSettings(rate, uid);
  });

  void changeMonth(int offset) {
    setState(() => month = DateTime(month.year, month.month + offset));
  }

  int extraCents(Map<String, dynamic> expense) {
    final extra = monthlyExtras[('${expense['id']}', isoDay(month))];
    return extra == null ? 0 : moneyCents(extra['amount']);
  }

  Future<void> editExtra(Map<String, dynamic> expense) => run((uid) async {
    final period = isoDay(month);
    final extra = monthlyExtras[('${expense['id']}', period)];
    final values = await zeroForm(
      context,
      'Ajuste de ${expense['name']}',
      const [
        ZeroField(
          'amount',
          'Ajuste del mes (+ o −)',
          type: 'money',
          zero: true,
          signed: true,
        ),
        ZeroField('reason', 'Motivo (opcional)', required: false),
      ],
      initial: {
        'amount':
            ((extra == null ? 0 : moneyCents(extra['amount'])) / moneyScale)
                .toStringAsFixed(6),
        'reason': extra?['reason'] ?? '',
      },
      info:
          'Un valor positivo aumenta el total y uno negativo lo reduce solo en este mes. Ejemplo: -25 para reducir una cuota de 100 a 75. Usa 0 para quitar el ajuste. Registra el pago real en Movimientos.',
    );
    if (values == null || !mounted) return;
    checkPersonSession(uid);
    final baseAmount = isVariable(expense)
        ? (monthlyTotals[('${expense['id']}', period)]?.cents ?? 0) -
              extraCents(expense)
        : moneyCents(expense['amount']);
    if (baseAmount + moneyCents(values['amount']) < 0) {
      throw StateError(
        'El ajuste no puede dejar el total del mes por debajo de cero.',
      );
    }
    await supabase.rpc(
      isVariable(expense)
          ? 'set_recurring_variable_extra'
          : 'set_recurring_fixed_extra',
      params: {
        'p_expense': expense['id'],
        'p_period': period,
        'p_amount': moneyCents(values['amount']) / moneyScale,
        'p_currency': isVariable(expense)
            ? (monthlyTotals[('${expense['id']}', period)]?.currency ??
                  expense['currency'])
            : expense['currency'],
        'p_reason': values['reason'] ?? '',
      },
    );
    checkPersonSession(uid);
  });

  Widget serviceCard(Map<String, dynamic> expense, {required bool inMonth}) {
    final checked = isChecked(expense);
    final stateColor = appDueColor(
      recurringDue(expense, month),
      settled: checked,
      inactive: !inMonth,
    );
    final theme = Theme.of(context);
    final extra = extraCents(expense);
    final extraRow = monthlyExtras[('${expense['id']}', isoDay(month))];
    final amount = formatMoneyCents(
      moneyCents(expense['amount']) + extra,
      '${expense['currency']}',
    );
    final notes = '${expense['notes'] ?? ''}'.trim();
    final currency = '${expense['currency']}';
    final discount = moneyCents(expense['discount_amount'] ?? 0);
    final hasDiscount =
        discount > 0 || (expense['split_count'] as num? ?? 1) > 1;
    final reason = '${extraRow?['reason'] ?? ''}'.trim();
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.micro,
              AppSpace.sm,
              AppSpace.micro,
              AppSpace.md,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  label:
                      '${checked ? 'Desmarcar' : 'Marcar'} ${expense['name']} como pagado',
                  child: Checkbox(
                    value: checked,
                    onChanged: inMonth && !saving
                        ? (value) => setChecked(expense, value == true)
                        : null,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpace.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight:
                                MediaQuery.textScalerOf(context).scale(
                                  theme.textTheme.bodyMedium?.fontSize ?? 16,
                                ) *
                                (theme.textTheme.bodyMedium?.height ?? 1.4) *
                                2,
                          ),
                          child: Tooltip(
                            message: '${expense['name']}',
                            child: Text(
                              '${expense['name']}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Text(
                          amount,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Text(
                          inMonth
                              ? '${checked ? 'Pagado · vence' : 'Vence'} el día ${recurringDue(expense, month).day}'
                              : expense['is_active'] == true
                              ? 'Fuera del mes'
                              : 'Pausado',
                          style: TextStyle(
                            color: stateColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                expenseMenu(expense),
              ],
            ),
          ),
          ExpansionTile(
            key: PageStorageKey('recurring-details-${expense['id']}'),
            tilePadding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            childrenPadding: const EdgeInsets.fromLTRB(
              AppSpace.md,
              0,
              AppSpace.md,
              AppSpace.md,
            ),
            title: const Text('Ver desglose'),
            shape: const Border(),
            collapsedShape: const Border(),
            children: [
              if (hasDiscount) ...[
                summaryLine(
                  'Monto total',
                  (expense['split_count'] as num? ?? 1) > 1
                      ? moneyCents(expense['amount']) + discount
                      : moneyCents(
                          expense['gross_amount'] ?? expense['amount'],
                        ),
                  currency,
                ),
                if (discount > 0) summaryLine('Descuento', -discount, currency),
              ],
              summaryLine(
                'Previsto mensual',
                moneyCents(expense['amount']),
                currency,
              ),
              if (extra != 0) summaryLine('Ajuste del mes', extra, currency),
              if (reason.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: AppSpace.micro,
                      bottom: AppSpace.sm,
                    ),
                    child: Text(reason),
                  ),
                ),
              const Divider(),
              summaryLine(
                'Total del mes',
                moneyCents(expense['amount']) + extra,
                currency,
                total: true,
              ),
              if (notes.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpace.sm),
                    child: Text(notes),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget summaryLine(
    String label,
    int cents,
    String currency, {
    bool total = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.micro),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: AppSpace.md),
        Text(
          formatMoneyCents(cents, currency),
          style: total
              ? Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
              : Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );

  Widget monthlySummary(
    Map<String, int> fixed,
    Map<String, int> variable,
    Map<String, int> pending,
  ) {
    final theme = Theme.of(context);
    final totals = {
      for (final currency in ['USD', 'NIO'])
        currency: fixed[currency]! + variable[currency]!,
    };
    final settings = financialSettings;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: AdaptiveColumns(
          minColumnWidth: 300,
          maxColumns: 3,
          spacing: AppSpace.lg,
          children: [
            for (final currency in ['USD', 'NIO'])
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    currency == 'USD' ? 'Dólares' : 'Córdobas',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpace.sm),
                  summaryLine('Fijos previstos', fixed[currency]!, currency),
                  summaryLine(
                    'Variables registrados',
                    variable[currency]!,
                    currency,
                  ),
                  summaryLine(
                    'Pendiente previsto',
                    pending[currency]!,
                    currency,
                  ),
                  const Divider(height: 16),
                  summaryLine(
                    'Total del mes',
                    totals[currency]!,
                    currency,
                    total: true,
                  ),
                ],
              ),
            Container(
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withValues(alpha: .4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Fijos + variables · total combinado',
                    style: theme.textTheme.titleSmall,
                  ),
                  if (settings != null) ...[
                    const SizedBox(height: AppSpace.sm),
                    for (final currency in ['USD', 'NIO'])
                      summaryLine(
                        currency == 'USD' ? 'En dólares' : 'En córdobas',
                        settings.rate.convert(totals['USD']!, 'USD', currency) +
                            settings.rate.convert(
                              totals['NIO']!,
                              'NIO',
                              currency,
                            ),
                        currency,
                        total: true,
                      ),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      'Tasa: C\$ ${settings.rate.decimal} por \$1',
                      style: theme.textTheme.bodySmall,
                    ),
                  ] else
                    TextButton.icon(
                      onPressed: saving ? null : configureRate,
                      icon: const Icon(Icons.currency_exchange),
                      label: const Text('Definir tasa'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget section(
    String title,
    List<Map<String, dynamic>> items, {
    bool inMonth = true,
  }) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$title · ${items.length}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpace.sm),
        AdaptiveColumns(
          minColumnWidth: 340,
          maxColumns: 3,
          children: [
            for (final item in [
              ...items.where((item) => item['currency'] == 'USD'),
              ...items.where((item) => item['currency'] != 'USD'),
            ])
              if (isVariable(item))
                variableCard(item, inMonth: inMonth)
              else
                serviceCard(item, inMonth: inMonth),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pending = <Map<String, dynamic>>[],
        paid = <Map<String, dynamic>>[],
        inactive = <Map<String, dynamic>>[],
        variables = <Map<String, dynamic>>[];
    final plannedAmounts = {'NIO': 0, 'USD': 0};
    final pendingAmounts = {'NIO': 0, 'USD': 0};
    final variableAmounts = {'NIO': 0, 'USD': 0};
    final period = isoDay(month);
    var hasVariableTotals = false;
    final variableIds = {
      for (final expense in expenses.where(isVariable)) '${expense['id']}',
    };
    for (final entry in monthlyTotals.entries) {
      if (entry.key.$2 != period || !variableIds.contains(entry.key.$1)) {
        continue;
      }
      final total = entry.value;
      final subtotal = variableAmounts[total.currency];
      if (subtotal == null) continue;
      variableAmounts[total.currency] = subtotal + total.cents;
      hasVariableTotals = true;
    }
    for (final expense in expenses) {
      if (!recurringInMonth(expense, month)) {
        inactive.add(expense);
        continue;
      }
      if (isVariable(expense)) {
        variables.add(expense);
        continue;
      }
      final currency = '${expense['currency']}';
      final amount = moneyCents(expense['amount']) + extraCents(expense);
      plannedAmounts[currency] = plannedAmounts[currency]! + amount;
      if (isChecked(expense)) {
        paid.add(expense);
      } else {
        pending.add(expense);
        pendingAmounts[currency] = pendingAmounts[currency]! + amount;
      }
    }
    pending.sort(
      (a, b) => recurringDue(a, month).compareTo(recurringDue(b, month)),
    );
    final count = pending.length + paid.length;
    final compact = compactLayout(context);
    final add = loading || saving || error != null ? null : () => edit();
    const months = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];
    return GuideScope(
      topic: 'recurring',
      ready: !loading && !saving,
      child: Scaffold(
        appBar: AppBar(
          title: GuideAnchor(
            id: 'title',
            child: const Text('Gastos fijos y suscripciones'),
          ),
          actions: [
            const AppHelpButton(topic: 'recurring'),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: loading || saving ? null : load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        bottomNavigationBar: compact
            ? CompactActionBar(label: 'Nuevo gasto mensual', onPressed: add)
            : null,
        floatingActionButton: compact
            ? null
            : FloatingActionButton.extended(
                onPressed: add,
                icon: const Icon(Icons.add),
                label: const Text('Nuevo gasto mensual'),
              ),
        body: GuideAnchor(
          id: 'overview',
          child: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: widePageMaxWidth),
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: () async {
                          if (!saving) await load();
                        },
                        child: ListView(
                          primary: false,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            pageGutter(context),
                            AppSpace.md,
                            pageGutter(context),
                            compact ? AppSpace.lg : 100,
                          ),
                          children: [
                            if (error case final problem?) ...[
                              const Text('No se pudo cargar la lista mensual.'),
                              SelectableText(problem),
                              TextButton(
                                onPressed: load,
                                child: const Text('Reintentar'),
                              ),
                            ] else ...[
                              Card(
                                margin: EdgeInsets.zero,
                                color: theme.colorScheme.primaryContainer,
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpace.md),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          IconButton(
                                            tooltip: 'Mes anterior',
                                            onPressed: saving
                                                ? null
                                                : () => changeMonth(-1),
                                            icon: const Icon(
                                              Icons.chevron_left,
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              '${months[month.month - 1]} ${month.year}',
                                              textAlign: TextAlign.center,
                                              style: theme.textTheme.titleLarge,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Mes siguiente',
                                            onPressed: saving
                                                ? null
                                                : () => changeMonth(1),
                                            icon: const Icon(
                                              Icons.chevron_right,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (count > 0) ...[
                                        Text(
                                          '${paid.length} de $count gastos fijos marcados como pagados',
                                          style: theme.textTheme.titleSmall,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              if (count > 0 ||
                                  variables.isNotEmpty ||
                                  hasVariableTotals) ...[
                                const SizedBox(height: AppSpace.md),
                                monthlySummary(
                                  plannedAmounts,
                                  variableAmounts,
                                  pendingAmounts,
                                ),
                                if (paid.isNotEmpty) section('Pagados', paid),
                                if (pending.isNotEmpty)
                                  section('Pendientes', pending),
                              ],
                              if (variables.isNotEmpty)
                                section('Gastos variables', variables),
                              if (count == 0 &&
                                  variables.isEmpty &&
                                  !hasVariableTotals)
                                const Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: AppSpace.lg,
                                  ),
                                  child: Text(
                                    'No hay servicios activos para este mes. Puedes agregar agua, luz, internet u otra suscripción.',
                                  ),
                                ),
                              if (inactive.isNotEmpty) ...[
                                const SizedBox(height: AppSpace.md),
                                CollapsibleFilters(
                                  children: [
                                    SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text(
                                        'Mostrar servicios pausados o fuera del mes',
                                      ),
                                      value: showInactive,
                                      onChanged: (value) =>
                                          setState(() => showInactive = value),
                                    ),
                                  ],
                                ),
                                if (showInactive)
                                  section(
                                    'Otros servicios',
                                    inactive,
                                    inMonth: false,
                                  ),
                              ],
                            ],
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
