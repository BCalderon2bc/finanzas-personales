import '../../core/design_tokens.dart';
import '../../data/financial_payment_repository.dart';
import '../../widgets/payment_recovery.dart';
import '../help/app_help.dart';
import '../../core/status_colors.dart';
import '../../core/app_theme.dart' show appMuted;
import '../../widgets/collapsible_filters.dart';
import '../../widgets/debt_candidate_picker.dart';
import '../person_accounts/receipt_draft_field.dart';
import 'package:flutter/material.dart';
import '../person_accounts/person_receipts_dialog.dart';
import '../../core/supabase_client.dart';
import '../../utils/money.dart';
import '../../data/debt_installment_repository.dart';
import '../../data/card_statement_repository.dart' show statementRows;
import '../../data/card_statement_logic.dart' show shortStatementDate;
import 'debt_installment_plan_dialog.dart';
import 'debt_payment_dialog.dart';

class DebtInstallmentsPage extends StatefulWidget {
  const DebtInstallmentsPage({super.key, required this.debt});
  final Map<String, dynamic> debt;
  @override
  State<DebtInstallmentsPage> createState() => _DebtInstallmentsPageState();
}

class _DebtInstallmentsPageState extends State<DebtInstallmentsPage> {
  DebtInstallmentData? data;
  late Map<String, dynamic> debt;
  bool loading = true,
      saving = false,
      history = false,
      pastInstallments = false;
  String? error;
  int requestId = 0;

  String get debtId => '${widget.debt['id']}';
  String money(int? n) => formatMoneyCents(n, '${debt['currency']}');

  String _normalizeStatus(Object? raw) =>
      raw?.toString().trim().toLowerCase() ?? '';

  bool get _isDebtActive =>
      ['active', 'overdue'].contains(_normalizeStatus(debt['status']));

  @override
  void initState() {
    super.initState();
    debt = Map<String, dynamic>.from(widget.debt);
    load();
  }

