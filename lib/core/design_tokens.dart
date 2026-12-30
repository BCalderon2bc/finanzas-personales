/// Shared rhythm. Four pixels are reserved for tightly related details;
/// the page layout uses multiples of eight.
abstract final class AppSpace {
  static const double micro = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 40;
  static const double section = 48;
  static const double roomy = 56;
  static const double hero = 64;
}

/// Logical font sizes. Flutter still applies the user's text scaler.
abstract final class AppType {
  static const double caption = 14;
  static const double body = 16;
  static const double section = 20;
  static const double title = 24;
  static const double heading = 28;
  static const double amount = 32;
  static const double hero = 40;
  static const double display = 48;
  static const double displayMedium = 56;
  static const double displayLarge = 64;
}
