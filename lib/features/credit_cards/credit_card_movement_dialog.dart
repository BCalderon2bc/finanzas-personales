import '../../core/design_tokens.dart';
import '../../utils/money.dart';
import '../../utils/card_cash_advance.dart';
import 'credit_card_balances.dart'
    show
        cardMovementType,
        cardPointsRedemption,
        cardPointsRedemptionLabel,
        cardRebate,
        cardRebateLabel;
import '../../data/payment_agenda_labels.dart' show additionalCardLabel;
import '../person_accounts/receipt_draft_field.dart';
import 'package:flutter/material.dart';

class CreditCardMovementDialog extends StatefulWidget {
  const CreditCardMovementDialog({
    super.key,
    required this.currency,
    required this.categories,
    this.movement,
    this.initialDraft,
    this.cashAccounts = const [],
    this.additionalCards = const [],
  });
  final String currency;
  final List<Map<String, dynamic>> cashAccounts;
  final List<Map<String, dynamic>> categories;
  final Map<String, dynamic>? movement;
  final Map<String, dynamic>? initialDraft;
  final List<Map<String, dynamic>> additionalCards;
  @override
  State<CreditCardMovementDialog> createState() =>
      _CreditCardMovementDialogState();
}

class _CreditCardMovementDialogState extends State<CreditCardMovementDialog> {
  final _receipt = ReceiptDraft();
  final commission = TextEditingController(text: '0');
  String? cashAccountId;
  bool get cashAdvance => type == cardCashAdvance;
  bool excludesFromLimit = false;
  bool get canExclude =>
      cashAdvance || const ['fee', 'insurance', 'interest'].contains(type);

  int? cashInputCents(String input) {
    final text = input.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d{1,12}(\.\d{1,6})?$').hasMatch(text)) return null;
    try {
      return moneyCents(text);
    } on FormatException {
      return null;
    }
  }

  final formKey = GlobalKey<FormState>();
  final amount = TextEditingController(),
      description = TextEditingController(),
      reference = TextEditingController();
  String type = 'purchase';
  String feeCategory = 'other';
  late String currency;
  String? categoryId;
  String additionalId = '';
  DateTime date = DateTime.now();
  bool get editing => widget.movement != null;
  bool get usesCategory => const [
    'purchase',
    'refund',
    'insurance',
    cardPointsRedemption,
    cardRebate,
    cardCashAdvance,
  ].contains(type);
  static const types = {
    'purchase': 'Compra',
    cardCashAdvance: cardCashAdvanceLabel,
    'interest': 'Intereses',
    'fee': 'Comisión',
    'insurance': 'Seguro de tarjeta',
    'refund': 'Devolución de compra',
    cardPointsRedemption: cardPointsRedemptionLabel,
    cardRebate: cardRebateLabel,
  };
  @override
  void initState() {
    super.initState();
    final tx = widget.movement ?? widget.initialDraft;
    _receipt.file = widget.initialDraft?[receiptDraftKey] as PendingReceipt?;
    currency = tx?['currency']?.toString() ?? widget.currency;
    if (tx == null) {
      return;
    }
    type = isCardCashAdvance(tx)
        ? cardCashAdvance
        : cardMovementType(tx['transaction_type'], tx['charge_kind']);
    feeCategory = tx['cost_category'] == 'membership' ? 'membership' : 'other';
    excludesFromLimit = tx['excludes_from_limit'] == true;
    categoryId = tx['category_id']?.toString();
    additionalId = tx['additional_card_id']?.toString() ?? '';
    amount.text = cashAdvance
        ? (cardCashAdvancePrincipal(tx) / moneyScale).toStringAsFixed(6)
        : tx['amount'].toString();
    commission.text = (cardCashAdvanceFee(tx) / moneyScale).toStringAsFixed(6);
    cashAccountId = tx['cash_advance_account_id']?.toString();
    description.text = tx['description']?.toString() ?? '';
    reference.text = tx['reference']?.toString() ?? '';
    date = DateTime.parse(tx['transaction_date'].toString()).toLocal();
  }

