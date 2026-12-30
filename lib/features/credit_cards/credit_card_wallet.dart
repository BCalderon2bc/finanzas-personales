import '../../core/design_tokens.dart';
import '../../core/app_theme.dart' show appBorder, primaryColor;
import 'package:flutter/material.dart';
import '../../widgets/adaptive_layout.dart' show compactLayout;
import '../../widgets/responsive_wallet.dart';
import 'credit_card_products.dart';
import 'credit_card_face.dart';

class CreditCardWallet extends StatelessWidget {
  const CreditCardWallet({
    super.key,
    required this.cards,
    required this.selectedId,
    this.onSelected,
  });
  final List<Map<String, dynamic>> cards;
  final String? selectedId;
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) => ResponsiveWallet(
    items: cards,
    selectedId: selectedId,
    onSelected: onSelected,
    title: 'Mi tarjetero',
    icon: Icons.wallet_outlined,
    desktopItemWidth: 320,
    showNextOnMobile: true,
    revealSelectionOnDesktop: true,
    labelFor: (card) {
      final ref = card['card_reference']?.toString().trim() ?? '';
      return '${card['name']}${ref.isEmpty ? '' : ' · $ref'}';
    },
    itemBuilder: (card, selected) {
      final id = '${card['id']}';
      return Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(
              color: selected ? primaryColor : appBorder,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onSelected == null ? null : () => onSelected!(id),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (compactLayout(context))
                    _MobileCardSummary(card: card)
                  else ...[
                    CreditCardFace(
                      card: card,
                      compact: true,
                      showProductLabel: false,
                    ),
                    const Divider(height: AppSpace.md),
                    _CardProductFooter(label: cardProductCaption(card)),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _MobileCardSummary extends StatelessWidget {
  const _MobileCardSummary({required this.card});

  final Map<String, dynamic> card;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bank = cardBankName(card);
    final visual = creditCardVisual(card, cardBankKey(bank));
    final digits = (card['card_reference']?.toString() ?? '').replaceAll(
      RegExp(r'\D'),
      '',
    );
    final ending = digits.length >= 4
        ? '••${digits.substring(digits.length - 4)}'
        : '';
    final icon = Icon(
      Icons.credit_card_outlined,
      color: theme.colorScheme.primary,
    );
    final identity = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          bank.isEmpty ? '${card['name']}' : bank,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (visual != null ||
            ending.isNotEmpty ||
            card['is_active'] != true) ...[
          const SizedBox(height: AppSpace.micro),
          Text(
            [
              if (visual != null) visual.label,
              if (ending.isNotEmpty) ending,
              if (card['is_active'] != true) 'Inactiva',
            ].join(' · '),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ],
    );
    final artwork = SizedBox(
      height: 192,
      child: visual == null
          ? Center(child: icon)
          : CreditCardFace(card: card, compact: true, imageOnly: true),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        artwork,
        const SizedBox(height: AppSpace.md),
        identity,
      ],
    );
  }
}

/// Centra el producto con un mínimo de dos líneas y permite crecer al texto
/// largo sin reducir la letra ni truncar el nombre.
class _CardProductFooter extends StatelessWidget {
  const _CardProductFooter({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    final style =
        (Theme.of(context).textTheme.bodyMedium ??
                const TextStyle(fontSize: AppType.caption))
            .copyWith(fontWeight: FontWeight.w600, height: 1.25);
    final lineHeight =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? AppType.body) * 1.25;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: lineHeight * 2),
      child: Center(
        child: Text(
          label,
          textAlign: TextAlign.center,
          softWrap: true,
          style: style,
        ),
      ),
    );
  }
}
