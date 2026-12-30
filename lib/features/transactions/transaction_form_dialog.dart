import '../../core/design_tokens.dart';
import 'category_split_editor.dart';
import '../tools/tools_repository.dart';
import '../person_accounts/receipt_draft_field.dart';
import '../../widgets/adaptive_layout.dart';
import 'package:flutter/material.dart';
import '../../data/transfer_exchange.dart';
import '../../utils/money.dart';
import '../help/app_help.dart';

typedef _Row = Map<String, dynamic>;

class TransactionFormDialog extends StatefulWidget {
  const TransactionFormDialog({
    super.key,
    required this.accounts,
    required this.categories,
    this.transaction,
    this.practice = false,
    this.initialDraft,
    this.templateMode = false,
    this.initiallySplit = false,
    this.guideTopic = 'movement_form',
  });

  final List<_Row> accounts;
  final List<_Row> categories;
  final _Row? transaction;
  final bool practice;
  final bool templateMode;
  final bool initiallySplit;
  final String guideTopic;
  final _Row? initialDraft;

  @override
  State<TransactionFormDialog> createState() => _TransactionFormDialogState();
}

class _TransactionFormDialogState extends State<TransactionFormDialog> {
  final _receipt = ReceiptDraft();
  List<ToolRow> classificationRules = [];
  Future<void> loadClassification() async {
    try {
      final c = await toolRpc('app_classification_rules_v1');
      if (mounted) setState(() => classificationRules = toolRows(c));
    } catch (_) {
      /* El registro normal sigue disponible si las herramientas no están instaladas. */
    }
  }

  final formKey = GlobalKey<FormState>();
  final rateController = TextEditingController();
  final amountController = TextEditingController();
  final descriptionController = TextEditingController();
  final referenceController = TextEditingController();
  bool get editing => widget.transaction != null;
  bool get editingFx => widget.transaction?['source'] == 'fx_transfer';

  List<_Row> get originAccounts => widget.accounts
      .where(
        (a) => !editingFx || a['currency'] == widget.transaction?['currency'],
      )
      .toList();

  bool divided = false;
  late final String splitOperation;
  final splitParts = <_Row>[];
  bool get canSplit =>
      !editing &&
      !widget.practice &&
      !widget.templateMode &&
      ['income', 'expense'].contains(transactionType);
  bool get useSplit => canSplit && divided;
  void addSplitPart() {
    splitParts.add({
      '_key': toolOperationId(),
      'category_id': null,
      'amount': '',
    });
  }

