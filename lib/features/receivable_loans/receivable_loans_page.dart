import 'receivable_loan_edit_dialog.dart';
import 'receivable_loan_export_dialog.dart';
import 'dart:developer';

import '../../core/status_colors.dart';
import '../../core/app_theme.dart'
    show appMuted, appNegative, appPositive, primaryColor;
import '../../widgets/collapsible_filters.dart';
import '../person_accounts/receipt_history.dart';
import '../person_accounts/receipt_draft_field.dart';
import '../../widgets/adaptive_layout.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import '../person_accounts/person_receipts_dialog.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase_client.dart';
import '../../utils/money.dart';
import '../../data/receivable_loan_repository.dart';
import '../../data/receivable_loan_logic.dart';
import '../../widgets/void_payment_dialog.dart';
import 'receivable_loan_dialogs.dart';
import 'receivable_loans_summary.dart';

typedef _Row = Map<String, dynamic>;

class ReceivableLoansPage extends StatefulWidget {
  const ReceivableLoansPage({super.key});
  @override
  State<ReceivableLoansPage> createState() => _ReceivableLoansPageState();
}

class _ReceivableLoansPageState extends State<ReceivableLoansPage> {
  List<_Row> loans = [], payments = [], accounts = [], creditCards = [];
  final search = TextEditingController();
  bool loading = true, saving = false;
  String? error;
  String filter = 'pending';
  int requestId = 0;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  void checkSession(String userId) {
    if (supabase.auth.currentUser?.id != userId) {
      throw StateError('La sesión cambió. Actualiza la pantalla.');
    }
  }

