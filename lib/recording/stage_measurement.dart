import 'recording_quality.dart';

/// An accepted recording, ready for persistence with a completed stage.
class StageMeasurement {
  const StageMeasurement._(this._data);

  final Map<String, dynamic> _data;

  Map<String, dynamic> toJson() => _data;

  static StageMeasurement? fromSession(
    Map<String, dynamic> session, {
    required int index,
    required String kind,
    required int durationSeconds,
  }) {
    if (parseRecordingQuality(session) != RecordingQuality.good) return null;
    final signal = session['clean_signal'];
    final peaks = session['real_peaks'];
    final fps = session['fps'];
    final start = session['signal_start_sec'];
    if (signal is! List ||
        signal.isEmpty ||
        peaks is! List ||
        fps is! num ||
        !fps.isFinite ||
        fps <= 0 ||
        start is! num ||
        !start.isFinite ||
        start < 0) {
      return null;
    }
    return StageMeasurement._({
      'index': index,
      'kind': kind,
      'duration_seconds': durationSeconds,
      'fps': fps,
      'signal_start_sec': start,
      'quality_label': 'good',
      'signal': signal,
      'peaks': peaks,
      for (final key in ['peak_window_start_sec', 'peak_window_end_sec'])
        if (session[key] is num) key: session[key],
    });
  }
}
