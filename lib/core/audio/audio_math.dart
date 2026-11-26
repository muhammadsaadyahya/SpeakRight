import 'dart:math' as math;

/// RMS level of a frame in dBFS (0 = loudest possible, about -90 = silence).
///
/// Only used for the live mic meter and the spike. Report scores never use
/// absolute dB: volume is always compared to the speaker's own average
/// within the answer (TRD §7.2).
double rmsDbfs(List<double> samples) {
  if (samples.isEmpty) return -120;
  var sum = 0.0;
  for (final s in samples) {
    sum += s * s;
  }
  final rms = math.sqrt(sum / samples.length);
  if (rms <= 1e-9) return -120;
  return 20 * math.log(rms) / math.ln10;
}
