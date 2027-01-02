// dart format off
import 'dart:js_interop';

@JS('liveEqStart')
external JSPromise<JSString> _liveEqStart(JSArray<JSNumber> gains);
@JS('liveEqSetGains')
external void _liveEqSetGains(JSArray<JSNumber> gains);
@JS('liveEqStop')
external void _liveEqStop();

class WebLiveEq {
  static bool running = false;
  static JSArray<JSNumber> _arr(List<double> gains) =>
      gains.map((g) => g.toJS).toList().toJS;
  static Future<void> start(List<double> gains) async {
    await _liveEqStart(_arr(gains)).toDart;
    running = true;
  }
  static void setGains(List<double> gains) {
    if (running) _liveEqSetGains(_arr(gains));
  }
  static void stop() {
    _liveEqStop();
    running = false;
  }
}