  String transactionType = 'expense';
  String? accountId;
  String? destinationAccountId;
  String? categoryId;
  DateTime transactionDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    if (!widget.practice && !editing) loadClassification();
    splitOperation =
        widget.initialDraft?['_operation_id'] as String? ?? toolOperationId();
    divided = widget.initiallySplit || widget.initialDraft?['parts'] is List;
    if (widget.initialDraft?['parts'] is List) {
      for (final p in widget.initialDraft!['parts'] as List) {
        splitParts.add({
          ...Map<String, dynamic>.from(p as Map),
          '_key': toolOperationId(),
        });
      }
    }
    if (divided && splitParts.isEmpty) {
      addSplitPart();
      addSplitPart();
    }
    final tx = widget.transaction ?? widget.initialDraft;
    _receipt.file = widget.initialDraft?[receiptDraftKey] as PendingReceipt?;
    if (tx == null) {
      if (widget.accounts.isNotEmpty) {
        accountId = widget.accounts.first['id'].toString();
      }
      return;
    }
    transactionType = tx['expense_kind'] == 'card_insurance'
        ? 'insurance'
        : tx['transaction_type'].toString();
    accountId = tx['account_id'].toString();
    destinationAccountId = tx['destination_account_id']?.toString();
    categoryId = tx['category_id']?.toString();
    if (widget.transaction == null) {
      if (!widget.accounts.any((a) => a['id'].toString() == accountId))
        accountId = widget.accounts.isEmpty
            ? null
            : widget.accounts.first['id'].toString();
      if (!widget.categories.any((c) => c['id'].toString() == categoryId))
        categoryId = null;
    }
    amountController.text = tx['amount'].toString();
    rateController.text = tx['exchange_rate']?.toString() ?? '';
    descriptionController.text = tx['description']?.toString() ?? '';
    referenceController.text = tx['reference']?.toString() ?? '';
    transactionDate =
        DateTime.tryParse('${tx['transaction_date']}')?.toLocal() ??
        DateTime.now();
  }

  @override
  void dispose() {
    rateController.dispose();
    amountController.dispose();
    descriptionController.dispose();
    referenceController.dispose();
    super.dispose();
  }

  String get selectedCurrency {
    for (final account in widget.accounts) {
      if (account['id'].toString() == accountId) {
        return account['currency']?.toString() ?? 'NIO';
      }
    }
    return 'NIO';
  }

  List<_Row> get filteredCategories {
    final targetType = transactionType == 'insurance'
        ? 'expense'
        : transactionType;
    final list = widget.categories
        .where((c) => c['category_type'] == targetType)
        .toList();
    list.sort((a, b) {
      final nameA = (a['name']?.toString() ?? '').trim().toLowerCase();
      final nameB = (b['name']?.toString() ?? '').trim().toLowerCase();
      final cmp = nameA.compareTo(nameB);
      return cmp != 0
          ? cmp
          : (a['id']?.toString() ?? '').compareTo(b['id']?.toString() ?? '');
    });
    return list;
  }

  bool get canChangeTransferCurrency =>
      !editingFx &&
      (widget.transaction?['transaction_type'] == 'transfer' ||
          widget.transaction?['transaction_type'] == 'expense');

  List<_Row> get availableDestinations => widget.accounts.where((a) {
    if (a['id'].toString() == accountId) return false;
    if (editingFx) {
      return a['currency'] == widget.transaction?['destination_currency'];
    }
    return !editing ||
        widget.practice ||
        canChangeTransferCurrency ||
        a['currency'] == selectedCurrency;
  }).toList();

  String get destinationCurrency =>
      widget.accounts
          .where((a) => '${a['id']}' == destinationAccountId)
          .map((a) => '${a['currency']}')
          .firstOrNull ??
      selectedCurrency;

  bool get crossCurrency =>
      transactionType == 'transfer' &&
      destinationAccountId != null &&
      destinationCurrency != selectedCurrency;

  int? get receivedCents {
    try {
      return transferReceivedCents(
        moneyCents(amountController.text.trim().replaceAll(',', '.')),
        selectedCurrency,
        destinationCurrency,
        double.parse(rateController.text.trim().replaceAll(',', '.')),
      );
    } catch (_) {
      return null;
    }
  }

  void save() {
    if (_receipt.picking) return;
    if (!formKey.currentState!.validate()) return;
    final amount = double.tryParse(
      amountController.text.trim().replaceAll(',', '.'),
    );
    if (amount == null || !amount.isFinite || amount <= 0) return;

    if (transactionType == 'transfer') {
      if (destinationAccountId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecciona la cuenta de destino.')),
        );
        return;
      }
      if (!availableDestinations.any(
        (a) => a['id'].toString() == destinationAccountId,
      )) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecciona otra cuenta como destino.')),
        );
        return;
      }
    }

    List<_Row>? parts;
    if (useSplit) {
      try {
        parts = validateCategorySplit(
          moneyCents(amountController.text.trim().replaceAll(',', '.')),
          splitParts,
          filteredCategories.map((c) => '${c['id']}').toSet(),
        );
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
        return;
      }
    }
    Navigator.of(context).pop(<String, dynamic>{
      if (parts != null) ...{'parts': parts, '_operation_id': splitOperation},
      ..._receipt.fields,
      if (crossCurrency) ...{
        'destination_amount': receivedCents! / moneyScale,
        'destination_currency': destinationCurrency,
        'exchange_rate': double.parse(
          rateController.text.trim().replaceAll(',', '.'),
        ),
      },
      'account_id': accountId,
      'destination_account_id': transactionType == 'transfer'
          ? destinationAccountId
          : null,
      'category_id': transactionType == 'transfer' || useSplit
          ? null
          : categoryId,
      'transaction_type': transactionType == 'insurance'
          ? 'expense'
          : transactionType,
      if (transactionType != 'transfer')
        'expense_kind': transactionType == 'insurance'
            ? 'card_insurance'
            : null,
      'amount': useSplit
          ? decimalUnits(
              moneyCents(amountController.text.trim().replaceAll(',', '.')),
            )
          : amount,
      'currency': selectedCurrency,
      'transaction_date': DateTime(
        transactionDate.year,
        transactionDate.month,
        transactionDate.day,
        12,
      ).toUtc().toIso8601String(),
      'description': descriptionController.text.trim().isEmpty
          ? null
          : descriptionController.text.trim(),
      'reference': referenceController.text.trim().isEmpty
          ? null
          : referenceController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final categoriesForDropdown = filteredCategories;
    return GuideScope(
      topic: widget.guideTopic,
      ready: true,
      excludedTargets: {
        if (transactionType != 'transfer') 'destination',
        if (!crossCurrency) 'rate',
        if (!canSplit) 'split',
      },
      child: AlertDialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: compactLayout(context) ? AppSpace.md : AppSpace.xxl,
          vertical: compactLayout(context) ? AppSpace.md : AppSpace.lg,
        ),
        contentPadding: EdgeInsets.fromLTRB(
          compactLayout(context) ? AppSpace.md : AppSpace.lg,
          AppSpace.md,
          compactLayout(context) ? AppSpace.md : AppSpace.lg,
          AppSpace.md,
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                widget.templateMode
                    ? 'Datos de la plantilla'
                    : widget.practice
                    ? (editing
                          ? 'Editar movimiento de práctica'
                          : 'Nuevo movimiento de práctica')
                    : (editing ? 'Editar movimiento' : 'Nuevo movimiento'),
              ),
            ),
            if (!widget.practice) const AppHelpButton(topic: 'movements'),
          ],
        ),
        content: SizedBox(
          width: 680,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AdaptiveColumns(
                    minColumnWidth: 235,
                    children: [
                      GuideAnchor(
                        id: 'type',
                        child: DropdownButtonFormField<String>(
                          initialValue: transactionType,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Tipo de movimiento',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: 'income',
                              child: Text('Ingreso'),
                            ),
                            const DropdownMenuItem(
                              value: 'expense',
                              child: Text('Gasto'),
                            ),
                            if (!widget.templateMode)
                              const DropdownMenuItem(
                                value: 'insurance',
                                child: Text('Seguro de tarjeta'),
                              ),
                            if (!widget.templateMode)
                              const DropdownMenuItem(
                                value: 'transfer',
                                child: Text('Transferencia'),
                              ),
                          ],
                          onChanged: editingFx
                              ? null
                              : (value) {
                                  if (value == null) return;
                                  setState(() {
                                    transactionType = value;
                                    categoryId = null;
                                    destinationAccountId = null;
                                  });
                                },
                        ),
                      ),
                      GuideAnchor(
                        id: 'origin',
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('origin-$accountId'),
                          initialValue:
                              originAccounts.any(
                                (a) => a['id'].toString() == accountId,
                              )
                              ? accountId
                              : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Cuenta de origen',
                          ),
                          items: originAccounts
                              .map(
                                (a) => DropdownMenuItem(
                                  value: a['id'].toString(),
                                  child: Text(
                                    '${a['name']} (${a['currency'] == 'USD' ? '\$' : 'C\$'})',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) => setState(() {
                            accountId = value;
                            if (!availableDestinations.any(
                              (a) => a['id'].toString() == destinationAccountId,
                            )) {
                              destinationAccountId = null;
                            }
                          }),
                          validator: (value) =>
                              value == null ? 'Selecciona una cuenta' : null,
                        ),
                      ),
                    ],
                  ),
                  if (transactionType == 'transfer') ...[
                    const SizedBox(height: AppSpace.md),
                    GuideAnchor(
                      id: 'destination',
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(
                          'destination-$accountId-$destinationAccountId',
                        ),
                        initialValue:
                            availableDestinations.any(
                              (a) => a['id'].toString() == destinationAccountId,
                            )
                            ? destinationAccountId
                            : null,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Cuenta de destino',
                          helperText:
                              editing &&
                                  !widget.practice &&
                                  !canChangeTransferCurrency
                              ? (editingFx
                                    ? 'Moneda de destino: ${widget.transaction?['destination_currency']}'
                                    : 'Selecciona una cuenta en $selectedCurrency.')
                              : null,
                        ),
                        items: availableDestinations
                            .map(
                              (a) => DropdownMenuItem(
                                value: a['id'].toString(),
                                child: Text('${a['name']} (${a['currency']})'),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => destinationAccountId = value),
                        validator: (value) => value == null
                            ? 'Selecciona la cuenta destino'
                            : null,
                      ),
                    ),
                    if (availableDestinations.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: AppSpace.sm),
                        child: Text(
                          'No hay cuentas disponibles para el destino.',
                        ),
                      ),
                  ] else if (categoriesForDropdown.isNotEmpty && !useSplit) ...[
                    const SizedBox(height: AppSpace.md),
                    DropdownButtonFormField<String>(
                      key: ValueKey(transactionType),
                      initialValue:
                          categoriesForDropdown.any(
                            (c) => c['id'].toString() == categoryId,
                          )
                          ? categoryId
                          : null,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Categoría (opcional)',
                      ),
                      items: categoriesForDropdown
                          .map(
                            (c) => DropdownMenuItem(
                              value: c['id'].toString(),
                              child: Text(c['name'].toString()),
                            ),
                          )
                          .toList(),
                      onChanged: (value) => setState(() => categoryId = value),
                    ),
                  ] else if (transactionType != 'transfer' && !useSplit) ...[
                    const SizedBox(height: AppSpace.sm),
                    const Text(
                      'No hay categorías de este tipo. Puedes guardar el movimiento sin categoría.',
                    ),
                  ],
                  const SizedBox(height: AppSpace.md),
                  GuideAnchor(
                    id: 'amount',
                    child: TextFormField(
                      controller: amountController,
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText:
                            'Monto (${selectedCurrency == 'USD' ? '\$' : 'C\$'})',
                      ),
                      validator: (value) {
                        final amount = double.tryParse(
                          (value ?? '').trim().replaceAll(',', '.'),
                        );
                        if (amount == null || !amount.isFinite || amount <= 0)
                          return 'Escribe un monto mayor que cero';
                        if (!RegExp(
                          r'^\d+([.,]\d{1,6})?$',
                        ).hasMatch((value ?? '').trim())) {
                          return 'Usa como máximo seis decimales, sin separadores de miles';
                        }
                        return null;
                      },
                    ),
                  ),
                  if (canSplit)
                    GuideAnchor(
                      id: 'split',
                      child: Column(
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Dividir en categorías'),
                            subtitle: const Text(
                              'Un solo movimiento en la cuenta',
                            ),
                            value: divided,
                            onChanged: (v) => setState(() {
                              divided = v;
                              if (v && splitParts.isEmpty) {
                                addSplitPart();
                                addSplitPart();
                              }
                            }),
                          ),
                          if (useSplit)
                            CategorySplitEditor(
                              parts: splitParts,
                              categories: categoriesForDropdown,
                              totalText: amountController.text,
                              currency: selectedCurrency,
                              onChanged: () => setState(() {}),
                              addPart: () => setState(addSplitPart),
                            ),
                        ],
                      ),
                    ),
                  if (crossCurrency) ...[
                    const SizedBox(height: AppSpace.md),
                    GuideAnchor(
                      id: 'rate',
                      child: TextFormField(
                        controller: rateController,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Tasa: Córdobas por \$ 1',
                          helperText:
                              'Usa la tasa aplicada por tu banco. Máximo seis decimales.',
                          helperMaxLines: 2,
                        ),
                        validator: (v) {
                          final text = (v ?? '').trim();
                          final rate = double.tryParse(
                            text.replaceAll(',', '.'),
                          );
                          if (!RegExp(r'^\d+([.,]\d{1,6})?$').hasMatch(text) ||
                              rate == null ||
                              !rate.isFinite ||
                              rate <= 0 ||
                              rate > 1000000)
                            return 'Introduce una tasa positiva válida';
                          if (receivedCents == null)
                            return 'Revisa el monto recibido';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      receivedCents == null
                          ? 'Introduce monto y tasa para ver cuánto recibe la otra cuenta.'
                          : 'Sale: ${amountController.text} $selectedCurrency\nRecibe: ${formatMoneyCents(receivedCents!, destinationCurrency)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                  const SizedBox(height: AppSpace.md),
                  TextFormField(
                    controller: descriptionController,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Descripción',
                      hintText: 'Ej. Salario, supermercado, gasolina',
                    ),
                  ),
                  if (!editing &&
                      !useSplit &&
                      categoryId == null &&
                      matchingRule(
                            classificationRules,
                            transactionType,
                            descriptionController.text,
                          ) !=
                          null)
                    TextButton.icon(
                      onPressed: () {
                        final r = matchingRule(
                          classificationRules,
                          transactionType,
                          descriptionController.text,
                        );
                        if (r != null)
                          setState(
                            () => categoryId = r['category_id'] as String?,
                          );
                      },
                      icon: const Icon(Icons.auto_fix_high),
                      label: const Text('Aplicar categoría sugerida por regla'),
                    ),
                  const SizedBox(height: AppSpace.md),
                  AdaptiveColumns(
                    minColumnWidth: 235,
                    children: [
                      GuideAnchor(
                        id: 'date',
                        child: InkWell(
                          onTap: () async {
                            final selected = await showDatePicker(
                              context: context,
                              initialDate: transactionDate,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (selected != null && mounted)
                              setState(() => transactionDate = selected);
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Fecha del movimiento',
                              suffixIcon: Icon(Icons.calendar_month),
                            ),
                            child: Text(
                              '${transactionDate.day.toString().padLeft(2, '0')}/${transactionDate.month.toString().padLeft(2, '0')}/${transactionDate.year}',
                            ),
                          ),
                        ),
                      ),
                      TextFormField(
                        controller: referenceController,
                        decoration: const InputDecoration(
                          labelText: 'Referencia (opcional)',
                        ),
                      ),
                    ],
                  ),
                  if (!widget.practice &&
                      !widget.templateMode &&
                      widget.transaction == null) ...[
                    const SizedBox(height: AppSpace.md),
                    ReceiptDraftField(draft: _receipt),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          GuideAnchor(
            id: 'save',
            child: FilledButton.icon(
              onPressed: save,
              icon: const Icon(Icons.save_outlined),
              label: Text(
                widget.templateMode
                    ? 'Continuar'
                    : widget.practice
                    ? 'Guardar simulación'
                    : 'Guardar',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
