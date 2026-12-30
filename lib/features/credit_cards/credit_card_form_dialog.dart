import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MaxLengthEnforcement;

import '../../utils/money.dart';
import '../../core/app_theme.dart' show appMuted;
import '../../widgets/adaptive_layout.dart';
import '../help/app_help.dart';
import 'credit_card_face.dart';
import 'credit_card_products.dart';
import 'credit_card_balances.dart';

class CreditCardFormDialog extends StatefulWidget {
  const CreditCardFormDialog({
    super.key,
    this.card,
    required this.institutions,
  });

  final Map<String, dynamic>? card;
  final List<Map<String, dynamic>> institutions;

  @override
  State<CreditCardFormDialog> createState() => _CreditCardFormDialogState();
}

class _CreditCardFormDialogState extends State<CreditCardFormDialog> {
  final formKey = GlobalKey<FormState>();

  final name = TextEditingController();
  final reference = TextEditingController();
  final limit = TextEditingController(text: '0.00');

  final nio = TextEditingController(text: '0.00');
  final usd = TextEditingController(text: '0.00');

  final rate = TextEditingController();
  final closing = TextEditingController();
  final payment = TextEditingController();

  final annualRateNio = TextEditingController();
  final annualRateUsd = TextEditingController();
  final annualFee = TextEditingController(text: '0');

  String currency = 'USD';
  String bankId = '';
  String network = '';
  String tier = 'unspecified';
  String product = 'standard';

  final limitsByCurrency = <String, String>{};

  final networks = <String, String>{
    '': 'Sin especificar',
    'visa': 'Visa',
    'mastercard': 'Mastercard',
    'amex': 'American Express',
  };

  bool get editing => widget.card != null;

  void selectCurrency(String? value) {
    if (value == null || value == currency) return;

    setState(() {
      limitsByCurrency[currency] = limit.text;
      currency = value;
      limit.text = limitsByCurrency[value] ?? '';
    });
  }

  double? _parseRate(dynamic value) {
    if (value == null) return null;

    if (value is num) return value.toDouble();

    if (value is String) {
      return double.tryParse(
        value.replaceAll('%', '').replaceAll(',', '.').trim(),
      );
    }

    return null;
  }

  String _initialRateText(List<dynamic> candidates) {
    for (final item in candidates) {
      final parsed = _parseRate(item);

      if (parsed != null && parsed > 0) {
        return parsed == parsed.roundToDouble()
            ? parsed.toStringAsFixed(0)
            : parsed.toStringAsFixed(2);
      }
    }

    return '';
  }

  String? validateAnnualRate(String? value) {
    final text = (value ?? '').replaceAll('%', '').trim();

    if (text.isEmpty) return null;

    final parsed = double.tryParse(text.replaceAll(',', '.'));

    if (parsed == null ||
        !parsed.isFinite ||
        parsed < 0 ||
        parsed > 200 ||
        !RegExp(r'^\d+([.,]\d{1,4})?$').hasMatch(text)) {
      return 'Tasa de 0 a 200 (máx. 4 decimales)';
    }

    return null;
  }

  double readAnnualRate(TextEditingController ctrl) {
    final text = ctrl.text.replaceAll('%', '').trim();

    if (text.isEmpty) return 0.0;

    return double.tryParse(text.replaceAll(',', '.')) ?? 0.0;
  }

  @override
  void initState() {
    super.initState();

    final c = widget.card;

    if (c == null) return;

    name.text = c['name']?.toString() ?? '';
    reference.text = c['card_reference']?.toString() ?? '';

    bankId = c['institution_id']?.toString() ?? '';

    if (bankId.isNotEmpty &&
        !widget.institutions.any((b) => b['id'].toString() == bankId)) {
      bankId = '';
    }

    network = c['network']?.toString().toLowerCase() ?? '';

    if (!networks.containsKey(network)) {
      networks[network] = network;
    }

    tier = c['card_tier']?.toString() ?? 'unspecified';
    product = c['card_product']?.toString() ?? 'standard';

    if (creditCardProduct(product) == null) {
      product = 'standard';
    }

    if (!cardTierLabels.containsKey(tier)) {
      tier = 'unspecified';
    }

    final savedCurrency = c['currency']?.toString() ?? 'USD';

    currency = (savedCurrency == 'NIO' || savedCurrency == 'USD')
        ? savedCurrency
        : 'USD';

    limit.text = '${c['credit_limit'] ?? 0}';
    annualFee.text = '${c['annual_fee'] ?? 0}';

    nio.text = (cardOpening(c, 'NIO') / moneyScale).toStringAsFixed(6);
    usd.text = (cardOpening(c, 'USD') / moneyScale).toStringAsFixed(6);

    rate.text = c['limit_exchange_rate']?.toString() ?? '';
    closing.text = c['closing_day']?.toString() ?? '';
    payment.text = c['payment_day']?.toString() ?? '';

    annualRateNio.text = _initialRateText([
      c['annual_interest_rate_nio'],
      c['interest_rate_nio'],
      if (currency == 'NIO') c['annual_interest_rate'],
    ]);

    annualRateUsd.text = _initialRateText([
      c['annual_interest_rate_usd'],
      c['interest_rate_usd'],
      if (currency == 'USD') c['annual_interest_rate'],
    ]);
  }

