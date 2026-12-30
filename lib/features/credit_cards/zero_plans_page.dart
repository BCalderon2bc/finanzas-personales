import '../../core/design_tokens.dart';
import '../../data/financial_payment_repository.dart';
import '../../widgets/payment_recovery.dart';
import '../../data/zero_installment_charges.dart';
import '../../widgets/collapsible_filters.dart';
import '../person_accounts/receipt_draft_field.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import '../person_accounts/person_receipts_dialog.dart';
import '../../core/supabase_client.dart';
import '../../data/card_statement_repository.dart' show statementRows;
import '../../data/zero_plan_repository.dart';
import '../../utils/money.dart';
import 'credit_card_balances.dart';
import 'zero_plan_form.dart';

class ZeroPlansPage extends StatefulWidget {
  const ZeroPlansPage({super.key, required this.card});
  final Map<String, dynamic> card;
  @override
  State<ZeroPlansPage> createState() => _ZeroPlansPageState();
}

class _ZeroPlansPageState extends State<ZeroPlansPage> {
  final commands = ZeroCommands();
  ZeroPlanData? data;
  Map<String, dynamic>? card;
  List<Map<String, dynamic>> accounts = [],
      categories = [],
      statements = [],
      availableCards = [],
      charges = [];
  bool loading = true, busy = false;
  String planFilter = 'active';
  static const planStates = {
    'active': 'Vigentes',
    'in_cuts': 'Incluidos en cortes',
    'paid': 'Pagados',
    'voided': 'Anulados',
    'all': 'Todos',
  };
  String? error;
  int request = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  void message(String s) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> load() async {
    final req = ++request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final uid = zeroUser();
      final rows = await Future.wait<Object>([
        loadZeroPlans(uid),
        supabase
            .from('credit_cards')
            .select()
            .eq('user_id', uid)
            .eq('id', widget.card['id'])
            .single(),
        statementRows('accounts', 'id,name,currency,is_active', uid),
        statementRows('categories', 'id,name,category_type,is_active', uid),
        statementRows(
          'credit_card_statements',
          'id,credit_card_id,currency,closing_date,due_date,is_archived,is_voided',
          uid,
        ),
        statementRows('credit_cards', 'id,name,currency,is_active', uid),
        loadZeroInstallmentCharges(uid),
      ]);
      zeroSession(uid);
      if (!mounted || req != request) return;
      setState(() {
        data = rows[0] as ZeroPlanData;
        card = Map<String, dynamic>.from(rows[1] as Map);
        accounts = rows[2] as List<Map<String, dynamic>>;
        categories = rows[3] as List<Map<String, dynamic>>;
        statements = rows[4] as List<Map<String, dynamic>>;
        availableCards = rows[5] as List<Map<String, dynamic>>;
        charges = rows[6] as List<Map<String, dynamic>>;
        loading = false;
      });
    } catch (e) {
      if (mounted && req == request)
        setState(() {
          error = '$e';
          loading = false;
        });
    }
  }

  Future<void> run(Future<void> Function() f) async {
    if (busy || loading) return;
    setState(() => busy = true);
    try {
      await f();
      if (mounted) await load();
    } catch (e) {
      message('No se pudo completar: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> add() => run(() async {
    final mode = await zeroForm(
      context,
      '¿Cómo vas a ingresar el plan?',
      const [
        ZeroField(
          'mode',
          'Origen del plan',
          type: 'choice',
          options: {
            'new': 'Compra nueva: sumar el total a la tarjeta',
            'included': 'Plan anterior: pendiente YA incluido en la tarjeta',
            'opening': 'Plan anterior: pendiente NO incluido en la tarjeta',
          },
        ),
      ],
      info:
          'Si ya registraste la compra o su pendiente como deuda inicial, usa YA incluido. Si el saldo de la app no incluye ese pendiente, usa NO incluido: solo añadirá lo que falta. Una compra nueva se registra como gasto una sola vez.',
    );
    if (mode == null || !mounted) return;
    final source = '${mode['mode']}';
    final v = await zeroForm(
      context,
      'Datos del plan tasa cero',
      [
        const ZeroField('description', 'Compra / descripción'),
        const ZeroField(
          'currency',
          'Moneda del plan',
          type: 'choice',
          options: {'NIO': 'Córdobas', 'USD': 'Dólares'},
        ),
        const ZeroField(
          'original_amount',
          'Monto original completo',
          type: 'money',
        ),
        const ZeroField(
          'total_installments',
          'Cantidad TOTAL de cuotas (1 a 120)',
        ),
        if (source != 'new')
          const ZeroField(
            'historical_paid',
            'Cuotas COMPLETAS ya pagadas antes de ingresarlo',
          ),
        const ZeroField(
          'monthly_amount',
          'Cuota mensual del banco (opcional)',
          type: 'money',
          required: false,
        ),
        const ZeroField('purchase_date', 'Fecha de compra', type: 'date'),
        const ZeroField(
          'first_due',
          'Vencimiento de la PRIMERA cuota',
          type: 'date',
        ),
        if (source == 'new')
          ZeroField(
            'category_id',
            'Categoría del gasto',
            type: 'choice',
            required: false,
            options: {
              '': 'Sin categoría',
              for (final c in categories.where(
                (c) =>
                    c['is_active'] == true && c['category_type'] == 'expense',
              ))
                '${c['id']}': '${c['name']}',
            },
          ),
      ],
      initial: {
        'currency': card!['currency'],
        'historical_paid': '0',
        'purchase_date': zeroDate(DateTime.now()),
        'first_due': zeroDate(DateTime.now()),
      },
      info:
          'Tasa de interés 0%. La moneda no se convierte. Indica la fecha de la PRIMERA cuota del plan original, incluso si ya pagaste algunas. Si dejas vacía la cuota mensual, se divide el monto y el último pago absorbe los centavos.',
    );
    if (v == null || !mounted) return;
    final count = int.tryParse('${v['total_installments']}'),
        paid = source == 'new' ? 0 : int.tryParse('${v['historical_paid']}');
    if (count == null || paid == null || paid < 0 || paid >= count)
      throw StateError(
        'Revisa la cantidad de cuotas y las ya pagadas. Debe quedar al menos una pendiente.',
      );
    final amounts = zeroSplit(
      moneyCents(v['original_amount']),
      count,
      monthly: v['monthly_amount'] == null
          ? null
          : moneyCents(v['monthly_amount']),
    );
    final pending = amounts.skip(paid).fold<int>(0, (s, a) => s + a),
        currency = '${v['currency']}';
    final first = DateTime.parse('${v['first_due']}'),
        purchase = DateTime.parse('${v['purchase_date']}');
    if (first.isBefore(purchase))
      throw StateError('La primera cuota no puede vencer antes de la compra.');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Revisar antes de guardar'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${v['description']} · $currency'),
              Text(
                'Original: ${formatMoneyCents(moneyCents(v['original_amount']), currency)}',
              ),
              Text('Pagadas previamente: $paid de $count'),
              Text(
                'Pendiente del plan: ${formatMoneyCents(pending, currency)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                'Próximo vencimiento: ${zeroDateLabel(zeroMonthlyDate(first, paid))}',
              ),
              const SizedBox(height: AppSpace.md),
              Text(
                source == 'included'
                    ? 'Confirmo que este pendiente YA está dentro de la deuda de la app. No cambiará el saldo ni el disponible.'
                    : source == 'opening'
                    ? 'Se añadirá SOLO el pendiente a la deuda inicial y bajará el disponible. No se registrará como gasto nuevo.'
                    : 'Se registrará UNA compra por el monto completo. Subirá la deuda, bajará el disponible y se contará el gasto en la fecha de compra.',
              ),
              const SizedBox(height: AppSpace.sm),
              const Text(
                'Las cuotas se muestran para controlar el plan; no se suman otra vez a la deuda. El pago de un corte puede incluir cuotas y otras compras.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirmar y guardar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    v['total_installments'] = count;
    v['historical_paid'] = paid;
    v['entry_mode'] = source;
    v['credit_card_id'] = card!['id'];
    v['confirmed'] = true;
    v['purchase_timestamp'] = DateTime(
      purchase.year,
      purchase.month,
      purchase.day,
      12,
    ).toUtc().toIso8601String();
    await commands.run('zero_plan_create', {'p_data': v}, operation: true);
    message('Plan registrado sin duplicar cuotas ni pagos anteriores.');
  });
  Future<void> editPlan(Map<String, dynamic> plan) => run(() async {
    if (charges.any((c) => c['plan_id'] == plan['id']))
      throw StateError(
        'Quita los cargos de cuota registrados antes de editar el plan.',
      );

    final sourceTx = data!.transactions
        .where((t) => t['id'] == plan['source_transaction_id'])
        .firstOrNull;
    final v = await zeroForm(
      context,
      'Editar plan tasa cero',
      [
        ZeroField(
          'credit_card_id',
          'Tarjeta del plan',
          type: 'choice',
          options: {
            for (final c in availableCards.where(
              (c) =>
                  c['is_active'] == true || c['id'] == plan['credit_card_id'],
            ))
              '${c['id']}': '${c['name']}',
          },
        ),
        const ZeroField('description', 'Descripción de la compra'),
        const ZeroField(
          'entry_mode',
          'Cómo está registrada la deuda',
          type: 'choice',
          options: {
            'new': 'Compra nueva registrada como gasto',
            'included': 'Pendiente YA incluido en la deuda de tarjeta',
            'opening': 'Pendiente añadido a la deuda inicial',
          },
        ),
        const ZeroField(
          'currency',
          'Moneda del plan',
          type: 'choice',
          options: {'NIO': 'Córdobas', 'USD': 'Dólares'},
        ),
        const ZeroField('original_amount', 'Monto original', type: 'money'),
        const ZeroField(
          'total_installments',
          'Cantidad TOTAL de cuotas (1 a 120)',
        ),
        const ZeroField(
          'historical_paid',
          'Cuotas completas pagadas ANTES de ingresarlo',
        ),
        const ZeroField(
          'monthly_amount',
          'Cuota mensual del banco (vacío: recalcular)',
          type: 'money',
          required: false,
        ),
        const ZeroField('purchase_date', 'Fecha de compra', type: 'date'),
        const ZeroField(
          'first_due',
          'Vencimiento de la PRIMERA cuota original',
          type: 'date',
        ),
        ZeroField(
          'category_id',
          'Categoría (solo para compra nueva)',
          type: 'choice',
          required: false,
          options: {
            '': 'Sin categoría',
            for (final c in categories.where(
              (c) =>
                  c['category_type'] == 'expense' &&
                  (c['is_active'] == true ||
                      c['id'] == sourceTx?['category_id']),
            ))
              '${c['id']}': '${c['name']}',
          },
        ),
      ],
      initial: {...plan, 'category_id': sourceTx?['category_id']},
      info:
          'Los pagos reales se conservan y no se convierten en cuotas históricas. Si usas Compra nueva, las cuotas históricas deben ser 0. Para cambiar moneda o tarjeta quita antes los vínculos de pagos y cortes. No se convierten monedas automáticamente.',
    );
    if (v == null || !mounted) return;
    final n = int.tryParse('${v['total_installments']}'),
        paid = int.tryParse('${v['historical_paid']}');
    if (n == null || paid == null || paid < 0 || paid > n)
      throw StateError('Revisa el total y las cuotas pagadas previamente.');
    if (v['entry_mode'] == 'new' && paid != 0)
      throw StateError(
        'Compra nueva usa cero cuotas históricas. Conserva los pagos reales mediante sus vínculos.',
      );
    final split = zeroSplit(
      moneyCents(v['original_amount']),
      n,
      monthly: v['monthly_amount'] == null
          ? null
          : moneyCents(v['monthly_amount']),
    );
    final pending = split.skip(paid).fold<int>(0, (sum, q) => sum + q),
        curr = '${v['currency']}';
    final purchase = DateTime.parse('${v['purchase_date']}'),
        first = DateTime.parse('${v['first_due']}');
    if (first.isBefore(purchase))
      throw StateError('La primera cuota no puede vencer antes de la compra.');
    final previousContribution = plan['entry_mode'] == 'new'
        ? moneyCents(plan['original_amount'])
        : plan['entry_mode'] == 'opening'
        ? moneyCents(plan['initial_pending'])
        : 0;
    final nextContribution = v['entry_mode'] == 'new'
        ? moneyCents(v['original_amount'])
        : v['entry_mode'] == 'opening'
        ? pending
        : 0;
    final oldName =
        availableCards
            .where((c) => c['id'] == plan['credit_card_id'])
            .firstOrNull?['name'] ??
        'Tarjeta original';
    final newName =
        availableCards
            .where((c) => c['id'] == v['credit_card_id'])
            .firstOrNull?['name'] ??
        'Tarjeta seleccionada';
    final same =
        plan['credit_card_id'] == v['credit_card_id'] &&
        plan['currency'] == curr;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Revisar cambios del plan'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${plan['description']} → ${v['description']}'),
              Text('Tarjeta: $newName'),
              Text(
                'Monto original: ${formatMoneyCents(moneyCents(v['original_amount']), curr)}',
              ),
              Text(
                '$paid de $n cuotas históricas. El resto conserva sus pagos vinculados.',
              ),
              Text(
                'Pendiente antes de restar pagos vinculados: ${formatMoneyCents(pending, curr)}',
              ),
              Text('Primera cuota: ${zeroDateLabel(first)}'),
              const SizedBox(height: AppSpace.md),
              if (same)
                Text(
                  'Variación en la deuda total de tarjeta: ${formatMoneyCents(nextContribution - previousContribution, curr)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                )
              else ...[
                Text(
                  'Se retira el aporte del plan en $oldName: ${formatMoneyCents(previousContribution, '${plan['currency']}')}',
                ),
                Text(
                  'Se registra en $newName: ${formatMoneyCents(nextContribution, curr)}',
                ),
              ],
              const SizedBox(height: AppSpace.sm),
              const Text(
                'YA incluido conserva la deuda que registraste por separado; debes comprobar que el pendiente esté dentro de ella. La edición no mueve ni convierte pagos bancarios, ni modifica los montos de cortes ya registrados. Una compra nueva corregida también actualiza el gasto y su fecha.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Guardar cambios'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    v['total_installments'] = n;
    v['historical_paid'] = paid;
    v['confirmed'] = true;
    v['purchase_timestamp'] = DateTime(
      purchase.year,
      purchase.month,
      purchase.day,
      12,
    ).toUtc().toIso8601String();
    await commands.run('zero_plan_edit', {
      'p_plan_id': plan['id'],
      'p_expected_revision': plan['revision'] ?? 0,
      'p_data': v,
    }, operation: true);
    message('Plan actualizado. Los pagos bancarios se conservan.');
  });

  Future<void> pay(
    Map<String, dynamic> p,
    Map<String, dynamic> i, {
    bool existing = false,
  }) => run(() async {
    final receiptUser = zeroUser();
    if (await recoverFinancialPayment(context, receiptUser)) return;
    final curr = '${p['currency']}', pending = data!.remaining(i);
    final availablePayments = data!.transactions
        .where(
          (t) =>
              t['credit_card_id'] == p['credit_card_id'] &&
              t['currency'] == curr &&
              t['transaction_type'] == 'payment' &&
              t['is_voided'] != true &&
              data!.unassigned(t) > 0,
        )
        .toList();
    final options = {
      for (final a in accounts.where(
        (a) => a['is_active'] == true && a['currency'] == curr,
      ))
        '${a['id']}': '${a['name']} ($curr)',
    };
    if (existing && availablePayments.isEmpty)
      throw StateError(
        'No hay pagos con importe libre en esta tarjeta y moneda.',
      );
    if (!existing && options.isEmpty)
      throw StateError('Necesitas una cuenta activa en $curr.');
    final v = await zeroForm(
      context,
      existing ? 'Vincular pago registrado' : 'Registrar pago de cuota',
      [
        if (existing)
          ZeroField(
            'payment_id',
            'Pago ya registrado',
            type: 'choice',
            options: {
              for (final t in availablePayments)
                '${t['id']}':
                    '${zeroDateLabel(t['transaction_date'])} · Libre ${formatMoneyCents(data!.unassigned(t), curr)} · ${t['description'] ?? ''}',
            },
          )
        else
          ZeroField(
            'account_id',
            'Cuenta de débito / efectivo',
            type: 'choice',
            options: options,
          ),
        const ZeroField(
          'amount',
          'Monto que corresponde a esta cuota',
          type: 'money',
        ),
        if (!existing)
          const ZeroField('date', 'Fecha real del pago', type: 'date'),
      ],
      initial: {
        'amount': (pending / moneyScale).toStringAsFixed(6),
        'date': zeroDate(DateTime.now()),
      },
      attachReceipt: !existing,
      info: existing
          ? 'Solo clasifica parte de un pago existente: NO vuelve a descontar tu cuenta ni la tarjeta.'
          : 'Registra el pago una sola vez: descuenta esta cuenta y reduce la deuda de tarjeta y el pendiente de esta cuota. Si ya anotaste el pago, cancela y usa Vincular pago registrado.',
    );
    if (v == null) return;
    final amount = moneyCents(v['amount']);
    if (amount > pending)
      throw StateError('El monto supera lo pendiente de la cuota.');
    final date = existing ? null : DateTime.parse('${v['date']}');
    final receipt = v.remove(receiptDraftKey) as PendingReceipt?;
    final saved = await confirmFinancialPayment(
      receiptUser,
      'zero_plan_allocate',
      {
        'p_installment_id': i['id'],
        'p_amount': v['amount'],
        'p_payment_id': existing ? v['payment_id'] : null,
        'p_account_id': existing ? null : v['account_id'],
        'p_payment_date': date == null
            ? null
            : DateTime(
                date.year,
                date.month,
                date.day,
                12,
              ).toUtc().toIso8601String(),
      },
      label: '${p['description']} · cuota ${i['number']} · $curr',
      hasReceipt: receipt != null,
    );
    if (mounted)
      await attachFinancialReceipt(
        context,
        receipt,
        receiptUser,
        'credit_card_transactions',
        saved,
      );
    message(
      existing ? 'Pago vinculado sin otro descuento.' : 'Pago registrado.',
    );
  });
  Future<void> registerCharge(
    Map<String, dynamic> p,
    Map<String, dynamic> i,
  ) => run(() async {
    final existing = charges
        .where((c) => c['installment_id'] == i['id'])
        .firstOrNull;
    final values = await zeroForm(
      context,
      existing == null ? 'Registrar cargo de cuota' : 'Editar cargo de cuota',
      const [
        ZeroField('description', 'Descripción'),
        ZeroField('amount', 'Monto cobrado por el banco', type: 'money'),
        ZeroField('date', 'Fecha publicada por el banco', type: 'date'),
        ZeroField('reference', 'Referencia (opcional)', required: false),
      ],
      attachReceipt: true,
      initial: {
        'description':
            existing?['description'] ??
            'Cuota ${i['number']}/${p['total_installments']} · ${p['description']}',
        'amount':
            existing?['amount'] ??
            (moneyCents(i['amount']) / moneyScale).toStringAsFixed(6),
        'date': existing?['charge_date'] ?? zeroDate(DateTime.now()),
        'reference': existing?['reference'] ?? '',
      },
      info:
          '${p['description']} · Cuota ${i['number']} · ${cardMoney(moneyCents(i['amount']), '${p['currency']}')}\nRegistro informativo: la compra completa ya consume el límite. El monto es editable y solo informativo; no modifica la cuota programada. No crea otra compra, no cambia la deuda ni marca la cuota como pagada. Cuando llegue el corte, usa Vincular / quitar corte.',
    );
    if (values == null) return;
    final date = DateTime.parse('${values['date']}');
    if (date.isAfter(DateUtils.dateOnly(DateTime.now())))
      throw StateError('La fecha no puede ser futura.');
    final receipt = values[receiptDraftKey] as PendingReceipt?;
    final uid = zeroUser();
    final saved = await commands.run('register_zero_installment_charge', {
      'p_installment_id': i['id'],
      'p_date': zeroDate(date),
      'p_amount': moneyCents(values['amount']) / moneyScale,
      'p_description': '${values['description']}'.trim(),
      'p_reference': values['reference'] ?? '',
    });
    if (mounted)
      await attachFinancialReceipt(
        context,
        receipt,
        uid,
        'card_zero_installment_charges',
        saved,
      );
    message('Cargo de cuota registrado sin duplicar deuda ni gasto.');
  });
  Future<void> removeCharge(Map<String, dynamic> i) => run(() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Quitar cargo de cuota'),
        content: const Text(
          'Solo quita el registro informativo. Conserva el plan, sus pagos y el vínculo con el corte.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (confirmed == true)
      await commands.run('remove_zero_installment_charge', {
        'p_installment_id': i['id'],
      });
  });
  Future<void> linkStatement(
    Map<String, dynamic> p,
    Map<String, dynamic> i,
  ) => run(() async {
    final v = await zeroForm(
      context,
      'Cuota incluida en un corte',
      [
        ZeroField(
          'statement_id',
          'Estado de cuenta',
          type: 'choice',
          required: false,
          options: {
            '': 'Sin corte vinculado',
            for (final s in statements.where(
              (s) =>
                  s['credit_card_id'] == p['credit_card_id'] &&
                  s['currency'] == p['currency'] &&
                  s['is_voided'] != true &&
                  s['is_archived'] != true,
            ))
              '${s['id']}':
                  'Corte ${zeroDateLabel(s['closing_date'])} · vence ${zeroDateLabel(s['due_date'])}',
          },
        ),
      ],
      initial: {
        'statement_id':
            statements.any(
              (s) =>
                  s['id'] == i['statement_id'] &&
                  s['is_voided'] != true &&
                  s['is_archived'] != true,
            )
            ? i['statement_id']
            : null,
      },
      info:
          'El saldo al corte que registraste del banco debe incluir esta cuota. Vincularla NO aumenta ese saldo ni crea otra compra. Al pagar desde aquí, el pago se vincula también al corte.',
    );
    if (v != null)
      await commands.run('zero_plan_statement', {
        'p_installment_id': i['id'],
        'p_statement_id': v['statement_id'],
      });
  });
  Future<void> voidPlan(Map<String, dynamic> p) => run(() async {
    final v = await zeroForm(
      context,
      'Anular plan creado por error',
      const [ZeroField('reason', 'Motivo')],
      info: p['entry_mode'] == 'included'
          ? 'Se anula el control del plan. La deuda que ya tenías registrada se conserva. Los pagos bancarios se conservan.'
          : 'Se retirará el cargo o deuda inicial que creó este plan. No se anulan los pagos bancarios: si hubo pagos, revisa su historial y corrige esos registros por separado. No uses esta opción para liquidar un plan real.',
    );
    if (v != null)
      await commands.run('zero_plan_void', {
        'p_id': p['id'],
        'p_reason': v['reason'],
      });
  });
  Widget installment(Map<String, dynamic> p, Map<String, dynamic> i) {
    final remaining = data!.remaining(i),
        paid = data!.paid(i),
        curr = '${p['currency']}',
        historical = i['historical_paid'] == true;
    final links = data!.allocations
        .where((a) => a['installment_id'] == i['id'] && a['is_removed'] != true)
        .toList();
    final charge = charges
        .where((c) => c['installment_id'] == i['id'])
        .firstOrNull;
    final statement = statements
        .where((s) => s['id'] == i['statement_id'])
        .firstOrNull;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Cuota ${i['number']} de ${p['total_installments']} · ${zeroDateLabel(i['due_date'])}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              'Monto: ${formatMoneyCents(moneyCents(i['amount']), curr)} · Pagado: ${formatMoneyCents(paid, curr)}',
            ),
            Text(
              historical
                  ? 'Pagada antes de ingresar el plan'
                  : data!.includedInCut(i, statements) && remaining > 0
                  ? 'Incluida en el corte · Se paga desde la tarjeta'
                  : remaining == 0
                  ? 'Cuota cubierta'
                  : 'Pendiente: ${formatMoneyCents(remaining, curr)}',
            ),
            if (charge != null)
              Text(
                'Cargo publicado: ${cardMoney(moneyCents(charge['amount']), curr)} · ${zeroDateLabel(charge['charge_date'])} · Sin efecto adicional en deuda, gasto o límite',
              ),
            if (charge != null)
              MovementReceiptsButton(
                table: 'card_zero_installment_charges',
                record: {...charge, 'is_voided': p['is_voided'] == true},
              ),
            if (i['statement_id'] != null)
              Text(
                'Incluida en corte ${zeroDateLabel(statement?['closing_date'])}${statement?['is_voided'] == true ? ' · ANULADO: revisar vínculo' : ''}',
              ),
            if (!historical && p['is_voided'] != true)
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.micro,
                children: [
                  TextButton.icon(
                    onPressed: busy ? null : () => registerCharge(p, i),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: Text(
                      charge == null
                          ? 'Registrar cargo de cuota'
                          : 'Editar cargo de cuota',
                    ),
                  ),
                  if (charge != null)
                    TextButton(
                      onPressed: busy ? null : () => removeCharge(i),
                      child: const Text('Quitar cargo'),
                    ),
                  if (remaining > 0 && !data!.includedInCut(i, statements)) ...[
                    TextButton(
                      onPressed: busy ? null : () => pay(p, i),
                      child: const Text('Pagar cuota'),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => pay(p, i, existing: true),
                      child: const Text('Vincular pago registrado'),
                    ),
                  ],
                  TextButton(
                    onPressed: busy ? null : () => linkStatement(p, i),
                    child: const Text('Vincular / quitar corte'),
                  ),
                ],
              ),
            ...links.map(
              (a) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${formatMoneyCents(moneyCents(a['amount']), curr)} · ${data!.live(a) ? 'Pago vinculado' : 'Pago anulado / por revisar'}',
                ),
                subtitle: Text(
                  'Pago: ${zeroDateLabel(data!.payment(a['payment_id'])?['transaction_date'])}',
                ),
                leading: data!.payment(a['payment_id']) == null
                    ? null
                    : MovementReceiptsButton(
                        table: 'credit_card_transactions',
                        record: data!.payment(a['payment_id'])!,
                        iconOnly: true,
                      ),
                trailing: IconButton(
                  tooltip: 'Quitar vínculo; conserva el pago bancario',
                  onPressed: busy || p['is_voided'] == true
                      ? null
                      : () => run(() async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                              title: const Text('Quitar vínculo'),
                              content: const Text(
                                'La cuota volverá a quedar pendiente. El pago y su descuento bancario se conservan; solo se quita su asignación a esta cuota.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(c, false),
                                  child: const Text('Cancelar'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(c, true),
                                  child: const Text('Quitar vínculo'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true)
                            await commands.run('zero_plan_unlink', {
                              'p_id': a['id'],
                            });
                        }),
                  icon: const Icon(Icons.link_off),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget discrepancyNotice() {
    final currencies = <String>[];
    for (final currency in cardCurrencies) {
      final tracked = data!.plans
          .where(
            (p) =>
                p['credit_card_id'] == card!['id'] &&
                p['currency'] == currency &&
                p['is_voided'] != true,
          )
          .fold<int>(0, (sum, p) => sum + data!.pending('${p['id']}'));
      final balance = cardBalance(card!, data!.transactions, currency);
      if (balance != null && tracked > balance) currencies.add(currency);
    }
    if (currencies.isEmpty) return const SizedBox.shrink();
    return Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Text(
          'Revisa los pagos o el origen de los planes en ${currencies.join(' / ')}: su pendiente supera la deuda total registrada. Puede haber pagos de tarjeta todavía sin vincular a las cuotas, devoluciones o un plan ingresado dos veces. Vincular un pago existente no vuelve a descontar dinero.',
        ),
      ),
    );
  }

  Widget planCard(Map<String, dynamic> p) {
    final list = data!.forPlan('${p['id']}'),
        pending = data!.pendingOutsideCuts('${p['id']}', statements),
        curr = '${p['currency']}';
    final source = data!.transactions
        .where((t) => t['id'] == p['source_transaction_id'])
        .firstOrNull;
    final inCuts = list
        .where((i) => data!.includedInCut(i, statements))
        .fold<int>(0, (sum, i) => sum + data!.remaining(i));
    final covered = list.where((i) => data!.remaining(i) == 0).length,
        next = list
            .where(
              (i) =>
                  data!.remaining(i) > 0 && !data!.includedInCut(i, statements),
            )
            .firstOrNull;
    final included = list
        .where(
          (i) => data!.remaining(i) > 0 && data!.includedInCut(i, statements),
        )
        .length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${p['description']}${p['is_voided'] == true ? ' · ANULADO' : ''}',
              style: const TextStyle(
                fontSize: AppType.section,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'Original: ${formatMoneyCents(moneyCents(p['original_amount']), curr)} · Interés: 0%',
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                label: Text(planStates[data!.planState(p, statements)]!),
              ),
            ),
            Text(
              '$covered cuotas pagadas · $included incluidas en corte · ${p['total_installments']} en total',
            ),
            Text(
              'Pendiente del plan: ${formatMoneyCents(pending, curr)}',
              style: const TextStyle(
                fontSize: AppType.title,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Incluido en cortes, por pagar al banco: ${formatMoneyCents(inCuts, curr)}',
            ),
            if (next != null)
              Text(
                'Próxima cuota: ${zeroDateLabel(next['due_date'])} · ${formatMoneyCents(data!.remaining(next), curr)}',
              ),
            Text(
              p['entry_mode'] == 'new'
                  ? 'Origen: compra nueva registrada una sola vez'
                  : p['entry_mode'] == 'opening'
                  ? 'Origen: pendiente añadido a deuda inicial'
                  : 'Origen: pendiente ya incluido en tu tarjeta',
              style: const TextStyle(fontSize: AppType.caption),
            ),
            if (source != null)
              MovementReceiptsButton(
                table: 'credit_card_transactions',
                record: source,
              ),
            if (p['is_voided'] == true) Text('Motivo: ${p['void_reason']}'),
            ExpansionTile(
              title: const Text('Ver cuotas, pagos y cortes'),
              children: list.map((i) => installment(p, i)).toList(),
            ),
            if (p['is_voided'] != true)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: busy ? null : () => editPlan(p),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar plan'),
                ),
              ),
            if (p['is_voided'] != true)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: busy ? null : () => voidPlan(p),
                  child: const Text('Anular plan por error'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plans =
        data?.plans
            .where(
              (p) =>
                  p['credit_card_id'] == widget.card['id'] &&
                  (planFilter == 'all' ||
                      data!.planState(p, statements) == planFilter),
            )
            .toList() ??
        [];
    return GuideScope(
      topic: 'zero',
      ready: !loading && error == null,
      child: Scaffold(
        appBar: AppBar(
          title: GuideAnchor(
            id: 'title',
            child: const Text('Planes tasa cero'),
          ),
          actions: [
            if (supabase.auth.currentUser case final user?)
              PaymentRecoveryButton(userId: user.id, onChanged: load),
            const AppHelpButton(topic: 'zero'),
            IconButton(
              onPressed: loading || busy ? null : load,
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: GuideAnchor(
              id: 'add',
              child: FilledButton.icon(
                onPressed: loading || busy || error != null ? null : add,
                icon: const Icon(Icons.add),
                label: Text(busy ? 'Procesando…' : 'Agregar plan tasa cero'),
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 850),
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      physics: const ClampingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.all(AppSpace.md),
                      children: [
                        Text(
                          '${card?['name'] ?? widget.card['name']}',
                          style: const TextStyle(
                            fontSize: AppType.title,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        GuideAnchor(
                          id: 'explanation',
                          child: const Text(
                            'La deuda total y el uso del límite incluyen el capital pendiente de los planes. Las cuotas distribuyen ese capital: no vuelven a sumarlo. El disponible es una estimación; usa la tasa del banco en la tarjeta.',
                          ),
                        ),
                        if (error != null) ...[
                          SelectableText(error!),
                          TextButton(
                            onPressed: load,
                            child: const Text('Reintentar'),
                          ),
                        ] else ...[
                          for (final curr in cardCurrencies)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpace.md),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Deuda TOTAL ${curr == 'NIO' ? 'en córdobas' : 'en dólares'}: ${cardMoney(cardBalance(card!, data!.transactions, curr), curr)}',
                                    ),
                                    Text(
                                      'De esa deuda, pendiente del plan sin incluir en cortes: ${cardMoney(data!.plans.where((p) => p['credit_card_id'] == card!['id'] && p['currency'] == curr && p['is_voided'] != true).fold<int>(0, (s, p) => s + data!.pendingOutsideCuts('${p['id']}', statements)), curr)}',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          Text(
                            'Disponible estimado: ${cardMoney(cardAvailable(card!, cardUsed(card!, data!.transactions)), '${card!['currency']}')}',
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: AppSpace.sm,
                            ),
                            child: Text(
                              'Al vincular una cuota a un corte, sale del pendiente del plan y queda incluida en ese corte. La deuda de la tarjeta se reduce al registrar el pago. Quitar el vínculo devuelve la cuota al pendiente del plan.',
                            ),
                          ),
                          CollapsibleFilters(
                            children: [
                              GuideAnchor(
                                id: 'voided',
                                child: DropdownButtonFormField<String>(
                                  initialValue: planFilter,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Estado del plan',
                                  ),
                                  items: [
                                    for (final state in planStates.entries)
                                      DropdownMenuItem(
                                        value: state.key,
                                        child: Text(state.value),
                                      ),
                                  ],
                                  onChanged: (value) {
                                    if (value != null)
                                      setState(() => planFilter = value);
                                  },
                                ),
                              ),
                            ],
                          ),
                          if (plans.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(AppSpace.lg),
                              child: Text(
                                'No hay planes en el estado seleccionado.',
                              ),
                            ),
                          discrepancyNotice(),
                          ...plans.map(planCard),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
