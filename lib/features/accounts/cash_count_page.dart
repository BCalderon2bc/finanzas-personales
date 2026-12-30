import '../../core/design_tokens.dart';
import '../settings/cash_denominations_page.dart';
import 'package:flutter/services.dart' show MaxLengthEnforcement;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:flutter/material.dart';
import '../../core/app_theme.dart' show appBorder, appMuted;
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../../utils/money.dart';
import '../../widgets/app_motion.dart';
import '../help/app_help.dart';
import '../tools/tools_repository.dart' show toolOperationId;
import 'cash_count_logic.dart';

Future<void> showCashCountDialog(
  BuildContext context,
  Map<String, dynamic> account, {
  DateTime? initialDate,
}) => showAppMotionDialog<void>(
  context: context,
  builder: (ctx) {
    final size = MediaQuery.sizeOf(ctx);
    final page = CashCountPage(account: account, initialDate: initialDate);
    return size.width < 680
        ? Dialog.fullscreen(child: page)
        : Dialog(
            insetPadding: const EdgeInsets.all(AppSpace.lg),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(width: 1100, height: size.height * .9, child: page),
          );
  },
);

class CashCountPage extends StatefulWidget {
  const CashCountPage({super.key, required this.account, this.initialDate});
  final DateTime? initialDate;
  final Map<String, dynamic> account;
  @override
  State<CashCountPage> createState() => _CashCountPageState();
}

class _CashCountPageState extends State<CashCountPage> {
  late final String currency, accountId;
  List<CashDenomination> denominations = [];
  List<CashDenomination> configured = [];
  final Map<String, TextEditingController> quantities = {};
  final notes = TextEditingController();
  DateTime day = DateUtils.dateOnly(DateTime.now());
  Map<String, dynamic>? preview;
  List<Map<String, dynamic>> history = [];
  String? error, owner, operation, savedId;
  String filter = 'all';
  bool busy = true,
      saving = false,
      dirty = false,
      countTouched = false,
      emptyConfirmed = false,
      askingExit = false;
  int request = 0;
  String get until =>
      DateTime(day.year, day.month, day.day + 1).toUtc().toIso8601String();
  int get offset =>
      DateTime(day.year, day.month, day.day + 1).timeZoneOffset.inMinutes;
  CashCountTotals? get totals {
    try {
      return CashCountTotals(currency, {
        for (final d in denominations) d.id: quantities[d.id]!.text,
      }, catalog: denominations);
    } catch (_) {
      return null;
    }
  }

  String get calculationProblem {
    try {
      CashCountTotals(currency, {
        for (final d in denominations) d.id: quantities[d.id]!.text,
      }, catalog: denominations);
      return '';
    } on FormatException catch (e) {
      return e.message;
    } catch (_) {
      return 'Revisa las cantidades del conteo.';
    }
  }

  int? get book =>
      preview == null ? null : moneyCents(preview!['book_balance']);
  bool get hasCount => countTouched || savedId != null || emptyConfirmed;
  @override
  void initState() {
    super.initState();
    if (widget.initialDate != null) {
      final d = DateUtils.dateOnly(widget.initialDate!);
      if (!d.isAfter(day)) day = d;
    }
    currency = '${widget.account['currency']}';
    accountId = '${widget.account['id']}';

    load();
  }

  @override
  void dispose() {
    request++;
    for (final c in quantities.values) c.dispose();
    notes.dispose();
    super.dispose();
  }

  void changed({bool quantity = true}) {
    setState(() {
      dirty = true;
      if (quantity) countTouched = true;
      operation = null;
      savedId = null;
    });
  }

  String readableError(Object e) {
    if (e is PostgrestException) {
      if (['PGRST202', 'PGRST205', '42P01', '42883'].contains(e.code))
        return 'El conteo no está disponible todavía. Revisa que la app esté actualizada.';
      return e.message;
    }
    if (e is StateError) return '${e.message}';
    if (e is FormatException) return e.message;
    return 'No se pudo completar la operación. Comprueba tu conexión e inténtalo nuevamente.';
  }

