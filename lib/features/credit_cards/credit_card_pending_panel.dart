import '../../core/design_tokens.dart';
import '../../widgets/app_motion.dart';
import '../person_accounts/receipt_draft_field.dart';
import '../person_accounts/person_receipts_dialog.dart'
    show PendingReceipt, PersonReceiptsDialog;
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../utils/money.dart';
import 'zero_plan_form.dart';

typedef _Row = Map<String, dynamic>;

class CreditCardPendingPanel extends StatefulWidget {
  const CreditCardPendingPanel({
    super.key,
    required this.card,
    required this.onChanged,
    required this.onProcessed,
    this.highlightedHoldId,
  });

  final _Row card;
  final Future<void> Function() onChanged;
  final VoidCallback onProcessed;
  final String? highlightedHoldId;

  @override
  State<CreditCardPendingPanel> createState() => _CreditCardPendingPanelState();
}

class _CreditCardPendingPanelState extends State<CreditCardPendingPanel> {
  List<_Row> rows = [];
  List<_Row> additions = [];
  List<_Row> categories = [];
  bool busy = false;
  bool loading = true;
  String? error;
  String? _activeHighlightId;
  bool _scrolledToHighlight = false;
  final Map<String, GlobalKey> _rowKeys = {};

  @override
  void initState() {
    super.initState();
    _activeHighlightId = widget.highlightedHoldId;
    load();
  }

