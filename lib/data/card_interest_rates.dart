/// Solo usa tasas guardadas. La referencia/terminación de una tarjeta no determina su tasa.
Map<String, dynamic> cardWithSavedInterestRates(Map<String, dynamic> card) {
  double? valid(dynamic raw) {
    final value = raw is num
        ? raw.toDouble()
        : double.tryParse(
            '$raw'.replaceAll('%', '').replaceAll(',', '.').trim(),
          );
    return value != null && value.isFinite && value >= 0 ? value : null;
  }

  final base = '${card['currency']}';
  double? rate(String currency) {
    final value = card['annual_interest_rate_${currency.toLowerCase()}'];
    return value != null
        ? valid(value)
        : base == currency
        ? valid(card['annual_interest_rate'])
        : null;
  }

  return {
    ...card,
    'annual_interest_rate_nio': rate('NIO'),
    'annual_interest_rate_usd': rate('USD'),
  };
}
