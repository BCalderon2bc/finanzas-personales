import '../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../data/financial_payment_repository.dart';
import '../data/productivity_repository.dart' show checkProductivityUser;
import '../utils/money.dart';

/// Devuelve true si había una solicitud: no abrir otro pago en ese mismo intento.
Future<bool> recoverFinancialPayment(BuildContext context, String uid) async {
  checkProductivityUser(uid);
  final rows = await pendingFinancialPayments();
  checkProductivityUser(uid);
  if (rows.isEmpty) return false;
  if (!context.mounted) return true;
  final row = rows.first,
      params = Map<String, dynamic>.from(rows.first['params'] as Map);
  final card =
      '${row['kind']}'.contains('credit_card') ||
      row['kind'] == 'zero_plan_allocate';
  final amount = card
      ? moneyCents(params['p_amount'])
      : moneyCents(params['p_principal_amount']) +
            moneyCents(params['p_interest_amount']) +
            moneyCents(params['p_fee_amount']) +
            moneyCents(params['p_insurance_amount']);
  final choice = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Pago por confirmar'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${row['label'] ?? 'Pago'}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'Importe: ${formatAmountCents(amount)} · ${card ? 'pago de tarjeta' : 'abono de préstamo'}',
            ),
            const SizedBox(height: AppSpace.md),
            const Text(
              'La respuesta anterior no quedó confirmada en este dispositivo. Reintentar recupera el mismo pago; no crea otro. Cancelar comprueba primero si ya se registró.',
            ),
            if (row['has_receipt'] == true)
              const Padding(
                padding: EdgeInsets.only(top: AppSpace.sm),
                child: Text(
                  'Si el pago se confirma, revisa sus comprobantes y adjunta el archivo desde el historial si falta.',
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, 'later'),
          child: const Text('Ahora no'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, 'cancel'),
          child: const Text('Cancelar solicitud'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, 'retry'),
          child: const Text('Reintentar mismo pago'),
        ),
      ],
    ),
  );
  if (choice == null || choice == 'later' || !context.mounted) return true;
  try {
    checkProductivityUser(uid);
    String message;
    if (choice == 'retry') {
      await retryFinancialPayment(row);
      message = 'Pago confirmado. Actualiza su historial para revisarlo.';
    } else {
      final result = await cancelFinancialPayment(row);
      message = result['cancelled'] == true
          ? 'Solicitud cancelada sin registrar otro pago.'
          : 'El pago ya estaba registrado. Se conservó; no se creó otro.';
    }
    if (context.mounted)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
  } catch (e) {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('La solicitud sigue por confirmar: $e')),
      );
  }
  return true;
}

class PaymentRecoveryButton extends StatefulWidget {
  const PaymentRecoveryButton({
    super.key,
    required this.userId,
    required this.onChanged,
  });
  final String userId;
  final Future<void> Function() onChanged;
  @override
  State<PaymentRecoveryButton> createState() => _PaymentRecoveryButtonState();
}

class _PaymentRecoveryButtonState extends State<PaymentRecoveryButton> {
  Future<List<Map<String, dynamic>>>? pending;
  @override
  void initState() {
    super.initState();
    pending = pendingFinancialPayments();
    paymentRequestsChanged.addListener(refresh);
  }

  @override
  void dispose() {
    paymentRequestsChanged.removeListener(refresh);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PaymentRecoveryButton old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId) refresh();
  }

  void refresh() {
    if (mounted) setState(() => pending = pendingFinancialPayments());
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: pending,
    builder: (context, snapshot) {
      if (!snapshot.hasError && (!snapshot.hasData || snapshot.data!.isEmpty))
        return const SizedBox.shrink();
      return IconButton(
        tooltip: 'Pagos por confirmar',
        icon: Badge(
          label: Text(snapshot.hasError ? '!' : '${snapshot.data!.length}'),
          child: const Icon(Icons.pending_actions_outlined),
        ),
        onPressed: () async {
          try {
            await recoverFinancialPayment(context, widget.userId);
            if (mounted) {
              refresh();
              await widget.onChanged();
            }
          } catch (e) {
            if (context.mounted)
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('No se pudo consultar el pago pendiente: $e'),
                ),
              );
          }
        },
      );
    },
  );
}
