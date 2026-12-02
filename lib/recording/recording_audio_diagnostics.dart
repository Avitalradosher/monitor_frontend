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
  Duration? _playingAt;
  Duration? _requestedAt;
  Timer? _positionCheck;

  RecordingAudioDiagnostics({required this.enabled});

  void listen(AudioPlayer player) {
    if (!_enabled || !enabled) return;
    void onError(Object error) =>
        log('player_error', error.runtimeType.toString());
    _subscriptions.addAll([
      player.onPlayerStateChanged.listen((state) {
        log('player_state', '${state.name} player_volume=${player.volume}');
        if (state == PlayerState.playing) {
          _playingAt = captureClock?.elapsed;
          final cue = _cue;
          _positionCheck?.cancel();
          _positionCheck = Timer(const Duration(milliseconds: 50), () {
            unawaited(_logPosition(player, cue));
          });
        } else {
          _positionCheck?.cancel();
        }
      }, onError: onError),
      player.onPlayerComplete.listen((_) {
        final now = captureClock?.elapsed;
        final requested = _requestedAt;
        final playing = _playingAt;
        log(
          'player_complete',
          'since_request_us=${now == null || requested == null ? null : (now - requested).inMicroseconds} '
              'since_playing_us=${now == null || playing == null ? null : (now - playing).inMicroseconds}',
        );
      }, onError: onError),
      player.onDurationChanged.listen(
        (duration) =>
            log('player_duration', 'duration_ms=${duration.inMilliseconds}'),
        onError: onError,
      ),
      player.onSeekComplete.listen(
        (_) => log('player_seek_complete'),
        onError: onError,
      ),
    ]);
  }

  Future<void> _logPosition(AudioPlayer player, int cue) async {
    try {
      final position = await player.getCurrentPosition();
      if (_cue == cue && player.state == PlayerState.playing) {
        log('player_position', 'position_ms=${position?.inMilliseconds}');
      }
    } catch (error) {
      if (_cue == cue) log('position_error', error.runtimeType.toString());
    }
  }

  void beginCue() {
    _cue++;
    _playingAt = null;
    _requestedAt = null;
  }

  void logCueRequest(Duration onset) {
    _requestedAt = onset;
    log('play_requested', 'onset_us=${onset.inMicroseconds}');
  }

  void log(String event, [String detail = '']) {
    if (!_enabled || !enabled) return;
    debugPrint(
      'recording_audio run=${identityHashCode(this)} cue=$_cue '
      'session_us=${_sessionClock.elapsedMicroseconds} '
      'capture_us=${captureClock?.elapsedMicroseconds} '
      'event=$event $detail',
    );
  }

  Future<void> close() async {
    _positionCheck?.cancel();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }
}
