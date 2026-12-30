import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../core/app_theme.dart' show appBorder, appMuted, appSurfaceSubtle;
import '../../core/supabase_client.dart';
import '../../data/productivity_repository.dart'
    show productivityUser, checkProductivityUser;
import '../../utils/money.dart';
import 'cash_count_snapshot.dart';
import 'cash_count_page.dart';

class CashCountOverview extends StatefulWidget {
  const CashCountOverview({
    super.key,
    required this.account,
    required this.balanceUnits,
    this.revision = 0,
  });
  final Map<String, dynamic> account;
  final int balanceUnits, revision;
  @override
  State<CashCountOverview> createState() => _CashCountOverviewState();
}

class _CashCountOverviewState extends State<CashCountOverview> {
  CashCountSnapshot? snapshot;
  bool loading = true, showAll = false;
  String? error;
  int request = 0;
  String get currency => '${widget.account['currency']}';
  String money(int units) => formatBalanceMoneyCents(units, currency);
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant CashCountOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account['id'] != widget.account['id'] ||
        oldWidget.account['currency'] != currency ||
        oldWidget.revision != widget.revision)
      load();
  }

  Future<void> load() async {
    final token = ++request,
        id = '${widget.account['id']}',
        selectedCurrency = currency;
    setState(() {
      loading = true;
      showAll = false;
      error = null;
      snapshot = null;
    });
    try {
      final uid = productivityUser();
      final rows = await supabase
          .from('app_cash_counts')
          .select('account_id,currency,day,counts,counted')
          .eq('user_id', uid)
          .eq('account_id', id)
          .eq('currency', selectedCurrency)
          .order('day', ascending: false)
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .limit(1);
      checkProductivityUser(uid);
      final result = rows.isEmpty
          ? null
          : CashCountSnapshot(
              Map<String, dynamic>.from(rows.first),
              id,
              selectedCurrency,
            );
      if (!mounted || token != request) return;
      setState(() {
        snapshot = result;
        loading = false;
      });
    } catch (_) {
      if (!mounted || token != request) return;
      setState(() {
        error = 'No se pudo consultar el último conteo. Vuelve a intentarlo.';
        loading = false;
      });
    }
  }

  Future<void> count() async {
    await showCashCountDialog(context, widget.account);
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) {
    final saved = snapshot, total = snapshot?.totals;
    final matchesAtCents =
        total != null &&
        balanceDisplayUnits(total.total) ==
            balanceDisplayUnits(widget.balanceUnits);
    final accent = Theme.of(context).colorScheme.primary;
    final action = OutlinedButton.icon(
      onPressed: count,
      icon: const Icon(Icons.calculate_outlined),
      label: Text(saved == null ? 'Contar efectivo' : 'Actualizar conteo'),
    );
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Desglose de efectivo',
          style: TextStyle(
            fontSize: AppType.section,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpace.micro),
        Text(
          saved == null
              ? 'Billetes y monedas de esta cuenta'
              : 'Último conteo · ${saved.day.day.toString().padLeft(2, '0')}/${saved.day.month.toString().padLeft(2, '0')}/${saved.day.year}',
          style: TextStyle(color: appMuted, fontSize: AppType.caption),
        ),
      ],
    );
    Widget summary(IconData icon, String label, String value) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: accent),
        const SizedBox(width: AppSpace.sm),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: appMuted, fontSize: AppType.caption),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: AppType.body,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    Widget denomination(Map<String, dynamic> row) {
      final note = row['kind'] == 'note', quantity = row['quantity'] as int;
      final units = (row['minor'] as int) * (moneyScale ~/ 100);
      return Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: accent.withAlpha(7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withAlpha(35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpace.sm),
                  decoration: BoxDecoration(
                    color: accent.withAlpha(18),
                    borderRadius: BorderRadius.circular(note ? 8 : 24),
                  ),
                  child: Icon(
                    note ? Icons.payments_outlined : Icons.toll_outlined,
                    size: 22,
                    color: accent,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        money(units),
                        style: const TextStyle(
                          fontSize: AppType.section,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$quantity ${note ? (quantity == 1 ? 'billete' : 'billetes') : (quantity == 1 ? 'moneda' : 'monedas')}',
                        style: TextStyle(
                          color: appMuted,
                          fontSize: AppType.caption,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'Subtotal ${money(units * quantity)}',
              style: const TextStyle(
                fontSize: AppType.caption,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        border: Border.all(color: appBorder),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth >= 650 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 21) {
                return Row(
                  children: [
                    Expanded(child: heading),
                    const SizedBox(width: AppSpace.md),
                    action,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading,
                  const SizedBox(height: AppSpace.sm),
                  action,
                ],
              );
            },
          ),
          const SizedBox(height: AppSpace.md),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(AppSpace.md),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (error != null) ...[
            Text(error!),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: load,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ),
          ] else if (saved == null) ...[
            Container(
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                color: appSurfaceSubtle,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Aún no has guardado un conteo. Cuenta tu efectivo para ver aquí cuántos billetes y monedas tienes.',
                style: TextStyle(color: appMuted, height: 1.4),
              ),
            ),
          ] else ...[
            LayoutBuilder(
              builder: (context, box) {
                final columns = MediaQuery.textScalerOf(context).scale(14) > 21
                    ? 1
                    : box.maxWidth >= 760
                    ? 3
                    : box.maxWidth >= 440
                    ? 2
                    : 1;
                final width = (box.maxWidth - (columns - 1) * 16) / columns;
                return Wrap(
                  spacing: AppSpace.md,
                  runSpacing: AppSpace.md,
                  children: [
                    summary(
                      Icons.account_balance_wallet_outlined,
                      'Total contado',
                      money(total!.total),
                    ),
                    summary(
                      Icons.payments_outlined,
                      '${total.notePieces} ${total.notePieces == 1 ? 'billete' : 'billetes'}',
                      money(total.notes),
                    ),
                    summary(
                      Icons.toll_outlined,
                      '${total.coinPieces} ${total.coinPieces == 1 ? 'moneda' : 'monedas'}',
                      money(total.coins),
                    ),
                  ].map((e) => SizedBox(width: width, child: e)).toList(),
                );
              },
            ),
            const SizedBox(height: AppSpace.md),
            if (total!.pieces == 0)
              Text(
                'Conteo guardado sin billetes ni monedas.',
                style: TextStyle(color: appMuted),
              )
            else
              LayoutBuilder(
                builder: (context, box) {
                  final cardWidth =
                      MediaQuery.textScalerOf(context).scale(14) > 21
                      ? box.maxWidth
                      : box.maxWidth < 430
                      ? box.maxWidth
                      : 210.0;
                  return Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.sm,
                    children: total.counts
                        .take(showAll ? 80 : 6)
                        .map(
                          (r) => SizedBox(
                            width: cardWidth,
                            child: denomination(r),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
            if (total.counts.length > 6)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => setState(() => showAll = !showAll),
                  icon: Icon(showAll ? Icons.expand_less : Icons.expand_more),
                  label: Text(
                    showAll
                        ? 'Ver menos'
                        : 'Ver las ${total.counts.length} denominaciones',
                  ),
                ),
              ),
            const SizedBox(height: AppSpace.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  matchesAtCents
                      ? Icons.check_circle_outline
                      : Icons.info_outline,
                  size: 18,
                  color: matchesAtCents
                      ? const Color(0xFF397455)
                      : Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(
                    matchesAtCents
                        ? 'Coincide con el saldo registrado a centavos.'
                        : 'Diferencia con el saldo actual: ${money(total.total - widget.balanceUnits)} (conteo − saldo).',
                    style: TextStyle(
                      fontSize: AppType.caption,
                      color: matchesAtCents
                          ? const Color(0xFF397455)
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'Es un conteo guardado. Si cambiaste billetes o monedas, actualízalo; los movimientos no cambian este desglose.',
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
}
