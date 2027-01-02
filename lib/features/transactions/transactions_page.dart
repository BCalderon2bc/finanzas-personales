import '../tools/import_page.dart';
import '../tools/queue_page.dart';
import '../../widgets/responsive_app_bar.dart';
import '../../core/design_tokens.dart';
import '../tools/tools_repository.dart';
import '../tools/tools_page.dart';
import '../planning/movement_preflight.dart';
import '../planning/movement_review_page.dart';
import '../../data/finance_read_repository.dart';
import 'dart:async' show unawaited, Timer;

import '../../core/app_theme.dart' show appMuted;
import '../../utils/card_cash_advance.dart';
import '../../widgets/mobile_navigation.dart';
import '../person_accounts/receipt_history.dart';
import '../person_accounts/receipt_draft_field.dart';
import '../../widgets/adaptive_layout.dart';
import 'package:flutter/material.dart';
import '../help/app_help.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase_client.dart';
import '../categories/categories_page.dart';
import 'transaction_form_dialog.dart';
import '../productivity/quick_templates_page.dart';
import 'transaction_filter.dart';
import 'transaction_filters_bar.dart';
import 'transaction_details_dialog.dart';
import 'transaction_tile.dart';

typedef _Row = Map<String, dynamic>;

_Row _toRow(Object? raw) {
  if (raw is _Row) return raw;
  if (raw is Map) {
    return _Row.fromEntries(
      raw.entries.map((e) => MapEntry('${e.key}', e.value)),
    );
  }
  return const {};
}

