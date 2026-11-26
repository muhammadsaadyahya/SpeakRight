// The ONLY thing we take from `record` directly (see pubspec comment).
import 'package:record/record.dart' show AudioInterruptionMode;
import 'package:vad/vad.dart';

/// Android microphone sources compared in the week-1 spike (TRD §4.2).
/// DECIDED: v1 uses [MicSource.voiceRecognition] (passed gain, noise, pitch
/// and echo on a Samsung A15). The others stay only for Mic Lab testing.
///
/// - voiceRecognition: meant for speech recognition; Android expects no
///   automatic gain control. Preferred, because AGC would break volume scores.
/// - voiceCommunication: the "phone call" source; best echo cancellation, but
///   many phones apply their own gain control in it.
/// - unprocessed: raw mic, if the phone supports it (Android 7+).
enum MicSource {
  voiceRecognition(AndroidAudioSource.voiceRecognition),
  voiceCommunication(AndroidAudioSource.voiceCommunication),
  unprocessed(AndroidAudioSource.unprocessed);

  const MicSource(this.android);
  final AndroidAudioSource android;
}

/// The recording settings decided for v1:
/// 16 kHz, mono, 16-bit PCM; automatic gain control OFF; noise suppression
/// and echo cancellation configurable (default on) for the spike.
///
/// `RecordConfig` comes from the `record` package, re-exported by `vad`, so
/// we don't depend on `record` directly.
///
/// Audio mode stays "normal" and speakerphone off: switching the phone into
/// call mode needs the MODIFY_AUDIO_SETTINGS permission, which we don't
/// declare. Bluetooth headset routing is off in v1.
///
/// audioInterruption: none. The mic stays open for the whole interview and
/// TTS plays while it's open. With record's default ("pause") the recorder
/// grabs Android audio focus and pauses (without resuming) as soon as TTS
/// takes focus; "none" makes it ignore audio focus entirely.
RecordConfig buildRecordConfig({
  MicSource source = MicSource.voiceRecognition,
  bool noiseSuppress = true,
  bool echoCancel = true,
}) {
  return RecordConfig(
    encoder: AudioEncoder.pcm16bits,
    sampleRate: 16000,
    numChannels: 1,
    autoGain: false,
    noiseSuppress: noiseSuppress,
    echoCancel: echoCancel,
    audioInterruption: AudioInterruptionMode.none,
    androidConfig: AndroidRecordConfig(
      audioSource: source.android,
      audioManagerMode: AudioManagerMode.modeNormal,
      speakerphone: false,
      manageBluetooth: false,
    ),
  );
}
