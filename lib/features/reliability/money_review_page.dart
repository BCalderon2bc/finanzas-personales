import '../../core/design_tokens.dart';
import 'package:flutter/services.dart';
import '../../core/appearance.dart';
import 'package:flutter/material.dart';
import 'package:file_saver/file_saver.dart';
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart';
import '../../data/financial_rules.dart';
import '../../data/export_report_writer.dart';
import '../../data/export_report_models.dart';
import '../../data/exchange_rate.dart';
import '../../utils/money.dart';
import '../tools/tools_repository.dart'
    show toolOperationId, pendingMovementCount;
import '../help/app_help.dart';
import '../dashboard/dashboard_overview.dart';
import '../dashboard/dashboard_conversion.dart';
import '../accounts/account_summary_dialog.dart';
import '../productivity/reconcile_account_page.dart';
import '../planning/movement_review_page.dart';
import 'reliability_logic.dart';

class MoneyReviewPage extends StatefulWidget {
  const MoneyReviewPage({super.key, this.initialMonth});
  final DateTime? initialMonth;
  @override
  State<MoneyReviewPage> createState() => _MoneyReviewPageState();
}

class _MoneyReviewPageState extends State<MoneyReviewPage> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month - 1);
  String currency = 'USD';
  ReviewRow? review;
  List<ReviewRow> history = [];
  bool busy = false, saving = false;
  String? error, checkResult, operation;
  int request = 0, pending = 0;
  @override
  void initState() {
    super.initState();
    if (widget.initialMonth != null)
      month = DateTime(widget.initialMonth!.year, widget.initialMonth!.month);
    load();
  }

  @override
  void dispose() {
    request++;
    super.dispose();
  }

  int get offset => month.timeZoneOffset.inMinutes;
  Future<void> load() async {
    final token = ++request;
    setState(() {
      busy = true;
      error = null;
      review = null;
      checkResult = null;
      operation = null;
      history = [];
    });
    try {
      final uid = productivityUser();
      final result = await Future.wait<dynamic>([
        supabase.rpc(
          'app_money_review_v2',
          params: {'p_month': reviewMonth(month), 'p_offset_minutes': offset},
        ),
        supabase
            .from('app_month_closures')
            .select()
            .eq('user_id', uid)
            .eq('month', reviewMonth(month))
            .order('revision', ascending: false)
            .limit(25),
        pendingMovementCount(),
      ]);
      checkProductivityUser(uid);
      if (mounted && token == request)
        setState(() {
          review = ReviewRow.from(result[0] as Map);
          history = reviewRows(result[1]);
          pending = result[2] as int;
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

  Future<void> chooseMonth() async {
    final d = await showDatePicker(
      context: context,
      initialDate: month,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Elige cualquier día del mes',
    );
    if (d != null && mounted) {
      month = DateTime(d.year, d.month);
      await load();
    }
  }

  Future<void> closeMonth() async {
    if (review == null || saving) return;
    setState(() => saving = true);
    try {
      await confirmAndClose();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> confirmAndClose() async {
    pending = await pendingMovementCount();
    if (!mounted) return;
    final warnings = reviewWarnings(review!, pending);
    final note = TextEditingController();
    bool accepted = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          title: const Text('Guardar fotografía del mes'),
          content: SizedBox(
            width: 580,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Conserva saldos, entradas, salidas y resultados del mes con sus tasas. No bloquea ni cambia movimientos. Una nueva versión conserva las anteriores.',
                  ),
                  for (final w in warnings)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.sm),
                      child: Text('• $w'),
                    ),
                  TextField(
                    controller: note,
                    maxLength: 1000,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Nota del cierre',
                    ),
                  ),
                  CheckboxListTile(
                    value: accepted,
                    onChanged: (v) => change(() => accepted = v == true),
                    title: const Text('Revisé las cifras y las advertencias.'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: accepted ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Guardar cierre'),
            ),
          ],
        ),
      ),
    );
    final notes = note.text;
    note.dispose();
    if (ok != true || !mounted) return;
    setState(() => saving = true);
    final uid = productivityUser();
    operation ??= toolOperationId();
    try {
      await supabase.rpc(
        'app_close_month_v2',
        params: {
          'p_operation': operation,
          'p_month': reviewMonth(month),
          'p_expected': review,
          'p_notes': notes,
          'p_offset_minutes': offset,
        },
      );
      checkProductivityUser(uid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cierre guardado. La fotografía queda conservada.'),
          ),
        );
        await load();
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> verify() async {
    if (review == null) return;
    setState(() => saving = true);
    try {
      final uid = productivityUser();
      final selected = reviewMonth(month);
      final data = await loadDashboardOverview(month);
      checkProductivityUser(uid);
      final rate = ExchangeRate.tryParse('${review!['app_rate'] ?? ''}');
      final results = <String>[];
      final exports = normalizeExportMovements(
        accountMovements: data.transactions
            .where((r) => r['_summary'] != true)
            .toList(),
        cardMovements: data.creditCardTransactions
            .where((r) => r['_summary'] != true)
            .toList(),
        debtPayments: data.debtPayments
            .where((r) => r['_summary'] != true)
            .toList(),
        accounts: data.accounts,
        categories: [],
        cards: data.creditCards,
        debts: data.debts,
      );
      for (final c in ['USD', 'NIO']) {
        final target = reviewRows(
          review!['financial'],
        ).firstWhere((r) => r['currency'] == c);
        if ((target['missing_rate'] as num) > 0) {
          results.add(
            '$c: pendiente de tasa; no se certifica un total parcial.',
          );
          continue;
        }
        int fi = 0, fe = 0, ri = 0, re = 0;
        for (final f in data.financialFlows.where(
          (f) => data.period.contains(f.date),
        )) {
          final value = f.currency == c
              ? f.cents
              : (f.rate ?? rate)!.convert(f.cents, f.currency, c);
          if (f.kind == 'income')
            fi += value;
          else
            fe += value;
        }
        for (final r in exports.where((r) => data.period.contains(r.date))) {
          int convert(int n) => r.currency == c
              ? n
              : (r.movementRate ?? rate)!.convert(n, r.currency, c);
          ri += convert(r.income);
          re += convert(r.expense);
        }
        final si = moneyCents(target['income']),
            se = moneyCents(target['expense']);
        final categories = rate == null
            ? data.currencies[c]!.categories.values.fold<int>(
                0,
                (a, b) => a + b,
              )
            : dashboardCategoryAmounts(
                data,
                c,
                rate,
              ).values.fold<int>(0, (a, b) => a + b);
        final matched =
            fi == si && fe == se && ri == si && re == se && categories == se;
        results.add(
          matched
              ? '$c: Inicio, categorías, reporte y revisión coinciden en importes exactos.'
              : '$c: hay una diferencia; actualiza y revisa los movimientos. No se ha ajustado ningún saldo.',
        );
      }
      if (mounted && reviewMonth(month) == selected)
        setState(() => checkResult = results.join('\n'));
    } catch (e) {
      if (mounted)
        setState(() => checkResult = 'No se pudo completar la comparación: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> showClosure(ReviewRow row) async {
    bool exporting = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cierre ${row['month']} · v${row['revision']}'),
        content: SizedBox(
          width: 650,
          child: SingleChildScrollView(
            child: reviewBody(
              ReviewRow.from(row['snapshot'] as Map),
              historical: true,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.download),
            label: const Text('Exportar PDF'),
            onPressed: () async {
              if (exporting) return;
              exporting = true;
              try {
                final uid = productivityUser();
                final regular = await rootBundle.load(
                  AppearanceController.instance.regularAsset,
                );
                final bold = await rootBundle.load(
                  AppearanceController.instance.boldAsset,
                );
                final bytes = await reportPdf(
                  closureReport(row),
                  regularFont: regular,
                  boldFont: bold,
                );
                checkProductivityUser(uid);
                await FileSaver.instance.saveFile(
                  name: 'cierre_${row['month']}_v${row['revision']}',
                  bytes: bytes,
                  fileExtension: 'pdf',
                  mimeType: MimeType.pdf,
                );
              } catch (e) {
                if (ctx.mounted)
                  ScaffoldMessenger.of(
                    ctx,
                  ).showSnackBar(SnackBar(content: Text('$e')));
              } finally {
                exporting = false;
              }
            },
          ),
        ],
      ),
    );
  }

  Widget line(String title, int value, String c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
    child: Row(
      children: [
        Expanded(child: Text(title)),
        const SizedBox(width: AppSpace.sm),
        Flexible(
          child: Text(
            formatMoneyCents(value, c),
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
  Widget reviewBody(ReviewRow s, {bool historical = false}) {
    final total = reviewRows(
      s['financial'],
    ).firstWhere((r) => r['currency'] == currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!historical)
          const Text(
            'Reconstruido con los movimientos y saldos iniciales actualmente registrados. El resumen actual de una cuenta puede tener otras fechas.',
          ),
        Text(
          historical
              ? 'Fotografía guardada · tasas y valores de esa versión'
              : 'Revisión actual del mes',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Resultado financiero · $currency',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                line('Ingresos', moneyCents(total['income']), currency),
                line('Gasto neto', moneyCents(total['expense']), currency),
                line(
                  'Ingresos − gasto neto',
                  moneyCents(total['income']) - moneyCents(total['expense']),
                  currency,
                ),
                if ((total['missing_rate'] as num) > 0)
                  Text('Parcial: ${total['missing_rate']} aportes sin tasa.'),
                Text(
                  'Tasa general: ${s['app_rate'] ?? 'sin configurar'} C\$/USD. Se prioriza la tasa del movimiento.',
                ),
                const ExpansionTile(
                  title: Text('¿Qué se incluye?'),
                  children: [
                    Padding(
                      padding: EdgeInsets.all(AppSpace.md),
                      child: Text(financialRulesExplanation),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        ExpansionTile(
          title: const Text('Tasas utilizadas'),
          children: [
            for (final r in reviewRows(s['rate_basis']))
              ListTile(
                title: Text(
                  '${r['currency']} · ${r['rate'] ?? 'sin tasa'} C\$/USD',
                ),
                subtitle: Text(
                  '${r['source'] == 'movement' ? 'Tasa propia del movimiento' : 'Tasa general'} · ${r['contributions']} aportes',
                ),
              ),
          ],
        ),
        const Text(
          'Dinero en cuentas y efectivo',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const Text(cashFlowExplanation),
        for (final a in reviewRows(s['accounts']))
          Card(
            child: ExpansionTile(
              title: Text('${a['name']} · ${a['currency']}'),
              subtitle: Text(
                'Saldo al final: ${formatMoneyCents(moneyCents(a['end_balance']), '${a['currency']}')} · ${a['reconciled'] == true ? 'Conciliada' : 'Por conciliar'}',
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      line(
                        'Saldo al inicio',
                        moneyCents(a['start_balance']),
                        '${a['currency']}',
                      ),
                      line(
                        'Entradas del mes',
                        moneyCents(a['incoming']),
                        '${a['currency']}',
                      ),
                      line(
                        'Salidas del mes',
                        moneyCents(a['outgoing']),
                        '${a['currency']}',
                      ),
                      line(
                        'Saldo al final',
                        moneyCents(a['end_balance']),
                        '${a['currency']}',
                      ),
                      Text(
                        '${a['movement_count']} movimientos. Saldo al inicio + entradas − salidas = saldo al final. Los cálculos conservan seis decimales y se muestran con redondeo habitual.',
                      ),
                      if ((a['invalid'] as num) > 0)
                        const Text(
                          'Hay movimientos incompatibles. Revisa antes de cerrar.',
                        ),
                      if (!historical)
                        Wrap(
                          spacing: AppSpace.sm,
                          children: [
                            TextButton(
                              onPressed: saving
                                  ? null
                                  : () => showAccountSummaryDialog(
                                      context,
                                      '${a['account_id']}',
                                    ),
                              child: const Text('Resumen actual'),
                            ),
                            TextButton(
                              onPressed: saving
                                  ? null
                                  : () async {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ReconcileAccountPage(
                                            initialDate: DateTime(
                                              month.year,
                                              month.month + 1,
                                              0,
                                            ),
                                            account: {
                                              'id': a['account_id'],
                                              'name': a['name'],
                                              'currency': a['currency'],
                                            },
                                          ),
                                        ),
                                      );
                                      if (mounted) load();
                                    },
                              child: const Text('Conciliar saldo'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (historical) ...[
          const SizedBox(height: AppSpace.sm),
          for (final w in reviewWarnings(s, 0)) Text('• $w'),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: GuideScope(
      topic: 'money_review',
      ready: !busy && !saving && error == null,
      child: Scaffold(
        appBar: AppBar(
          title: const GuideAnchor(
            id: 'title',
            child: Text('Revisar cifras y cierre mensual'),
          ),
          actions: [
            const AppHelpButton(topic: 'money_review'),
            IconButton(
              onPressed: busy || saving ? null : load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              padding: const EdgeInsets.all(AppSpace.lg),
              children: [
                GuideAnchor(
                  id: 'period',
                  child: Wrap(
                    spacing: AppSpace.md,
                    runSpacing: AppSpace.md,
                    children: [
                      OutlinedButton.icon(
                        onPressed: busy || saving ? null : chooseMonth,
                        icon: const Icon(Icons.calendar_month),
                        label: Text('${month.month}/${month.year}'),
                      ),
                      DropdownButton<String>(
                        value: currency,
                        items: [
                          for (final c in ['USD', 'NIO'])
                            DropdownMenuItem(value: c, child: Text(c)),
                        ],
                        onChanged: busy || saving
                            ? null
                            : (c) => setState(() => currency = c!),
                      ),
                    ],
                  ),
                ),
                if (busy) const LinearProgressIndicator(),
                if (error != null) Text(error!),
                if (review != null) ...[
                  GuideAnchor(id: 'figures', child: reviewBody(review!)),
                  for (final w in reviewWarnings(review!, pending))
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.sm),
                      child: Text('• $w'),
                    ),
                  const SizedBox(height: AppSpace.md),
                  GuideAnchor(
                    id: 'verify',
                    child: OutlinedButton.icon(
                      onPressed: saving ? null : verify,
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text(
                        'Comparar Inicio, categorías y reporte',
                      ),
                    ),
                  ),
                  if (checkResult != null) SelectableText(checkResult!),
                  OutlinedButton.icon(
                    onPressed: saving
                        ? null
                        : () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    MovementReviewPage(initialMonth: month),
                              ),
                            );
                            if (mounted) load();
                          },
                    icon: const Icon(Icons.find_in_page_outlined),
                    label: const Text(
                      'Revisar movimientos y posibles duplicados',
                    ),
                  ),
                  GuideAnchor(
                    id: 'close',
                    child: FilledButton.icon(
                      onPressed:
                          saving ||
                              !month.isBefore(
                                DateTime(
                                  DateTime.now().year,
                                  DateTime.now().month,
                                ),
                              )
                          ? null
                          : closeMonth,
                      icon: const Icon(Icons.lock_clock_outlined),
                      label: Text(
                        saving ? 'Procesando…' : 'Guardar cierre del mes',
                      ),
                    ),
                  ),
                  const Text(
                    'El cierre guarda una fotografía; no impide corregir movimientos. Solo se cierra un mes terminado. Las advertencias se conservan.',
                  ),
                ],
                const SizedBox(height: AppSpace.lg),
                GuideAnchor(
                  id: 'history',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Últimas 25 versiones de este mes',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      for (final r in history)
                        Card(
                          child: ListTile(
                            title: Text(
                              'Versión ${r['revision']} · ${reviewStamp(r['created_at'])}',
                            ),
                            subtitle: Text('${r['notes'] ?? ''}'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: saving ? null : () => showClosure(r),
                          ),
                        ),
                    ],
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