  Future<void> loadData() async {
    if (!mounted) {
      return;
    }
    final request = ++requestId;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw StateError('Debes iniciar sesión nuevamente.');
      }
      final data = await loadReceivableLoanData(user.id);
      final accountRows = <_Row>[];
      for (var offset = 0; ; offset += 500) {
        final result = await supabase
            .from('accounts')
            .select('id, name, currency, is_active')
            .eq('user_id', user.id)
            .order('id')
            .range(offset, offset + 499);
        final page = List.of(result.map((e) => _Row.from(e)));
        accountRows.addAll(page);
        if (page.length < 500) {
          break;
        }
      }
      final cardRows = <_Row>[];
      for (var offset = 0; ; offset += 500) {
        final result = await supabase
            .from('credit_cards')
            .select('id, name, card_reference, is_active')
            .eq('user_id', user.id)
            .order('id')
            .range(offset, offset + 499);
        final page = List.of(result.map((e) => _Row.from(e)));
        cardRows.addAll(page);
        if (page.length < 500) {
          break;
        }
      }
      for (final l in data.loans.where((l) => l['is_voided'] != true)) {
        receivablePending(l, data.payments);
      }
      checkSession(user.id);
      if (!mounted || request != requestId) {
        return;
      }
      setState(() {
        loans = data.loans;
        payments = data.payments;
        accounts = accountRows;
        creditCards = cardRows;
        loading = false;
      });
    } catch (e) {
      if (mounted && request == requestId) {
        setState(() {
          error = e.toString();
          loading = false;
        });
      }
    }
  }

  Future<void> createLoan() async {
    // debugger();

    if (loading || saving) {
      return;
    }
    final user = supabase.auth.currentUser;
    if (user == null) {
      message('Debes iniciar sesión nuevamente.');
      return;
    }
    setState(() => saving = true);
    try {
      final data = await showDialog<_Row>(
        context: context,
        builder: (_) => ReceivableLoanFormDialog(
          accounts: accounts,
          creditCards: creditCards,
        ),
      );
      if (data == null || !mounted) {
        return;
      }
      checkSession(user.id);
      final receipt = data.remove(receiptDraftKey) as PendingReceipt?;
      final saved = await supabase.rpc(
        'register_receivable_loan_v2',
        params: data,
      );
      if (receipt != null && mounted) {
        String table = 'receivable_loans';
        Object? id = saved;
        try {
          final row = await supabase
              .from('receivable_loans')
              .select('card_transaction_id')
              .eq('id', saved)
              .eq('user_id', user.id)
              .single();
          if (row['card_transaction_id'] != null) {
            table = 'credit_card_transactions';
            id = row['card_transaction_id'];
          }
        } catch (_) {
          id = null;
        }
        if (mounted) {
          await attachFinancialReceipt(context, receipt, user.id, table, id);
        }
      }
      if (!mounted) {
        return;
      }
      message('Préstamo registrado.');
      await loadData();
    } on PostgrestException catch (e) {
      message(e.message);
    } catch (e) {
      message('No se pudo guardar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> editLoan(_Row loan) async {
    if (loading || saving || loan['is_voided'] == true) return;
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    setState(() => saving = true);
    try {
      final data = await showDialog<_Row>(
        context: context,
        builder: (_) => ReceivableLoanEditDialog(loan: loan),
      );
      if (data == null || !mounted) return;
      checkSession(uid);
      final receipt = data.remove(receiptDraftKey) as PendingReceipt?;
      await supabase.rpc(
        'edit_receivable_loan_details',
        params: {'p_loan_id': loan['id'], ...data},
      );
      checkSession(uid);
      if (receipt != null && mounted) {
        await attachFinancialReceipt(
          context,
          receipt,
          uid,
          loan['card_transaction_id'] == null
              ? 'receivable_loans'
              : 'credit_card_transactions',
          loan['card_transaction_id'] ?? loan['id'],
        );
      }
      if (!mounted) return;
      message('Deuda actualizada.');
      await loadData();
    } catch (e) {
      message('No se pudo actualizar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> collect(_Row loan) async {
    // debugger();

    if (loading || saving || loan['is_voided'] == true) {
      return;
    }
    final user = supabase.auth.currentUser;
    if (user == null) {
      message('Debes iniciar sesión nuevamente.');
      return;
    }
    final available = accounts.where((a) => a['is_active'] == true).toList();
    if (available.isEmpty) {
      message('Necesitas una cuenta activa para recibir el cobro.');
      return;
    }
    setState(() => saving = true);
    try {
      final data = await showDialog<_Row>(
        context: context,
        builder: (_) => ReceivableLoanPaymentDialog(
          loan: loan,
          pendingCents: receivablePending(loan, payments),
          accounts: available,
        ),
      );
      if (data == null || !mounted) {
        return;
      }
      checkSession(user.id);
      final receipt = data.remove(receiptDraftKey) as PendingReceipt?;
      final saved = await supabase.rpc(
        'register_receivable_loan_payment',
        params: data,
      );
      if (mounted) {
        await attachFinancialReceipt(
          context,
          receipt,
          user.id,
          'receivable_loan_payments',
          saved,
        );
      }
      if (!mounted) {
        return;
      }
      message('Cobro registrado.');
      await loadData();
    } on PostgrestException catch (e) {
      message(e.message);
    } catch (e) {
      message('No se pudo guardar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> editPayment(_Row loan, _Row payment) async {
    if (loading ||
        saving ||
        loan['is_voided'] == true ||
        payment['is_voided'] == true) {
      return;
    }
    final user = supabase.auth.currentUser;
    if (user == null) {
      message('Debes iniciar sesión nuevamente.');
      return;
    }
    final available = accounts.where((a) => a['is_active'] == true).toList();
    if (available.isEmpty) {
      message('Necesitas una cuenta activa para recibir el cobro.');
      return;
    }
    setState(() => saving = true);
    try {
      final cleanPayment = _Row.from(payment)..remove('_action');
      final data = await showDialog<_Row>(
        context: context,
        builder: (_) => ReceivableLoanPaymentDialog(
          loan: loan,
          pendingCents: receivablePending(loan, payments),
          accounts: available,
          initialPayment: cleanPayment,
        ),
      );
      if (data == null || !mounted) {
        return;
      }
      checkSession(user.id);
      data.remove(receiptDraftKey);
      await supabase.rpc(
        'edit_receivable_loan_payment',
        params: {'p_payment_id': cleanPayment['id'], ...data},
      );
      if (!mounted) {
        return;
      }
      message('Cobro actualizado.');
      await loadData();
    } on PostgrestException catch (e) {
      message(e.message);
    } catch (e) {
      message('No se pudo actualizar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> voidRecord({_Row? loan, _Row? payment}) async {
    if (loading || saving) {
      return;
    }
    final user = supabase.auth.currentUser;
    if (user == null) {
      message('Debes iniciar sesión nuevamente.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(payment != null ? 'Anular cobro' : 'Anular préstamo'),
        content: Text(
          payment != null
              ? 'Se retirará el capital y los intereses recibidos de la cuenta. El capital volverá a quedar pendiente.'
              : 'Se anula el registro por error. Se retira el descuento de la cuenta o el cargo vinculado en la tarjeta. '
                    'No uses esta opción para registrar una deuda que no te pagaron.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || saving || loading) {
      return;
    }
    setState(() => saving = true);
    try {
      final reason = await showDialog<String>(
        context: context,
        builder: (_) => const VoidPaymentDialog(),
      );
      if (reason == null || !mounted) {
        return;
      }
      checkSession(user.id);
      await supabase.rpc(
        payment != null
            ? 'void_receivable_loan_payment'
            : 'void_receivable_loan',
        params: {
          if (payment != null)
            'p_payment_id': payment['id']
          else
            'p_loan_id': loan!['id'],
          'p_reason': reason,
        },
      );
      if (!mounted) {
        return;
      }
      message('Registro anulado.');
      await loadData();
    } on PostgrestException catch (e) {
      message(e.message);
    } catch (e) {
      message('No se pudo anular: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> deleteLoan(_Row loan) async {
    if (loading || saving) return;
    if (loan['is_voided'] != true) {
      message('Primero anula el préstamo antes de eliminarlo definitivamente.');
      return;
    }
    final user = supabase.auth.currentUser;
    if (user == null) {
      message('Debes iniciar sesión nuevamente.');
      return;
    }
    setState(() => saving = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => DeleteReceivableLoanDialog(loan: loan),
      );
      if (confirmed != true || !mounted) return;
      checkSession(user.id);
      await supabase.rpc(
        'delete_void_receivable_loan',
        params: {'p_loan_id': loan['id'], 'p_confirmation': 'ELIMINAR'},
      );
      checkSession(user.id);
      if (!mounted) return;
      message('Préstamo eliminado definitivamente. Los saldos se conservan.');
      await loadData();
    } on PostgrestException catch (e) {
      message(e.message);
    } catch (e) {
      message('No se pudo eliminar: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  String accountName(dynamic id) {
    for (final a in accounts) {
      if (a['id'].toString() == id?.toString()) {
        return a['name'].toString();
      }
    }
    return 'Cuenta no disponible';
  }

  String creditCardName(dynamic id) {
    for (final c in creditCards) {
      if (c['id'].toString() == id?.toString()) {
        return c['name'].toString();
      }
    }
    return 'Tarjeta no disponible';
  }

  Future<void> history(_Row loan) async {
    final rows =
        payments
            .where((p) => p['loan_id'].toString() == loan['id'].toString())
            .toList()
          ..sort(
            (a, b) => DateTime.parse(
              b['payment_date'].toString(),
            ).compareTo(DateTime.parse(a['payment_date'].toString())),
          );
    final currency = loan['currency'].toString();
    final uid = supabase.auth.currentUser?.id;
    Map<String, int>? counts;
    var filter = ReceiptFilter.all;
    int countFor(_Row row) =>
        counts?['receivable_loan_payments/${row['id']}'] ?? 0;
    Future<void> refreshCounts() async {
      if (uid == null) return;
      try {
        counts = await loadReceiptCounts(
          uid,
          'movement-receipts',
          rows.map((row) => 'receivable_loan_payments/${row['id']}'),
        );
      } catch (_) {
        counts = null;
      }
    }

    await refreshCounts();
    if (!mounted || supabase.auth.currentUser?.id != uid) return;
    final selected = await showDialog<_Row>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text('Cobros · ${loan['borrower_name']}'),
          content: SizedBox(
            width: 550,
            height: MediaQuery.sizeOf(ctx).height * 0.55,
            child: rows.isEmpty
                ? const Center(child: Text('Todavía no registras cobros.'))
                : ListView(
                    children: [
                      if (counts != null)
                        CollapsibleFilters(
                          children: [
                            ReceiptFilterField(
                              value: filter,
                              onChanged: (value) =>
                                  update(() => filter = value),
                            ),
                          ],
                        ),
                      ...rows.where((p) => counts == null || filter.matches(countFor(p))).map((
                        p,
                      ) {
                        final voided = p['is_voided'] == true;
                        final payCurrency =
                            (p['currency']?.toString() ?? '').isEmpty
                            ? currency
                            : p['currency'].toString();
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  '${receivableDate(DateTime.parse(p['payment_date'].toString()).toLocal())}${voided ? ' · Anulado' : ''}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Capital abonado: ${receivableMoney(moneyCents(p['principal_amount']), payCurrency)}',
                                ),
                                if (p['applied_principal_amount'] != null)
                                  Text(
                                    'Aplicado al préstamo: ${receivableMoney(moneyCents(p['applied_principal_amount']), currency)}',
                                  ),
                                Text(
                                  'Intereses: ${receivableMoney(moneyCents(p['interest_amount']), payCurrency)}',
                                ),
                                if (p['exchange_rate'] != null)
                                  Text('Tasa: ${p['exchange_rate']}'),
                                Text('Cuenta: ${accountName(p['account_id'])}'),
                                if ((p['reference']?.toString() ?? '')
                                    .isNotEmpty)
                                  SelectableText(
                                    'Referencia: ${p['reference']}',
                                  ),
                                MovementReceiptsButton(
                                  table: 'receivable_loan_payments',
                                  record: p,
                                  count: countFor(p),
                                  onClosed: () async {
                                    await refreshCounts();
                                    if (ctx.mounted) update(() {});
                                  },
                                ),
                                if (voided) Text('Motivo: ${p['void_reason']}'),
                                if (!voided)
                                  Wrap(
                                    alignment: WrapAlignment.end,
                                    spacing: 8,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () => Navigator.pop(ctx, {
                                          ...p,
                                          '_action': 'edit',
                                        }),
                                        icon: const Icon(Icons.edit_outlined),
                                        label: const Text('Editar'),
                                      ),
                                      TextButton.icon(
                                        onPressed: () => Navigator.pop(ctx, {
                                          ...p,
                                          '_action': 'void',
                                        }),
                                        icon: const Icon(Icons.cancel_outlined),
                                        label: const Text('Anular cobro'),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      final action = selected['_action']?.toString();
      if (action == 'edit') {
        await editPayment(loan, selected);
      } else if (action == 'void') {
        await voidRecord(payment: selected);
      }
    }
  }

  Widget loanCard(_Row loan) {
    final currency = loan['currency'].toString();
    final pending = receivablePending(loan, payments);
    final original = moneyCents(loan['principal_amount']);
    final voided = loan['is_voided'] == true;
    final overdue = receivableOverdue(loan, pending, DateTime.now());
    final color = voided
        ? appMuted
        : overdue
        ? appNegative
        : pending == 0
        ? appPositive
        : appDueColor(DateTime.tryParse('${loan['due_date']}'));
    final due = DateTime.tryParse('${loan['due_date']}');
    final hasPayments = payments.any(
      (p) =>
          p['loan_id'].toString() == loan['id'].toString() &&
          p['is_voided'] != true,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: EdgeInsets.all(compactLayout(context) ? 14 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: color.withAlpha(15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.person_outline_rounded, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loan['borrower_name'].toString(),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        voided
                            ? 'Anulado'
                            : pending == 0
                            ? 'Capital recuperado'
                            : overdue
                            ? 'Capital vencido'
                            : 'Pendiente de cobro',
                        style: TextStyle(color: color, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            MovementReceiptsButton(
              table: loan['card_transaction_id'] == null
                  ? 'receivable_loans'
                  : 'credit_card_transactions',
              record: {
                ...loan,
                'id': loan['card_transaction_id'] ?? loan['id'],
              },
            ),
            if ((loan['description']?.toString() ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(loan['description'].toString()),
              ),
            const SizedBox(height: 16),
            Text(
              voided ? 'Registro sin efecto en saldos' : 'Capital que te deben',
              style: TextStyle(color: appMuted, fontSize: 14),
            ),
            Text(
              receivableMoney(voided ? 0 : pending, currency),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 27,
              ),
            ),
            const SizedBox(height: 10),
            Text('Capital registrado: ${receivableMoney(original, currency)}'),
            if (!voided)
              Text(
                'Recuperado: ${receivableMoney(original - pending, currency)}',
              ),
            const SizedBox(height: 12),
            if (!voided)
              LinearProgressIndicator(
                value: ((original - pending) / original)
                    .clamp(0.0, 1.0)
                    .toDouble(),
                color: color,
                backgroundColor: color.withAlpha(15),
                minHeight: 7,
              ),
            const SizedBox(height: 12),
            Text(
              'Fecha: ${receivableDate(DateTime.parse(loan['loan_date'].toString()).toLocal())}',
            ),
            if (due != null) Text('Vence: ${receivableDate(due)}'),
            if (loan['exchange_rate'] != null)
              Text('Tasa configurada: ${loan['exchange_rate']}'),
            Text(
              loan['is_historical'] == true
                  ? 'Préstamo anterior · sin cargo nuevo'
                  : loan['is_sale_receivable'] == true
                  ? 'Venta / cobro pendiente · sin salida de cuenta'
                  : loan['credit_card_id'] != null
                  ? 'Origen: crédito · ${creditCardName(loan['credit_card_id'])}'
                  : loan['account_id'] == null
                  ? 'Sin cuenta de origen'
                  : 'Origen: cuenta / débito · ${accountName(loan['account_id'])}',
              style: TextStyle(color: appMuted, fontSize: 14),
            ),
            if ((loan['reference']?.toString() ?? '').isNotEmpty)
              SelectableText('Referencia: ${loan['reference']}'),
            if (voided) Text('Motivo: ${loan['void_reason']}'),
            const Divider(height: 28),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (voided)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    onPressed: saving ? null : () => deleteLoan(loan),
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: const Text('Eliminar definitivamente'),
                  ),
                if (!voided)
                  TextButton.icon(
                    onPressed: saving ? null : () => editLoan(loan),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar'),
                  ),
                if (!voided && !hasPayments)
                  TextButton(
                    onPressed: saving ? null : () => voidRecord(loan: loan),
                    child: const Text('Anular registro'),
                  ),
                OutlinedButton.icon(
                  onPressed: loading || saving
                      ? null
                      : () => showDialog<void>(
                          context: context,
                          builder: (_) => ReceivableLoanExportDialog(
                            loanId: '${loan['id']}',
                          ),
                        ),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Compartir / PDF'),
                ),
                TextButton.icon(
                  onPressed: saving ? null : () => history(loan),
                  icon: const Icon(Icons.history),
                  label: const Text('Cobros'),
                ),
                if (!voided)
                  FilledButton.icon(
                    onPressed: saving ? null : () => collect(loan),
                    icon: const Icon(Icons.south_west_rounded),
                    label: const Text('Registrar cobro'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = search.text.trim().toLowerCase();
    final visible =
        loans.where((l) {
          if (query.isNotEmpty &&
              !'${l['borrower_name']} ${l['description'] ?? ''}'
                  .toLowerCase()
                  .contains(query)) {
            return false;
          }
          final voided = l['is_voided'] == true;
          if (filter == 'voided') {
            return voided;
          }
          if (voided) {
            return false;
          }
          final pending = receivablePending(l, payments);
          if (filter == 'pending') {
            return pending > 0;
          }
          if (filter == 'paid') {
            return pending == 0;
          }
          if (filter == 'overdue') {
            return receivableOverdue(l, pending, DateTime.now());
          }
          return true;
        }).toList()..sort(
          (a, b) => a['borrower_name'].toString().toLowerCase().compareTo(
            b['borrower_name'].toString().toLowerCase(),
          ),
        );
    return GuideScope(
      topic: 'receivables',
      ready: !loading && error == null,
      child: Scaffold(
        appBar: AppBar(
          title: GuideAnchor(
            id: 'title',
            child: const Text('Préstamos por cobrar'),
          ),
          actions: [
            const AppHelpButton(topic: 'receivables'),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: loading || saving ? null : loadData,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        bottomNavigationBar: compactLayout(context)
            ? GuideAnchor(
                id: 'add',
                child: CompactActionBar(
                  label: saving ? 'Guardando...' : 'Dinero que presté',
                  onPressed: loading || saving || error != null
                      ? null
                      : createLoan,
                ),
              )
            : null,
        floatingActionButton: compactLayout(context)
            ? null
            : GuideAnchor(
                id: 'add',
                child: FloatingActionButton.extended(
                  onPressed: loading || saving || error != null
                      ? null
                      : createLoan,
                  icon: const Icon(Icons.add),
                  label: Text(saving ? 'Guardando...' : 'Dinero que presté'),
                ),
              ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('No se pudieron cargar los préstamos.'),
                      SelectableText(error!),
                      TextButton(
                        onPressed: loadData,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1050),
                  child: RefreshIndicator(
                    onRefresh: loadData,
                    child: ListView(
                      physics: const ClampingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        compactLayout(context) ? 24 : 110,
                      ),
                      children: [
                        GuideAnchor(
                          id: 'summary',
                          child: ReceivableLoansSummary(
                            loans: loans,
                            payments: payments,
                          ),
                        ),
                        const SizedBox(height: 20),
                        CollapsibleFilters(
                          children: [
                            GuideAnchor(
                              id: 'search',
                              child: TextField(
                                controller: search,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Buscar persona o descripción',
                                  prefixIcon: Icon(Icons.search),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: filter,
                              decoration: const InputDecoration(
                                labelText: 'Mostrar',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'pending',
                                  child: Text('Pendientes'),
                                ),
                                DropdownMenuItem(
                                  value: 'overdue',
                                  child: Text('Vencidos'),
                                ),
                                DropdownMenuItem(
                                  value: 'paid',
                                  child: Text('Capital recuperado'),
                                ),
                                DropdownMenuItem(
                                  value: 'all',
                                  child: Text('Todos los vigentes'),
                                ),
                                DropdownMenuItem(
                                  value: 'voided',
                                  child: Text('Anulados'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => filter = v);
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (visible.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(30),
                            child: Text(
                              'No hay préstamos para este filtro.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ...visible.map(loanCard),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class DeleteReceivableLoanDialog extends StatefulWidget {
  const DeleteReceivableLoanDialog({super.key, required this.loan});
  final _Row loan;
  @override
  State<DeleteReceivableLoanDialog> createState() =>
      _DeleteReceivableLoanDialogState();
}

class _DeleteReceivableLoanDialogState
    extends State<DeleteReceivableLoanDialog> {
  final confirmation = TextEditingController();
  @override
  void dispose() {
    confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Eliminar préstamo definitivamente'),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.loan['borrower_name']}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              'Capital original: ${receivableMoney(moneyCents(widget.loan['principal_amount']), '${widget.loan['currency']}')}',
            ),
            const SizedBox(height: 12),
            const Text(
              'Se eliminará este préstamo anulado y sus cobros anulados. No podrás recuperarlos desde la app. No modifica otra vez los saldos. Si tuvo un cargo en tarjeta, ese cargo permanece anulado en su historial.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmation,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Escribe ELIMINAR para confirmar',
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancelar'),
      ),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
        onPressed: confirmation.text.trim() == 'ELIMINAR'
            ? () => Navigator.pop(context, true)
            : null,
        icon: const Icon(Icons.delete_forever_outlined),
        label: const Text('Eliminar definitivamente'),
      ),
    ],
  );
}
