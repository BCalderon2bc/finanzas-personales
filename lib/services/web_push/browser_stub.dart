Stream<Map<String, dynamic>> get browserPushTaps => const Stream.empty();
Future<Map<String, dynamic>> browserPushCall(
  String method, [
  Map<String, dynamic> args = const {},
]) async => {'supported': false, 'configured': false};
