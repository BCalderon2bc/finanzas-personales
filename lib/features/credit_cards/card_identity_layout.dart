import 'dart:math' as math;

String cardIdentityName(Map<String, dynamic> card) =>
    (card['name']?.toString() ?? '')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .toUpperCase();
String cardIdentityEnding(Map<String, dynamic> card) {
  final digits = (card['card_reference']?.toString() ?? '').replaceAll(
    RegExp(r'\D'),
    '',
  );
  return digits.length < 4 ? '' : digits.substring(digits.length - 4);
}

class CardTextArea {
  const CardTextArea(this.left, this.top, this.width, this.height);
  final double left, top, width, height;
}

class CardIdentityLayout {
  const CardIdentityLayout({
    required this.aspectRatio,
    required this.name,
    required this.number,
    this.dark = false,
    this.verticalNumber = false,
    this.nameSize = .036,
    this.numberSize = .052,
  });
  final double aspectRatio, nameSize, numberSize;
  final CardTextArea name, number;
  final bool dark, verticalNumber;
}

const cardIdentityLayouts = <String, CardIdentityLayout>{
  'avanz_visa_gold': CardIdentityLayout(
    aspectRatio: 482 / 768,
    name: CardTextArea(.12, .28, .80, .06),
    number: CardTextArea(.64, .40, .27, .25),
    verticalNumber: true,
    nameSize: .038,
    numberSize: .075,
  ),
  'ficohsa_cashback_classic': CardIdentityLayout(
    aspectRatio: 496 / 768,
    name: CardTextArea(.09, .73, .82, .055),
    number: CardTextArea(.09, .80, .62, .055),
    nameSize: .042,
    numberSize: .054,
  ),
  'bac_amex_classic': CardIdentityLayout(
    aspectRatio: 960 / 606,
    name: CardTextArea(.07, .85, .62, .07),
    number: CardTextArea(.73, .85, .21, .07),
    dark: true,
    nameSize: .040,
    numberSize: .040,
  ),
  'bac_pricesmart_classic': CardIdentityLayout(
    aspectRatio: 960 / 605,
    name: CardTextArea(.08, .81, .65, .075),
    number: CardTextArea(.09, .68, .60, .075),
    nameSize: .038,
    numberSize: .048,
  ),
  'bac_gascard': CardIdentityLayout(
    aspectRatio: 960 / 594,
    name: CardTextArea(.09, .82, .62, .07),
    number: CardTextArea(.10, .51, .79, .09),
    nameSize: .036,
    numberSize: .051,
  ),
  'lafise_mastercard_gold': CardIdentityLayout(
    aspectRatio: 960 / 605,
    name: CardTextArea(.09, .81, .63, .075),
    number: CardTextArea(.10, .55, .80, .10),
    dark: true,
    nameSize: .036,
    numberSize: .051,
  ),
};

/// La identidad sigue el rectángulo de la tarjeta, no el espacio lateral
/// que deja BoxFit.contain en las imágenes verticales.
({double width, double height}) fittedIdentitySize(
  double width,
  double height,
  double aspectRatio,
) {
  if (!width.isFinite ||
      !height.isFinite ||
      width <= 0 ||
      height <= 0 ||
      !aspectRatio.isFinite ||
      aspectRatio <= 0) {
    return (width: 0, height: 0);
  }
  final w = math.min(width, height * aspectRatio);
  return (width: w, height: w / aspectRatio);
}

String cardIdentityNumber(String reference, String product) {
  final ending = cardIdentityEnding({'card_reference': reference});
  if (ending.isEmpty) return '';
  if (cardIdentityLayouts[product]?.verticalNumber == true)
    return '••••\n••••\n••••\n$ending';
  return product == 'bac_amex_classic' || product == 'ficohsa_cashback_classic'
      ? '•••• $ending'
      : '••••  ••••  ••••  $ending';
}
