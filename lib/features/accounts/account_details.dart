import 'cash_count_overview.dart';
import '../../core/app_theme.dart'
    show appBorder, appMuted, appSurfaceMuted, appSurfaceSubtle;
import '../../widgets/account_share_section.dart';
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import '../productivity/reconcile_account_page.dart';
import '../../widgets/bank_brand.dart';
import 'account_summary_dialog.dart';

class AccountDetails extends StatelessWidget {
  const AccountDetails({
    super.key,
    required this.account,
    required this.balanceCents,
    this.onEdit,
    this.onToggle,
    this.onMovements,
    this.revision = 0,
    this.onRefresh,
  });
  final Map<String, dynamic> account;
  final int balanceCents;
  final int revision;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onEdit, onToggle, onMovements;

  String money(int cents) =>
      formatBalanceMoneyCents(cents, account['currency']?.toString() ?? 'NIO');

  @override
  Widget build(BuildContext context) {
    final muted = appMuted;
    final border = appBorder;
    final active = account['is_active'] != false;
    final type = account['account_type']?.toString() ?? '';
    final institution = account['financial_institutions'];
    final bank = institution is Map
        ? institution['name']?.toString() ?? ''
        : '';
    final rawDesign = account['card_design'];
    final design = rawDesign is Map ? rawDesign : <String, dynamic>{};
    final debit =
        design['enabled'] == true && ['savings', 'checking'].contains(type);
    final network = design['network']?.toString().trim() ?? '';
    final digits = design['last_four']?.toString() ?? '';
    final reference = account['account_reference']?.toString().trim() ?? '';
    final notes = account['notes']?.toString().trim() ?? '';
    final opening = moneyCents(account['opening_balance'] ?? 0);
    final difference = balanceCents - opening;
    final color = balanceDisplayUnits(balanceCents) < 0
        ? const Color(0xFFB13D32)
        : type == 'cash'
        ? const Color(0xFF397455)
        : bankGradient(bank).first;
    const types = {
      'savings': 'Cuenta de ahorro',
      'checking': 'Cuenta corriente',
      'cash': 'Efectivo',
      'wallet': 'Billetera digital',
      'investment': 'Inversión',
      'other': 'Otra cuenta',
    };

    Widget detail(String label, String value, IconData icon) => Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: appSurfaceSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: muted, size: 21),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: muted, fontSize: 14)),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'CUENTA SELECCIONADA',
          style: TextStyle(color: muted, fontSize: 14, letterSpacing: 1.2),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              account['name']?.toString() ?? 'Mi cuenta',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            if (type == 'cash')
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFECFDF5) : appSurfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  active ? 'Activa' : 'Inactiva',
                  style: TextStyle(
                    color: active ? const Color(0xFF397455) : muted,
                    fontSize: 14,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (onMovements != null)
          OutlinedButton.icon(
            onPressed: onMovements,
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Ver movimientos'),
          ),
        OutlinedButton.icon(
          onPressed: () =>
              showAccountSummaryDialog(context, account['id'].toString()),
          icon: const Icon(Icons.insights_outlined),
          label: const Text('Resumen de la cuenta'),
        ),
      ],
    );

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                if (type == 'cash' &&
                    box.maxWidth >= 1000 &&
                    MediaQuery.textScalerOf(context).scale(14) <= 17.5) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: identity),
                      const SizedBox(width: 20),
                      actions,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [identity, const SizedBox(height: 12), actions],
                );
              },
            ),
            if (type != 'cash') ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (bank.isNotEmpty)
                    BankLogo(name: bank, width: 105, height: 30),
                  if (bank.isNotEmpty)
                    Text(bank, style: TextStyle(color: muted, fontSize: 14)),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: active ? const Color(0xFFECFDF5) : appSurfaceMuted,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      active ? 'Activa' : 'Inactiva',
                      style: TextStyle(
                        color: active ? const Color(0xFF397455) : muted,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, box) {
                if (type == 'cash')
                  return _CashBalanceHeader(
                    balance: money(balanceCents),
                    opening: money(opening),
                    movement:
                        '${balanceDisplayUnits(difference) > 0 ? '+' : ''}${money(difference)}',
                    currency: account['currency']?.toString() ?? 'NIO',
                    color: color,
                    fractional:
                        balanceCents != 0 &&
                        balanceDisplayUnits(balanceCents) == 0,
                  );
                final balance = Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: color.withAlpha(12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Saldo registrado',
                        style: TextStyle(
                          color: color,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          money(balanceCents),
                          style: TextStyle(
                            color: color,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        balanceCents != 0 &&
                                balanceDisplayUnits(balanceCents) == 0
                            ? 'Saldo inferior a un centavo. Se conserva el importe exacto en los cálculos.'
                            : 'Incluye los movimientos y pagos vinculados a esta cuenta.',
                        style: TextStyle(
                          color: muted,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                );
                return balance;
              },
            ),
            if (type != 'cash') ...[
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, box) {
                  final largeText =
                      MediaQuery.textScalerOf(context).scale(14) > 17.5;
                  final columns = largeText
                      ? 1
                      : box.maxWidth >= 1000
                      ? 4
                      : box.maxWidth >= 480
                      ? 2
                      : 1;
                  final width = (box.maxWidth - 12 * (columns - 1)) / columns;
                  final items = [
                    detail(
                      'Tipo de cuenta',
                      types[type] ?? 'Cuenta',
                      Icons.account_balance_wallet_outlined,
                    ),
                    detail(
                      'Moneda',
                      account['currency']?.toString() ?? 'NIO',
                      Icons.payments_outlined,
                    ),
                    detail(
                      'Saldo inicial',
                      money(opening),
                      Icons.account_balance_outlined,
                    ),
                    detail(
                      'Variación por movimientos',
                      '${balanceDisplayUnits(difference) > 0 ? '+' : ''}${money(difference)}',
                      Icons.swap_horiz_rounded,
                    ),
                    if (debit) ...[
                      detail(
                        'Tarjeta de débito',
                        network.isEmpty
                            ? 'Marca sin especificar'
                            : network.toUpperCase(),
                        Icons.credit_card_outlined,
                      ),
                      detail(
                        'Terminación',
                        RegExp(r'^\d{4}$').hasMatch(digits)
                            ? '•••• $digits'
                            : 'Sin registrar',
                        Icons.pin_outlined,
                      ),
                    ],
                  ];
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: items
                        .map((item) => SizedBox(width: width, child: item))
                        .toList(),
                  );
                },
              ),
            ],
            if (type == 'cash') ...[
              const SizedBox(height: 14),
              CashCountOverview(
                account: account,
                balanceUnits: balanceCents,
                revision: revision,
              ),
            ],
            const SizedBox(height: 16),
            if (type != 'cash') AccountShareSection(account: account),
            if (type == 'cash' &&
                '${account['account_holder'] ?? ''}'.trim().isNotEmpty)
              Text(
                'Titular: ${account['account_holder']}',
                style: TextStyle(color: muted, fontSize: 14),
              ),
            if (reference.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Referencia', style: TextStyle(color: muted, fontSize: 14)),
              const SizedBox(height: 5),
              SelectableText(reference),
            ],
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Notas', style: TextStyle(color: muted, fontSize: 14)),
              const SizedBox(height: 5),
              Text(notes),
            ],
            if (!active)
              Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  'Esta cuenta conserva su historial y no se ofrece para nuevos movimientos.',
                  style: TextStyle(color: muted, fontSize: 14, height: 1.5),
                ),
              ),
            Divider(height: 22, color: border),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ReconcileAccountPage(account: account),
                      ),
                    );
                    if (context.mounted) await onRefresh?.call();
                  },
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Conciliar saldo'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: onToggle,
                  icon: Icon(
                    active
                        ? Icons.pause_circle_outline
                        : Icons.play_circle_outline,
                  ),
                  label: Text(active ? 'Desactivar' : 'Activar'),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar cuenta'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CashBalanceHeader extends StatelessWidget {
  const _CashBalanceHeader({
    required this.balance,
    required this.opening,
    required this.movement,
    required this.currency,
    required this.color,
    required this.fractional,
  });
  final String balance, opening, movement, currency;
  final Color color;
  final bool fractional;
  @override
  Widget build(BuildContext context) {
    Widget metric(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: appMuted, fontSize: 14)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ],
    );
    final amount = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Saldo registrado',
          style: TextStyle(
            color: color,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          balance,
          style: TextStyle(
            color: color,
            fontSize: 34,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (fractional)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Inferior a un centavo; se conserva el importe exacto.',
              style: TextStyle(color: appMuted, fontSize: 14),
            ),
          ),
      ],
    );
    final metrics = LayoutBuilder(
      builder: (context, box) {
        final columns = MediaQuery.textScalerOf(context).scale(14) > 21
            ? 1
            : box.maxWidth >= 600
            ? 3
            : box.maxWidth >= 400
            ? 2
            : 1;
        final width = (box.maxWidth - (columns - 1) * 16) / columns;
        return Wrap(
          spacing: 16,
          runSpacing: 14,
          children: [
            metric(
              'Dinero en efectivo',
              currency == 'USD' ? 'Dólares · USD' : 'Córdobas · NIO',
            ),
            metric('Saldo inicial', opening),
            metric('Variación por movimientos', movement),
          ].map((e) => SizedBox(width: width, child: e)).toList(),
        );
      },
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withAlpha(12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth >= 1000 &&
              MediaQuery.textScalerOf(context).scale(14) <= 17.5) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: amount),
                const SizedBox(width: 24),
                Expanded(flex: 2, child: metrics),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [amount, const SizedBox(height: 16), metrics],
          );
        },
      ),
    );
  }
}