  @override
  void dispose() {
    for (final controller in [
      name,
      reference,
      limit,
      nio,
      usd,
      rate,
      closing,
      payment,
      annualRateNio,
      annualRateUsd,
      annualFee,
    ]) {
      controller.dispose();
    }

    super.dispose();
  }

  Map<String, dynamic> get preview {
    final banks = widget.institutions.where(
      (b) => b['id'].toString() == bankId,
    );

    return {
      'name': name.text.trim().isEmpty ? 'Mi tarjeta' : name.text.trim(),
      'card_reference': reference.text.trim(),
      'network': network,
      'card_tier': tier,
      'card_product': product,
      'financial_institutions': banks.isEmpty ? null : banks.first,
    };
  }

  String get selectedBank {
    for (final b in widget.institutions) {
      if (b['id'].toString() == bankId) {
        return cardBankKey(b['name'].toString());
      }
    }

    return '';
  }

  void selectProduct(String value) {
    final design = creditCardProduct(value);

    setState(() {
      product = value;

      if (design != null) {
        network = design.network;
        tier = design.tier;
      }
    });
  }

  String? validateAmount(String? value, {bool allowNegative = false}) {
    final text = (value ?? '').trim();

    final amount = double.tryParse(text.replaceAll(',', '.'));

    if (amount == null || !amount.isFinite || (!allowNegative && amount < 0)) {
      return 'Introduce un monto válido';
    }

    return RegExp(
          allowNegative ? r'^-?\d+([.,]\d{1,6})?$' : r'^\d+([.,]\d{1,6})?$',
        ).hasMatch(text)
        ? null
        : 'Usa máximo seis decimales, sin separadores de miles';
  }

  double number(TextEditingController controller) {
    return double.parse(controller.text.trim().replaceAll(',', '.'));
  }

  Widget amountField(
    String label,
    TextEditingController controller, {
    bool allowNegative = false,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      keyboardType: TextInputType.numberWithOptions(
        decimal: true,
        signed: allowNegative,
      ),
      validator: (value) => validateAmount(value, allowNegative: allowNegative),
    );
  }