  @override
  void dispose() {
    commission.dispose();
    amount.dispose();
    description.dispose();
    reference.dispose();
    super.dispose();
  }

  void save() {
    if (_receipt.picking) return;
    if (!formKey.currentState!.validate()) {
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      ..._receipt.fields,
      'cost_category': type == 'fee' && feeCategory == 'membership'
          ? 'membership'
          : null,
      'excludes_from_limit': canExclude && excludesFromLimit,
      'transaction_type': switch (type) {
        'insurance' => 'fee',
        cardCashAdvance => 'purchase',
        cardPointsRedemption || cardRebate => 'refund',
        _ => type,
      },
      'charge_kind': switch (type) {
        'insurance' ||
        cardPointsRedemption ||
        cardRebate ||
        cardCashAdvance => type,
        _ => null,
      },
      'currency': currency,
      'amount': cashAdvance
          ? (cashInputCents(amount.text)! + cashInputCents(commission.text)!) /
                moneyScale
          : double.parse(amount.text.trim().replaceAll(',', '.')),
      if (cashAdvance) ...{
        'cash_advance_fee': cashInputCents(commission.text)! / moneyScale,
        'cash_advance_account_id': cashAccountId,
      },
      'additional_card_id': additionalId.isEmpty ? null : additionalId,
      'category_id': usesCategory ? categoryId : null,
      'description': description.text.trim().isEmpty
          ? null
          : description.text.trim(),
      'reference': reference.text.trim().isEmpty ? null : reference.text.trim(),
      'transaction_date': DateTime(
        date.year,
        date.month,
        date.day,
        12,
      ).toUtc().toIso8601String(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final cashOptions = widget.cashAccounts
        .where(
          (account) =>
              account['currency'] == currency &&
              (account['is_active'] == true ||
                  '${account['id']}' ==
                      widget.movement?['cash_advance_account_id']?.toString()),
        )
        .toList();
    final principalCents = cashInputCents(amount.text);
    final feeCents = cashInputCents(commission.text);
    final categories = [...widget.categories];
    if (categoryId != null &&
        !categories.any((c) => c['id'].toString() == categoryId)) {
      categories.add({'id': categoryId, 'name': 'Categoría actual'});
    }
    final selectableCards = widget.additionalCards
        .where(
          (card) =>
              card['is_active'] == true ||
              card['id'].toString() ==
                  widget.movement?['additional_card_id']?.toString(),
        )
        .toList();
    return AlertDialog(
      title: Text(editing ? 'Editar movimiento' : 'Movimiento de tarjeta'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (selectableCards.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    initialValue: additionalId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Tarjeta del movimiento',
                    ),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Titular')),
                      for (final card in selectableCards)
                        DropdownMenuItem(
                          value: card['id'].toString(),
                          child: Text(
                            additionalCardLabel(card),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => additionalId = value ?? ''),
                  ),
                  const SizedBox(height: AppSpace.md),
                ],
                DropdownButtonFormField<String>(
                  initialValue: currency,
                  decoration: const InputDecoration(
                    labelText: 'Moneda del movimiento',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'NIO',
                      child: Text('Córdobas (C\$)'),
                    ),
                    DropdownMenuItem(value: 'USD', child: Text('Dólares (\$)')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        currency = value;
                        cashAccountId = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: AppSpace.md),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: types.entries
                      .where(
                        (entry) =>
                            cashAdvance ||
                            !editing ||
                            entry.key != cardCashAdvance,
                      )
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: editing && cashAdvance
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() {
                              type = value;
                              if (!usesCategory) {
                                categoryId = null;
                              }
                            });
                          }
                        },
                ),
                if (type == 'fee')
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    child: DropdownButtonFormField<String>(
                      initialValue: feeCategory,
                      decoration: const InputDecoration(
                        labelText: 'Clase de comisión',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'other',
                          child: Text('Otra comisión / sin clasificar'),
                        ),
                        DropdownMenuItem(
                          value: 'membership',
                          child: Text('Membresía o anualidad'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => feeCategory = v);
                      },
                    ),
                  ),
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: amount,
                  onChanged: cashAdvance ? (_) => setState(() {}) : null,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText:
                        '${cashAdvance ? 'Efectivo recibido' : 'Monto'} (${currency == 'USD' ? '\$' : 'C\$'})',
                    helperText: type == cardPointsRedemption
                        ? 'Ingresa el importe abonado por el banco.'
                        : null,
                    helperMaxLines: 2,
                  ),
                  validator: (v) {
                    final text = (v ?? '').trim();
                    final n = double.tryParse(text.replaceAll(',', '.'));
                    if (n == null || !n.isFinite || n <= 0) {
                      return 'Escribe un monto mayor que cero';
                    }
                    if (cashAdvance && cashInputCents(text) == null)
                      return 'Usa hasta 12 enteros y seis decimales';
                    return RegExp(r'^\d+([.,]\d{1,6})?$').hasMatch(text)
                        ? null
                        : 'Usa máximo seis decimales, sin separadores de miles';
                  },
                ),
                if (cashAdvance) ...[
                  const SizedBox(height: AppSpace.md),
                  TextFormField(
                    controller: commission,
                    onChanged: (_) => setState(() {}),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          'Comisión del banco (${currency == 'USD' ? '\$' : 'C\$'})',
                      helperText: 'Ingresa el cargo que aplicó el banco.',
                    ),
                    validator: (value) {
                      return cashInputCents(value ?? '') != null
                          ? null
                          : 'Ingresa cero o una comisión con hasta seis decimales';
                    },
                  ),
                  const SizedBox(height: AppSpace.md),
                  DropdownButtonFormField<String>(
                    key: ValueKey('cash-$currency'),
                    isExpanded: true,
                    initialValue:
                        cashOptions.any((a) => '${a['id']}' == cashAccountId)
                        ? cashAccountId
                        : '',
                    decoration: const InputDecoration(
                      labelText: 'Recibir en cuenta de efectivo (opcional)',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Solo registrar en la tarjeta'),
                      ),
                      for (final account in cashOptions)
                        DropdownMenuItem(
                          value: '${account['id']}',
                          child: Text(
                            '${account['name']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(
                      () => cashAccountId = value == '' ? null : value,
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  if (principalCents != null &&
                      principalCents > 0 &&
                      feeCents != null)
                    Text(
                      'Aumenta la deuda: ${formatMoneyCents(principalCents + feeCents, currency)}',
                    ),
                  const Text(
                    'La comisión se registra como gasto. El efectivo se suma a la cuenta elegida.',
                  ),
                ],
                if (canExclude)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      cashAdvance
                          ? 'La comisión no consume límite'
                          : 'No consume límite',
                    ),
                    subtitle: Text(
                      cashAdvance
                          ? 'El efectivo retirado sigue consumiendo límite.'
                          : 'El cargo sigue sumando a la deuda.',
                    ),
                    value: excludesFromLimit,
                    onChanged: (value) =>
                        setState(() => excludesFromLimit = value),
                  ),
                if (usesCategory) ...[
                  const SizedBox(height: AppSpace.md),
                  DropdownButtonFormField<String>(
                    key: ValueKey('$type-$categoryId'),
                    initialValue: categoryId ?? 'none',
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: cashAdvance
                          ? 'Categoría de la comisión (opcional)'
                          : 'Categoría (opcional)',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 'none',
                        child: Text('Sin categoría'),
                      ),
                      ...categories.map(
                        (c) => DropdownMenuItem(
                          value: c['id'].toString(),
                          child: Text(
                            c['name'].toString(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) =>
                        setState(() => categoryId = v == 'none' ? null : v),
                  ),
                ],
                const SizedBox(height: AppSpace.md),
                TextFormField(
                  controller: description,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                ),
                const SizedBox(height: AppSpace.md),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
                  ),
                  onPressed: () async {
                    final today = DateTime.now();
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: date.isBefore(DateTime(2000))
                          ? date
                          : DateTime(2000),
                      lastDate: date.isAfter(today) ? date : today,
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
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (widget.movement == null) ReceiptDraftField(draft: _receipt),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: save, child: const Text('Guardar')),
      ],
    );
  }
}