  Future<void> load() async {
    final token = ++request;
    setState(() {
      busy = true;
      error = null;
      preview = null;
      history = [];
    });
    try {
      final uid = productivityUser();
      final results = await Future.wait<dynamic>([
        supabase.rpc(
          'app_reconcile_preview_v1',
          params: {'p_account': accountId, 'p_until': until},
        ),
        supabase
            .from('app_cash_counts')
            .select(
              'id,day,until_at,currency,counts,counted,book_balance,difference,notes,created_at',
            )
            .eq('user_id', uid)
            .eq('account_id', accountId)
            .eq('currency', currency)
            .order('day', ascending: false)
            .order('created_at', ascending: false)
            .order('id', ascending: false)
            .limit(25),
        supabase.rpc('app_cash_catalog_v2', params: {'p_currency': currency}),
        supabase
            .from('accounts')
            .select('id,account_type,currency')
            .eq('id', accountId)
            .eq('user_id', uid)
            .maybeSingle(),
      ]);
      checkProductivityUser(uid);
      final account = results[3];
      if (account == null ||
          account['account_type'] != 'cash' ||
          account['currency'] != currency)
        throw StateError(
          'La cuenta cambió o no está disponible como efectivo. Ábrela nuevamente.',
        );
      final data = Map<String, dynamic>.from(results[0] as Map);
      if (data['currency'] != currency || data['account_id'] != accountId)
        throw StateError('No se pudo verificar el saldo de esta cuenta.');
      moneyCents(data['book_balance']);
      if (mounted && token == request)
        setState(() {
          final catalog = Map<String, dynamic>.from(results[2] as Map);
          configured = parseCashDenominations(
            currency,
            List<dynamic>.from(catalog['rows'] as List),
          );
          denominations = cashCountingCatalog(
            configured,
            previous: denominations,
            quantities: {
              for (final e in quantities.entries) e.key: e.value.text,
            },
          );
          for (final d in denominations)
            quantities.putIfAbsent(d.id, () => TextEditingController());
          owner = uid;
          preview = data;
          history = [
            for (final r in results[1] as List)
              Map<String, dynamic>.from(r as Map),
          ];
          if (operation != null && history.any((r) => r['id'] == operation)) {
            savedId = operation;
            dirty = false;
          }
          busy = false;
        });
    } catch (e) {
      if (mounted && token == request)
        setState(() {
          error = readableError(e);
          busy = false;
        });
    }
  }

