import 'dart:convert';
import 'dart:io';
import '../lib/data/debt_installment_logic.dart';
import '../lib/data/card_statement_logic.dart';
import '../lib/data/payment_agenda_logic.dart';
import '../lib/features/credit_cards/credit_card_balances.dart';
import '../lib/utils/money.dart';

void main() {
  final raw =
      jsonDecode(
            File.fromUri(Platform.script.resolve('payment_read_fixture.json')).readAsStringSync(),
          )
          as Map;
  List<Map<String, dynamic>> rows(dynamic value) => [
    for (final r in value as List) Map<String, dynamic>.from(r as Map),
  ];
  final w = raw['workspace'] as Map, c = raw['current'] as Map;
  final old = DebtInstallmentData(
    installments: rows(raw['installments']),
    links: rows(raw['installmentLinks']),
    payments: rows(raw['debtPayments']),
  );
  final current = DebtInstallmentData(
    installments: rows(w['installments']),
    links: rows(w['links']),
    payments: rows(w['payments']),
    principalPaid: {
      for (final e in (w['principal_paid'] as Map).entries)
        '${e.key}': moneyCents(e.value),
    },
  );
  final oldCards = CardStatementData(
    statements: rows(raw['statements']),
    links: rows(raw['links']),
    payments: rows(raw['payments']),
    credits: rows(raw['credits']),
  );
  final currentCards = CardStatementData(
    statements: rows(c['statements']),
    links: rows(c['links']),
    payments: rows(c['payments']),
    credits: rows(c['credits']),
  );
  var count = 0;
  void check(bool b, String label) {
    if (!b) throw StateError(label);
    count++;
    print('PASS $label');
  }

  final debtRows = rows(raw['debts']);
  for (final d in debtRows.where((d) => d['status'] == 'active')) {
    final paid = rows(raw['debtPayments'])
        .where((p) => p['debt_id'] == d['id'] && p['is_voided'] != true)
        .fold<int>(0, (s, p) => s + moneyCents(p['principal_amount']));
    check(
      current.principalPaid[d['id']] == paid,
      'Capital agregado coincide con historial completo',
    );
  }
  for (final i in current.installments) {
    check(
      current.progress(i).remaining == old.progress(i).remaining,
      'Cuota conserva remanente con pagos seleccionados',
    );
  }
  for (final s in currentCards.statements.where(
    (s) => s['is_archived'] != true,
  )) {
    final a = currentCards.progress(s), b = oldCards.progress(s);
    check(
      a.remaining == b.remaining &&
          a.minimumRemaining == b.minimumRemaining &&
          a.known == b.known,
      'Corte conserva saldo y mínimo',
    );
  }
  int reservation(CardStatementData data) => cardBonifiableReservations(
    data.statements,
  ).fold<int>(0, (s, r) => s + moneyCents(r['amount']));
  check(
    reservation(currentCards) == reservation(oldCards),
    'Reservas bonificables idénticas',
  );
  final totals = [
    for (final d in debtRows)
      {
        'debt_id': d['id'],
        'currency': d['currency'],
        'principal_amount': moneyDecimal(current.principalPaid[d['id']] ?? 0),
        'is_voided': false,
      },
  ];
  String agenda(
    CardStatementData cards,
    DebtInstallmentData schedules,
    List<Map<String, dynamic>> payments,
  ) => jsonEncode(
    buildPaymentAgenda(
          today: DateTime(2026, 12, 24),
          cards: rows(raw['cards']),
          statements: cards,
          debts: debtRows,
          debtPayments: payments,
          installments: schedules,
        )
        .map(
          (i) => {
            'id': i.id,
            'amount': i.amount,
            'min': i.minimumRemaining,
            'date': i.date.toIso8601String(),
          },
        )
        .toList(),
  );
  check(
    agenda(currentCards, current, totals) ==
        agenda(oldCards, old, rows(raw['debtPayments'])),
    'Agenda completa coincide con versión de historial completo',
  );
  check(
    current.payments.length < rows(raw['debtPayments']).length,
    'Se reduce descarga de abonos sin cambiar cifras',
  );
  print('$count READ CHECKS PASSED');
}
