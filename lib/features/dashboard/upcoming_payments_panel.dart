import '../../core/design_tokens.dart';
import '../../core/app_theme.dart' show appMuted, primaryColor;
import 'zero_plans_agenda.dart';
import '../../data/payment_agenda_labels.dart';
import 'package:flutter/material.dart';
import '../../core/supabase_client.dart';
import '../../data/card_statement_repository.dart';
import '../../data/payment_agenda_logic.dart';
import '../../data/debt_installment_repository.dart';
import '../../utils/money.dart';
import '../../widgets/adaptive_layout.dart';

class UpcomingPaymentsPanel extends StatefulWidget {
  const UpcomingPaymentsPanel({
    super.key,
    required this.refreshToken,
    required this.onCard,
    required this.onDebt,
    this.onInstallments,
  });

  final Object refreshToken;
  final ValueChanged<Map<String, dynamic>> onCard;
  final ValueChanged<Map<String, dynamic>> onDebt;
  final ValueChanged<Map<String, dynamic>>? onInstallments;

  @override
  State<UpcomingPaymentsPanel> createState() => _UpcomingPaymentsPanelState();
}

class _UpcomingPaymentsPanelState extends State<UpcomingPaymentsPanel> {
  bool loading = true;
  bool expanded = false;

  String? error;

  int requestId = 0;

  List<AgendaItem> items = [];

