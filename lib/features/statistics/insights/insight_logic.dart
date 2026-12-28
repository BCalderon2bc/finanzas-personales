import '../../../utils/money.dart';

typedef InsightRow = Map<String, dynamic>;
List<InsightRow> insightRows(dynamic raw) => [
  for (final r in raw as List? ?? const []) Map<String, dynamic>.from(r as Map),
];
DateTime insightMonth(DateTime day) => DateTime(day.year, day.month);
DateTime insightThrough(DateTime month, DateTime now) {
  final end = DateTime(month.year, month.month + 1, 0);
  final today = DateTime(now.year, now.month, now.day);
  return end.isBefore(today) ? end : today;
}

String insightDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String insightMonthLabel(DateTime d) =>
    '${const ['Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre'][d.month - 1]} ${d.year}';
({int income, int expense, int skipped}) insightTotals(
  InsightRow data,
  bool current,
) {
  final row = insightRows(
    data['totals'],
  ).where((e) => e['current'] == current).firstOrNull;
  return (
    income: moneyCents(row?['income'] ?? 0),
    expense: moneyCents(row?['expense'] ?? 0),
    skipped: (row?['skipped'] as num?)?.toInt() ?? 0,
  );
}

const insightTitles = <String, String>{
  'bridge': '¿Por qué cambió mi saldo?',
  'card': 'Disponible de la tarjeta',
  'comparison': 'Este mes frente al anterior',
  'wealth': 'Evolución de tu patrimonio',
  'costs': 'Costo de tus deudas',
  'calendar': 'Calendario del dinero',
  'closing': 'Resumen del cierre mensual',
  'income_use': '¿En qué se fue mi ingreso?',
  'growth': 'Gastos que están creciendo',
};
const bridgeLabels = {
  'income': 'Ingresos',
  'deposit': 'Depósitos y cobros',
  'expense': 'Gastos',
  'withdrawal': 'Retiros',
  'transfer': 'Transferencias enviadas',
  'transfer_in': 'Transferencias recibidas',
  'card_payment': 'Pagos de tarjetas',
  'debt_payment': 'Pagos de préstamos',
};
String insightExplanation(String kind) => switch (kind) {
  'bridge' =>
    'Saldo al inicio del mes + entradas − salidas = saldo al final del mes. Las transferencias y los pagos de capital cambian tu saldo, pero no se cuentan de nuevo como gastos financieros. La cuenta conserva su moneda original. Incluye movimientos fechados en todo el mes, incluso programados con fecha futura.',
  'card' =>
    'Disponible estimado = límite − uso del límite compartido. Se usa la tasa propia del límite, no la tasa de una compra. Se incluyen flotantes activos e intereses bonificables pendientes que reservan límite; los cargos excluidos del límite se separan. El banco puede tener otros cargos o aplicar otra tasa.',
  'comparison' =>
    'Comparamos del día 1 hasta el día seleccionado con los mismos días del mes anterior, limitados a los días que existen en ese mes. Cada movimiento usa su tasa guardada; si falta, usa la tasa general. Las devoluciones reducen el gasto una vez. Los pagos de tarjeta y el capital de préstamos no duplican gastos.',
  'wealth' =>
    'Se muestran importes en su moneda original, separados entre USD y NIO. Patrimonio = cuentas + bienes estimados + capital por cobrar + saldo neto con personas − tarjetas − capital de préstamos. La línea usa la última captura guardada de cada mes; no reconstruye meses sin capturas. El valor actual corresponde a hoy, no al mes histórico seleccionado.',
  'costs' =>
    'Total pagado = capital + intereses + seguro + otras comisiones. El seguro ya está incluido en fee_amount y aquí se separa, nunca se suma dos veces. El capital reduce la deuda; el resto es costo financiero. Cada componente se convierte con la tasa del pago o la general. Se excluyen pagos anulados.',
  'calendar' =>
    'El calendario muestra ingresos y gastos financieros registrados por día, no saldos ni todas las entradas de efectivo. Una fecha puede tener ambos. Toca un día para ver sus movimientos en la moneda original; el resumen usa la seleccionada. Las transferencias y el capital de préstamos no se duplican como gasto.',
  _ =>
    'Este es un resumen calculado con los registros actuales; no declara que hayas cerrado el mes. Guardar o consultar una fotografía del cierre se hace en Revisar y cerrar mes. La conciliación corresponde al saldo y fecha exactos de cada cuenta. Una corrección posterior puede cambiar este resumen sin cambiar una fotografía ya guardada.',
};
