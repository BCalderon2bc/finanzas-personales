import '../lib/data/card_interest_rates.dart';
import '../lib/utils/money.dart';
import '../lib/features/credit_cards/credit_card_balances.dart';
import '../lib/data/debt_installment_logic.dart';
import '../lib/data/card_statement_logic.dart';

void main() {
  var count = 0;
  void check(bool ok, String name) {
    if (!ok) throw StateError(name);
    count++;
    print('PASS $name');
  }

  final accounts = <Map<String, dynamic>>[
    {'id': 'a', 'currency': 'USD', 'opening_balance': '100'},
    {'id': 'b', 'currency': 'NIO', 'opening_balance': '0'},
  ];
  Map<String, dynamic> tx(String type, String amount, {bool voided = false}) =>
      {
        'account_id': 'a',
        'transaction_type': type,
        'amount': amount,
        'is_voided': voided,
      };
  final balances = calculateBalances(
    accounts,
    [
      tx('expense', '20'),
      tx('expense', '90', voided: true),
      tx('income', '10'),
      tx('adjustment', '4', voided: true),
    ],
    cardPayments: [
      {'account_id': 'a', 'currency': 'USD', 'amount': '5', 'is_voided': false},
      {
        'account_id': 'a',
        'currency': 'NIO',
        'amount': '100',
        'is_voided': true,
      },
    ],
    debtPayments: [
      {
        'account_id': 'a',
        'currency': 'USD',
        'principal_amount': '10',
        'interest_amount': '2',
        'fee_amount': '3',
        'insurance_amount': '1',
      },
      {
        'account_id': 'a',
        'currency': 'USD',
        'principal_amount': '90',
        'interest_amount': '0',
        'fee_amount': '0',
        'is_voided': true,
      },
    ],
  );
  check(
    balances['a'] == moneyCents('70'),
    'Anulaciones no afectan saldo; seguro incluido una sola vez',
  );
  final fx = calculateBalances(accounts, [
    {
      'account_id': 'a',
      'destination_account_id': 'b',
      'transaction_type': 'transfer',
      'amount': '10',
      'destination_amount': '366.243',
      'currency': 'USD',
    },
  ]);
  check(
    fx['a'] == moneyCents('90') && fx['b'] == moneyCents('366.243'),
    'Transferencia FX conserva ambas cantidades',
  );
  check(
    debtPaymentTotalCents({
          'principal_amount': '10',
          'interest_amount': '2',
          'fee_amount': '3',
          'insurance_amount': '1',
        }) ==
        moneyCents('15'),
    'Convención de seguro vigente en BD',
  );
  for (final value in [
    '0',
    '13.150684',
    '-0.000684',
    '9007199254.740991',
    '0.005',
    '-67.05',
  ]) {
    check(
      moneyCents(moneyDecimal(moneyCents(value))) == moneyCents(value),
      'Importe exacto de ida y vuelta $value',
    );
  }
  check(
    moneyDecimal(9007199254740991) == '9007199254.740991',
    'Serialización conserva micro cerca del límite JS',
  );
  check(
    formatMoneyCents(moneyCents('4000.004450'), 'NIO') == r'C$4,000.00',
    'Presentación mantiene redondeo habitual',
  );
  final card = {
    'id': 'card',
    'currency': 'USD',
    'opening_balance_usd': '100',
    'opening_balance_nio': '0',
    'credit_limit': '700',
    'limit_exchange_rate': '36.6243',
  };
  Map<String, dynamic> ct(String type, String amount, {bool voided = false}) =>
      {
        'credit_card_id': 'card',
        'currency': 'USD',
        'transaction_type': type,
        'amount': amount,
        'is_voided': voided,
      };
  final movements = [
    ct('purchase', '30'),
    ct('refund', '5'),
    ct('payment', '20'),
    ct('purchase', '999', voided: true),
  ];
  check(
    cardBalance(card, movements, 'USD') == moneyCents('105'),
    'Tarjeta: compra, devolución y pago una vez',
  );
  final holds = [ct('pending_purchase', '10')];
  check(
    cardBalance(card, holds, 'USD') == moneyCents('100'),
    'Flotante no aumenta deuda procesada',
  );
  check(
    cardBalance(card, holds, 'USD', forLimit: true) == moneyCents('110'),
    'Flotante reserva límite',
  );
  check(
    cardLimitUsed(card, moneyCents('366.243'), moneyCents('-5')) ==
        moneyCents('5'),
    'Saldo a favor compensa uso compartido',
  );
  check(
    cardLimitUsed(
          {...card, 'limit_exchange_rate': null},
          0,
          moneyCents('10'),
        ) ==
        moneyCents('10'),
    'Sin conversión no exige tasa',
  );
  check(
    cardLimitUsed({...card, 'limit_exchange_rate': null}, 1, 0) == null,
    'Sin tasa no inventa conversión',
  );
  check(
    cardLimitUsed({...card, 'currency': 'EUR'}, 0, 0) == null,
    'Moneda desconocida por revisar',
  );
  check(
    cardLimitUsed(card, 9007199254740991, 0) == 245935055543478,
    'Conversión de límite conserva micro exacto con tasa fraccionaria',
  );
  check(
    cardLimitUsed(card, 9007199254740991, 9007199254740991) == null,
    'Suma fuera de precisión devuelve por revisar',
  );
  final cut = <String, dynamic>{
    'id': 's',
    'credit_card_id': 'card',
    'currency': 'USD',
    'balance_due': '100',
    'minimum_due': '15',
  };
  final payments = <Map<String, dynamic>>[
    {'id': 'pay', ...ct('payment', '40')},
    {'id': 'refund', ...ct('refund', '10')},
  ];
  final progress = calculateStatementProgress(
    cut,
    [
      {'statement_id': 's', 'payment_id': 'pay'},
      {'statement_id': 's', 'payment_id': 'pay'},
    ],
    payments,
    [
      {
        'statement_id': 's',
        'refund_id': 'refund',
        'balance_credit': '10',
        'minimum_credit': '5',
      },
    ],
  );
  check(progress.paid == moneyCents('40'), 'Vínculo duplicado no duplica pago');
  check(
    progress.remaining == moneyCents('50') && progress.minimumRemaining == 0,
    'Corte descuenta pagos y créditos correctos',
  );
  final missing = calculateStatementProgress(cut, [
    {'statement_id': 's', 'payment_id': 'absent'},
  ], []);
  check(
    !missing.known && missing.remaining == null,
    'Pago faltante muestra por revisar, no cero',
  );
  final reversed = calculateStatementProgress(
    cut,
    [
      {'statement_id': 's', 'payment_id': 'pay'},
    ],
    [
      {...payments.first, 'is_voided': true},
    ],
  );
  check(reversed.remaining == moneyCents('100'), 'Anular pago reabre corte');
  final installment = <String, dynamic>{
    'id': 'i',
    'debt_id': 'd',
    'currency': 'USD',
    'amount': '100',
  };
  final links = <Map<String, dynamic>>[
    {'installment_id': 'i', 'payment_id': 'p'},
  ];
  final dp = <String, dynamic>{
    'id': 'p',
    'debt_id': 'd',
    'currency': 'USD',
    'principal_amount': '70',
    'interest_amount': '10',
    'fee_amount': '20',
    'insurance_amount': '5',
    'is_voided': false,
  };
  check(
    installmentProgress(installment, links, [dp]).settled,
    'Cuota cubierta incluye seguro una sola vez',
  );
  check(
    installmentProgress(installment, links, [
          {...dp, 'is_voided': true},
        ]).remaining ==
        moneyCents('100'),
    'Anular abono reabre cuota',
  );
  check(
    installmentProgress(installment, links, []).remaining == null,
    'Abono faltante no se considera cuota pagada',
  );
  check(
    installmentProgress(installment, links, [
          {...dp, 'currency': 'NIO'},
        ]).remaining ==
        null,
    'Moneda de abono incorrecta requiere revisión',
  );
  final schedules = DebtInstallmentData(
    installments: [
      {...installment, 'due_date': '2026-12-24'},
      {
        ...installment,
        'id': 'old',
        'is_archived': true,
        'due_date': '2026-11-24',
      },
    ],
    links: links,
    payments: [dp],
  );
  check(
    schedules.currentFor('d').length == 1 && schedules.payableFor('d').isEmpty,
    'Cuotas archivadas y pagadas no crean vencimiento',
  );
  final ownRates = cardWithSavedInterestRates({
    'card_reference': '2705',
    'currency': 'USD',
  });
  check(
    ownRates['annual_interest_rate_nio'] == null &&
        ownRates['annual_interest_rate_usd'] == null,
    'Referencia personal no inventa tasas para otro usuario',
  );
  final zeroRate = cardWithSavedInterestRates({
    'currency': 'USD',
    'annual_interest_rate_usd': 0,
    'annual_interest_rate': 30,
  });
  check(
    zeroRate['annual_interest_rate_usd'] == 0,
    'Tasa cero guardada no se sustituye',
  );
  final legacy = cardWithSavedInterestRates({
    'currency': 'NIO',
    'annual_interest_rate': '36.5',
  });
  check(
    legacy['annual_interest_rate_nio'] == 36.5 &&
        legacy['annual_interest_rate_usd'] == null,
    'Tasa heredada solo aplica a su moneda',
  );
  check(
    cardWithSavedInterestRates({
          'currency': 'USD',
          'annual_interest_rate_usd': -1,
        })['annual_interest_rate_usd'] ==
        null,
    'Tasa inválida queda sin configurar',
  );
  print('$count MODULE CHECKS PASSED');
}
