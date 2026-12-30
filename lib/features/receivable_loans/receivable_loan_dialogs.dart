import '../../core/design_tokens.dart';
import '../../utils/money.dart';
import '../../core/app_theme.dart' show appMuted;
import '../person_accounts/receipt_draft_field.dart';
import 'package:flutter/material.dart';
import '../../data/receivable_loan_logic.dart';

typedef _Row = Map<String, dynamic>;
typedef _StringKey = String;

String receivableDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String receivableTimestamp(DateTime date) =>
    DateTime(date.year, date.month, date.day, 12).toUtc().toIso8601String();

String? receivableAmountValidator(String? value) {
  final text = (value ?? '').trim();
  final amount = double.tryParse(text.replaceAll(',', '.'));
  if (amount == null || !amount.isFinite || amount < 0) {
    return 'Introduce un monto válido';
  }
  return RegExp(r'^\d+([.,]\d{1,6})?$').hasMatch(text)
      ? null
      : 'Usa máximo seis decimales, sin separadores de miles';
}

String? receivableRateValidator(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return null;
  final rate = double.tryParse(text.replaceAll(',', '.'));
  if (rate == null || !rate.isFinite || rate <= 0 || rate > 1000000) {
    return 'Introduce una tasa positiva válida';
  }
  return RegExp(r'^\d+([.,]\d{1,6})?$').hasMatch(text)
      ? null
      : 'Usa máximo seis decimales, sin separadores de miles';
}

double receivableNumber(TextEditingController controller) =>
    double.parse(controller.text.trim().replaceAll(',', '.'));