  CardStatementData? statementData;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant UpcomingPaymentsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.refreshToken != widget.refreshToken) {
      load();
    }
  }

  @override
  void dispose() {
    requestId++;
    super.dispose();
  }

  Future<void> load() async {
    if (!mounted) return;

    final request = ++requestId;

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final userId = supabase.auth.currentUser?.id;

      if (userId == null) {
        throw StateError('Debes iniciar sesión.');
      }

      final values = await Future.wait<Object>([
        loadCurrentCardStatements(userId),
        statementRows(
          'credit_cards',
          'id,name,currency,closing_day,payment_day,is_active,card_reference,financial_institutions(name)',
          userId,
        ),
        statementRows(
          'debts',
          'id,description,creditor_name,currency,original_amount,status,due_date',
          userId,
        ),
        loadDebtWorkspace(userId),
      ]);

      if (!mounted || request != requestId) return;

      if (supabase.auth.currentUser?.id != userId) {
        throw StateError('La sesión cambió.');
      }

      final statements = values[0] as CardStatementData;
      final schedules = values[3] as DebtInstallmentData;
      final debtRows = values[2] as List<Map<String, dynamic>>;

      final agenda = buildPaymentAgenda(
        today: DateTime.now(),
        statements: statements,
        cards: values[1] as List<Map<String, dynamic>>,
        debts: values[2] as List<Map<String, dynamic>>,
        debtPayments: [
          for (final debt in debtRows)
            {
              'debt_id': debt['id'],
              'currency': debt['currency'],
              'principal_amount': moneyDecimal(
                schedules.principalPaid['${debt['id']}'] ?? 0,
              ),
              'is_voided': false,
            },
        ],
        installments: schedules,
      );

      if (!mounted || request != requestId) return;

      setState(() {
        statementData = statements;
        items = agenda;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (!mounted || request != requestId) return;

      setState(() {
        error = '$e';
        loading = false;
      });
    }
  }

  DateTime _dateOnly(DateTime date) {
    final local = date.isUtc ? date.toLocal() : date;

    return DateTime(local.year, local.month, local.day);
  }

  int _calendarDaysDiff(DateTime target, DateTime today) {
    return _dateOnly(target).difference(_dateOnly(today)).inDays;
  }

  String _relativeDayLabel(int days, {required bool isCut}) {
    if (days < 0) {
      final absDays = -days;

      return '${isCut ? 'Pasó' : 'Venció'} hace '
          '$absDays ${absDays == 1 ? 'día' : 'días'}';
    }

    if (days == 0) return 'Hoy';
    if (days == 1) return 'Mañana';

    return 'En $days días';
  }

  DateTime? bonusDateFor(AgendaItem item) {
    if (item.kind != AgendaKind.cardPayment) return null;

    final statements = statementData?.statements;

    if (statements == null || statements.isEmpty) {
      return null;
    }

    final cardId = '${item.entity['id'] ?? ''}';

    final currency = (item.currency ?? '').trim().toUpperCase();

    if (cardId.isEmpty || currency.isEmpty) return null;

    final dueIso = _dateOnly(item.date).toIso8601String().split('T').first;

    final matching = statements.where((s) {
      if (s['is_voided'] == true || s['is_archived'] == true) {
        return false;
      }

      if ('${s['credit_card_id'] ?? ''}' != cardId) {
        return false;
      }

      return '${s['currency'] ?? ''}'.trim().toUpperCase() == currency;
    }).toList();

    if (matching.isEmpty) return null;

    Map<String, dynamic>? chosen;

    for (final statement in matching) {
      final statementDue = '${statement['due_date'] ?? ''}'.split('T').first;

      if (statementDue == dueIso) {
        chosen = statement;
        break;
      }
    }

    chosen ??= matching.first;

    final rawBonus = chosen['bonus_payment_date']?.toString().trim();

    if (rawBonus == null || rawBonus.isEmpty) {
      return null;
    }

    return DateTime.tryParse(rawBonus);
  }

  Widget agendaRow(AgendaItem item, DateTime today) {
    final compact = compactLayout(context);

    final days = _calendarDaysDiff(item.date, today);

    final isCut = item.kind == AgendaKind.cardCut;

    final loan =
        item.kind == AgendaKind.loanMaturity ||
        item.kind == AgendaKind.loanInstallment;

    final coveredMinimum =
        item.kind == AgendaKind.cardPayment && item.minimumRemaining == 0;

    final Color color;

    if (isCut) {
      color = primaryColor;
    } else if (days < 0 &&
        (loan || (!coveredMinimum && item.minimumRemaining != null))) {
      color = const Color(0xFFB13D32);
    } else if (days <= 0) {
      color = const Color(0xFF946200);
    } else {
      color = primaryColor;
    }

    final when = _relativeDayLabel(days, isCut: isCut);

    final label = isCut
        ? 'Corte de tarjeta'
        : item.kind == AgendaKind.loanInstallment
        ? 'Cuota de préstamo'
        : loan
        ? 'Vencimiento de capital'
        : 'Pago de tarjeta';

    final bonusDate = bonusDateFor(item);

    final bonusDays = bonusDate == null
        ? null
        : _calendarDaysDiff(bonusDate, today);

    return Padding(
      padding: EdgeInsets.only(top: AppSpace.sm),
      child: Material(
        color: color.withAlpha(9),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (item.kind == AgendaKind.loanInstallment) {
              (widget.onInstallments ?? widget.onDebt)(item.entity);
            } else if (loan) {
              widget.onDebt(item.entity);
            } else {
              widget.onCard(item.entity);
            }
          },
          child: Padding(
            padding: EdgeInsets.all(compact ? AppSpace.sm : AppSpace.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isCut
                      ? Icons.event_note_outlined
                      : loan
                      ? Icons.handshake_outlined
                      : Icons.credit_card_outlined,
                  color: color,
                  size: compact ? 18 : 22,
                ),

                SizedBox(width: AppSpace.sm),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              loan
                                  ? (item.title.trim().isEmpty
                                        ? 'Préstamo sin descripción'
                                        : item.title)
                                  : agendaCardLabel(
                                      item.entity,
                                      includeName: false,
                                    ),
                              style: const TextStyle(
                                fontSize: AppType.body,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),

                          const SizedBox(width: AppSpace.sm),

                          Text(
                            when,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: color,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),

                      if (loan) ...[
                        const SizedBox(height: AppSpace.micro),

                        Text(
                          agendaDebtCreditor(item.entity),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],

                      const SizedBox(height: AppSpace.micro),

                      Text(
                        '$label'
                        '${item.currency == null ? '' : ' · ${item.currency}'}'
                        ' · ${isCut ? 'Corte' : 'Fecha límite'}'
                        ' · ${shortStatementDate(item.date.toIso8601String())}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),

                      if (bonusDate != null && bonusDays != null) ...[
                        const SizedBox(height: AppSpace.micro),

                        Text(
                          bonusDays < 0
                              ? 'Bonificación venció · '
                                    '${shortStatementDate(bonusDate.toIso8601String())}'
                              : 'Para bonificar · '
                                    '${shortStatementDate(bonusDate.toIso8601String())}'
                                    ' (${bonusDays == 0
                                        ? 'Hoy'
                                        : bonusDays == 1
                                        ? 'Mañana'
                                        : 'En $bonusDays días'})',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: bonusDays < 0
                                    ? appMuted
                                    : const Color(0xFF946200),
                                fontWeight: bonusDays < 0
                                    ? FontWeight.w400
                                    : FontWeight.w600,
                              ),
                        ),
                      ],

                      if (item.amount != null) ...[
                        const SizedBox(height: AppSpace.sm),

                        Text(
                          '${item.kind == AgendaKind.loanInstallment
                              ? 'Cuota pendiente'
                              : loan
                              ? 'Capital pendiente'
                              : 'Saldo pendiente del corte'} · '
                          '${formatMoneyCents(item.amount!, item.currency!)}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),

                        if (item.kind == AgendaKind.cardPayment)
                          Text(
                            item.minimumRemaining == null
                                ? 'Mínimo: sin registrar'
                                : item.minimumRemaining == 0
                                ? 'Mínimo cubierto'
                                : 'Mínimo pendiente · '
                                      '${formatMoneyCents(item.minimumRemaining!, item.currency!)}',
                          ),
                      ] else if (!isCut)
                        Text(
                          item.needsStatement
                              ? 'Registra el corte para conocer el monto.'
                              : 'Monto por revisar.',
                        ),
                    ],
                  ),
                ),

                const SizedBox(width: AppSpace.micro),

                Tooltip(
                  message: 'Ver detalle',
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: appMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> agendaGroups(DateTime today) {
    const titles = ['Vencidos', 'Hoy', 'Próximos', 'Cortes de tarjeta'];

    final visible = items.take(expanded ? items.length : 5).toList();

    final result = <Widget>[];

    for (var group = 0; group < titles.length; group++) {
      final groupItems = visible
          .where((item) => agendaUrgency(item, today) == group)
          .toList();

      if (groupItems.isEmpty) continue;

      result.add(
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.md),
          child: Text(
            titles[group],
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      );

      result.add(
        AdaptiveColumns(
          minColumnWidth: 380,
          maxColumns: 2,
          spacing: AppSpace.md,
          children: [for (final item in groupItems) agendaRow(item, today)],
        ),
      );
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.event_available_outlined, color: primaryColor),

                const SizedBox(width: AppSpace.sm),

                const Expanded(
                  child: Text(
                    'Próximos pagos',
                    style: TextStyle(
                      fontSize: AppType.section,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),

                IconButton(
                  tooltip: 'Actualizar próximos pagos',
                  onPressed: loading ? null : load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),

            Text(
              'Fechas pasadas, hoy y próximos 7 días. Importes en la moneda del pago.',
              style: TextStyle(color: appMuted, fontSize: AppType.caption),
            ),

            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                child: LinearProgressIndicator(),
              )
            else if (error != null) ...[
              const SizedBox(height: AppSpace.md),

              const Text('No se pudo cargar la agenda.'),

              SelectableText(
                error!,
                style: const TextStyle(fontSize: AppType.caption),
              ),

              TextButton(onPressed: load, child: const Text('Reintentar')),
            ] else if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.lg),
                child: Text(
                  'No hay otros vencimientos pendientes ni cortes previstos para los próximos 7 días.',
                ),
              )
            else ...[
              ...agendaGroups(DateTime.now()),

              if (items.length > 5)
                TextButton(
                  onPressed: () {
                    setState(() {
                      expanded = !expanded;
                    });
                  },
                  child: Text(
                    expanded ? 'Mostrar menos' : 'Ver todos (${items.length})',
                  ),
                ),
            ],

            ZeroPlansAgenda(
              refreshToken: (widget.refreshToken, requestId),
              onChanged: load,
            ),

            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text(
                'Qué incluye esta agenda',
                style: TextStyle(fontSize: AppType.caption),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.md),
                  child: Text(
                    'Las tarjetas usan el estado de cuenta vigente de cada moneda. Si aún no hay corte, la fecha habitual '
                    'solo aparece como recordatorio sin monto. Los préstamos muestran su fecha registrada de vencimiento y '
                    'el capital pendiente si no hay cuotas configuradas. Con un calendario vigente, muestra sus cuotas pendientes, sin sumarlas otra vez al capital. Los pagos cubiertos no aparecen como pendientes. '
                    'La agenda se calcula al actualizar el inicio y es independiente del mes del reporte.',
                    style: TextStyle(
                      color: appMuted,
                      fontSize: AppType.caption,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
