import 'dart:developer';

import '../../widgets/collapsible_filters.dart';
import '../../data/transaction_repository.dart';
import '../person_accounts/receipt_draft_field.dart';
import '../../widgets/adaptive_layout.dart';
import '../help/app_help.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase_client.dart';
import '../../utils/money.dart';
import '../../data/debt_installment_repository.dart';
import '../../data/card_statement_logic.dart' show shortStatementDate;
import 'debt_installments_page.dart';
import 'debt_card.dart';
import 'debt_form_dialog.dart';
import 'debt_payment_dialog.dart';
import 'debt_payments_page.dart';
import 'debt_edit_dialog.dart';
import 'debt_due_status.dart';
import 'debts_summary.dart';
import 'loan_simulator_dialog.dart';

enum DebtSort { dueAsc, dueDesc, debtDesc, debtAsc }

class DebtsPage extends StatefulWidget {
  const DebtsPage({super.key, this.initialSearch = ''});

  final String initialSearch;

  @override
  State<DebtsPage> createState() => _DebtsPageState();
}

class _DebtsPageState extends State<DebtsPage> {
  List<Map<String, dynamic>> debts = [];

  Map<String, int> principalPaid = {};

  bool loading = true;
  bool saving = false;
  bool hasLoaded = false;

  DebtInstallmentData? installmentData;

  String? error;

  int requestId = 0;

  DebtSort sortBy = DebtSort.dueAsc;

  String filter = 'active';

  final searchController = TextEditingController();

  final scrollController = ScrollController(keepScrollOffset: false);

  @override
  void initState() {
    super.initState();

    searchController.text = widget.initialSearch;

    loadData();
  }

  @override
  void dispose() {
    requestId++;

    searchController.dispose();
    scrollController.dispose();

    super.dispose();
  }

  String money(int cents, String currency) {
    return formatMoneyCents(cents, currency);
  }

  void message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _normalizeStatus(Object? raw) {
    return raw?.toString().trim().toLowerCase() ?? '';
  }

  DateTime? _parseDateOnly(Object? raw) {
    final text = raw?.toString().trim();

    if (text == null || text.isEmpty) return null;

    final parsed = DateTime.tryParse(text);

    if (parsed == null) return null;

    final local = parsed.isUtc ? parsed.toLocal() : parsed;

    return DateTime(local.year, local.month, local.day);
  }

  /// Fecha estimada de salida/vencimiento para ordenar
  /// de la que sale antes a la que tarda más en pagarse.
  ///
  /// Prioriza el vencimiento final del plan activo si existe,
  /// o la próxima cuota/fecha registrada de la deuda.
  DateTime? _payoffDateFor(Map<String, dynamic> debt) {
    final id = '${debt['id']}';

    final schedule = installmentData?.payableFor(id) ?? const [];

    if (schedule.isNotEmpty) {
      final lastDue = _parseDateOnly(schedule.last['due_date']);

      if (lastDue != null) return lastDue;

      final firstDue = _parseDateOnly(schedule.first['due_date']);

      if (firstDue != null) return firstDue;
    }

    return _parseDateOnly(debt['due_date']);
  }

  int _pendingCentsFor(Map<String, dynamic> debt) {
    final paid = principalPaid['${debt['id']}'] ?? 0;

    return moneyCents(debt['original_amount']) - paid;
  }

  int _compareDebts(Map<String, dynamic> a, Map<String, dynamic> b) {
    switch (sortBy) {
      case DebtSort.dueAsc:
      case DebtSort.dueDesc:
        final da = _payoffDateFor(a);
        final db = _payoffDateFor(b);

        if (da == null && db == null) {
          return '${a['description'] ?? ''}'.toLowerCase().compareTo(
            '${b['description'] ?? ''}'.toLowerCase(),
          );
        }

        if (da == null) return 1;
        if (db == null) return -1;

        final cmp = da.compareTo(db);

        if (cmp != 0) {
          return sortBy == DebtSort.dueAsc ? cmp : -cmp;
        }

        return '${a['description'] ?? ''}'.toLowerCase().compareTo(
          '${b['description'] ?? ''}'.toLowerCase(),
        );

      case DebtSort.debtDesc:
        return _pendingCentsFor(b).compareTo(_pendingCentsFor(a));

      case DebtSort.debtAsc:
        return _pendingCentsFor(a).compareTo(_pendingCentsFor(b));
    }
  }

