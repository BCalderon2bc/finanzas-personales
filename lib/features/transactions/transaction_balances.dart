import '../../core/design_tokens.dart';
import '../../core/app_theme.dart' show appMuted, appPrimaryDeep, primaryColor;
import 'package:flutter/material.dart';
import '../../utils/money.dart';

class TransactionBalances extends StatelessWidget {
  const TransactionBalances({
    super.key,
    required this.nioCents,
    required this.usdCents,
    this.onDetails,
  });
  final int nioCents, usdCents;
  final ValueChanged<String>? onDetails;

  Widget balance(String currency, int cents) {
    final usd = currency == 'USD';
    final colors = usd
        ? const [Color(0xFF3E6D66), Color(0xFF4B7B72)]
        : [appPrimaryDeep, primaryColor];
    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.white,
                size: 22,
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  usd ? 'Dólares' : 'Córdobas',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                currency,
                style: TextStyle(
                  color: Colors.white.withAlpha(200),
                  fontSize: AppType.caption,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              formatMoneyCents(cents, currency),
              style: const TextStyle(
                color: Colors.white,
                fontSize: AppType.heading,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
          ),
          if (onDetails != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => onDetails!(currency),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Ver desglose'),
              ),
            ),
          const SizedBox(height: AppSpace.sm),
          Text(
            'Saldo registrado · cuentas activas',
            style: TextStyle(
              color: Colors.white.withAlpha(210),
              fontSize: AppType.caption,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LayoutBuilder(
        builder: (context, box) {
          final nio = balance('NIO', nioCents);
          final usd = balance('USD', usdCents);
          if (box.maxWidth < 600) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                nio,
                const SizedBox(height: AppSpace.md),
                usd,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: nio),
              const SizedBox(width: AppSpace.md),
              Expanded(child: usd),
            ],
          );
        },
      ),
      const SizedBox(height: AppSpace.sm),
      Text(
        'Los saldos incluyen todos los registros y no cambian con los filtros.',
        style: TextStyle(color: appMuted, fontSize: AppType.caption),
      ),
    ],
  );
}
