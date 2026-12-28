import '../../widgets/app_motion.dart';
import 'package:flutter/material.dart';
import '../../core/app_theme.dart' show appMuted, appBorder, primaryColor;
import '../../core/supabase_client.dart';
import '../../utils/money.dart';

Future<void> showAccountSummaryDialog(BuildContext context, String accountId) =>
    showAppMotionDialog<void>(
      context: context,
      builder: (_) => AccountSummaryDialog(accountId: accountId),
    );

class AccountSummaryDialog extends StatefulWidget {
  const AccountSummaryDialog({super.key, required this.accountId});
  final String accountId;
  @override
  State<AccountSummaryDialog> createState() => _AccountSummaryDialogState();
}

class _AccountSummaryDialogState extends State<AccountSummaryDialog> {
  Map<String, dynamic>? summary;
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
      summary = null;
    });
    try {
      final uid = supabase.auth.currentUser?.id;
      if (uid == null) throw StateError('Inicia sesión nuevamente.');
      final raw = await supabase.rpc(
        'app_account_summary_v1',
        params: {'p_account_id': widget.accountId},
      );
      if (!mounted) return;
      if (supabase.auth.currentUser?.id != uid) {
        throw StateError(
          'La sesión cambió. Cierra este resumen e inicia sesión nuevamente.',
        );
      }
      final result = Map<String, dynamic>.from(raw as Map);
      if (result['account_id'] != widget.accountId ||
          !['USD', 'NIO'].contains(result['currency'])) {
        throw StateError('No se pudo verificar el resumen de esta cuenta.');
      }
      for (final key in [
        'opening_balance',
        'incoming',
        'outgoing',
        'balance',
      ]) {
        moneyCents(result[key]);
      }
      setState(() {
        summary = result;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e is StateError
            ? '${e.message}'
            : 'No se pudo cargar el resumen. Comprueba tu conexión y vuelve a intentarlo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    title: Row(
      children: [
        Icon(Icons.account_balance_wallet_outlined, color: primaryColor),
        SizedBox(width: 10),
        Expanded(child: Text('Resumen de la cuenta')),
      ],
    ),
    content: SizedBox(
      width: 580,
      child: SingleChildScrollView(
        child: loading
            ? const Padding(
                padding: EdgeInsets.all(36),
                child: Center(child: CircularProgressIndicator()),
              )
            : error != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off_outlined, color: appMuted, size: 36),
                  const SizedBox(height: 12),
                  Text(error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: load,
                    icon: Icon(Icons.refresh),
                    label: Text('Reintentar'),
                  ),
                ],
              )
            : contents(summary!),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text('Cerrar'),
      ),
    ],
  );

  Widget contents(Map<String, dynamic> data) {
    final currency = data['currency'] as String;
    final balance = moneyCents(data['balance']);
    final displayBalance = balanceDisplayUnits(balance);
    final fraction = balance != 0 && displayBalance == 0;
    final color = displayBalance < 0 ? const Color(0xFFB13D32) : primaryColor;
    final incoming = moneyCents(data['incoming']);
    final outgoing = moneyCents(data['outgoing']);
    final count = (data['movement_count'] as num).toInt();
    String money(int units) => formatBalanceMoneyCents(units, currency);
    // Se parte del texto decimal del servidor, sin convertir a double.
    String exact(String key) {
      final units = BigInt.from(moneyCents(data[key]));
      final abs = units.abs();
      final whole = (abs ~/ BigInt.from(moneyScale))
          .toString()
          .replaceAllMapped(
            RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
            (m) => '${m[1]},',
          );
      final decimal = (abs % BigInt.from(moneyScale)).toString().padLeft(
        6,
        '0',
      );
      return '${currency == 'USD' ? r'$' : r'C$'}${units.isNegative ? '-' : ''}$whole.$decimal';
    }

    Widget tile(String label, int value, IconData icon, Color tone) =>
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tone.withAlpha(10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: appBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: tone, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(label, style: TextStyle(color: appMuted)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                money(value),
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: tone,
                ),
              ),
            ],
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${data['name']}',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Todo el historial · $currency · $count ${count == 1 ? 'movimiento' : 'movimientos'}',
          style: TextStyle(color: appMuted),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: color.withAlpha(12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Saldo actual', style: TextStyle(color: color)),
              const SizedBox(height: 6),
              Text(
                money(balance),
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              if (fraction) ...[
                const SizedBox(height: 8),
                Text(
                  'El saldo exacto es inferior a un centavo. Se muestra como cero y se conserva para los cálculos.',
                  style: TextStyle(color: appMuted, height: 1.4),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final columns =
                box.maxWidth >= 420 &&
                    MediaQuery.textScalerOf(context).scale(14) <= 20
                ? 2
                : 1;
            final width = (box.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: width,
                  child: tile(
                    'Entradas',
                    incoming,
                    Icons.south_west_rounded,
                    const Color(0xFF397455),
                  ),
                ),
                SizedBox(
                  width: width,
                  child: tile(
                    'Salidas',
                    outgoing,
                    Icons.north_east_rounded,
                    const Color(0xFFB13D32),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text('Saldo inicial', style: TextStyle(color: appMuted)),
            ),
            Flexible(
              child: Text(
                money(moneyCents(data['opening_balance'])),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Saldo inicial + entradas − salidas = saldo actual',
          style: TextStyle(color: appMuted, fontSize: 14),
        ),
        const SizedBox(height: 10),
        Text(
          'Incluye transferencias y pagos vinculados. Las entradas y salidas representan movimientos de dinero; no equivalen al resultado de ingresos menos gastos.',
          style: TextStyle(color: appMuted, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('Ver importes exactos', style: TextStyle(fontSize: 14)),
          subtitle: Text(
            'Sin redondeo · 6 decimales',
            style: TextStyle(fontSize: 14, color: appMuted),
          ),
          children: [
            for (final entry in const {
              'opening_balance': 'Saldo inicial',
              'incoming': 'Entradas',
              'outgoing': 'Salidas',
              'balance': 'Saldo actual',
            }.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(entry.value, style: TextStyle(color: appMuted)),
                    SelectableText(exact(entry.key)),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
