import 'package:flutter/material.dart';
import '../../../data/card_statement_logic.dart';
import '../../../data/payment_agenda_labels.dart';
import '../../../utils/money.dart';
import '../../credit_cards/credit_cards_page.dart';
import '../../receivable_loans/receivable_loans_page.dart';
import '../../recurring_expenses/recurring_expenses_page.dart';
import '../../planning/planning_page.dart';
import '../../planning/movement_review_page.dart';
import '../../accounts/accounts_page.dart';
import '../insights/insight_logic.dart';
import '../insights/insight_repository.dart';
import 'home_highlight_logic.dart';
import 'service_payment_link.dart';

class HomeHighlight extends StatefulWidget {
  const HomeHighlight({
    super.key,
    required this.kind,
    required this.repository,
    required this.revision,
  });
  final String kind;
  final InsightRepository repository;
  final Object revision;
  @override
  State<HomeHighlight> createState() => _HomeHighlightState();
}

class _HomeHighlightState extends State<HomeHighlight> {
  String currency = 'USD';
  late Future<InsightRow> future;
  @override
  void initState() {
    super.initState();
    widget.repository.addListener(reload);
    fetch();
  }

  @override
  void dispose() {
    widget.repository.removeListener(reload);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HomeHighlight old) {
    super.didUpdateWidget(old);
    if (old.repository != widget.repository) {
      old.repository.removeListener(reload);
      widget.repository.addListener(reload);
    }
    if (old.revision != widget.revision ||
        old.kind != widget.kind ||
        old.repository != widget.repository)
      fetch();
  }

  void reload() {
    if (mounted) setState(fetch);
  }

  void fetch() {
    final now = insightMonth(DateTime.now());
    Future<InsightRow> read(String kind) =>
        widget.repository.load(kind, now, currency, widget.revision);
    future = widget.kind == 'attention'
        ? Future.wait([
            read('planning'),
            read('review'),
          ]).then((r) => {'planning': r[0], 'review': r[1]})
        : read(widget.kind);
  }