  Widget dayField(String label, TextEditingController controller) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      keyboardType: TextInputType.number,
      validator: (v) {
        if ((v ?? '').trim().isEmpty) {
          return null;
        }

        final day = int.tryParse(v!.trim());

        return day == null || day < 1 || day > 31
            ? 'Introduce un día del 1 al 31'
            : null;
      },
    );
  }

  Widget sectionTitle(String title, {String? description}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: AppType.body,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (description != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
              description,
              style: TextStyle(
                color: appMuted,
                fontSize: AppType.caption,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget sectionDivider() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpace.lg),
      child: Divider(height: 1),
    );
  }

  void save() {
    if (!formKey.currentState!.validate()) {
      return;
    }

    final rateNio = readAnnualRate(annualRateNio);
    final rateUsd = readAnnualRate(annualRateUsd);

    Navigator.pop<Map<String, dynamic>>(context, {
      'name': name.text.trim(),
      'card_reference': reference.text.trim().isEmpty
          ? null
          : reference.text.trim(),
      'institution_id': bankId.isEmpty ? null : bankId,
      'network': network.isEmpty ? null : network,
      'card_tier': tier,
      'card_product': product,
      'currency': currency,
      'credit_limit': number(limit),
      'opening_balance_nio': number(nio),
      'opening_balance_usd': number(usd),
      'opening_balance': currency == 'USD' ? number(usd) : number(nio),
      'limit_exchange_rate': rate.text.trim().isEmpty ? null : number(rate),
      'closing_day': int.tryParse(closing.text.trim()),
      'payment_day': int.tryParse(payment.text.trim()),
      'annual_fee': number(annualFee),
      'annual_interest_rate_nio': rateNio,
      'annual_interest_rate_usd': rateUsd,
      'annual_interest_rate': currency == 'USD' ? rateUsd : rateNio,
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final availableHeight = media.size.height - media.viewInsets.bottom;

    final mobile = screenWidth < 600;
    final tablet = screenWidth >= 600 && screenWidth < 1024;

    final double dialogWidth = mobile
        ? screenWidth - 48
        : tablet
        ? (screenWidth - 80).clamp(0.0, 720.0).toDouble()
        : (screenWidth - 120).clamp(0.0, 900.0).toDouble();

    final double maxContentHeight = (availableHeight - 190)
        .clamp(120.0, mobile ? 620.0 : 760.0)
        .toDouble();

    return GuideScope(
      topic: 'card_form',
      ready: true,
      child: AlertDialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: mobile ? AppSpace.md : AppSpace.xl,
          vertical: mobile ? AppSpace.sm : AppSpace.lg,
        ),
        titlePadding: EdgeInsets.fromLTRB(
          mobile ? AppSpace.md : AppSpace.xl,
          mobile ? AppSpace.md : AppSpace.lg,
          mobile ? AppSpace.md : AppSpace.xl,
          AppSpace.sm,
        ),
        contentPadding: EdgeInsets.fromLTRB(
          mobile ? AppSpace.md : AppSpace.xl,
          AppSpace.sm,
          mobile ? AppSpace.md : AppSpace.xl,
          AppSpace.md,
        ),
        actionsPadding: EdgeInsets.fromLTRB(
          mobile ? AppSpace.md : AppSpace.lg,
          AppSpace.sm,
          mobile ? AppSpace.md : AppSpace.lg,
          mobile ? AppSpace.md : AppSpace.lg,
        ),
        actionsAlignment: MainAxisAlignment.end,
        actionsOverflowAlignment: OverflowBarAlignment.end,
        actionsOverflowDirection: VerticalDirection.up,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          GuideAnchor(
            id: 'save',
            child: FilledButton(onPressed: save, child: const Text('Guardar')),
          ),
        ],
        title: Row(
          children: [
            Expanded(
              child: Text(
                editing ? 'Editar tarjeta' : 'Nueva tarjeta',
                style: TextStyle(
                  fontSize: AppType.section,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const AppHelpButton(topic: 'cards'),
          ],
        ),
        content: SizedBox(
          width: dialogWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxContentHeight),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Vista previa
                    Center(
                      child: SizedBox(
                        width: 250,
                        child: CreditCardFace(card: preview),
                      ),
                    ),

                    const SizedBox(height: AppSpace.lg),

                    // Identidad
                    sectionTitle(
                      'Identidad de la tarjeta',
                      description:
                          'Selecciona el banco y las características de tu tarjeta.',
                    ),

                    DropdownButtonFormField<String>(
                      initialValue: bankId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Banco emisor',
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: '',
                          child: Text('Sin banco asignado'),
                        ),
                        ...widget.institutions.map(
                          (b) => DropdownMenuItem<String>(
                            value: b['id'].toString(),
                            child: Text(
                              b['name'].toString(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            bankId = v;
                            product = 'standard';
                          });
                        }
                      },
                    ),

                    const SizedBox(height: AppSpace.md),

                    CreditCardProductField(
                      bank: selectedBank,
                      value: product,
                      onChanged: selectProduct,
                    ),

                    const SizedBox(height: AppSpace.md),

                    AdaptiveColumns(
                      minColumnWidth: 210,
                      children: [
                        DropdownButtonFormField<String>(
                          key: ValueKey('network-$network'),
                          initialValue: network,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Marca'),
                          items: networks.entries
                              .map(
                                (e) => DropdownMenuItem<String>(
                                  value: e.key,
                                  child: Text(e.value),
                                ),
                              )
                              .toList(),
                          onChanged: product != 'standard'
                              ? null
                              : (v) {
                                  if (v != null) {
                                    setState(() => network = v);
                                  }
                                },
                        ),
                        DropdownButtonFormField<String>(
                          key: ValueKey('tier-$tier'),
                          initialValue: tier,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Categoría de tarjeta',
                          ),
                          items: cardTierLabels.entries
                              .map(
                                (e) => DropdownMenuItem<String>(
                                  value: e.key,
                                  child: Text(e.value),
                                ),
                              )
                              .toList(),
                          onChanged: product != 'standard'
                              ? null
                              : (v) {
                                  if (v != null) {
                                    setState(() => tier = v);
                                  }
                                },
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpace.md),

                    AdaptiveColumns(
                      minColumnWidth: 210,
                      children: [
                        GuideAnchor(
                          id: 'name',
                          child: TextFormField(
                            controller: name,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Nombre',
                            ),
                            validator: (v) => (v ?? '').trim().isEmpty
                                ? 'Escribe un nombre'
                                : null,
                          ),
                        ),
                        TextFormField(
                          controller: reference,
                          maxLengthEnforcement: MaxLengthEnforcement.enforced,
                          maxLength: 4,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Últimos 4 dígitos (opcional)',
                          ),
                          validator: (v) {
                            final text = (v ?? '').trim();

                            if (text.isEmpty ||
                                RegExp(r'^\d{4}$').hasMatch(text)) {
                              return null;
                            }

                            return 'Escribe los últimos 4 dígitos';
                          },
                        ),
                      ],
                    ),

                    sectionDivider(),

                    // Límite y moneda
                    sectionTitle(
                      'Límite y moneda',
                      description:
                          'Las compras y pagos se registran en su moneda. El límite corresponde a toda la tarjeta.',
                    ),

                    GuideAnchor(
                      id: 'currency',
                      child: DropdownButtonFormField<String>(
                        initialValue: currency,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Moneda del límite compartido',
                          helperText:
                              'Al cambiarla, ingresa el límite que informa el banco en esa moneda. Tus deudas conservan su moneda e importe.',
                          helperMaxLines: 3,
                        ),
                        items: const [
                          DropdownMenuItem<String>(
                            value: 'NIO',
                            child: Text('Córdobas (C\$)'),
                          ),
                          DropdownMenuItem<String>(
                            value: 'USD',
                            child: Text('Dólares (\$)'),
                          ),
                        ],
                        onChanged: selectCurrency,
                      ),
                    ),

                    const SizedBox(height: AppSpace.md),

                    AdaptiveColumns(
                      minColumnWidth: 210,
                      children: [
                        GuideAnchor(
                          id: 'limit',
                          child: amountField('Límite total ($currency)', limit),
                        ),
                        GuideAnchor(
                          id: 'rate',
                          child: TextFormField(
                            controller: rate,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Córdobas por \$ 1 (opcional)',
                              helperText:
                                  'Estima el disponible; no convierte tus deudas.',
                              helperMaxLines: 2,
                            ),
                            validator: (v) {
                              final text = (v ?? '').trim();

                              if (text.isEmpty) {
                                return null;
                              }

                              final r = double.tryParse(
                                text.replaceAll(',', '.'),
                              );

                              return r == null ||
                                      !r.isFinite ||
                                      r <= 0 ||
                                      !RegExp(
                                        r'^\d+([.,]\d{1,6})?$',
                                      ).hasMatch(text)
                                  ? 'Introduce una tasa positiva con máximo seis decimales'
                                  : null;
                            },
                          ),
                        ),
                      ],
                    ),

                    sectionDivider(),

                    // Tasas
                    sectionTitle(
                      'Tasas de interés',
                      description:
                          'Registra la tasa anual correspondiente a cada moneda.',
                    ),

                    AdaptiveColumns(
                      minColumnWidth: 210,
                      children: [
                        TextFormField(
                          controller: annualRateNio,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Tasa anual NIO (%)',
                            hintText: 'Ej. 49.92',
                          ),
                          validator: validateAnnualRate,
                        ),
                        TextFormField(
                          controller: annualRateUsd,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Tasa anual USD (%)',
                            hintText: 'Ej. 15.00',
                          ),
                          validator: validateAnnualRate,
                        ),
                      ],
                    ),

                    sectionDivider(),

                    amountField(
                      'Membresía anual configurada ($currency)',
                      annualFee,
                    ),
                    const SizedBox(height: AppSpace.sm),
                    const Text(
                      'Es una condición de referencia; no registra un cargo. Cuando el banco la cobre, registra el movimiento correspondiente. Los cambios de límite y condiciones se guardan en Revisar y organizar → Historial.',
                    ),
                    sectionDivider(),
                    // Saldos iniciales
                    sectionTitle(
                      'Saldos iniciales',
                      description:
                          'Ingresa el saldo anterior al historial registrado: positivo si debías o negativo si tenías saldo a favor (ejemplo: -40). Los movimientos existentes se suman a estos importes.',
                    ),

                    AdaptiveColumns(
                      minColumnWidth: 210,
                      children: [
                        GuideAnchor(
                          id: 'opening',
                          child: amountField(
                            'Saldo inicial en córdobas (C\$)',
                            nio,
                            allowNegative: true,
                          ),
                        ),
                        amountField(
                          'Saldo inicial en dólares (\$)',
                          usd,
                          allowNegative: true,
                        ),
                      ],
                    ),

                    sectionDivider(),

                    // Ciclo de pago
                    sectionTitle(
                      'Ciclo de pago',
                      description:
                          'Configura las fechas habituales de corte y pago de tu tarjeta.',
                    ),

                    AdaptiveColumns(
                      minColumnWidth: 210,
                      children: [
                        dayField('Día de corte (opcional)', closing),
                        dayField('Día de pago (opcional)', payment),
                      ],
                    ),

                    const SizedBox(height: AppSpace.md),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
