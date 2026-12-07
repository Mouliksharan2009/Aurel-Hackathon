import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'app_controller.dart';
import 'aurel_api_client.dart';

/// Plays real Sarvam speech returned by the AUREL backend.
class TtsService {
  TtsService() : player = AudioPlayer() {
    player.setReleaseMode(ReleaseMode.stop);
    player.onPlayerComplete.listen((_) => _finishPlayback());
  }

  final AudioPlayer player;
  Completer<void>? _playbackDone;

  Stream<Duration> get onPositionChanged => player.onPositionChanged;
  Stream<Duration> get onDurationChanged => player.onDurationChanged;
  Stream<void> get onPlayerComplete => player.onPlayerComplete;
  bool get isPlaying => player.state == PlayerState.playing;

  Future<void> speak({
    required AurelApiClient api,
    required AppController app,
    required String text,
    String language = 'en-IN',
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    await stop();
    final reply = await api.tts(text: clean, language: language);
    if (reply.usage != null) app.applyAurelUsage(reply.usage!);
    await playBytes(reply.audio, reply.mimeType);
  }

  Future<void> playBytes(Uint8List audio, String mimeType) async {
    await player.play(BytesSource(audio, mimeType: mimeType));
  }

  /// Plays one utterance and waits for that specific playback to finish.
  /// Stopping playback completes the future so callers can resume listening.
  Future<void> playBytesToCompletion(Uint8List audio, String mimeType) async {
    final completer = Completer<void>();
    _playbackDone = completer;
    try {
      await player.play(BytesSource(audio, mimeType: mimeType));
      await completer.future;
    } finally {
      if (identical(_playbackDone, completer)) _playbackDone = null;
    }
  }

  void _finishPlayback() {
    final completer = _playbackDone;
    if (completer != null && !completer.isCompleted) completer.complete();
  }

  Future<void> stop() async {
    try {
      await player.stop();
    } catch (_) {}
    _finishPlayback();
  }

  Future<void> dispose() async {
    await player.dispose();
  }
}
