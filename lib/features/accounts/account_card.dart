import '../../core/design_tokens.dart';
import 'package:flutter/material.dart';
import '../../utils/money.dart';
import '../../widgets/bank_brand.dart';
import '../../widgets/adaptive_layout.dart';

const debitDesignLabels = {
  'classic': 'Color del banco',
  'gold': 'Dorado',
  'platinum': 'Plateado',
  'black': 'Negro',
};

class AccountCard extends StatelessWidget {
  const AccountCard({
    super.key,
    required this.account,
    required this.balanceCents,
    this.balanceLabel = 'Saldo registrado',
    this.centerOnMobile = false,
    this.onEdit,
    this.onToggle,
  });
  final Map<String, dynamic> account;
  final int balanceCents;
  final String balanceLabel;
  final bool centerOnMobile;
  final VoidCallback? onEdit, onToggle;

  Widget bankLogo(String bank, bool cash) => BankLogo(
    name: bank,
    fallbackIcon: cash
        ? Icons.payments_outlined
        : Icons.account_balance_outlined,
  );

  @override
  Widget build(BuildContext context) {
    final compact = compactLayout(context);
    final centered = compact && centerOnMobile;
    final textAlign = centered ? TextAlign.center : TextAlign.start;
    final raw = account['card_design'];
    final design = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final type = account['account_type']?.toString() ?? '';
    final debit =
        design['enabled'] == true && ['savings', 'checking'].contains(type);
    final active = account['is_active'] != false;
    final institution = account['financial_institutions'];
    final bank = institution is Map
        ? institution['name']?.toString() ?? ''
        : '';
    final network = design['network']?.toString() ?? '';
    final digits = design['last_four']?.toString() ?? '';
    final ending = RegExp(r'^\d{4}$').hasMatch(digits) ? digits : '••••';
    final currency = account['currency']?.toString() ?? 'NIO';
    final reference = account['account_reference']?.toString().trim() ?? '';
    final notes = account['notes']?.toString().trim() ?? '';
    const types = {
      'savings': 'Cuenta de ahorro',
      'checking': 'Cuenta corriente',
      'cash': 'Efectivo',
      'wallet': 'Billetera digital',
      'investment': 'Inversión',
      'other': 'Otra cuenta',
    };

    final typeLabel = types[type] ?? 'Cuenta';
    final accountSubtitle = bank.isEmpty
        ? typeLabel
        : centered
        ? '$bank\n$typeLabel'
        : '$bank · $typeLabel';

    final bankColors = type == 'cash'
        ? const [Color(0xFF065F46), Color(0xFF0D9470)]
        : bankGradient(bank);

    final colors = switch (design['style']) {
      'gold' => const [Color(0xFF63451E), Color(0xFFB88A43)],
      'platinum' => const [Color(0xFF334155), Color(0xFF94A3B8)],
      'black' => const [Color(0xFF101319), Color(0xFF303B4C)],
      _ => bankColors,
    };

    return Container(
      padding: EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: colors.first.withAlpha(35),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: centered
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: centered
                ? WrapAlignment.center
                : WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              Container(
                width: compact ? 88 : 112,
                height: compact ? 36 : 42,
                padding: const EdgeInsets.all(AppSpace.sm),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: bankLogo(bank, type == 'cash'),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.sm,
                  vertical: AppSpace.sm,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(24),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  active ? 'Activa' : 'Inactiva',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppType.caption,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? AppSpace.sm : AppSpace.md),
          Text(
            account['name']?.toString() ?? 'Mi cuenta',
            textAlign: textAlign,
            style: const TextStyle(
              color: Colors.white,
              fontSize: AppType.section,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            accountSubtitle,
            textAlign: textAlign,
            style: TextStyle(
              color: Colors.white.withAlpha(205),
              fontSize: AppType.caption,
            ),
          ),
          SizedBox(height: compact ? AppSpace.sm : AppSpace.md),
          Text(
            balanceLabel,
            textAlign: textAlign,
            style: TextStyle(
              color: Colors.white.withAlpha(205),
              fontSize: AppType.caption,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: centered ? Alignment.center : Alignment.centerLeft,
            child: Text(
              formatBalanceMoneyCents(balanceCents, currency),
              style: const TextStyle(
                color: Colors.white,
                fontSize: AppType.amount,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),
          ),
          if (debit) ...[
            SizedBox(height: compact ? AppSpace.sm : AppSpace.md),
            Divider(color: Colors.white.withAlpha(40), height: 1),
            SizedBox(height: AppSpace.sm),
            Wrap(
              alignment: centered
                  ? WrapAlignment.center
                  : WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.md,
              runSpacing: AppSpace.sm,
              children: [
                Column(
                  crossAxisAlignment: centered
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DÉBITO',
                      style: TextStyle(
                        color: Colors.white.withAlpha(190),
                        fontSize: AppType.caption,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      '••••  $ending',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: AppType.section,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.sm,
                    vertical: AppSpace.sm,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: network == 'visa' || network == 'mastercard'
                      ? Image.asset(
                          'assets/networks/$network.png',
                          width: 48,
                          height: 25,
                          fit: BoxFit.contain,
                        )
                      : const Icon(
                          Icons.credit_card_outlined,
                          color: Color(0xFF334155),
                        ),
                ),
              ],
            ),
          ],
          if (reference.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            Text(
              'Referencia: $reference',
              style: TextStyle(
                color: Colors.white.withAlpha(210),
                fontSize: AppType.caption,
              ),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
              notes,
              style: TextStyle(
                color: Colors.white.withAlpha(190),
                fontSize: AppType.caption,
              ),
            ),
          ],
          if (onEdit != null || onToggle != null) ...[
            const SizedBox(height: AppSpace.md),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpace.sm,
              children: [
                if (onEdit != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  ),
                if (onToggle != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: onToggle,
                    icon: Icon(
                      active
                          ? Icons.pause_circle_outline
                          : Icons.play_circle_outline,
                      size: 18,
                    ),
                    label: Text(active ? 'Desactivar' : 'Activar'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
