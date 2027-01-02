// dart format off
class WebLiveEq {
  static bool running = false;
  static Future<void> start(List<double> gains) async {
    throw UnsupportedError('Live tab EQ is web only');
  }
  static void setGains(List<double> gains) {}
  static void stop() { running = false; }
}