  List<Map<String, dynamic>> get visibleDebts {
    final now = DateTime.now();

    final query = searchController.text.trim().toLowerCase();

    final list = debts.where((debt) {
      if (query.isNotEmpty) {
        final description = debt['description']?.toString().toLowerCase() ?? '';

        final creditor = debt['creditor_name']?.toString().toLowerCase() ?? '';

        if (!description.contains(query) && !creditor.contains(query)) {
          return false;
        }
      }

      final paid = principalPaid[debt['id'].toString()] ?? 0;

      final due = debtDueStatus(debt, paid, now);
      final status = _normalizeStatus(debt['status']);

      switch (filter) {
        case 'active':
          return ['active', 'overdue'].contains(status);

        case 'overdue':
          return due == DebtDueStatus.overdue;

        case 'today':
          return due == DebtDueStatus.today;

        case 'paused':
          return status == 'paused';

        case 'paid':
          return status == 'paid';

        case 'cancelled':
          return status == 'cancelled';

        default:
          return true;
      }
    }).toList();

    list.sort(_compareDebts);

    return list;
  }

  Future<void> editDebt(Map<String, dynamic> debt) async {
    if (loading || saving) return;

    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => DebtEditDialog(
        debt: debt,
        principalPaidCents: principalPaid[debt['id'].toString()] ?? 0,
      ),
    );

    if (data == null || !mounted) return;

    final user = supabase.auth.currentUser;

    if (user == null) return;

    setState(() => saving = true);

    try {
      await supabase
          .from('debts')
          .update(data)
          .eq('id', debt['id'])
          .eq('user_id', user.id)
          .select('id')
          .single();

      if (!mounted) return;

      message('Deuda actualizada.');

      await loadData();
    } on PostgrestException catch (e) {
      message('No se pudo actualizar: ${e.message}');
    } catch (e) {
      message('No se pudo actualizar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> addPayment(Map<String, dynamic> debt) async {
    if (loading || saving) return;

    final normalizedStatus = _normalizeStatus(debt['status']);

    if (!['active', 'overdue'].contains(normalizedStatus)) {
      message('La deuda no admite abonos en su estado actual.');
      return;
    }

    final pending =
        moneyCents(debt['original_amount']) -
        (principalPaid[debt['id'].toString()] ?? 0);

    if (pending < 0) {
      message('Revisa los abonos: superan el capital original.');
      return;
    }

    if (pending == 0) {
      message('Esta deuda ya no tiene capital pendiente.');
      return;
    }

    setState(() => saving = true);

    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        message('Debes iniciar sesión nuevamente.');
        return;
      }

      final rows = await readRows(
        'accounts',
        'id, name, currency, is_active',
        user.id,
      );

      final expenses = (await loadUserTransactions(user.id))
          .where(
            (row) =>
                row['transaction_type'] == 'expense' &&
                row['source'] == null &&
                row['currency'] == debt['currency'],
          )
          .toList();

      final accounts = rows
          .where(
            (account) =>
                account['is_active'] == true &&
                account['currency'] == debt['currency'],
          )
          .toList();

      if (!mounted) return;

      if (accounts.isEmpty && expenses.isEmpty) {
        message('Necesitas una cuenta activa en la misma moneda.');
        return;
      }

      final data = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => DebtPaymentDialog(
          currency: debt['currency'].toString(),
          remainingCents: pending,
          accounts: accounts,
          expenses: expenses,
          installments: installmentData?.payableFor('${debt['id']}') ?? [],
        ),
      );

      // debugger();

      if (data == null || !mounted) return;

      final installmentId = data['installment_id'];

      final receipt = data.remove(receiptDraftKey) as PendingReceipt?;

      final saved = await supabase.rpc(
        data['transaction_id'] == null
            ? 'register_debt_payment_breakdown'
            : 'register_debt_payment_from_expense',
        params: {
          'p_debt_id': debt['id'],

          if (data['transaction_id'] == null)
            'p_account_id': data['account_id'],

          if (data['transaction_id'] != null)
            'p_transaction_id': data['transaction_id'],

          'p_principal_amount': data['principal_amount'],
          'p_interest_amount': data['interest_amount'],
          'p_fee_amount': data['fee_amount'],
          'p_insurance_amount': data['insurance_amount'],

          if (data['transaction_id'] == null)
            'p_payment_date': data['payment_date'],

          'p_reference': data['reference'],

          if (installmentId != null) 'p_installment_id': installmentId,
        },
      );

