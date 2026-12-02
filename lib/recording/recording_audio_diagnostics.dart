import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Local diagnostics for counting trials. Never logs participant information.
class RecordingAudioDiagnostics {
  static const _enabled = bool.fromEnvironment('RECORDING_AUDIO_DIAGNOSTICS');
  final bool enabled;
  final Stopwatch _sessionClock = Stopwatch()..start();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Stopwatch? captureClock;
  int _cue = 0;

  RecordingAudioDiagnostics({required this.enabled});

  void listen(AudioPlayer player) {
    if (!_enabled || !enabled) return;
    void onError(Object error) => log('player_error', error.runtimeType.toString());
    _subscriptions.addAll([
      player.onPlayerStateChanged.listen(
        (state) => log('player_state', state.name),
        onError: onError,
      ),
      player.onPlayerComplete.listen(
        (_) => log('player_complete'),
        onError: onError,
      ),
    ]);
  }

  void beginCue() => _cue++;

  void logCueRequest(Duration onset) =>
      log('play_requested', 'onset_us=${onset.inMicroseconds}');

  void log(String event, [String detail = '']) {
    if (!_enabled || !enabled) return;
    debugPrint('recording_audio run=${identityHashCode(this)} cue=$_cue '
        'session_us=${_sessionClock.elapsedMicroseconds} '
        'capture_us=${captureClock?.elapsedMicroseconds} '
        'event=$event $detail');
  }

  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }
}