  void message(String s) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
    }
  }

  String owner() {
    final id = supabase.auth.currentUser?.id;
    if (id == null) {
      throw StateError('Debes iniciar sesión.');
    }
    return id;
  }

  void same(String id) {
    if (supabase.auth.currentUser?.id != id) {
      throw StateError('La sesión cambió.');
    }
  }

  Future<void> load() async {
    final request = ++requestId;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final uid = owner();
      final results = await Future.wait<Object>([
        loadDebtWorkspace(uid, debtId: debtId, includeArchived: history),
        supabase
            .from('debts')
            .select('id,description,currency,original_amount,status,due_date')
            .eq('id', debtId)
            .eq('user_id', uid)
            .single(),
      ]);
      same(uid);
      if (!mounted || request != requestId) {
        return;
      }
      setState(() {
        data = results[0] as DebtInstallmentData;
        debt = Map<String, dynamic>.from(results[1] as Map);
        loading = false;
      });
    } catch (e) {
      if (mounted && request == requestId) {
        setState(() {
          loading = false;
          error = '$e';
        });
      }
    }
  }

  Future<void> run(Future<void> Function(String) action) async {
    if (loading || saving) {
      return;
    }
    setState(() => saving = true);
    try {
      await action(owner());
      if (mounted) {
        await load();
      }
    } catch (e) {
      message('No se pudo completar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> configure([Map<String, dynamic>? i]) => run((uid) async {
    if (!_isDebtActive) {
      message('La deuda no admite cambios en su estado actual.');
      return;
    }
    final v = await showDialog(
      context: context,
      barrierDismissible: i == null,
      builder: (_) => DebtInstallmentPlanDialog(
        currency: '${debt['currency']}',
        installment: i,
        onSaveEdit: i == null
            ? null
            : (values) async {
                same(uid);
                await supabase.rpc(
                  'update_debt_installment',
                  params: {
                    'p_installment_id': i['id'],
                    'p_amount': values['amount'],
                    'p_due_date': values['first_due'],
                    'p_notes': values['notes'],
                  },
                );
              },
      ),
    );
    if (v == null || !mounted) {
      return;
    }
    same(uid);
    if (i == null) {
      await supabase.rpc(
        'create_debt_installment_plan',
        params: {
          'p_debt_id': debtId,
          'p_amount': v['amount'],
          'p_first_due': v['first_due'],
          'p_count': v['count'],
          'p_month_day': v['day'],
          'p_last_amount': v['last'],
        },
      );
    }
    message(i == null ? 'Calendario guardado.' : 'Cuota actualizada.');
  });

  int get principalRemaining {
    if (_normalizeStatus(debt['status']) == 'paid') return 0;
    return moneyCents(debt['original_amount']) -
        (data!.principalPaid[debtId] ?? 0);
  }

  Future<void> pay(Map<String, dynamic> i) => run((uid) async {
    if (await recoverFinancialPayment(context, uid)) return;
    if (!_isDebtActive) {
      message('La deuda no admite abonos en su estado actual.');
      return;
    }

    final remaining = principalRemaining;
    if (remaining < 0) {
      throw StateError('Los abonos superan el capital original.');
    }
    final rows = await statementRows(
      'accounts',
      'id,name,currency,is_active',
      uid,
    );
    final accounts = rows
        .where(
          (a) => a['is_active'] == true && a['currency'] == debt['currency'],
        )
        .toList();
    if (!mounted) {
      return;
    }
    final v = await showDialog(
      context: context,
      builder: (_) => DebtPaymentDialog(
        currency: '${debt['currency']}',
        remainingCents: remaining,
        accounts: accounts,
        pickExpense: () => pickDebtCandidate(
          context,
          kind: 'expense',
          currency: '${debt['currency']}',
        ),
        installments: [i],
        initialInstallmentId: '${i['id']}',
        expectedTotalCents: data!.progress(i).remaining,
      ),
    );
    if (v == null || !mounted) {
      return;
    }
    same(uid);
    final linked = v['installment_id'];
    final receipt = v.remove(receiptDraftKey) as PendingReceipt?;

    final saved = await confirmFinancialPayment(
      uid,
      v['transaction_id'] == null
          ? 'register_debt_payment_breakdown'
          : 'register_debt_payment_from_expense',
      {
        'p_debt_id': debtId,
        if (v['transaction_id'] == null) 'p_account_id': v['account_id'],
        if (v['transaction_id'] != null)
          'p_transaction_id': v['transaction_id'],
        'p_principal_amount': v['principal_amount'],
        'p_interest_amount': v['interest_amount'],
        'p_fee_amount': v['fee_amount'],
        'p_insurance_amount': v['insurance_amount'],
        if (v['transaction_id'] == null) 'p_payment_date': v['payment_date'],
        'p_reference': v['reference'],
        if (linked != null) 'p_installment_id': linked,
      },
      label: '${debt['description']} · ${debt['currency']}',
      hasReceipt: receipt != null,
    );
    if (mounted) {
      await attachFinancialReceipt(
        context,
        receipt,
        uid,
        'debt_payments',
        saved,
      );
    }
    message('Abono registrado.');
  });

  Future<void> link(Map<String, dynamic> i) => run((uid) async {
    final selected = await pickDebtCandidate(
      context,
      kind: 'payment',
      currency: '${debt['currency']}',
      debtId: debtId,
    );
    if (selected == null || !mounted) return;
    final id = '${selected['id']}';
    same(uid);
    await supabase.rpc(
      'assign_debt_installment_payment',
      params: {'p_installment_id': i['id'], 'p_payment_id': id},
    );
  });

  Future<bool> confirm(String text) async =>
      await showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Confirmar'),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> unlink(String id) => run((uid) async {
    if (!await confirm(
          'El abono seguirá registrado. Solo se quita su aplicación a la cuota.',
        ) ||
        !mounted) {
      return;
    }
    same(uid);
    await supabase.rpc(
      'unassign_debt_installment_payment',
      params: {'p_payment_id': id},
    );
  });

  Future<void> archive() => run((uid) async {
    if (!await confirm(
          'Se archivará el calendario vigente, conservando sus cuotas y pagos. La deuda y los abonos reales no cambian.',
        ) ||
        !mounted) {
      return;
    }
    same(uid);
    await supabase.rpc(
      'archive_debt_installment_plan',
      params: {'p_debt_id': debtId},
    );
  });

  DateTime _dateOnly(DateTime d) {
    final local = d.isUtc ? d.toLocal() : d;
    return DateTime(local.year, local.month, local.day);
  }

  bool _isPastInstallment(Map<String, dynamic> i, DateTime todayStart) {
    if (data!.progress(i).settled) return true;
    final due = DateTime.tryParse('${i['due_date'] ?? ''}');
    if (due == null) return false;
    return _dateOnly(due).isBefore(todayStart);
  }

  Widget installmentCard(Map<String, dynamic> i) {
    final p = data!.progress(i),
        current = i['is_archived'] != true && i['is_voided'] != true;
    final active = _isDebtActive;
    final links = data!.links.where(
      (l) => '${l['installment_id']}' == '${i['id']}',
    );
    final stateColor = appDueColor(
      DateTime.tryParse('${i['due_date']}'),
      settled: p.settled,
      inactive: !current || !active,
    );
    return Card(
      color: stateColor.withValues(alpha: .06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: stateColor.withValues(alpha: .3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Cuota ${i['number']} · ${!current
                  ? 'Histórica'
                  : p.settled
                  ? 'Cubierta'
                  : 'Pendiente'}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: AppType.body,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'Vence: ${shortStatementDate(i['due_date'])}',
              style: TextStyle(color: stateColor, fontWeight: FontWeight.w600),
            ),
            Text('Programado: ${money(moneyCents(i['amount']))}'),
            Text('Abonos vinculados: ${money(p.paid)}'),
            Text(
              'Pendiente: ${money(p.remaining)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if ((i['notes']?.toString() ?? '').isNotEmpty)
              Text('${i['notes']}'),
            if (current)
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: [
                  if (!p.settled && p.remaining != null && active)
                    FilledButton(
                      onPressed: saving ? null : () => pay(i),
                      child: const Text('Registrar abono'),
                    ),
                  TextButton(
                    onPressed: saving ? null : () => link(i),
                    child: const Text('Vincular abono'),
                  ),
                  TextButton(
                    onPressed: saving ? null : () => configure(i),
                    child: const Text('Editar cuota'),
                  ),
                ],
              ),
            if (links.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Abonos vinculados'),
                children: links.map((l) {
                  final values = data!.payments.where(
                    (p) => '${p['id']}' == '${l['payment_id']}',
                  );
                  final tx = values.isEmpty ? null : values.first;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      tx == null
                          ? 'Abono no disponible'
                          : money(debtPaymentTotalCents(tx)),
                    ),
                    subtitle: Text(
                      tx?['is_voided'] == true
                          ? 'Anulado'
                          : shortStatementDate(tx?['payment_date']),
                    ),
                    leading: tx == null
                        ? null
                        : MovementReceiptsButton(
                            table: 'debt_payments',
                            record: tx,
                            iconOnly: true,
                          ),
                    trailing: IconButton(
                      tooltip: 'Quitar vínculo',
                      onPressed: saving
                          ? null
                          : () => unlink('${l['payment_id']}'),
                      icon: const Icon(Icons.link_off),
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    final rows =
        data?.installments.where((i) {
          if ('${i['debt_id']}' != debtId) return false;

          final isArchivedOrVoided =
              i['is_archived'] == true || i['is_voided'] == true;
          if (!history && isArchivedOrVoided) return false;

          final isPast = _isPastInstallment(i, todayStart);
          if (!pastInstallments && isPast) return false;

          return true;
        }).toList() ??
        List.of(const []);
    rows.sort((a, b) => '${a['due_date']}'.compareTo('${b['due_date']}'));

    return GuideScope(
      topic: 'debt_installments',
      ready: !loading && !saving,
      child: Scaffold(
        appBar: AppBar(
          title: GuideAnchor(
            id: 'title',
            child: const Text('Cuotas del préstamo'),
          ),
          actions: [
            const AppHelpButton(topic: 'debt_installments'),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: loading || saving ? null : load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: GuideAnchor(
          id: 'overview',
          child: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : error != null
                    ? ListView(
                        padding: const EdgeInsets.all(AppSpace.lg),
                        children: [
                          Text(error!),
                          TextButton(
                            onPressed: load,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      )
                    : RefreshIndicator(
                        onRefresh: load,
                        child: ListView(
                          padding: const EdgeInsets.all(AppSpace.md),
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            Text(
                              '${debt['description']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: AppType.section,
                              ),
                            ),
                            const SizedBox(height: AppSpace.md),
                            const Text(
                              'El calendario contiene pagos esperados, no deuda adicional. Cada abono conserva su desglose real de capital, intereses y comisiones.',
                            ),
                            const SizedBox(height: AppSpace.md),
                            FilledButton.icon(
                              onPressed: saving || !_isDebtActive
                                  ? null
                                  : () => configure(),
                              icon: const Icon(Icons.calendar_month),
                              label: const Text('Configurar cuotas mensuales'),
                            ),
                            CollapsibleFilters(
                              children: [
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    'Mostrar calendarios anteriores',
                                  ),
                                  value: history,
                                  onChanged: saving || loading
                                      ? null
                                      : (v) {
                                          setState(() => history = v);
                                          load();
                                        },
                                ),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Ver cuotas anteriores'),
                                  subtitle: const Text(
                                    'Incluye cuotas ya cubiertas o de fecha anterior a hoy',
                                  ),
                                  value: pastInstallments,
                                  onChanged: (v) =>
                                      setState(() => pastInstallments = v),
                                ),
                              ],
                            ),
                            if (rows.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(AppSpace.lg),
                                child: Text(
                                  'No hay cuotas pendientes por pagar.',
                                ),
                              ),
                            ...rows.map(installmentCard),
                            TextButton(
                              onPressed: saving ? null : archive,
                              child: const Text('Archivar calendario vigente'),
                            ),
                            Text(
                              'Un abono se vincula completo a una cuota. Vincularlo no descuenta dinero otra vez. Si se anula, deja de cubrirla. '
                              'Si liquidaste el préstamo anticipadamente, revisa y archiva las cuotas futuras que ya no correspondan.',
                              style: TextStyle(
                                fontSize: AppType.caption,
                                color: appMuted,
                              ),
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
