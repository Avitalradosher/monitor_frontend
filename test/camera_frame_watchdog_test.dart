import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:heart_feedback/recording/camera_frame_watchdog.dart';

void main() {
  late CameraFrameWatchdog watchdog;

  setUp(() => watchdog = CameraFrameWatchdog());
  tearDown(() => watchdog.stop());

  test('reports two consecutive analysis failures once per attempt', () {
    var reports = 0;
    watchdog.start(() => reports++);

    watchdog.analysisFinished(succeeded: false);
    watchdog.analysisFinished(succeeded: true);
    watchdog.analysisFinished(succeeded: false);
    expect(reports, 0);

    watchdog.analysisFinished(succeeded: false);
    watchdog.analysisFinished(succeeded: false);
    expect(reports, 1);

    watchdog.start(() => reports++);
    watchdog.analysisFinished(succeeded: false);
    expect(reports, 1);
  });

  test('reports when the stream delivers no frames', () async {
    final reported = Completer<void>();
    watchdog.start(reported.complete);
    await reported.future.timeout(const Duration(seconds: 6));
  });
}
