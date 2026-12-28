import '../utils/money.dart';
import 'export_report_models.dart';
import 'exchange_rate.dart';

/// El saldo conserva el signo del registro; los nombres aclaran la dirección
/// para quien reciba el archivo, sin depender de interpretar un + o un -.
class PersonAccountExportReport extends ExportReport {
  const PersonAccountExportReport({
    required super.title,
    required super.period,
    required super.generatedAt,
    required super.tables,
    required super.totals,
    required super.notes,
    super.showTotalsSummary,
    super.scopeLabel,
    required this.ownerName,
    required this.personName,
    required this.closingCents,
    this.settlementRate,
  });
  @override
  PersonAccountExportReport copyWithTables(
    List<ReportTable> value, {
    List<String>? notes,
  }) => PersonAccountExportReport(
    title: title,
    period: period,
    generatedAt: generatedAt,
    tables: value,
    totals: totals,
    notes: notes ?? this.notes,
    showTotalsSummary: showTotalsSummary,
    scopeLabel: scopeLabel,
    ownerName: ownerName,
    personName: personName,
    closingCents: closingCents,
    settlementRate: settlementRate,
  );
  final String ownerName, personName;
  final int closingCents;
  final ExchangeRate? settlementRate;
  bool get settled => closingCents == 0;
  String get debtor => closingCents > 0 ? ownerName : personName;
  String get creditor => closingCents > 0 ? personName : ownerName;
  String get direction => settled
      ? 'Ninguno le debe al otro'
      : balanceDisplayUnits(closingCents) == 0
      ? 'Diferencia menor a un centavo'
      : '$debtor le debe a $creditor';
  String get amountLabel => formatMoneyCents(closingCents.abs(), 'NIO');
  int? get paymentUsdCents => settled
      ? 0
      : settlementRate?.paymentAmountUp(closingCents.abs(), 'NIO', 'USD');
  String get paymentNioLabel => 'Si paga en córdobas: $amountLabel';
  String get paymentUsdLabel => paymentUsdCents == null
      ? 'Si paga en dólares: indica una tasa de pago'
      : 'Si paga en dólares: ${formatMoneyCents(paymentUsdCents!, 'USD')}';
  int? get paymentUsdExcessNio =>
      paymentUsdCents == null || settlementRate == null
      ? null
      : settlementRate!.convert(paymentUsdCents!, 'USD', 'NIO') -
            closingCents.abs();
  String get paymentRoundingNote =>
      paymentUsdExcessNio == null || paymentUsdExcessNio == 0
      ? 'El saldo se conserva con su precisión original; la pantalla muestra dos decimales.'
      : 'El pago en dólares está redondeado hacia arriba. Con esta tasa deja '
            '${formatMoneyCents(paymentUsdExcessNio!.abs(), 'NIO')} a favor de quien paga. '
            'El saldo se calcula con hasta seis decimales. Cualquier ajuste acordado debe registrarse explícitamente.';
  String get paymentRateLabel => settlementRate == null
      ? 'Sin tasa de pago indicada'
      : 'Tasa de pago: C\$ ${settlementRate!.decimal} por \$ 1';
}
