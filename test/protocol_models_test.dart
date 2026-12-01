import 'package:flutter_test/flutter_test.dart';
import 'package:heart_feedback/protocols/protocol_models.dart';
import 'package:heart_feedback/recording/recording_quality.dart';
import 'package:heart_feedback/recording/stage_measurement.dart';

void main() {
  test(
      'recording quality preserves explicit results and prioritizes no reading',
      () {
    expect(parseRecordingQuality(null), RecordingQuality.notReading);
    expect(parseRecordingQuality({'quality_label': 'good'}),
        RecordingQuality.good);
    expect(
        parseRecordingQuality({'quality_label': 'bad'}), RecordingQuality.bad);
    expect(parseRecordingQuality({}), RecordingQuality.unknown);
    expect(parseRecordingQuality({'quality_label': 'other'}),
        RecordingQuality.unknown);
    expect(
      parseRecordingQuality({'not_reading': true, 'quality_label': 'good'}),
      RecordingQuality.notReading,
    );
    expect(isBadProtocolReading({}), isFalse);
  });

  test('ML bad readings trigger rejection and good readings proceed', () {
    expect(isBadProtocolReading({'quality_label': 'bad'}), isTrue);
    expect(isBadProtocolReading({'quality_label': 'good'}), isFalse);
    expect(isBadProtocolReading({'not_reading': true}), isTrue);
  });

  test('temporary BPM is derived from the real peaks', () {
    expect(
        meanHrFromSession({
          'real_peaks': [0.5, 1.25, 2.0]
        }),
        80);
    expect(
        meanHrFromSession({
          'real_peaks': [0.5]
        }),
        isNull);
  });

  test('only accepted signals are included in the completed stage', () {
    final session = {
      'quality_label': 'good',
      'real_peaks': [0.5, 1.25, 2.0],
      'clean_signal': [0.0, 0.3],
      'fps': 30.0,
      'signal_start_sec': 3.0,
      'peak_window_start_sec': 3.2,
      'peak_window_end_sec': 28.2,
      'quality': {'mean_hr_bpm': 91, 'rmssd': 12},
    };
    StageMeasurement? measurement(Map<String, dynamic> data) =>
        StageMeasurement.fromSession(data,
            index: 1, kind: 'count', durationSeconds: 25);
    expect(measurement({...session, 'quality_label': 'bad'}), isNull);
    expect(measurement({...session, 'not_reading': true}), isNull);
    final saved = measurement(session)!.toJson();
    expect(saved, {
      'index': 1,
      'kind': 'count',
      'duration_seconds': 25,
      'fps': 30.0,
      'signal_start_sec': 3.0,
      'quality_label': 'good',
      'signal': [0.0, 0.3],
      'peaks': [0.5, 1.25, 2.0],
      'peak_window_start_sec': 3.2,
      'peak_window_end_sec': 28.2,
    });
    ProtocolRound round(int index, Map<String, dynamic> data) => ProtocolRound(
          roundIndex: index,
          netStableSec: 25,
          sessionData: data,
          guessedBeats: 3,
          confidencePercent: 100,
          sliderBpm: 80,
        );
    final result = protocolSessionResultFromRounds([
      round(0, session),
      round(1, {...session, 'quality_label': 'unknown'}),
    ]);
    expect(result.measurements.single.toJson()['kind'], 'training');
    expect(result.measurements.single.toJson()['index'], 1);
  });

  test('bpm mapping center and extremes', () {
    expect(bpmFromSliderValue(0.5).round(), 90);
    expect(bpmFromSliderValue(0.0).round(), 150);
    expect(bpmFromSliderValue(1.0).round(), 40);
  });

  test('random net stable in range', () {
    for (var i = 0; i < 50; i++) {
      final n = drawRandomNetStableSec();
      expect(n, inInclusiveRange(netStableMinSec, netStableMaxSec));
      expect(videoSecondsForNetStable(n), n + backendTrimSeconds);
    }
  });

  test('slider waypoints map to bpm range', () {
    expect(bpmForWaypoint(0).round(), 150);
    expect(bpmForWaypoint(hrSliderWaypointCount - 1).round(), 40);
    final mid = hrWaypointIndexFromSlider(0.5);
    expect(bpmForWaypoint(mid).round(), 90);
  });
}