  Future<void> open(Widget page) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) widget.repository.clear();
  }

  String cash(dynamic value, dynamic unit) => value == null
      ? 'Por revisar'
      : formatMoneyCents(moneyCents(value), '$unit');
  Widget action(String label, Widget page) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: () => open(page),
      icon: const Icon(Icons.arrow_forward, size: 18),
      label: Text(label),
    ),
  );
  Widget note(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
  Widget row(
    String title,
    String subtitle,
    String amount, {
    VoidCallback? onTap,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 150),
      child: Text(
        amount,
        textAlign: TextAlign.right,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    onTap: onTap,
  );
  void preview(InsightRow r) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('${r['title']}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${r['origin']} · ${shortStatementDate(r['date'])}'),
            const SizedBox(height: 12),
            Text('Importe original: ${cash(r['amount'], r['currency'])}'),
            if (r['currency'] != currency)
              Text('Equivalente: ${cash(r['converted'], currency)}'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );

  Widget content(InsightRow data) {
    final rows = insightRows(data['rows']);
    switch (widget.kind) {
      case 'priority':
        final statements = CardStatementData(
          statements: insightRows(data['statements']),
          links: insightRows(data['links']),
          payments: insightRows(data['payments']),
          credits: insightRows(data['credits']),
        );
        final ranked = prioritizedStatements(statements, DateTime.now());
        final cards = {
          for (final c in insightRows(data['cards'])) '${c['id']}': c,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            note(
              'Primero mínimos vencidos; después cortes por revisar y próximos vencimientos. Cada moneda conserva su importe. No compara tasas de interés.',
            ),
            if (ranked.isEmpty)
              const Text('No hay cortes vigentes pendientes registrados.'),
            for (final p in ranked.take(3))
              Builder(
                builder: (_) {
                  final s = p.statement,
                      card = cards['${p.statement['credit_card_id']}'];
                  final bonus = statementDate(s['bonus_payment_date']);
                  final eligible =
                      p.known &&
                      moneyCents(s['bonifiable_interest_due'] ?? '0') > 0 &&
                      s['bonifiable_interest_status'] == 'pending' &&
                      bonus != null &&
                      daysUntil(bonus, DateTime.now()) >= 0;
                  final due = statementDate(s['due_date']);
                  final late =
                      due != null &&
                      daysUntil(due, DateTime.now()) < 0 &&
                      (p.minimumRemaining ?? 0) > 0;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${agendaCardLabel(card, includeName: false)} · ${s['currency']}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            '${late ? 'Mínimo vencido' : 'Vence'} · ${shortStatementDate(s['due_date'])}',
                          ),
                          Text(
                            'Mínimo pendiente: ${formatMoneyCents(p.minimumRemaining, '${s['currency']}')}',
                          ),
                          Text(
                            'Falta para cubrir el corte: ${formatMoneyCents(p.remaining, '${s['currency']}')}',
                          ),
                          if (!p.known)
                            const Text(
                              'Revisa los vínculos de pagos antes de decidir cuánto abonar.',
                            ),
                          if (eligible)
                            Text(
                              'Puedes cumplir la fecha de bonificación registrada: ${shortStatementDate(s['bonus_payment_date'])}. Confirma las condiciones del banco.',
                            ),
                          if (!eligible &&
                              s['bonifiable_interest_status'] == 'pending')
                            const Text(
                              'Bonificación pendiente: revisa la fecha y las condiciones del corte.',
                            ),
                          action(
                            'Ver corte y pagos',
                            CreditCardsPage(
                              initialCardId: '${s['credit_card_id']}',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            if (ranked.length > 3)
              action('Ver las demás tarjetas', const CreditCardsPage()),
          ],
        );
      case 'purchases':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            note(
              'Mes actual hasta hoy. Cinco compras de cuentas y tarjetas, ordenadas por importe convertido. Excluye pagos, retiros de tarjeta e intereses. Toca una compra para ver su importe original.',
            ),
            if ((data['skipped'] as num? ?? 0) > 0)
              Text(
                '${data['skipped']} compras sin tasa válida quedaron fuera; la clasificación es parcial.',
              ),
            if (rows.isEmpty)
              const Text('No hay compras comparables en este mes.'),
            for (final r in rows)
              row(
                '${r['title']}',
                '${r['origin']} · ${shortStatementDate(r['date'])}',
                cash(r['converted'], currency),
                onTap: () => preview(r),
              ),
          ],
        );
      case 'incoming':
        final totals = insightRows(data['totals']);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            note(
              'Capital pendiente de Préstamos por cobrar. Próximos 30 días incluye hoy. No se suma al dinero disponible ni garantiza que lo recibirás; no incluye cuentas compartidas ni intereses futuros.',
            ),
            if (totals.isEmpty)
              const Text('No hay préstamos por cobrar registrados.'),
            for (final t in totals) ...[
              row(
                'Por entrar · ${t['currency']}',
                'Desde hoy hasta ${shortStatementDate(insightDay(DateTime.now().add(const Duration(days: 30))))}',
                cash(t['upcoming'], t['currency']),
              ),
              row(
                'Vencido',
                'Pendiente con fecha anterior a hoy',
                cash(t['overdue'], t['currency']),
              ),
              if (moneyCents(t['undated']) > 0)
                row(
                  'Sin fecha acordada',
                  'Fuera de la previsión de 30 días',
                  cash(t['undated'], t['currency']),
                ),
              if (moneyCents(t['later']) > 0)
                row(
                  'Más adelante',
                  'Vence después de los próximos 30 días',
                  cash(t['later'], t['currency']),
                ),
              if ((t['issues'] as num? ?? 0) > 0)
                const Text(
                  'Total parcial: hay pagos en otra moneda sin capital aplicado. Revisa el préstamo.',
                ),
            ],
            for (final r in rows)
              row(
                '${r['title']}',
                'Vence ${shortStatementDate(r['date'])}',
                cash(r['amount'], r['currency']),
              ),
            action('Revisar cobros y fechas', const ReceivableLoansPage()),
          ],
        );
      case 'fixed':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            note(
              'Último pago real frente al anterior, en la misma moneda y períodos distintos. Busca hasta 24 meses. El aumento puede incluir extras o cambios en tu parte; no implica que el proveedor subió su tarifa.',
            ),
            if (rows.isEmpty)
              const Text(
                'No se detectaron aumentos con dos pagos comparables.',
              ),
            for (final r in rows)
              row(
                '${r['title']}',
                '${shortStatementDate(r['prior_period'])}: ${cash(r['previous'], r['currency'])}\n${shortStatementDate(r['period'])}: ${cash(r['amount'], r['currency'])}',
                '+${formatMoneyCents(moneyCents(r['amount']) - moneyCents(r['previous']), '${r['currency']}')}',
              ),
            if (data['has_more'] == true)
              note(
                'Se muestran cinco servicios; revisa los demás desde Gastos fijos.',
              ),
            TextButton.icon(
              onPressed: () async {
                final changed = await linkServicePayment(context);
                if (changed == true && mounted) widget.repository.clear();
              },
              icon: const Icon(Icons.link),
              label: const Text('Vincular un pago real'),
            ),
            note(
              'Si solo marcaste el mes como pagado, vincula su movimiento para poder comparar los importes.',
            ),
            action(
              'Revisar servicios y suscripciones',
              const RecurringExpensesPage(),
            ),
          ],
        );
      default:
        final planning = Map<String, dynamic>.from(data['planning'] as Map);
        final review = Map<String, dynamic>.from(data['review'] as Map);
        final flags = Map<String, dynamic>.from(review['review'] as Map);
        final issues = insightRows(flags['rows']);
        final accounts = insightRows(review['accounts']);
        final today = DateTime.now();
        final due = insightRows(planning['events']).where((e) {
          final d = statementDate(e['due_date']);
          return e['direction'] == 'expense' &&
              d != null &&
              daysUntil(d, today) <= 7;
        }).toList();
        final overdue = due
            .where((e) => daysUntil(statementDate(e['due_date'])!, today) < 0)
            .length;
        if (due.isEmpty && issues.isEmpty && accounts.isEmpty)
          return const Text(
            'Todo al día: sin pagos próximos ni avisos de revisión registrados.',
          );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (due.isNotEmpty) ...[
              Text(
                '$overdue pagos vencidos · ${due.length - overdue} próximos en 7 días',
              ),
              for (final r in due.take(3))
                row(
                  '${r['title']}',
                  shortStatementDate(r['due_date']),
                  cash(r['amount'], r['currency']),
                ),
              action('Revisar pagos previstos', const PlanningPage()),
            ],
            if (issues.isNotEmpty) ...[
              Text(
                '${flags['has_more'] == true ? 'Al menos ' : ''}${issues.length} avisos en movimientos del mes. Son indicios, no errores confirmados.',
              ),
              action(
                'Revisar movimientos',
                MovementReviewPage(initialMonth: insightMonth(today)),
              ),
            ],
            if (accounts.isNotEmpty) ...[
              Text(
                '${accounts.length} cuentas sin conciliación vigente. No significa que tengan una diferencia.',
              ),
              action(
                'Revisar conciliación',
                AccountsPage(initialAccountId: '${accounts.first['id']}'),
              ),
            ],
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  homeHighlightTitles[widget.kind]!,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Actualizar resúmenes',
                onPressed: widget.repository.clear,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (widget.kind == 'purchases')
            Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'USD', label: Text('USD')),
                  ButtonSegment(value: 'NIO', label: Text('C\$')),
                ],
                selected: {currency},
                onSelectionChanged: (v) => setState(() {
                  currency = v.first;
                  fetch();
                }),
              ),
            ),
          FutureBuilder<InsightRow>(
            future: future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done)
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: LinearProgressIndicator(),
                );
              if (snap.hasError)
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'No se pudo cargar el resumen. Revisa la conexión y que estén instaladas las funciones actualizadas.',
                    ),
                    TextButton(
                      onPressed: () => widget.repository.clear(),
                      child: const Text('Reintentar'),
                    ),
                  ],
                );
              try {
                return content(snap.data!);
              } catch (_) {
                return const Text(
                  'Hay datos incompletos o importes inválidos. Revisa este módulo antes de usar el resumen.',
                );
              }
            },
          ),
        ],
      ),
    ),
  );
}