String _formatEditableAmount(int cents) {
  final value = cents / moneyScale;
  final fixed = value.toStringAsFixed(6);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

class ReceivableLoanFormDialog extends StatefulWidget {
  const ReceivableLoanFormDialog({
    super.key,
    required this.accounts,
    required this.creditCards,
  });
  final List<_Row> accounts, creditCards;
  @override
  State<ReceivableLoanFormDialog> createState() =>
      _ReceivableLoanFormDialogState();
}

class _ReceivableLoanFormDialogState extends State<ReceivableLoanFormDialog> {
  final _receipt = ReceiptDraft();
  final formKey = GlobalKey<FormState>();
  final borrower = TextEditingController(),
      amount = TextEditingController(),
      exchangeRate = TextEditingController(),
      description = TextEditingController(),
      reference = TextEditingController();
  String currency = 'NIO';
  String? sourceId;
  bool historical = false;
  bool pendingSale = false;
  DateTime date = DateTime.now();
  DateTime? due;

  @override
  void dispose() {
    borrower.dispose();
    amount.dispose();
    exchangeRate.dispose();
    description.dispose();
    reference.dispose();
    super.dispose();
  }

  void save() {
    if (_receipt.picking) return;
    if (!formKey.currentState!.validate()) {
      return;
    }
    final rateText = exchangeRate.text.trim();
    final rate = rateText.isEmpty ? null : receivableNumber(exchangeRate);
    final noAccountDeduction = historical || pendingSale;
    Navigator.pop(context, <_StringKey, dynamic>{
      ..._receipt.fields,
      'p_borrower_name': borrower.text.trim(),
      'p_principal_amount': receivableNumber(amount),
      'p_currency': currency,
      'p_exchange_rate': rate,
      'p_account_id':
          !noAccountDeduction && sourceId?.startsWith('account:') == true
          ? sourceId!.substring(8)
          : null,
      'p_credit_card_id':
          !noAccountDeduction && sourceId?.startsWith('credit:') == true
          ? sourceId!.substring(7)
          : null,
      'p_is_historical': historical,
      'p_is_sale_receivable': pendingSale,
      'p_loan_date': receivableTimestamp(date),
      'p_due_date': due == null
          ? null
          : '${due!.year}-${due!.month.toString().padLeft(2, '0')}-${due!.day.toString().padLeft(2, '0')}',
      'p_description': description.text.trim(),
      'p_reference': reference.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final available = widget.accounts
        .where((a) => a['is_active'] == true && a['currency'] == currency)
        .toList();
    final sources = <_StringKey, String>{
      for (final a in available)
        'account:${a['id']}': 'Cuenta / débito · ${a['name']} ($currency)',
      for (final c in widget.creditCards.where((c) => c['is_active'] == true))
        'credit:${c['id']}':
            'Crédito · ${c['name']}${(c['card_reference']?.toString() ?? '').isEmpty ? '' : ' · ${c['card_reference']}'}',
    };
    final creditSource = sourceId?.startsWith('credit:') == true;
    final noAccountDeduction = historical || pendingSale;
    return AlertDialog(
      title: const Text('Dinero que presté'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: borrower,
                  textCapitalization: TextCapitalization.words,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Persona o cliente que te debe',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Escribe el nombre' : null,
                ),
                const SizedBox(height: AppSpace.md),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: pendingSale,
                  title: const Text(
                    'Venta / cobro pendiente sin salida de caja',
                  ),
                  subtitle: const Text(
                    'No descuenta saldo de tus cuentas ni crea cargos en tarjeta.',
                  ),
                  onChanged: (v) => setState(() {
                    pendingSale = v;
                    if (v) {
                      historical = false;
                      sourceId = null;
                    }
                  }),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: historical,
                  title: const Text('Préstamo anterior a mis registros'),
                  subtitle: const Text(
                    'No descuenta cuentas ni crea cargos nuevos de tarjeta.',
                  ),
                  onChanged: (v) => setState(() {
                    historical = v;
                    if (v) {
                      pendingSale = false;
                      sourceId = null;
                    }
                  }),
                ),
                const SizedBox(height: AppSpace.md),
                DropdownButtonFormField<String>(
                  initialValue: currency,
                  decoration: const InputDecoration(labelText: 'Moneda'),
                  items: const [
                    DropdownMenuItem(
                      value: 'NIO',
                      child: Text('Córdobas (C\$)'),
                    ),
                    DropdownMenuItem(value: 'USD', child: Text('Dólares (\$)')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        currency = v;
                        sourceId = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: exchangeRate,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: receivableRateValidator,
                  decoration: const InputDecoration(
                    labelText: 'Tasa de cambio (C\$ por \$ 1, opcional)',
                    helperText:
                        'Se tomará como tasa inicial al abonar en otra moneda.',
                    helperMaxLines: 2,
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: historical
                        ? 'Capital que todavía te deben'
                        : pendingSale
                        ? 'Monto pendiente por cobrar'
                        : 'Capital prestado',
                    helperText: historical
                        ? 'Registra solo lo pendiente al comenzar este historial.'
                        : pendingSale
                        ? 'Queda por cobrar sin descontar ninguna cuenta.'
                        : creditSource
                        ? 'Se crea un cargo vinculado en tu tarjeta, en la moneda seleccionada.'
                        : 'Sale de tu cuenta, sin contarse como gasto.',
                    helperMaxLines: 3,
                  ),
                  validator: (v) {
                    final error = receivableAmountValidator(v);
                    if (error != null) {
                      return error;
                    }
                    return receivableNumber(amount) <= 0
                        ? 'El capital debe ser mayor que cero'
                        : null;
                  },
                ),
                if (!noAccountDeduction) ...[
                  const SizedBox(height: AppSpace.md),
                  DropdownButtonFormField<String>(
                    key: ValueKey('source-$currency'),
                    initialValue: sourceId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'De dónde salió',
                    ),
                    items: sources.entries
                        .map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(
                              e.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    validator: (v) => v == null || !sources.containsKey(v)
                        ? 'Selecciona una cuenta o tarjeta activa'
                        : null,
                    onChanged: (v) => setState(() => sourceId = v),
                  ),
                  if (sources.isEmpty)
                    const Text(
                      'No hay cuentas en esta moneda ni tarjetas de crédito activas.',
                      style: TextStyle(color: Color(0xFFB13D32)),
                    ),
                  if (creditSource)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.sm),
                      child: Text(
                        'No registres otra compra manual por este mismo préstamo. El cargo se crea al guardar.',
                        style: TextStyle(
                          color: appMuted,
                          fontSize: AppType.caption,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: AppSpace.md),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text('Fecha: ${receivableDate(date)}'),
                  onPressed: () async {
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (selected != null && mounted) {
                      setState(() => date = selected);
                    }
                  },
                ),
                const SizedBox(height: AppSpace.sm),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    due == null
                        ? 'Vencimiento opcional'
                        : 'Vence: ${receivableDate(due!)}',
                  ),
                  onPressed: () async {
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: due ?? date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100, 12, 31),
                    );
                    if (selected != null && mounted) {
                      setState(() => due = selected);
                    }
                  },
                ),
                if (due != null)
                  TextButton(
                    onPressed: () => setState(() => due = null),
                    child: const Text('Quitar vencimiento'),
                  ),
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: description,
                  decoration: const InputDecoration(
                    labelText: 'Descripción (opcional)',
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: reference,
                  decoration: const InputDecoration(
                    labelText: 'Referencia (opcional)',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        ReceiptDraftField(draft: _receipt),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: save, child: const Text('Guardar préstamo')),
      ],
    );
  }
}

