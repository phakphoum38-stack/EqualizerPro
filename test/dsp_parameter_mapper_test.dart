import 'package:equalizer_pro/audio/dsp_parameter_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DspParameterMapper', () {
    test('maps decibels to linear amplitude', () {
      expect(DspParameterMapper.equalizerLinearGain(0), closeTo(1, 1e-9));
      expect(
        DspParameterMapper.equalizerLinearGain(6),
        closeTo(1.995262, 1e-5),
      );
      expect(
        DspParameterMapper.equalizerLinearGain(-6),
        closeTo(0.501187, 1e-5),
      );
    });

    test('bounds extreme equalizer gains to safe engine range', () {
      expect(DspParameterMapper.equalizerLinearGain(100), 4);
      expect(
        DspParameterMapper.equalizerLinearGain(-100),
        closeTo(0.0630957, 1e-6),
      );
    });

    test('maps and clamps bass boost, reverb and output gain', () {
      expect(DspParameterMapper.bassBoostMultiplier(0), 1);
      expect(DspParameterMapper.bassBoostMultiplier(0.5), 4);
      expect(DspParameterMapper.bassBoostMultiplier(2), 7);
      expect(DspParameterMapper.reverbWet(0.5), closeTo(0.21, 1e-9));
      expect(DspParameterMapper.outputGain(-1), 0);
      expect(DspParameterMapper.outputGain(2), 1);
    });
  });
}
