/// Comparte peticiones simultáneas, descarta errores y limita memoria por pantalla.
class InsightCache<T> {
  InsightCache({this.capacity = 16}) : assert(capacity > 0);
  final int capacity;
  final _entries = <String, Future<T>>{};
  void clear() => _entries.clear();
  Future<T> get(String key, Future<T> Function() read) {
    final existing = _entries[key];
    if (existing != null) return existing;
    if (_entries.length >= capacity) _entries.clear();
    final future = Future<T>.sync(read);
    _entries[key] = future;
    future.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        if (identical(_entries[key], future)) _entries.remove(key);
      },
    );
    return future;
  }
}