class ReceivableLoanPaymentDialog extends StatefulWidget {
  const ReceivableLoanPaymentDialog({
    super.key,
    required this.loan,
    required this.pendingCents,
    required this.accounts,
    this.initialPayment,
  });
  final _Row loan;
  final int pendingCents;
  final List<_Row> accounts;
  final _Row? initialPayment;
  @override
  State<ReceivableLoanPaymentDialog> createState() =>
      _ReceivableLoanPaymentDialogState();
}

class _ReceivableLoanPaymentDialogState
    extends State<ReceivableLoanPaymentDialog> {
  final _receipt = ReceiptDraft();
  final formKey = GlobalKey<FormState>();
  final capital = TextEditingController(text: '0.00'),
      interest = TextEditingController(text: '0.00'),
      rateController = TextEditingController(),
      reference = TextEditingController();
  String? accountId;
  DateTime date = DateTime.now();
  String? error;

  bool get isEditing => widget.initialPayment != null;

  int get maxAllowedPendingCents {
    final existing = widget.initialPayment;
    if (existing == null) return widget.pendingCents;
    final currentApplied = moneyCents(
      existing['applied_principal_amount'] ?? existing['principal_amount'],
    );
    return widget.pendingCents + currentApplied;
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.initialPayment;
    if (existing != null) {
      accountId = existing['account_id']?.toString();
      capital.text = _formatEditableAmount(
        moneyCents(existing['principal_amount']),
      );
      interest.text = _formatEditableAmount(
        moneyCents(existing['interest_amount']),
      );
      final payRate = receivableRate(
        existing['exchange_rate'] ?? widget.loan['exchange_rate'],
      );
      if (payRate != null) {
        rateController.text = payRate.toString();
      }
      final parsedDate = DateTime.tryParse('${existing['payment_date']}');
      if (parsedDate != null) {
        date = parsedDate.toLocal();
      }
      reference.text = (existing['reference']?.toString() ?? '');
    } else {
      final initialRate = receivableRate(widget.loan['exchange_rate']);
      if (initialRate != null) {
        rateController.text = initialRate.toString();
      }
      if (widget.accounts.isNotEmpty) {
        accountId = widget.accounts.first['id'].toString();
      }
    }
  }

  @override
  void dispose() {
    capital.dispose();
    interest.dispose();
    rateController.dispose();
    reference.dispose();
    super.dispose();
  }

  _Row? get selectedAccount {
    for (final a in widget.accounts) {
      if (a['id'].toString() == accountId) return a;
    }
    return null;
  }

  String get loanCurrency => widget.loan['currency'].toString();

  String get accountCurrency =>
      selectedAccount?['currency']?.toString() ?? loanCurrency;

  bool get needsRate => accountCurrency != loanCurrency;

  double? get activeRate {
    if (!needsRate) return null;
    return receivableRate(rateController.text);
  }

  /// Capital descontado del préstamo (en moneda del préstamo).
  int? get appliedPrincipalCents {
    final cap = double.tryParse(capital.text.trim().replaceAll(',', '.'));
    if (cap == null || !cap.isFinite || cap < 0) return null;
    final capCents = (cap * moneyScale).round();
    if (!needsRate) return capCents;
    final rate = activeRate;
    if (rate == null) return null;
    return convertReceivableCents(
      capCents,
      accountCurrency,
      loanCurrency,
      rate,
    );
  }

  void save() {
    if (_receipt.picking) return;
    setState(() => error = null);
    if (!formKey.currentState!.validate()) {
      return;
    }
    final principal = receivableNumber(capital),
        fees = receivableNumber(interest);
    final appliedCents = appliedPrincipalCents;
    if (appliedCents == null) {
      setState(() => error = 'Ingresa una tasa de cambio válida.');
      return;
    }
    if (appliedCents > maxAllowedPendingCents) {
      setState(
        () => error = 'El capital abonado supera lo pendiente del préstamo.',
      );
      return;
    }
    if (principal + fees <= 0) {
      setState(() => error = 'El total debe ser mayor que cero.');
      return;
    }
    final appliedPrincipal = appliedCents / moneyScale;
    final rate = needsRate ? activeRate : null;
    final accountPrincipal = needsRate ? principal : appliedPrincipal;
    final accountInterest = needsRate && rate != null
        ? (convertReceivableCents(
                    (fees * moneyScale).round(),
                    loanCurrency,
                    accountCurrency,
                    rate,
                  ) ??
                  (fees * moneyScale).round()) /
              moneyScale
        : fees;
    Navigator.pop(context, <_StringKey, dynamic>{
      ..._receipt.fields,
      'p_loan_id': widget.loan['id'],
      'p_account_id': accountId,
      'p_currency': accountCurrency,
      'p_loan_currency': loanCurrency,
      'p_exchange_rate': rate,
      'p_applied_principal_amount': appliedPrincipal,
      'p_principal_amount': principal,
      'p_interest_amount': fees,
      'p_account_amount': accountPrincipal + accountInterest,
      'p_payment_date': receivableTimestamp(date),
      'p_reference': reference.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final loanDate = DateTime.parse(
      widget.loan['loan_date'].toString(),
    ).toLocal();
    final firstDate = DateTime(loanDate.year, loanDate.month, loanDate.day);
    final applied = appliedPrincipalCents;
    return AlertDialog(
      title: Text(
        isEditing ? 'Editar cobro recibido' : 'Registrar dinero recibido',
      ),
      content: SizedBox(
        width: 430,
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.loan['borrower_name'].toString(),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  'Capital pendiente: ${receivableMoney(widget.pendingCents, loanCurrency)}',
                ),
                const SizedBox(height: AppSpace.md),
                DropdownButtonFormField<String>(
                  initialValue: accountId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Cuenta que recibe el dinero',
                  ),
                  items: widget.accounts
                      .map(
                        (a) => DropdownMenuItem(
                          value: a['id'].toString(),
                          child: Text(
                            '${a['name']} (${a['currency']})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  validator: (v) => v == null ? 'Selecciona una cuenta' : null,
                  onChanged: (v) => setState(() {
                    accountId = v;
                    error = null;
                  }),
                ),
                if (needsRate) ...[
                  const SizedBox(height: AppSpace.md),
                  TextFormField(
                    controller: rateController,
                    onChanged: (_) => setState(() => error = null),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Tasa de cambio (C\$ por \$ 1)',
                      helperText:
                          'Tomada del préstamo si la configuraste; puedes ajustarla.',
                      helperMaxLines: 2,
                    ),
                    validator: (v) {
                      final err = receivableRateValidator(v);
                      if (err != null) return err;
                      if ((v ?? '').trim().isEmpty) {
                        return 'Requerida para convertir $accountCurrency a $loanCurrency';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: capital,
                  onChanged: (_) => setState(() => error = null),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: receivableAmountValidator,
                  decoration: InputDecoration(
                    labelText: 'Capital devuelto ($accountCurrency)',
                    helperText: 'No se cuenta como ingreso.',
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () {
                      final targetCents = needsRate
                          ? (convertReceivableCents(
                                  maxAllowedPendingCents,
                                  loanCurrency,
                                  accountCurrency,
                                  activeRate,
                                ) ??
                                maxAllowedPendingCents)
                          : maxAllowedPendingCents;
                      setState(() {
                        capital.text = _formatEditableAmount(targetCents);
                        error = null;
                      });
                    },
                    child: const Text('Cobrar todo el capital pendiente'),
                  ),
                ),
                if (needsRate && applied != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: Text(
                      'Descuenta del préstamo: ${receivableMoney(applied, loanCurrency)}',
                      style: TextStyle(
                        color: appMuted,
                        fontSize: AppType.caption,
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpace.micro),
                TextFormField(
                  controller: interest,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: receivableAmountValidator,
                  decoration: InputDecoration(
                    labelText: 'Intereses cobrados ($accountCurrency)',
                    helperText: 'Sí se cuentan como ingreso.',
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(receivableDate(date)),
                  onPressed: () async {
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: firstDate,
                      lastDate: DateTime.now(),
                    );
                    if (selected != null && mounted) {
                      setState(() => date = selected);
                    }
                  },
                ),
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: reference,
                  decoration: const InputDecoration(
                    labelText: 'Referencia (opcional)',
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (!isEditing) ReceiptDraftField(draft: _receipt),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: save,
          child: Text(isEditing ? 'Guardar cambios' : 'Registrar cobro'),
        ),
      ],
    );
  }
}
