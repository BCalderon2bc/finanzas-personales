import '../../core/design_tokens.dart';
import 'card_costs_panel.dart';
import '../../widgets/app_motion.dart';
import 'package:flutter/material.dart';
import '../../core/app_theme.dart' show appMuted, appBorder, primaryColor;
import '../../core/supabase_client.dart';
import '../../data/payment_agenda_labels.dart';
import '../../utils/money.dart';
import 'credit_card_summary_logic.dart';

Future<void> showCreditCardSummaryDialog(
  BuildContext context,
  Map<String, dynamic> card,
  List<Map<String, dynamic>> movements,
) async {
  CardSummaryData? data;
  String? error;
  try {
    if (supabase.auth.currentUser == null)
      throw StateError('Inicia sesión nuevamente.');
    data = buildCardSummary(card, movements);
  } catch (e) {
    error = e is StateError
        ? '${e.message}'
        : 'No se pudo calcular el resumen. Actualiza la pantalla y revisa los movimientos.';
  }
  await showAppMotionDialog<void>(
    context: context,
    builder: (_) =>
        CreditCardSummaryDialog(card: card, data: data, error: error),
  );
}

class CreditCardSummaryDialog extends StatelessWidget {
  const CreditCardSummaryDialog({
    super.key,
    required this.card,
    this.data,
    this.error,
  });
  final Map<String, dynamic> card;
  final CardSummaryData? data;
  final String? error;

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(
      horizontal: AppSpace.md,
      vertical: AppSpace.lg,
    ),
    title: Row(
      children: [
        Icon(Icons.credit_card_outlined, color: primaryColor),
        const SizedBox(width: AppSpace.sm),
        const Expanded(child: Text('Resumen de la tarjeta')),
      ],
    ),
    content: SizedBox(
      width: 640,
      child: SingleChildScrollView(
        child: data == null
            ? Text(error ?? 'No se pudo cargar el resumen.')
            : contents(context, data!),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cerrar'),
      ),
    ],
  );

  Widget line(String label, String amount, {bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: strong ? null : appMuted)),
        ),
        const SizedBox(width: AppSpace.md),
        Flexible(
          child: Text(
            amount,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );

  Widget contents(BuildContext context, CardSummaryData summary) {
    final base = '${card['currency']}';
    String money(int? amount, String currency) =>
        formatBalanceMoneyCents(amount, currency);
    final available = summary.available;
    final over = available != null && balanceDisplayUnits(available) < 0;
    final accent = over ? const Color(0xFFB13D32) : primaryColor;
    Widget currencyPanel(CardCurrencySummary s) {
      final credit = balanceDisplayUnits(s.registered) < 0;
      return Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          border: Border.all(color: appBorder),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.currency == 'USD' ? 'DÓLARES · USD' : 'CÓRDOBAS · NIO',
              style: TextStyle(
                color: primaryColor,
                fontSize: AppType.caption,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              credit ? 'Saldo a favor' : 'Deuda registrada',
              style: TextStyle(color: appMuted),
            ),
            const SizedBox(height: AppSpace.micro),
            Text(
              money(s.registered.abs(), s.currency),
              style: TextStyle(
                fontSize: AppType.heading,
                fontWeight: FontWeight.w800,
                color: credit ? const Color(0xFF397455) : primaryColor,
              ),
            ),
            const SizedBox(height: AppSpace.md),
            line('Saldo inicial', money(s.opening, s.currency)),
            line('Cargos procesados', money(s.charges, s.currency)),
            line('Pagos', money(s.payments, s.currency)),
            line('Devoluciones y otros créditos', money(s.credits, s.currency)),
            const Divider(),
            line(
              'Saldo procesado',
              money(s.processed, s.currency),
              strong: true,
            ),
            if (s.reserved != 0)
              line(
                'Intereses bonificables pendientes',
                money(s.reserved, s.currency),
              ),
            line('Flotantes', money(s.pending, s.currency)),
            if (s.registered != 0 && balanceDisplayUnits(s.registered) == 0)
              Text(
                'Saldo inferior a un centavo; se muestra como cero.',
                style: TextStyle(color: appMuted, fontSize: AppType.caption),
              ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          agendaCardLabel(card, includeName: false),
          style: const TextStyle(
            fontSize: AppType.section,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpace.micro),
        Text(
          'Situación actual · Todo el historial registrado',
          style: TextStyle(color: appMuted),
        ),
        const SizedBox(height: AppSpace.md),
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            color: accent.withAlpha(12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                over ? 'Límite excedido' : 'Disponible estimado',
                style: TextStyle(color: accent),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                available == null
                    ? 'Pendiente de tasa'
                    : money(over ? available.abs() : available, base),
                style: TextStyle(
                  fontSize: AppType.heading,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              line('Límite compartido', money(summary.limit, base)),
              line('Uso estimado', money(summary.used, base)),
              if (summary.used != null && summary.limit > 0) ...[
                const SizedBox(height: AppSpace.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (summary.used! / summary.limit).clamp(0.0, 1.0),
                    color: accent,
                    backgroundColor: appBorder,
                    minHeight: 8,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        CardCostsPanel(cardId: '${card['id']}'),
        const SizedBox(height: AppSpace.md),
        LayoutBuilder(
          builder: (context, box) {
            final columns =
                box.maxWidth >= 590 &&
                    MediaQuery.textScalerOf(context).scale(14) <= 17
                ? 2
                : 1;
            final width = (box.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: AppSpace.md,
              runSpacing: AppSpace.md,
              children: [
                for (final s in summary.currencies)
                  SizedBox(width: width, child: currencyPanel(s)),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpace.md),
        Text(
          'Saldo inicial + cargos − pagos − devoluciones = saldo procesado. Los cargos incluyen compras, retiros de efectivo, intereses, seguros y comisiones.',
          style: TextStyle(
            color: appMuted,
            fontSize: AppType.caption,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          'La deuda registrada suma los intereses bonificables pendientes al saldo procesado. Los flotantes se muestran por separado; no son cargos procesados.',
          style: TextStyle(
            color: appMuted,
            fontSize: AppType.caption,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          'El disponible usa el límite compartido, los flotantes, las reservas y las exclusiones de cargos configuradas. Los saldos a favor también cuentan. '
          '${summary.used == null ? 'Configura una tasa válida en la tarjeta para estimar el disponible entre monedas.' : 'La conversión usa la tasa de la tarjeta: C\$${card['limit_exchange_rate'] ?? 'sin definir'} por USD 1; solo se necesita si hay saldo en la otra moneda.'}',
          style: TextStyle(
            color: appMuted,
            fontSize: AppType.caption,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text(
            'Ver importes exactos',
            style: TextStyle(fontSize: AppType.caption),
          ),
          subtitle: Text(
            'Sin redondeo de presentación · 6 decimales',
            style: TextStyle(color: appMuted, fontSize: AppType.caption),
          ),
          children: [
            for (final s in summary.currencies) ...[
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.md),
                child: Text(
                  s.currency,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              for (final entry in <String, int>{
                'Saldo inicial': s.opening,
                'Cargos': s.charges,
                'Pagos': s.payments,
                'Devoluciones y otros créditos': s.credits,
                'Saldo procesado': s.processed,
                'Intereses bonificables pendientes': s.reserved,
                'Flotantes': s.pending,
                'Saldo registrado': s.registered,
              }.entries)
                line(entry.key, exactCardSummaryMoney(entry.value, s.currency)),
            ],
            const Divider(),
            line(
              'Límite compartido',
              exactCardSummaryMoney(summary.limit, base),
            ),
            if (summary.used != null)
              line('Uso estimado', exactCardSummaryMoney(summary.used!, base)),
            if (available != null)
              line(
                'Disponible estimado',
                exactCardSummaryMoney(available, base),
              ),
            Text(
              'Los valores convertidos del límite son estimaciones a la tasa configurada.',
              style: TextStyle(color: appMuted, fontSize: AppType.caption),
            ),
          ],
        ),
      ],
    );
  }
}
