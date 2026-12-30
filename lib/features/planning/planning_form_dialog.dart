import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import 'planning_logic.dart';
import 'planning_repository.dart';

class PlanningFormDialog extends StatefulWidget {
  const PlanningFormDialog({
    super.key,
    required this.goal,
    required this.accounts,
    this.old,
  });
  final bool goal;
  final List<Map<String, dynamic>> accounts;
  final Map<String, dynamic>? old;
  @override
  State<PlanningFormDialog> createState() => _PlanningFormDialogState();
}

class _PlanningFormDialogState extends State<PlanningFormDialog> {
  final form = GlobalKey<FormState>();
  late final TextEditingController name, amount, saved;
  late String currency, direction;
  late DateTime date;
  String? account, error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    final r = widget.old;
    name = TextEditingController(text: r?['name']);
    amount = TextEditingController(
      text: r?[widget.goal ? 'target_amount' : 'amount']?.toString(),
    );
    saved = TextEditingController(text: r?['saved_amount']?.toString() ?? '0');
    currency = r?['currency'] ?? 'USD';
    direction = r?['direction'] ?? 'income';
    account = r?['account_id'];
    date = r == null
        ? DateTime(
            DateTime.now().year,
            DateTime.now().month + 1,
            DateTime.now().day,
          )
        : planDate(r[widget.goal ? 'deadline' : 'due_date']);
  }

  @override
  void dispose() {
    name.dispose();
    amount.dispose();
    saved.dispose();
    super.dispose();
  }

  String? validAmount(String? value, {bool zero = false}) {
    try {
      final v = moneyCents(value ?? '');
      if (v < (zero ? 0 : 1) || v > 1000000000 * moneyScale)
        return 'Revisa el importe (máximo 1,000 millones).';
      return null;
    } catch (_) {
      return 'Usa un importe con hasta seis decimales.';
    }
  }

  bool get savedPositive {
    try {
      return moneyCents(saved.text) > 0;
    } catch (_) {
      return false;
    }
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await savePlanningRow(
        widget.goal ? 'app_saving_goals' : 'app_cash_plans',
        {
          'name': name.text.trim(),
          'currency': currency,
          'account_id': account,
          if (widget.goal) ...{
            'target_amount': amount.text.replaceAll(',', '.'),
            'saved_amount': saved.text.replaceAll(',', '.'),
            'deadline': planIso(date),
          } else ...{
            'amount': amount.text.replaceAll(',', '.'),
            'direction': direction,
            'due_date': planIso(date),
          },
        },
        widget.old,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text(
        '${widget.old == null ? 'Nueva' : 'Editar'} ${widget.goal ? 'meta de ahorro' : 'previsión'}',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: name,
                  enabled: !busy,
                  maxLength: 100,
                  decoration: InputDecoration(
                    labelText: widget.goal ? 'Nombre de la meta' : 'Concepto',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Escribe un nombre.' : null,
                ),
                DropdownButtonFormField<String>(
                  initialValue: currency,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Moneda'),
                  items: const [
                    DropdownMenuItem(
                      value: 'USD',
                      child: Text('Dólares · USD'),
                    ),
                    DropdownMenuItem(
                      value: 'NIO',
                      child: Text('Córdobas · C\$'),
                    ),
                  ],
                  onChanged: busy
                      ? null
                      : (v) => setState(() {
                          currency = v!;
                          account = null;
                        }),
                ),
                const SizedBox(height: AppSpace.md),
                if (!widget.goal)
                  DropdownButtonFormField<String>(
                    initialValue: direction,
                    decoration: const InputDecoration(labelText: 'Tipo'),
                    items: const [
                      DropdownMenuItem(
                        value: 'income',
                        child: Text('Ingreso previsto'),
                      ),
                      DropdownMenuItem(
                        value: 'expense',
                        child: Text('Salida prevista'),
                      ),
                    ],
                    onChanged: busy
                        ? null
                        : (v) => setState(() => direction = v!),
                  ),
                TextFormField(
                  controller: amount,
                  enabled: !busy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: widget.goal
                        ? 'Objetivo total'
                        : 'Importe previsto',
                  ),
                  validator: (v) => validAmount(v),
                ),
                const SizedBox(height: AppSpace.md),
                DropdownButtonFormField<String>(
                  key: ValueKey('$currency:$account'),
                  initialValue: account,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: widget.goal
                        ? 'Cuenta donde apartas el dinero'
                        : 'Cuenta (opcional)',
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: null,
                      child: Text('Sin cuenta asignada'),
                    ),
                    for (final a in widget.accounts)
                      if (a['currency'] == currency)
                        DropdownMenuItem(
                          value: '${a['id']}',
                          child: Text(
                            '${a['name']}${a['is_active'] == false ? ' · Inactiva' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                  ],
                  onChanged: busy ? null : (v) => setState(() => account = v),
                  validator: (v) => widget.goal && savedPositive && v == null
                      ? 'Elige dónde está apartado el dinero.'
                      : null,
                ),
                if (widget.goal) ...[
                  TextFormField(
                    controller: saved,
                    enabled: !busy,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Ya apartado para esta meta',
                    ),
                    validator: (v) {
                      final err = validAmount(v, zero: true);
                      if (err != null) return err;
                      try {
                        if (moneyCents(v) > moneyCents(amount.text))
                          return 'No puede superar el objetivo.';
                      } catch (_) {
                        return 'Revisa el objetivo.';
                      }
                      if (moneyCents(v) > 0 && account == null)
                        return 'Selecciona la cuenta del dinero apartado.';
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpace.sm),
                  const Text(
                    'Apartar dinero es una reserva de planificación. No crea transferencias ni cambia el saldo bancario.',
                  ),
                ],
                const SizedBox(height: AppSpace.md),
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final chosen = await showDatePicker(
                            context: context,
                            initialDate: date,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (chosen != null && mounted)
                            setState(() => date = chosen);
                        },
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    '${widget.goal ? 'Fecha objetivo' : 'Fecha prevista'}: ${planDateText(date)}',
                  ),
                ),
                if (!widget.goal)
                  const Text(
                    'No se registrará dinero real. Si este pago ya figura como cuota, servicio o tarjeta, no lo añadas otra vez aquí.',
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
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Guardando…' : 'Guardar'),
        ),
      ],
    ),
  );
}
