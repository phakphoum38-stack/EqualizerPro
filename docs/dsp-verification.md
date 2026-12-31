# DSP verification boundaries

The existing Flutter controller configures SoLoud filters for imported local audio. These tests cover deterministic parameter conversion only; they do not prove that a hardware output signal was audibly processed.

| Control | Engine mapping | Automated evidence |
| --- | --- | --- |
| 10-band EQ | dB gain converted to linear amplitude, bounded to engine range | Pure mapping tests |
| Bass boost | normalized amount to multiplier | Pure mapping tests |
| Reverb | normalized amount to wet mix | Pure mapping tests |
| Output gain | normalized [0,1] gain | Pure mapping tests |

The mapper is now used by the controller for the local SoLoud EQ, bass, reverb, and output controls.
| Compressor, limiter, waveshaper | Existing SoLoud filter parameters | Requires engine/device integration test |

A signal-level integration test and physical Android/iOS playback verification remain required. Parameter conversion tests are not evidence of system-wide EQ or YouTube audio processing. The helper is intentionally limited to local SoLoud controls. before claiming end-to-end DSP acceptance. YouTube playback remains external and is not processed by this engine.

## Evidence boundary

The parameter-mapper unit tests verify deterministic value conversion and safe bounds. They do not prove audible output on every device, Bluetooth route, sample rate, or audio interruption path. Physical Android and iPhone listening/session checks remain release validation items.

## Regression acceptance

Run the deterministic mapper and controller tests on every change to DSP parameters. Keep clipping prevention and output headroom checks in the test suite; confirm audible behavior separately on physical devices and routes.
