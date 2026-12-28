import '../../../utils/money.dart';
import '../../planning/planning_logic.dart';

const briefTitles = {
  'until_income': 'Hasta tu próximo ingreso',
  'changes': 'Qué cambió desde el mes pasado',
  'review': 'Pendientes por revisar',
  'income_use': '¿En qué se fue mi ingreso?',
  'growth': 'Gastos que están creciendo',
  'annual_cards': 'Cuánto cuesta mantener cada tarjeta',
  'collections': 'Cómo van tus cobros',
  'next_month': 'Carga de pagos del próximo mes',
};
({int incoming, int outgoing, int variation}) cashUseTotals(
  List<Map<String, dynamic>> groups,
) {
  var incoming = 0, outgoing = 0, net = 0;
  for (final r in groups) {
    final value = moneyCents(r['amount']);
    net = planningSum(net, value);
    if (['income', 'deposit'].contains(r['kind']))
      incoming = planningSum(incoming, value);
    if ([
      'expense',
      'withdrawal',
      'card_payment',
      'debt_payment',
    ].contains(r['kind']))
      outgoing = planningSum(outgoing, -value);
  }
  return (incoming: incoming, outgoing: outgoing, variation: net);
}

({
  int registered,
  int estimated,
  int income,
  int unknown,
  List<Map<String, dynamic>> events,
})
nextMonthLoad(
  Map<String, dynamic> snapshot,
  String currency, {
  Set<String>? selected,
}) {
  final today = planDate(snapshot['today']),
      first = DateTime(
        planDate(snapshot['today']).year,
        planDate(snapshot['today']).month + 1,
      ),
      last = DateTime(today.year, today.month + 2);
  var registered = 0, estimated = 0, income = 0, unknown = 0;
  final events = <Map<String, dynamic>>[];
  for (final raw in snapshot['events'] as List) {
    final r = Map<String, dynamic>.from(raw as Map),
        date = planDate(raw['due_date']);
    if (r['kind'] == 'service' ||
        r['currency'] != currency ||
        date.isBefore(first) ||
        !date.isBefore(last) ||
        (selected != null &&
            r['account_id'] != null &&
            !selected.contains('${r['account_id']}')))
      continue;
    events.add(r);
    if (r['amount'] == null) {
      unknown++;
      continue;
    }
    final amount = moneyCents(r['amount']);
    if (r['direction'] == 'income')
      income = planningSum(income, amount);
    else if (r['kind'] == 'manual')
      estimated = planningSum(estimated, amount);
    else
      registered = planningSum(registered, amount);
  }
  return (
    registered: registered,
    estimated: estimated,
    income: income,
    unknown: unknown,
    events: events,
  );
}