List<_Row> _toRowList(Object? raw) {
  if (raw is Iterable) {
    return List.of(raw.map(_toRow));
  }
  return List.of(const <_Row>[]);
}

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({
    super.key,
    this.initialAccountId,
    this.initialQuick = false,
    this.initialSplit = false,
  }) : assert(!(initialQuick && initialSplit));
  final bool initialQuick, initialSplit;
  final String? initialAccountId;

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  bool initialActionConsumed = false;
  bool loading = true;
  bool hasLoaded = false;
  bool refreshing = false;
  bool saving = false;
  String? error;
  var filter = const TransactionFilter();
  int requestId = 0;
  List<_Row> accounts = List.of(const <_Row>[]);
  List<_Row> categories = List.of(const <_Row>[]);
  List<_Row> transactions = List.of(const <_Row>[]);
  bool hasMore = false, loadingMore = false;
  Map<String, dynamic>? nextCursor;
  Timer? searchTimer;
  var receiptFilter = ReceiptFilter.all;
  Map<String, int>? receiptCounts;
  int receiptRequest = 0;

  @override
  void initState() {
    super.initState();
    filter = TransactionFilter(accountId: widget.initialAccountId);
    loadData();
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> refreshReceiptCounts() async {
    final request = ++receiptRequest;
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final counts = await loadReceiptCounts(
        uid,
        'movement-receipts',
        allMovements.map(financialReceiptFolder).whereType<String>(),
      );
      if (mounted && request == receiptRequest) {
        setState(() => receiptCounts = counts);
      }
    } catch (_) {
      if (mounted && request == receiptRequest) {
        setState(() => receiptCounts = null);
      }
    }
  }

  Future<void> loadData({bool reloadCatalogs = true}) async {
    if (!mounted) {
      return;
    }
    searchTimer?.cancel();
    ++receiptRequest;
    final request = ++requestId;
    loadingMore = false;
    setState(() {
      loading = !hasLoaded;
      refreshing = hasLoaded;
      error = null;
    });
    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw Exception('Debes iniciar sesión nuevamente.');
      }
      final values = await Future.wait<Object>([
        reloadCatalogs || !hasLoaded
            ? supabase
                  .from('accounts')
                  .select('id, name, currency, is_active')
                  .eq('user_id', user.id)
                  .order('name')
            : Future.value(accounts),
        reloadCatalogs || !hasLoaded
            ? supabase
                  .from('categories')
                  .select('id, name, category_type, is_active, icon, color')
                  .eq('user_id', user.id)
                  .order('name')
            : Future.value(categories),
        fetchPage(user.id),
      ]);
      if (supabase.auth.currentUser?.id != user.id) return;
      final accountRows = values[0];
      final categoryRows = values[1];
      final page = values[2] as MovementPage;
      if (!mounted || request != requestId) {
        return;
      }
      setState(() {
        accounts = _toRowList(accountRows);
        categories = _toRowList(categoryRows);
        transactions = page.rows;
        hasMore = page.hasMore;
        nextCursor = page.cursor;
        receiptCounts = {
          for (final row in transactions)
            if (financialReceiptFolder(row) != null)
              financialReceiptFolder(row)!:
                  (row['receipt_count'] as num?)?.toInt() ?? 0,
        };
        loading = false;
        refreshing = false;
        hasLoaded = true;
      });
      if (!initialActionConsumed &&
          (widget.initialQuick || widget.initialSplit)) {
        initialActionConsumed = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && ModalRoute.of(context)?.isCurrent == true) {
            if (widget.initialQuick) {
              openQuickRegistration();
            } else {
              addTransaction();
            }
          }
        });
      }
    } catch (e) {
      if (!mounted || request != requestId) {
        return;
      }
      setState(() {
        error = e.toString();
        loading = false;
        refreshing = false;
      });
    }
  }

  String typeLabel(String? type) => switch (type) {
    'income' => 'Ingreso',
    'expense' => 'Gasto',
    'transfer' => 'Transferencia',
    'deposit' => 'Depósito',
    'withdrawal' => 'Retiro',
    'card_payment' => 'Pago de tarjeta',
    'debt_payment' => 'Abono de deuda',
    'adjustment' => 'Ajuste',
    _ => type ?? 'Movimiento',
  };

  String accountName(String? id) {
    for (final account in accounts) {
      if (account['id'].toString() == id) {
        return account['name']?.toString() ?? 'Cuenta';
      }
    }
    return 'Cuenta no disponible';
  }

  _Row? categoryFor(dynamic id) {
    if (id == null) {
      return null;
    }
    for (final category in categories) {
      if (category['id'].toString() == id.toString()) {
        return category;
      }
    }
    return null;
  }

  String categoryName(String? id) => categoryFor(id)?['name']?.toString() ?? '';

  Future<void> openQuickRegistration() async {
    if (loading || saving) return;
    final guide =
        context.getInheritedWidgetOfExactType<GuideLaunch>()?.topic ==
        'quick_templates';
    final page = QuickTemplatesPage(
      accounts: accounts.where((a) => a['is_active'] != false).toList(),
      categories: categories,
    );
    final draft = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            guide ? GuideLaunch(topic: 'quick_templates', child: page) : page,
      ),
    );
    if (draft != null && mounted) await addTransaction(null, draft);
  }

  Future<void> addTransaction([_Row? transaction, _Row? initialDraft]) async {
    if (saving || loading) {
      return;
    }
    final editing = transaction != null;
    if (editing &&
        ![
          'income',
          'expense',
          'transfer',
        ].contains(transaction['transaction_type'])) {
      message(
        'La edición está disponible para ingresos, gastos y transferencias.',
      );
      return;
    }
    final availableAccounts = accounts
        .where(
          (a) =>
              a['is_active'] == true ||
              (editing &&
                  (a['id'].toString() ==
                          transaction['account_id']?.toString() ||
                      a['id'].toString() ==
                          transaction['destination_account_id']?.toString())),
        )
        .toList();
    if (availableAccounts.isEmpty) {
      message('Primero crea una cuenta activa.');
      return;
    }
    final availableCategories =
        categories
            .where(
              (c) =>
                  c['is_active'] == true ||
                  (editing &&
                      c['id'].toString() ==
                          transaction['category_id']?.toString()),
            )
            .toList()
          ..sort((a, b) {
            final nameA = (a['name']?.toString() ?? '').trim().toLowerCase();
            final nameB = (b['name']?.toString() ?? '').trim().toLowerCase();
            final cmp = nameA.compareTo(nameB);
            return cmp != 0
                ? cmp
                : (a['id']?.toString() ?? '').compareTo(
                    b['id']?.toString() ?? '',
                  );
          });
    Map<String, dynamic>? rawResult;
    var draft = initialDraft;
    while (mounted) {
      final value = await showDialog(
        context: context,
        builder: (_) {
          final form = TransactionFormDialog(
            transaction: transaction,
            initialDraft: draft,
            accounts: availableAccounts,
            categories: availableCategories,
            initiallySplit: widget.initialSplit && !editing,
            guideTopic: widget.initialSplit && !editing
                ? 'tools_split'
                : 'movement_form',
          );
          final launch = context.getInheritedWidgetOfExactType<GuideLaunch>();
          return widget.initialSplit && launch?.topic == 'tools_split'
              ? GuideLaunch(topic: 'tools_split', child: form)
              : form;
        },
      );
      if (value == null || !mounted) return;
      rawResult = _toRow(value);
      if (editing) break;
      final isFx = rawResult['destination_currency'] != null;
      setState(() => saving = true);
      try {
        if (await approveMovement(context, isFx ? 'fx' : 'native', rawResult))
          break;
      } catch (e) {
        if (mounted) message('No se pudo verificar el movimiento: $e');
      } finally {
        if (mounted) setState(() => saving = false);
      }
      draft = rawResult;
    }
    if (!mounted || rawResult == null) return;
    final user = supabase.auth.currentUser;
    if (user == null) {
      return;
    }
    setState(() => saving = true);
    bool splitQueued = false;
    String? splitConfirmed;
    try {
      final result = _toRow(rawResult);
      final fx =
          transaction?['source'] == 'fx_transfer' ||
          result['destination_currency'] != null;
      final table = fx ? 'app_fx_transfers' : 'transactions';
      if (transaction == null) {
        final receipt = result.remove(receiptDraftKey) as PendingReceipt?;
        if (result['parts'] is List) {
          final operation = '${result['_operation_id'] ?? toolOperationId()}';
          final row = <String, dynamic>{
            for (final k in [
              'account_id',
              'currency',
              'transaction_type',
              'amount',
              'transaction_date',
              'description',
              'reference',
              'category_id',
              'parts',
            ])
              k: result[k],
            'apply_rules': false,
          };
          splitQueued = true;
          splitConfirmed = await confirmSplitMovement(operation, row);
          if (receipt != null && mounted) {
            await attachFinancialReceipt(
              context,
              receipt,
              user.id,
              'transactions',
              splitConfirmed,
            );
          }
        } else {
          final payload = _toRow({...result, 'user_id': user.id});
          if (fx) {
            payload.remove('transaction_type');
            payload.remove('category_id');
          }
          final insert = supabase.from(table).insert(payload);
          if (receipt == null) {
            await insert;
          } else {
            final saved = await insert.select('id').single();
            if (mounted) {
              await attachFinancialReceipt(
                context,
                receipt,
                user.id,
                table,
                saved['id'],
              );
            }
          }
        }
      } else {
        final changes = _toRow({
          for (final key in [
            'account_id',
            'destination_account_id',
            'amount',
            if (!fx) ...['transaction_type', 'currency', 'category_id'],
            'description',
            if (!fx) 'expense_kind',
            'reference',
            if (fx) ...['exchange_rate', 'destination_amount'],
          ])
            key: result[key],
        });
        final originalDate = DateTime.parse(
          transaction['transaction_date'].toString(),
        ).toLocal();
        final selectedDate = DateTime.parse(
          result['transaction_date'].toString(),
        ).toLocal();
        if (originalDate.year != selectedDate.year ||
            originalDate.month != selectedDate.month ||
            originalDate.day != selectedDate.day) {
          changes['transaction_date'] = result['transaction_date'];
        }
        if (fx && transaction['source'] != 'fx_transfer') {
          await supabase.rpc(
            'convert_transaction_to_fx',
            params: {
              'p_id': transaction['id'],
              'p_account_id': result['account_id'],
              'p_destination_account_id': result['destination_account_id'],
              'p_amount': result['amount'],
              'p_currency': result['currency'],
              'p_destination_currency': result['destination_currency'],
              'p_exchange_rate': result['exchange_rate'],
              'p_transaction_date': changes['transaction_date'],
              'p_description': result['description'],
              'p_reference': result['reference'],
            },
          );
        } else {
          final updated = await supabase
              .from(table)
              .update(changes)
              .eq('id', transaction['id'])
              .eq('user_id', user.id)
              .select('id');
          if (updated.isEmpty) {
            throw StateError(
              'No se actualizó: puede que ya no exista o falten permisos.',
            );
          }
        }
      }
      if (!mounted) {
        return;
      }
      message(
        editing
            ? 'Movimiento actualizado.'
            : 'Movimiento guardado correctamente.',
      );
      setState(() => saving = false);
      unawaited(loadData(reloadCatalogs: false));
    } on PostgrestException catch (e) {
      if (mounted) {
        message('Error de base de datos: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        message(
          splitConfirmed != null
              ? 'El movimiento se confirmó; revisa el comprobante: $e'
              : splitQueued
              ? 'No se confirmó el envío. Revisa Pendientes de sincronizar antes de registrar otra vez. Si había un comprobante, adjúntalo después de sincronizar. Detalle: $e'
              : 'No se pudo guardar: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> deleteTransaction(_Row tx) async {
    if (saving || loading) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar movimiento'),
        content: const Text(
          '¿Eliminar este movimiento? Se actualizarán los saldos de las cuentas involucradas. '
          'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || saving || loading) {
      return;
    }
    final user = supabase.auth.currentUser;
    if (user == null) {
      return;
    }
    setState(() => saving = true);
    try {
      final deleted = await supabase
          .from(
            tx['source'] == 'fx_transfer' ? 'app_fx_transfers' : 'transactions',
          )
          .delete()
          .eq('id', tx['id'])
          .eq('user_id', user.id)
          .select('id');
      if (!mounted) {
        return;
      }
      message(
        deleted.isEmpty
            ? 'No se eliminó: puede que ya no exista o falten permisos.'
            : 'Movimiento eliminado.',
      );
      setState(() => saving = false);
      unawaited(loadData(reloadCatalogs: false));
    } on PostgrestException catch (e) {
      if (mounted) {
        message('No se pudo eliminar: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        message('No se pudo eliminar: $e');
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  List<_Row> get allMovements => transactions;

  Future<MovementPage> fetchPage(String uid, {Map<String, dynamic>? cursor}) =>
      loadMovementPage(
        uid,
        cursor: cursor,
        type: filter.type,
        accountId: filter.accountId,
        from: filter.start,
        until: filter.end,
        query: filter.query,
        receipts: switch (receiptFilter) {
          ReceiptFilter.all => 'all',
          ReceiptFilter.withReceipt => 'with',
          ReceiptFilter.withoutReceipt => 'without',
        },
      );

  void changeFilter(TransactionFilter value) {
    final searching = value.query != filter.query;
    searchTimer?.cancel();
    ++requestId;
    setState(() {
      filter = value;
      loadingMore = false;
      refreshing = hasLoaded;
    });
    if (searching) {
      searchTimer = Timer(const Duration(milliseconds: 300), () {
        if (mounted) unawaited(loadData(reloadCatalogs: false));
      });
    } else {
      unawaited(loadData(reloadCatalogs: false));
    }
  }

  Future<void> loadMore() async {
    if (loadingMore || refreshing || loading || !hasMore || nextCursor == null)
      return;
    final request = requestId;
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    setState(() => loadingMore = true);
    try {
      final page = await fetchPage(uid, cursor: nextCursor);
      if (!mounted || request != requestId) return;
      setState(() {
        final keys = transactions
            .map((r) => '${r['source']}:${r['id']}')
            .toSet();
        transactions.addAll(
          page.rows.where((r) => keys.add('${r['source']}:${r['id']}')),
        );
        hasMore = page.hasMore;
        nextCursor = page.cursor;
        receiptCounts = {
          ...?receiptCounts,
          for (final row in page.rows)
            if (financialReceiptFolder(row) != null)
              financialReceiptFolder(row)!:
                  (row['receipt_count'] as num?)?.toInt() ?? 0,
        };
      });
    } catch (e) {
      if (mounted && request == requestId)
        message('No se pudo cargar la siguiente página: $e');
    } finally {
      if (mounted && request == requestId) setState(() => loadingMore = false);
    }
  }

  @override
  void dispose() {
    searchTimer?.cancel();
    ++requestId;
    ++receiptRequest;
    super.dispose();
  }

  Widget _transactionCard(_Row tx) {
    final external = [
      'credit_card_payment',
      'debt_payment',
      'receivable_loan',
      cashAdvanceDepositSource,
    ].contains(tx['source']);
    return TransactionTile(
      transaction: tx,
      receiptCount: receiptCounts?[financialReceiptFolder(tx)] ?? 0,
      label: tx['expense_kind'] == 'card_insurance'
          ? 'Seguro de tarjeta'
          : typeLabel(tx['transaction_type']?.toString()),
      account: accountName(tx['account_id']?.toString()),
      destination: accountName(tx['destination_account_id']?.toString()),
      category: categoryName(tx['category_id']?.toString()),
      categoryStyle: categoryFor(tx['category_id']),
      onTap: saving
          ? null
          : () async {
              await showDialog<void>(
                context: context,
                builder: (dialogContext) => TransactionDetailsDialog(
                  transaction: tx,
                  account: accountName(tx['account_id']?.toString()),
                  destination: accountName(
                    tx['destination_account_id']?.toString(),
                  ),
                  category: categoryName(tx['category_id']?.toString()),
                  onEdit: external
                      ? null
                      : () {
                          Navigator.pop(dialogContext);
                          addTransaction(tx);
                        },
                  onDelete: external
                      ? null
                      : () {
                          Navigator.pop(dialogContext);
                          deleteTransaction(tx);
                        },
                ),
              );
              if (mounted) await refreshReceiptCounts();
            },
    );
  }

  Future<void> openMovementTool(String key) async {
    if (loading || saving) return;
    if (key == 'quick') {
      await openQuickRegistration();
      return;
    }
    final page = switch (key) {
      'import' => const BankImportPage(),
      'rule' => const ToolCollectionPage(kind: 'rule'),
      'offline' => const PendingQueuePage(),
      'review' => const MovementReviewPage(),
      _ => const CategoriesPage(),
    };
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (mounted) await loadData();
  }

  Widget movementTools() => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: PopupMenuButton<String>(
      tooltip: 'Herramientas de movimientos',
      enabled: !loading && !saving && !refreshing,
      onSelected: openMovementTool,
      itemBuilder: (_) => [
        for (final key in ['import', 'rule', 'offline'])
          PopupMenuItem(value: key, child: Text(toolTitles[key]!)),
        const PopupMenuItem(
          value: 'review',
          child: Text('Revisar movimientos'),
        ),
        const PopupMenuItem(value: 'quick', child: Text('Registro rápido')),
        const PopupMenuItem(value: 'categories', child: Text('Categorías')),
      ],
      child: const Padding(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.md,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.more_horiz),
            SizedBox(width: AppSpace.sm),
            Text('Más opciones'),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final compact = compactLayout(context);
    final gutter = pageGutter(context);
    final VoidCallback? add = saving || loading || error != null
        ? null
        : () => addTransaction();
    final label = saving ? 'Guardando...' : 'Nuevo movimiento';
    final movements = allMovements;
    final visibleTransactions = movements
        .where(
          (row) =>
              filter.matches(row) &&
              (receiptCounts == null ||
                  receiptFilter.matches(
                    receiptCounts?[financialReceiptFolder(row)] ?? 0,
                  )),
        )
        .toList();
    return GuideScope(
      topic: 'movements',
      ready: !loading && error == null,
      child: Scaffold(
        appBar: responsiveAppBar(
          context,
          title: const GuideAnchor(id: 'title', child: Text('Movimientos')),
          actions: [
            const AppHelpButton(topic: 'movements'),
            IconButton(
              tooltip: 'Actualizar',
              onPressed: loading || saving || refreshing ? null : loadData,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        bottomNavigationBar: compact
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GuideAnchor(
                    id: 'add',
                    child: CompactActionBar(label: label, onPressed: add),
                  ),
                  const MobileNavigation(index: 1),
                ],
              )
            : null,
        floatingActionButton: compact
            ? null
            : GuideAnchor(
                id: 'add',
                child: FloatingActionButton.extended(
                  onPressed: add,
                  icon: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add),
                  label: Text(label),
                ),
              ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 48),
                      const SizedBox(height: AppSpace.md),
                      const Text('No se pudieron cargar los movimientos'),
                      const SizedBox(height: AppSpace.sm),
                      SelectableText(error!),
                      const SizedBox(height: AppSpace.md),
                      FilledButton(
                        onPressed: loadData,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: widePageMaxWidth),
                  child: RefreshIndicator(
                    onRefresh: loadData,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        gutter,
                        AppSpace.md,
                        gutter,
                        compact ? AppSpace.lg : 100,
                      ),
                      itemCount:
                          visibleTransactions.length + 2 + (hasMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (refreshing) const LinearProgressIndicator(),
                              GuideAnchor(
                                id: 'filters',
                                child: TransactionFiltersBar(
                                  accounts: accounts,
                                  value: filter,
                                  receiptFilter: receiptCounts == null
                                      ? null
                                      : receiptFilter,
                                  onReceiptChanged: (value) {
                                    setState(() => receiptFilter = value);
                                    unawaited(loadData(reloadCatalogs: false));
                                  },
                                  onChanged: changeFilter,
                                ),
                              ),
                              movementTools(),
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpace.md,
                                ),
                                child: Text(
                                  '${visibleTransactions.length} movimientos cargados${hasMore ? ' · hay más' : ''}',
                                  style: TextStyle(
                                    color: appMuted,
                                    fontSize: AppType.caption,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpace.md),
                            ],
                          );
                        }
                        if (index == visibleTransactions.length + 2) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpace.md,
                            ),
                            child: OutlinedButton.icon(
                              onPressed: loadingMore || refreshing
                                  ? null
                                  : loadMore,
                              icon: loadingMore
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.expand_more),
                              label: Text(
                                loadingMore
                                    ? 'Cargando…'
                                    : 'Cargar más movimientos',
                              ),
                            ),
                          );
                        }
                        if (visibleTransactions.isEmpty)
                          return const Padding(
                            padding: EdgeInsets.all(AppSpace.xl),
                            child: Column(
                              children: [
                                Icon(Icons.receipt_long_outlined, size: 48),
                                SizedBox(height: AppSpace.md),
                                Text(
                                  'No hay movimientos para mostrar.',
                                  textAlign: TextAlign.center,
                                ),
                                Text(
                                  'Revisa los filtros o registra un movimiento.',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          );
                        if (index == 1) {
                          return const Padding(
                            padding: EdgeInsets.only(bottom: AppSpace.sm),
                            child: Text(
                              'Movimientos más recientes primero',
                              style: TextStyle(fontSize: AppType.caption),
                            ),
                          );
                        }
                        return _transactionCard(visibleTransactions[index - 2]);
                      },
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