  Future<void> save() async {
    final counted = totals;
    if (busy ||
        saving ||
        preview == null ||
        counted == null ||
        !hasCount ||
        owner == null)
      return;
    FocusScope.of(context).unfocus();
    setState(() => saving = true);
    try {
      checkProductivityUser(owner!);
      operation ??= toolOperationId();
      final id = await supabase.rpc(
        'app_save_cash_count_v1',
        params: {
          'p_operation': operation,
          'p_account': accountId,
          'p_currency': currency,
          'p_day': cashDay(day),
          'p_offset_minutes': offset,
          'p_counts': counted.counts,
          'p_expected_book': preview!['book_balance'],
          'p_notes': notes.text.trim(),
        },
      );
      checkProductivityUser(owner!);
      if (!mounted) return;
      setState(() {
        savedId = '$id';
        dirty = false;
        emptyConfirmed = false;
      });
      showAppSuccess(
        context,
        'Conteo y verificación guardados. El saldo de la cuenta no cambió.',
      );
      await load();
    } catch (e) {
      if (mounted)
        setState(
          () => error =
              'No se confirmó el guardado: ${readableError(e)}\nPuedes reintentar sin cambiar el conteo. Si el saldo cambió, actualízalo antes de guardar.',
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> askExit(bool didPop) async {
    if (didPop || saving || !dirty || askingExit) return;
    askingExit = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Salir sin guardar el conteo?'),
        content: const Text(
          'Las cantidades que estás editando todavía no están guardadas. Los conteos anteriores se conservarán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Seguir contando'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Descartar y salir'),
          ),
        ],
      ),
    );
    askingExit = false;
    if (discard == true && mounted) {
      setState(() => dirty = false);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> chooseDay() async {
    final date = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Fecha del conteo al cierre del día',
    );
    if (date == null || !mounted || DateUtils.isSameDay(day, date)) return;
    setState(() {
      day = date;
      operation = null;
      savedId = null;
      if (hasCount) dirty = true;
    });
    await load();
  }

  Future<void> reset() async {
    final confirmed =
        !hasCount ||
        await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Empezar un conteo nuevo'),
                content: const Text(
                  'Se limpiarán las cantidades de esta pantalla. El historial guardado se conserva.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Empezar de cero'),
                  ),
                ],
              ),
            ) ==
            true;
    if (!confirmed || !mounted) return;
    setState(() {
      for (final c in quantities.values) c.clear();
      notes.clear();
      dirty = false;
      countTouched = false;
      emptyConfirmed = false;
      savedId = null;
      operation = null;
      filter = 'all';
      denominations = configured.where((d) => d.active).toList();
    });
  }

  Future<bool> confirmReplace(String title) async {
    if (!dirty || !hasCount) return true;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(title),
            content: const Text(
              'Se reemplazarán las cantidades de este borrador. Los conteos guardados se conservan.',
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
        ) ==
        true;
  }

  Future<void> markEmpty() async {
    if (!await confirmReplace('¿Marcar el efectivo en cero?') || !mounted)
      return;
    setState(() {
      for (final c in quantities.values) c.clear();
      dirty = true;
      countTouched = true;
      emptyConfirmed = true;
      savedId = null;
      operation = null;
    });
  }

  Future<void> copySaved(Map<String, dynamic> row) async {
    if (!await confirmReplace('¿Usar las cantidades de este conteo?') ||
        !mounted)
      return;
    try {
      if (row['currency'] != currency)
        throw const FormatException('La moneda del conteo no coincide.');
      final input = cashInputFromSaved(
        currency,
        List<dynamic>.from(row['counts'] as List),
      );
      setState(() {
        denominations = cashCountingCatalog(
          configured,
          copied: parseCashDenominations(
            currency,
            List<dynamic>.from(row['counts'] as List),
          ),
        );
        for (final d in denominations)
          quantities.putIfAbsent(d.id, () => TextEditingController());
        for (final e in quantities.entries) e.value.text = input[e.key] ?? '';
        notes.text = 'Base: conteo del ${row['day']}. Revisar cantidades.';
        dirty = true;
        countTouched = true;
        emptyConfirmed = false;
        savedId = null;
        operation = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Cantidades cargadas como borrador. Revisa lo que tienes ahora antes de guardar.',
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  String money(int units) => formatMoneyCents(units, currency);
  String dateLabel(dynamic value) {
    final d = DateTime.tryParse('$value');
    return d == null
        ? '$value'
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  String differenceLabel(int diff) {
    final rounded = displayUnitsRounded(diff);
    return rounded == 0
        ? 'Coincide a centavos'
        : rounded < 0
        ? 'Faltan ${money(diff.abs())}'
        : 'Sobran ${money(diff)}';
  }

  Widget amountRow(String label, String amount) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.micro),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: AppSpace.md),
        Flexible(
          child: Text(
            amount,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
  Widget summary(CashCountTotals? total) {
    final diff = total == null || book == null ? null : total.total - book!;
    final tone = diff == null || !hasCount
        ? Theme.of(context).colorScheme.primary
        : displayUnitsRounded(diff) == 0
        ? const Color(0xFF397455)
        : Theme.of(context).colorScheme.error;
    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tone.withValues(alpha: .22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            savedId != null && !dirty ? 'Conteo guardado' : 'Total contado',
            style: TextStyle(color: tone, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              !hasCount
                  ? 'Empieza a contar'
                  : total == null
                  ? 'Revisa las cantidades'
                  : money(total.total),
              style: TextStyle(
                fontSize: AppType.amount,
                fontWeight: FontWeight.w800,
                color: tone,
              ),
            ),
          ),
          if (total == null && hasCount) Text(calculationProblem),
          if (total != null && hasCount) ...[
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: AppSpace.md,
              runSpacing: AppSpace.sm,
              children: [
                Text('${total.notePieces} billetes · ${money(total.notes)}'),
                Text('${total.coinPieces} monedas · ${money(total.coins)}'),
              ],
            ),
          ],
          const Divider(height: 24),
          amountRow(
            'Saldo registrado al cierre del ${dateLabel(cashDay(day))}',
            book == null ? '—' : money(book!),
          ),
          if (hasCount && diff != null) ...[
            Text(
              differenceLabel(diff),
              style: TextStyle(fontWeight: FontWeight.w700, color: tone),
            ),
            if (diff != 0 && displayUnitsRounded(diff) == 0)
              const Text(
                'Hay una fracción menor a medio centavo; se conserva exacta sin ajustar la cuenta.',
              ),
          ],
          if (!hasCount)
            const Text(
              'Cuenta el dinero físico. Las cantidades no se deducen automáticamente de los movimientos.',
            ),
        ],
      ),
    );
  }

  Widget denominationCard(CashDenomination d) {
    final c = quantities[d.id]!,
        q = cashQuantity(c.text),
        selected = q != null && q > 0;
    final tone = d.kind == CashKind.note
        ? Theme.of(context).colorScheme.primary
        : const Color(0xFF9A7026);
    void step(int delta) {
      if (q == null) return;
      final next = (q + delta).clamp(0, 1000000);
      c.text = '$next';
      c.selection = TextSelection.collapsed(offset: c.text.length);
      changed();
    }

    return AnimatedContainer(
      duration: appMotionDuration(context, milliseconds: 160),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: selected
            ? tone.withValues(alpha: .06)
            : Theme.of(context).colorScheme.surface,
        border: Border.all(
          color: selected ? tone : appBorder,
          width: selected ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 44,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(
                    d.kind == CashKind.note ? 10 : 26,
                  ),
                  border: Border.all(color: tone.withValues(alpha: .3)),
                ),
                child: Icon(
                  d.kind == CashKind.note
                      ? Icons.payments_outlined
                      : Icons.monetization_on_outlined,
                  color: tone,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.kind == CashKind.note ? 'Billete de' : 'Moneda de',
                      style: TextStyle(
                        color: appMuted,
                        fontSize: AppType.caption,
                      ),
                    ),
                    Text(
                      money(d.units),
                      style: const TextStyle(
                        fontSize: AppType.section,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!d.active)
            const Padding(
              padding: EdgeInsets.only(top: AppSpace.sm),
              child: Text('Archivada · conservada del borrador o historial'),
            ),
          const SizedBox(height: AppSpace.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton.filledTonal(
                tooltip: 'Quitar una unidad de ${money(d.units)}',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: saving || q == null || q == 0
                    ? null
                    : () => step(-1),
                icon: const Icon(Icons.remove),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: TextField(
                  controller: c,
                  enabled: !saving,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 7,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  decoration: InputDecoration(
                    labelText: 'Cantidad',
                    hintText: '0',
                    counterText: '',
                    errorText: q == null ? 'Entero de 0 a 1,000,000' : null,
                    errorMaxLines: 3,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) => changed(),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              IconButton.filledTonal(
                tooltip: 'Agregar una unidad de ${money(d.units)}',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: saving || q == null || q == 1000000
                    ? null
                    : () => step(1),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            q == null
                ? 'Corrige la cantidad'
                : cashSafeSubtotal(d, q) == null
                ? 'El subtotal supera el máximo'
                : '${q == 0 ? '0' : q} × ${money(d.units)} = ${money(cashSafeSubtotal(d, q)!)}',
            textAlign: TextAlign.end,
            style: TextStyle(
              color: selected ? tone : appMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget denominationSection(CashKind kind) {
    final items = denominations.where((d) => d.kind == kind).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.lg),
        Text(
          kind == CashKind.note ? 'Billetes' : 'Monedas',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpace.sm),
        LayoutBuilder(
          builder: (ctx, box) {
            final scale = MediaQuery.textScalerOf(ctx).scale(16) / 16;
            final width = scale > 1.4 ? 420.0 : 280.0;
            final columns = ((box.maxWidth + 12) / (width + 12)).floor().clamp(
              1,
              3,
            );
            final cardWidth = (box.maxWidth - 12 * (columns - 1)) / columns;
            return Wrap(
              spacing: AppSpace.md,
              runSpacing: AppSpace.md,
              children: [
                for (final d in items)
                  SizedBox(
                    key: ValueKey(d.id),
                    width: cardWidth,
                    child: denominationCard(d),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> savedDetails(Map<String, dynamic> row) async {
    try {
      if (row['currency'] != currency)
        throw const FormatException('La moneda de ese conteo no coincide.');
      final input = cashInputFromSaved(
        currency,
        List<dynamic>.from(row['counts'] as List),
      );
      final snapshotCatalog = parseCashDenominations(
        currency,
        List<dynamic>.from(row['counts'] as List),
      );
      final t = CashCountTotals(currency, input, catalog: snapshotCatalog);
      if (t.total != moneyCents(row['counted']))
        throw const FormatException(
          'El desglose guardado no coincide con su total.',
        );
      await showAppMotionDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Conteo del ${dateLabel(row['day'])}'),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${widget.account['name']} · $currency'),
                  const SizedBox(height: AppSpace.md),
                  for (final d in snapshotCatalog)
                    if (input.containsKey(d.id))
                      amountRow(
                        '${input[d.id]} ${d.kind == CashKind.note ? 'billetes' : 'monedas'} de ${money(d.units)}',
                        money(d.units * int.parse(input[d.id]!)),
                      ),
                  const Divider(),
                  amountRow('Total contado', money(t.total)),
                  amountRow(
                    'Saldo registrado al verificar',
                    money(moneyCents(row['book_balance'])),
                  ),
                  Text(differenceLabel(moneyCents(row['difference']))),
                  if ('${row['notes'] ?? ''}'.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.md),
                      child: Text('${row['notes']}'),
                    ),
                  const SizedBox(height: AppSpace.md),
                  const Text(
                    'Es una fotografía de esa fecha. Los movimientos posteriores no cambian este desglose.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                copySaved(row);
              },
              child: const Text('Usar cantidades como borrador'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = totals;
    return PopScope(
      canPop: !saving && !dirty,
      onPopInvokedWithResult: (didPop, _) => askExit(didPop),
      child: GuideScope(
        topic: 'cash_count',
        ready: !busy && !saving && preview != null,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Cerrar conteo',
              onPressed: saving ? null : () => Navigator.maybePop(context),
              icon: const Icon(Icons.close),
            ),
            title: const GuideAnchor(
              id: 'title',
              child: Text('Desglose de efectivo'),
            ),
            actions: const [AppHelpButton(topic: 'cash_count')],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpace.md),
            children: [
              Text(
                '${widget.account['name']} · $currency',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Text(
                'Indica cuántas unidades tienes de cada denominación. Puedes escribir la cantidad o usar + y −.',
              ),
              const SizedBox(height: AppSpace.md),
              GuideAnchor(
                id: 'date',
                child: Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: [
                    OutlinedButton.icon(
                      onPressed: saving || busy ? null : chooseDay,
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text('Al cierre del ${dateLabel(cashDay(day))}'),
                    ),
                    TextButton.icon(
                      onPressed: saving || busy ? null : load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Actualizar saldo'),
                    ),
                    TextButton.icon(
                      onPressed: saving || busy
                          ? null
                          : () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CashDenominationsPage(
                                    initialCurrency: currency,
                                  ),
                                ),
                              );
                              if (mounted) await load();
                            },
                      icon: const Icon(Icons.tune),
                      label: const Text('Denominaciones'),
                    ),
                  ],
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              if (!busy && denominations.isEmpty && preview != null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                  child: Text(
                    'No hay denominaciones activas. Abre Denominaciones para agregarlas o restaurarlas.',
                  ),
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpace.md),
              GuideAnchor(id: 'summary', child: summary(t)),
              if (history.isNotEmpty) ...[
                const SizedBox(height: AppSpace.sm),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(
                      'Último conteo: ${money(moneyCents(history.first['counted']))}',
                    ),
                    subtitle: Text(
                      '${dateLabel(history.first['day'])} · Los movimientos posteriores pueden cambiar el efectivo.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: saving ? null : () => savedDetails(history.first),
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.md),
              GuideAnchor(
                id: 'denominations',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: AppSpace.sm,
                      runSpacing: AppSpace.sm,
                      children: [
                        for (final choice in [
                          ('all', 'Todo'),
                          ('note', 'Billetes'),
                          ('coin', 'Monedas'),
                        ])
                          ChoiceChip(
                            label: Text(choice.$2),
                            selected: filter == choice.$1,
                            onSelected: saving
                                ? null
                                : (_) => setState(() => filter = choice.$1),
                          ),
                      ],
                    ),
                    if (filter != 'coin') denominationSection(CashKind.note),
                    if (filter != 'note') denominationSection(CashKind.coin),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              TextField(
                controller: notes,
                enabled: !saving,
                maxLength: 1000,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Nota del conteo (opcional)',
                  hintText: 'Ej. Efectivo en billetera y caja',
                ),
                onChanged: (_) => changed(quantity: false),
              ),
              Wrap(
                spacing: AppSpace.md,
                runSpacing: AppSpace.sm,
                children: [
                  TextButton.icon(
                    onPressed: saving ? null : reset,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Nuevo conteo'),
                  ),
                  TextButton(
                    onPressed: saving ? null : markEmpty,
                    child: const Text('Marcar que no hay efectivo'),
                  ),
                ],
              ),
              const Text(
                'Guardar conserva el desglose y una verificación del saldo. No crea movimientos ni corrige diferencias automáticamente.',
              ),
              const SizedBox(height: AppSpace.md),
              GuideAnchor(
                id: 'history',
                child: ExpansionTile(
                  title: const Text('Historial de conteos'),
                  subtitle: const Text(
                    'Últimos 25 por fecha en esta cuenta y moneda',
                  ),
                  children: [
                    if (history.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(AppSpace.md),
                        child: Text('Todavía no hay conteos guardados.'),
                      ),
                    for (final row in history)
                      ListTile(
                        title: Text(
                          '${dateLabel(row['day'])} · ${money(moneyCents(row['counted']))}',
                        ),
                        subtitle: Text(
                          differenceLabel(moneyCents(row['difference'])),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: saving ? null : () => savedDetails(row),
                      ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: Material(
            elevation: 8,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.md,
                  vertical: AppSpace.md,
                ),
                child: GuideAnchor(
                  id: 'save',
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpace.md,
                    runSpacing: AppSpace.sm,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            !hasCount
                                ? 'Sin contar'
                                : t == null
                                ? 'Revisa las cantidades'
                                : money(t.total),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          if (hasCount && t != null && book != null)
                            Text(differenceLabel(t.total - book!)),
                        ],
                      ),
                      FilledButton.icon(
                        onPressed:
                            busy ||
                                saving ||
                                preview == null ||
                                t == null ||
                                !hasCount ||
                                (!dirty && savedId != null)
                            ? null
                            : save,
                        icon: saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          saving
                              ? 'Guardando…'
                              : savedId != null && !dirty
                              ? 'Conteo guardado'
                              : 'Guardar conteo',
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