  @override
  void didUpdateWidget(covariant CreditCardPendingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlightedHoldId != widget.highlightedHoldId) {
      _activeHighlightId = widget.highlightedHoldId;
      _scrolledToHighlight = false;
      _scheduleHighlightScroll();
    }
  }

  GlobalKey _keyForHold(String holdId) =>
      _rowKeys.putIfAbsent(holdId, () => GlobalKey());

  void _scheduleHighlightScroll() {
    final targetId = _activeHighlightId;
    if (targetId == null ||
        targetId.isEmpty ||
        _scrolledToHighlight ||
        loading) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _scrolledToHighlight) return;
      final key = _rowKeys[targetId];
      final ctx = key?.currentContext;
      if (ctx == null) return;

      _scrolledToHighlight = true;
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.25,
      );

      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      if (_activeHighlightId == targetId) {
        setState(() => _activeHighlightId = null);
      }
    });
  }

  Future<void> load({bool refreshCatalogs = true}) async {
    try {
      final uid = supabase.auth.currentUser?.id;
      if (uid == null) throw StateError('Inicia sesión nuevamente.');
      final results = await Future.wait<List<_Row>>([
        _cardRows('credit_card_holds', uid),
        refreshCatalogs
            ? _cardRows('credit_card_additionals', uid)
            : Future.value(additions),
        refreshCatalogs ? _expenseCategories(uid) : Future.value(categories),
      ]);
      final all = results[0];
      if (!mounted) return;
      if (supabase.auth.currentUser?.id != uid) {
        throw StateError('La sesión cambió.');
      }
      final list = all
          .where(
            (r) =>
                r['credit_card_id'] == widget.card['id'] &&
                r['status'] == 'active',
          )
          .toList();
      list.sort((a, b) => '${b['hold_date']}'.compareTo('${a['hold_date']}'));
      setState(() {
        additions = results[1];
        categories = results[2];
        rows = list;
        loading = false;
        error = null;
      });
      _scheduleHighlightScroll();
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = '$e';
        });
      }
    }
  }

  Future<List<_Row>> _cardRows(String table, String uid) async {
    final result = <_Row>[];
    for (var offset = 0; ; offset += 500) {
      var query = supabase
          .from(table)
          .select()
          .eq('user_id', uid)
          .eq('credit_card_id', widget.card['id']);
      if (table == 'credit_card_holds') query = query.eq('status', 'active');
      final page = await query.order('id').range(offset, offset + 499);
      result.addAll(List<_Row>.from(page));
      if (page.length < 500) break;
    }
    return result;
  }

  Future<List<_Row>> _expenseCategories(String uid) async {
    final result = <_Row>[];
    for (var offset = 0; ; offset += 500) {
      final page = await supabase
          .from('categories')
          .select('id, name, category_type, is_active')
          .eq('user_id', uid)
          .eq('category_type', 'expense')
          .order('name')
          .range(offset, offset + 499);
      result.addAll(List<_Row>.from(page));
      if (page.length < 500) break;
    }
    return result;
  }

  Map<String, String> _categoryOptions({String? includeId}) {
    final options = <String, String>{'none': 'Sin categoría'};
    for (final c in categories) {
      final id = '${c['id']}';
      if (c['is_active'] == true || id == includeId) {
        options[id] = '${c['name']}';
      }
    }
    return options;
  }

  String categoryLabel(_Row row) {
    final id = row['category_id']?.toString();
    if (id == null || id.isEmpty) return '';
    final cat = categories.where((c) => '${c['id']}' == id).firstOrNull;
    return cat == null ? '' : '${cat['name']}';
  }

  String cardLabel(_Row row) {
    final id = row['additional_card_id'];
    if (id == null) return 'Tarjeta titular';
    final a = additions.where((a) => a['id'] == id).firstOrNull;
    return a == null
        ? 'Tarjeta adicional'
        : '${a['holder_name']} · ••${a['last_four']}';
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      await Future.wait<void>([
        load(refreshCatalogs: false),
        widget.onChanged(),
      ]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo completar: $e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit([_Row? row]) async {
    final initialCategoryId = row?['category_id']?.toString();
    final categoryOptions = _categoryOptions(includeId: initialCategoryId);
    final defaultCategory =
        initialCategoryId != null &&
            categoryOptions.containsKey(initialCategoryId)
        ? initialCategoryId
        : 'none';

    final v = await zeroForm(
      context,
      row == null ? 'Nuevo flotante' : 'Editar flotante',
      [
        ZeroField(
          'additional_card_id',
          'Tarjeta que hizo la compra',
          type: 'choice',
          options: {
            'primary': 'Tarjeta titular',
            for (final a in additions)
              if (a['is_active'] == true ||
                  a['id'] == row?['additional_card_id'])
                '${a['id']}': '${a['holder_name']} · ••${a['last_four']}',
          },
        ),
        const ZeroField('description', 'Descripción'),
        ZeroField('amount', 'Monto retenido', type: 'money', zero: true),
        ZeroField(
          'currency',
          'Moneda',
          type: 'choice',
          options: {'USD': 'Dólares (USD)', 'NIO': r'Córdobas (C$)'},
        ),
        ZeroField(
          'category_id',
          'Categoría (opcional)',
          type: 'choice',
          options: categoryOptions,
        ),
        ZeroField('date', 'Fecha', type: 'date'),
        ZeroField('reference', 'Referencia (opcional)', required: false),
      ],
      initial: {
        'description': row?['description'] ?? 'Compra en proceso',
        'amount': row?['amount'] ?? '',
        'currency': row?['currency'] ?? widget.card['currency'],
        'category_id': defaultCategory,
        'date':
            row?['hold_date'] ??
            DateTime.now().toIso8601String().substring(0, 10),
        'reference': row?['reference'] ?? '',
        'additional_card_id': row?['additional_card_id'] ?? 'primary',
      },
      attachReceipt: true,
    );
    if (v == null || !mounted) return;

    final selectedCategoryId =
        v['category_id'] == null || v['category_id'] == 'none'
        ? null
        : '${v['category_id']}';

    await run(() async {
      final uid = supabase.auth.currentUser!.id;
      final holdId = await supabase.rpc(
        'save_card_hold',
        params: {
          'p_additional_id': v['additional_card_id'] == 'primary'
              ? null
              : v['additional_card_id'],
          'p_id': row?['id'],
          'p_card_id': widget.card['id'],
          'p_date': v['date'],
          'p_amount': moneyCents(v['amount']) / moneyScale,
          'p_currency': v['currency'],
          'p_description': v['description'],
          'p_reference': v['reference'] ?? '',
        },
      );
      if (supabase.auth.currentUser?.id != uid) {
        throw StateError('La sesión cambió.');
      }
      final targetHoldId = holdId ?? row?['id'];
      if (targetHoldId != null) {
        await supabase
            .from('credit_card_holds')
            .update({'category_id': selectedCategoryId})
            .eq('id', targetHoldId)
            .eq('user_id', uid);
      }
      if (mounted) {
        await attachFinancialReceipt(
          context,
          v[receiptDraftKey] as PendingReceipt?,
          uid,
          'credit_card_holds',
          holdId,
        );
      }
    });
  }

  Future<void> release(_Row row) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Liberar flotante'),
        content: const Text(
          'La retención dejará de consumir disponible. No se registrará una compra.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Liberar'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await run(() async {
        await supabase.rpc('release_card_hold', params: {'p_id': row['id']});
      });
    }
  }

  Future<void> process(_Row row) async {
    final initialCategoryId = row['category_id']?.toString();
    final categoryOptions = _categoryOptions(includeId: initialCategoryId);
    final defaultCategory =
        initialCategoryId != null &&
            categoryOptions.containsKey(initialCategoryId)
        ? initialCategoryId
        : 'none';

    final v = await zeroForm(
      context,
      'Pasar flotante a procesado',
      [
        const ZeroField('description', 'Descripción'),
        ZeroField('amount', 'Monto final', type: 'money'),
        ZeroField(
          'category_id',
          'Categoría (opcional)',
          type: 'choice',
          options: categoryOptions,
        ),
        ZeroField('date', 'Fecha de publicación', type: 'date'),
      ],
      initial: {
        'description': row['description'],
        'amount': row['amount'],
        'category_id': defaultCategory,
        'date': DateTime.now().toIso8601String().substring(0, 10),
      },
      attachReceipt: true,
      info:
          'Úsalo cuando el banco publique la compra. Si ya la registraste en Movimientos, cancela y libera este flotante para evitar duplicarla.',
    );
    if (v == null || !mounted) return;

    final selectedCategoryId =
        v['category_id'] == null || v['category_id'] == 'none'
        ? null
        : '${v['category_id']}';

    var processedSuccessfully = false;
    await run(() async {
      final uid = supabase.auth.currentUser!.id;
      final txId = await supabase.rpc(
        'process_card_hold',
        params: {
          'p_id': row['id'],
          'p_date': v['date'],
          'p_amount': moneyCents(v['amount']) / moneyScale,
          'p_description': v['description'],
        },
      );
      if (txId != null) {
        await supabase
            .from('credit_card_transactions')
            .update({'category_id': selectedCategoryId})
            .eq('id', txId)
            .eq('user_id', uid);
      }
      if (mounted) {
        await attachFinancialReceipt(
          context,
          v[receiptDraftKey] as PendingReceipt?,
          uid,
          'credit_card_transactions',
          txId,
        );
      }
      processedSuccessfully = true;
    });
    if (mounted && processedSuccessfully) widget.onProcessed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                Text(
                  'Flotantes · ${rows.length}',
                  style: theme.textTheme.titleMedium,
                ),
                FilledButton.icon(
                  onPressed: busy || loading ? null : () => edit(),
                  icon: const Icon(Icons.add),
                  label: const Text('Agregar flotante'),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            const Text(
              'Reducen el disponible. Se suman al gasto cuando pasan a procesados.',
            ),
            if (loading) const LinearProgressIndicator(),
            if (error != null) ...[
              Text(error!),
              TextButton(onPressed: load, child: const Text('Reintentar')),
            ],
            if (!loading && error == null && rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpace.md),
                child: Text('No hay flotantes registrados.'),
              ),
            for (final row in rows)
              Builder(
                builder: (context) {
                  final holdId = '${row['id']}';
                  final isHighlighted =
                      _activeHighlightId != null &&
                      _activeHighlightId == holdId;
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final catName = categoryLabel(row);
                      return AnimatedContainer(
                        key: _keyForHold(holdId),
                        duration: appMotionDuration(context, milliseconds: 180),
                        margin: const EdgeInsets.symmetric(
                          vertical: AppSpace.micro,
                        ),
                        padding: isHighlighted
                            ? const EdgeInsets.symmetric(
                                horizontal: AppSpace.sm,
                              )
                            : EdgeInsets.zero,
                        decoration: BoxDecoration(
                          color: isHighlighted
                              ? theme.colorScheme.primaryContainer.withValues(
                                  alpha: 0.65,
                                )
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: isHighlighted
                              ? Border.all(
                                  color: theme.colorScheme.primary,
                                  width: 1.5,
                                )
                              : null,
                        ),
                        child: ExpansionTile(
                          key: ValueKey('tile_$holdId'),
                          tilePadding: EdgeInsets.zero,
                          title: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${row['description']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (constraints.maxWidth < 550)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpace.sm,
                                  ),
                                  child: Text(
                                    formatRecordMoneyCents(
                                      moneyCents(row['amount']),
                                      '${row['currency']}',
                                    ),
                                    style: const TextStyle(
                                      fontSize: AppType.section,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          subtitle: Text(
                            [
                              cardLabel(row),
                              '${row['hold_date']}',
                              if (catName.isNotEmpty) catName,
                              if ('${row['reference']}'.isNotEmpty)
                                '${row['reference']}',
                            ].join(' · '),
                          ),
                          trailing: constraints.maxWidth < 550
                              ? null
                              : Text(
                                  formatRecordMoneyCents(
                                    moneyCents(row['amount']),
                                    '${row['currency']}',
                                  ),
                                  style: const TextStyle(
                                    fontSize: AppType.section,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                          children: [
                            Wrap(
                              spacing: AppSpace.sm,
                              runSpacing: AppSpace.micro,
                              children: [
                                TextButton.icon(
                                  onPressed: busy
                                      ? null
                                      : () => showDialog<void>(
                                          context: context,
                                          builder: (_) =>
                                              PersonReceiptsDialog.movement(
                                                table: 'credit_card_holds',
                                                entryId: '$holdId',
                                                writable: true,
                                              ),
                                        ),
                                  icon: const Icon(Icons.attach_file),
                                  label: const Text('Comprobantes'),
                                ),
                                TextButton(
                                  onPressed: busy ? null : () => edit(row),
                                  child: const Text('Editar'),
                                ),
                                TextButton(
                                  onPressed: busy ? null : () => release(row),
                                  child: const Text('Liberar'),
                                ),
                                OutlinedButton(
                                  onPressed: busy ? null : () => process(row),
                                  child: const Text('Pasar a procesado'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
