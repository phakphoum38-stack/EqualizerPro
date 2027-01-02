import 'dart:math' as math;

/// Pure parameter mapping used by the SoLoud DSP controller.
class DspParameterMapper {
  const DspParameterMapper._();

  static double equalizerLinearGain(double decibels) {
    final bounded = decibels.clamp(-24.0, 24.0);
    return math.pow(10.0, bounded / 20.0).toDouble().clamp(0.0, 4.0).toDouble();
  }

  static double bassBoostMultiplier(double amount) {
    return (1.0 + amount.clamp(0.0, 1.0) * 6.0).toDouble();
  }

  static double reverbWet(double amount) {
    return (amount.clamp(0.0, 1.0) * 0.42).toDouble();
  }

  static double outputGain(double amount) => amount.clamp(0.0, 1.0).toDouble();
}
