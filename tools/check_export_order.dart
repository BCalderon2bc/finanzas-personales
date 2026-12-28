import '../lib/data/export_report_order.dart';
import '../lib/data/export_report_models.dart';
import '../lib/data/person_account_export_report.dart';
import '../lib/data/exchange_rate.dart';
import '../lib/data/card_export_reports.dart';
import '../lib/features/dashboard/menu_structure.dart';
import '../lib/utils/money.dart';

int checks = 0;
void check(bool ok, String message) {
  if (!ok) throw StateError(message);
  checks++;
  print('PASS $message');
}

void main() {
  final totals = [const ReportTotal('USD', 'Total', 12000000)];
  final footers = <List<Object?>>[
    ['Final', const MoneyCell(12000000)],
  ];
  final original = ExportReport(
    title: 'Test',
    period: 'Test',
    generatedAt: DateTime(2026),
    totals: totals,
    notes: ['Nota'],
    scopeLabel: 'Solo cuenta',
    showTotalsSummary: false,
    tables: [
      ReportTable(
        'Detalle',
        ['Fecha', 'Descripción', 'Saldo'],
        [
          ['31/12/2025', 'Old', const MoneyCell(1)],
          [
            ReportDateCell(DateTime(2026, 1, 2, 8)),
            'Morning',
            const MoneyCell(2),
          ],
          [
            ReportDateCell(DateTime(2026, 1, 2, 18)),
            'Evening',
            const MoneyCell(3),
          ],
          ['Sin fecha', 'Unknown', const MoneyCell(4)],
        ],
        footerRows: footers,
      ),
      ReportTable(
        'Resumen',
        ['Cuenta', 'Monto'],
        [
          ['B', 2],
          ['A', 1],
        ],
      ),
      ReportTable(
        'Cuotas',
        ['Vencimiento', 'Cuota'],
        [
          ['01/02/2026', 1],
          ['31/01/2026', 2],
          ['Sin fecha', 3],
        ],
      ),
    ],
  );
  final latest = orderExportReport(original);
  check(
    latest.tables.first.rows.map((r) => r[1]).join(',') ==
        'Evening,Morning,Old,Unknown',
    'Default sorts newest first, retaining hour',
  );
  final oldest = orderExportReport(
    original,
    order: ExportDateOrder.oldestFirst,
  );
  check(
    oldest.tables.first.rows.map((r) => r[1]).join(',') ==
        'Old,Morning,Evening,Unknown',
    'Oldest first supports year boundary and exact timestamp',
  );
  check(
    original.tables.first.rows.first[1] == 'Old',
    'Source order never mutated',
  );
  check(
    latest.tables.first.rows.first[2] == original.tables.first.rows[2][2],
    'Per-movement running balance travels with entire row',
  );
  check(identical(latest.totals, totals), 'Report totals unchanged');
  check(
    identical(latest.tables.first.footerRows, footers),
    'Footer rows retained',
  );
  check(
    identical(latest.tables[1], original.tables[1]),
    'Summary without date is kept intact',
  );
  check(
    latest.tables[2].rows.first[1] == 1 && oldest.tables[2].rows.first[1] == 2,
    'Installments use due date',
  );
  check(
    !latest.showTotalsSummary && latest.scopeLabel == 'Solo cuenta',
    'Formatting and scope metadata retained',
  );
  check(
    latest.notes.first == 'Nota' && latest.notes.last.contains('Más recientes'),
    'Export records selected order',
  );
  check(
    orderExportReport(
          latest,
        ).notes.where((n) => n.startsWith('Orden del detalle:')).length ==
        1,
    'Reapplying order does not duplicate note',
  );
  check(
    ReportDateCell(DateTime(2026, 1, 2, 18)).toString() == '02/01/2026',
    'Visible date format unchanged',
  );
  final equal = ExportReport(
    title: 'Equal',
    period: '',
    generatedAt: DateTime(2026),
    totals: [],
    notes: [],
    tables: [
      ReportTable(
        'Rows',
        ['Fecha', 'Title'],
        [
          ['01/01/2026', 'A'],
          ['01/01/2026', 'B'],
          ['bad', 'C'],
          ['31/02/2026', 'D'],
        ],
      ),
    ],
  );
  check(
    orderExportReport(equal).tables.first.rows.map((r) => r[1]).join(',') ==
        'A,B,C,D',
    'Equal dates stable; invalid dates last',
  );
  final person = PersonAccountExportReport(
    title: 'Person',
    period: '',
    generatedAt: DateTime(2026),
    tables: original.tables,
    totals: totals,
    notes: [],
    ownerName: 'Titular',
    personName: 'Persona',
    closingCents: moneyCents('2455.51'),
    settlementRate: ExchangeRate.tryParse('36.6243'),
  );
  final sortedPerson = orderExportReport(person);
  check(
    sortedPerson is PersonAccountExportReport,
    'Person-specific report type preserved',
  );
  final sp = sortedPerson as PersonAccountExportReport;
  check(
    sp.direction == person.direction &&
        sp.paymentUsdCents == person.paymentUsdCents &&
        sp.closingCents == person.closingCents,
    'Direction, payment alternative, rate and exact closing preserved',
  );
  final account = debitCardsExport(
    cards: [],
    accounts: [
      {'id': 'a', 'name': 'Cash', 'currency': 'USD', 'opening_balance': '10'},
    ],
    transactions: [
      {
        'id': '1',
        'account_id': 'a',
        'currency': 'USD',
        'transaction_type': 'income',
        'amount': '5',
        'transaction_date': '2020-01-01T12:00:00Z',
      },
      {
        'id': '2',
        'account_id': 'a',
        'currency': 'USD',
        'transaction_type': 'expense',
        'amount': '2',
        'transaction_date': '2020-01-02T12:00:00Z',
      },
    ],
    cardPayments: [],
    debtPayments: [],
    start: DateTime(2020),
    end: DateTime(2020, 1, 31),
    generatedAt: DateTime(2020, 2),
    currency: 'all',
    allAccounts: true,
  );
  final sortedAccount = orderExportReport(account);
  final table = sortedAccount.tables.firstWhere(
    (t) => t.name == 'Movimientos de cuentas',
  );
  check(
    '${table.rows.first[0]}' == '02/01/2020',
    'Real account export detail uses newest first',
  );
  check(
    (table.rows.first[7] as MoneyCell).cents == moneyCents('13') &&
        (table.rows.last[7] as MoneyCell).cents == moneyCents('15'),
    'Account balances computed oldest first, then displayed newest first',
  );
  check(
    sortedAccount.totals.map((t) => t.cents).join(',') ==
        account.totals.map((t) => t.cents).join(','),
    'Real account final totals identical',
  );
  final destinations = [
    for (final group in mainMenuGroups) ...group.destinations,
    ...settingsMaintenanceDestinations,
  ];
  check(
    destinations.length == MenuDestination.values.length &&
        destinations.toSet().length == destinations.length,
    'Every menu destination appears exactly once',
  );
  check(
    mainMenuGroups.last.id == 'settings',
    'Settings stays separate at the bottom',
  );
  final analysis = mainMenuGroups.firstWhere((g) => g.id == 'analysis');
  check(
    analysis.destinations.take(2).toList().join(',') ==
        [MenuDestination.statistics, MenuDestination.reports].join(','),
    'Statistics and reports lead analysis',
  );
  print('ALL $checks EXPORT AND MENU CHECKS PASSED');
}