      if (mounted) {
        await attachFinancialReceipt(
          context,
          receipt,
          user.id,
          'debt_payments',
          saved,
        );
      }

      if (!mounted) return;

      message('Abono registrado.');

      await loadData();
    } on PostgrestException catch (e) {
      message('No se pudo guardar: ${e.message}');
    } catch (e) {
      message('No se pudo guardar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<List<Map<String, dynamic>>> readRows(
    String table,
    String columns,
    String userId,
  ) async {
    final List<Map<String, dynamic>> rows = [];

    for (var offset = 0; ; offset += 500) {
      final result = table == 'debt_payments'
          ? await supabase
                .from(table)
                .select(columns)
                .eq('user_id', userId)
                .eq('is_voided', false)
                .order('id')
                .range(offset, offset + 499)
          : await supabase
                .from(table)
                .select(columns)
                .eq('user_id', userId)
                .order('id')
                .range(offset, offset + 499);

      final page = List<Map<String, dynamic>>.from(result);

      rows.addAll(page);

      if (page.length < 500) break;
    }

    return rows;
  }

  Future<void> loadData() async {
    final request = ++requestId;

    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Debes iniciar sesión nuevamente.');
      }

      final debtRows = await readRows(
        'debts',
        'id, description, creditor_name, currency, original_amount, status, due_date',
        user.id,
      );

      final paymentRows = await readRows(
        'debt_payments',
        'id, debt_id, principal_amount, currency',
        user.id,
      );

      final currencies = <String, dynamic>{
        for (final debt in debtRows) debt['id'].toString(): debt['currency'],
      };

      final paid = <String, int>{};

      for (final payment in paymentRows) {
        final id = payment['debt_id'].toString();

        if (!currencies.containsKey(id)) continue;

        if (currencies[id] != payment['currency']) {
          throw StateError('Hay un abono con moneda diferente a la deuda.');
        }

        paid[id] = (paid[id] ?? 0) + moneyCents(payment['principal_amount']);
      }

      final schedules = await loadDebtInstallments(user.id);

      if (supabase.auth.currentUser?.id != user.id) return;

      if (!mounted || request != requestId) return;

      setState(() {
        hasLoaded = true;
        debts = debtRows;
        principalPaid = paid;
        installmentData = schedules;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (mounted && request == requestId) {
        setState(() {
          if (!hasLoaded) {
            error = e.toString();
          }

          loading = false;
        });

        if (hasLoaded) {
          message('No se pudieron actualizar las deudas: $e');
        }
      }
    }
  }

  Future<void> addDebt() async {
    // debugger();
    if (loading || saving) return;

    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const DebtFormDialog(),
    );

    if (data == null || !mounted) return;

    final user = supabase.auth.currentUser;

    if (user == null) return;

    setState(() => saving = true);

    try {
      await supabase.from('debts').insert({...data, 'user_id': user.id});

      if (!mounted) return;

      message('Deuda registrada.');

      await loadData();
    } on PostgrestException catch (e) {
      message('No se pudo guardar: ${e.message}');
    } catch (e) {
      message('No se pudo guardar: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Widget debtCard(Map<String, dynamic> debt) {
    final paid = principalPaid[debt['id'].toString()] ?? 0;

    final pending = moneyCents(debt['original_amount']) - paid;

    final schedule = installmentData?.payableFor('${debt['id']}') ?? [];

    final next = schedule.isEmpty ? null : schedule.first;

    final status = _normalizeStatus(debt['status']);

    return DebtCard(
      key: ValueKey(debt['id']),

      nextInstallmentLabel:
          next == null || !['active', 'overdue'].contains(status)
          ? null
          : 'Cuota ${next['number']}: '
                '${formatMoneyCents(installmentData!.progress(next).remaining, '${debt['currency']}')}'
                ' · ${shortStatementDate(next['due_date'])}',

      onInstallments: loading || saving
          ? null
          : () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => DebtInstallmentsPage(debt: debt),
                ),
              );

              if (mounted) {
                await loadData();
              }
            },

      debt: debt,

      paidCents: paid,

      onEdit: saving ? null : () => editDebt(debt),

      onPayment: saving ? null : () => addPayment(debt),

      onHistory: loading || saving
          ? null
          : () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      DebtPaymentsPage(debtId: debt['id'].toString()),
                ),
              );

              if (mounted) {
                await loadData();
              }
            },

      onSimulate: saving
          ? null
          : () {
              showDialog<void>(
                context: context,
                builder: (_) => LoanSimulatorDialog(
                  principalCents: pending,
                  currency: debt['currency'].toString(),
                ),
              );
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    return GuideScope(
      topic: 'debts',
      ready: !loading && error == null,
      child: Scaffold(
        appBar: AppBar(
          title: GuideAnchor(
            id: 'title',
            child: const Text('Deudas y préstamos'),
          ),
          actions: [
            const AppHelpButton(topic: 'debts'),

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
                  label: saving ? 'Guardando...' : 'Nueva deuda',
                  onPressed: loading || saving || error != null
                      ? null
                      : addDebt,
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
                      : addDebt,
                  icon: const Icon(Icons.add),
                  label: Text(saving ? 'Guardando...' : 'Nueva deuda'),
                ),
              ),

        body: PageFrame(
          maxWidth: 1180,
          child: loading && !hasLoaded
              ? const Center(child: CircularProgressIndicator())
              : error != null
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('No se pudieron cargar las deudas.'),
                        SelectableText(error!),
                        TextButton(
                          onPressed: loadData,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: loadData,
                  child: ListView(
                    controller: scrollController,
                    primary: false,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      16,
                      16,
                      compactLayout(context) ? 24 : 100,
                    ),
                    children: [
                      GuideAnchor(
                        id: 'summary',
                        child: DebtsSummary(
                          debts: debts,
                          principalPaid: principalPaid,
                        ),
                      ),

                      const SizedBox(height: 12),

                      CollapsibleFilters(
                        children: [
                          GuideAnchor(
                            id: 'search',
                            child: TextField(
                              controller: searchController,
                              decoration: InputDecoration(
                                labelText: 'Buscar descripción o acreedor',
                                prefixIcon: const Icon(Icons.search),
                                suffixIcon: searchController.text.isEmpty
                                    ? null
                                    : IconButton(
                                        tooltip: 'Limpiar búsqueda',
                                        icon: const Icon(Icons.close),
                                        onPressed: () {
                                          setState(() {
                                            searchController.clear();
                                          });
                                        },
                                      ),
                              ),
                              onChanged: (_) {
                                setState(() {});
                              },
                            ),
                          ),

                          const SizedBox(height: 12),

                          DropdownButtonFormField<String>(
                            initialValue: filter,
                            decoration: const InputDecoration(
                              labelText: 'Mostrar deudas',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'all',
                                child: Text('Todas'),
                              ),
                              DropdownMenuItem(
                                value: 'active',
                                child: Text('Activas'),
                              ),
                              DropdownMenuItem(
                                value: 'overdue',
                                child: Text('Con capital vencido'),
                              ),
                              DropdownMenuItem(
                                value: 'today',
                                child: Text('Con vencimiento hoy'),
                              ),
                              DropdownMenuItem(
                                value: 'paused',
                                child: Text('Pausadas'),
                              ),
                              DropdownMenuItem(
                                value: 'paid',
                                child: Text('Saldadas'),
                              ),
                              DropdownMenuItem(
                                value: 'cancelled',
                                child: Text('Canceladas'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() {
                                  filter = value;
                                });
                              }
                            },
                          ),

                          const SizedBox(height: 12),

                          DropdownButtonFormField<DebtSort>(
                            initialValue: sortBy,
                            decoration: const InputDecoration(
                              labelText: 'Ordenar por',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: DebtSort.dueAsc,
                                child: Text(
                                  'Termina antes → termina más tarde',
                                ),
                              ),
                              DropdownMenuItem(
                                value: DebtSort.dueDesc,
                                child: Text(
                                  'Termina más tarde → termina antes',
                                ),
                              ),
                              DropdownMenuItem(
                                value: DebtSort.debtDesc,
                                child: Text('Mayor capital pendiente'),
                              ),
                              DropdownMenuItem(
                                value: DebtSort.debtAsc,
                                child: Text('Menor capital pendiente'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() {
                                  sortBy = value;
                                });
                              }
                            },
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          'El capital pendiente no incluye intereses '
                          'ni comisiones. Registrar una deuda no '
                          'modifica tus cuentas.',
                        ),
                      ),

                      Text(
                        '${visibleDebts.length} de '
                        '${debts.length} deudas',
                      ),

                      if (visibleDebts.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No hay deudas para este filtro.',
                            textAlign: TextAlign.center,
                          ),
                        ),

                      ...visibleDebts.map(debtCard),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
