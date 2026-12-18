import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

@JS('miBilletePush.call')
external JSPromise<JSString> _call(JSString method, JSString args);
@JS('miBilletePush.setTapCallback')
external void _listen(JSFunction callback);
final _taps = StreamController<Map<String, dynamic>>.broadcast();
bool _listening = false;
Stream<Map<String, dynamic>> get browserPushTaps {
  if (!_listening) {
    _listening = true;
    scheduleMicrotask(() {
      try {
        _listen(
          ((JSString text) {
            try {
              _taps.add(
                Map<String, dynamic>.from(jsonDecode(text.toDart) as Map),
              );
            } catch (_) {}
          }).toJS,
        );
      } catch (_) {
        _listening = false;
      }
    });
  }
  return _taps.stream;
}

Future<Map<String, dynamic>> browserPushCall(
  String method, [
  Map<String, dynamic> args = const {},
]) async {
  final result = await _call(method.toJS, jsonEncode(args).toJS).toDart;
  final map = Map<String, dynamic>.from(jsonDecode(result.toDart) as Map);
  if (map['error'] != null) throw StateError('${map['error']}');
  return map;
}
