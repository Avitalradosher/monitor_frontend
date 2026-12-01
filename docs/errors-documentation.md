# Errors Documentation

## 2026-09-20 — First practice blocked before recording (promo mode)

One reported incident: the first practice kept asking to lift/reposition the
finger and would not start recording, while other sessions worked. It worked
again after retrying and could not be reproduced afterward. Cause unconfirmed;
no detection behavior was changed. Temporary diagnostics were removed.

### Restore diagnostics if needed

These are code snippets, not saved runtime logs. Add them temporarily to
`lib/recording/heartbeat_recording_screen.dart`.

Add the import and these members to `_HeartbeatRecordingScreenState`:

```dart
// With the imports:
import 'package:flutter/foundation.dart' show kDebugMode;

// Inside the State class:
static const bool _cameraDiagnostics =
    bool.fromEnvironment('PPG_DIAGNOSTICS', defaultValue: false);
int _debugMetricsCounter = 0;

void _traceCamera(String message) {
  if (!kDebugMode && !_cameraDiagnostics) return;
  debugPrint(
    'PPG[${identityHashCode(this)} ${widget.sessionTitle ?? widget.flow.name} '
    'round=${widget.protocolRecordingNumber ?? 0} gen=$_cameraGeneration] '
    '$message',
  );
}
```

Restore these calls in their indicated methods:

```dart
// initState, after super.initState():
_traceCamera('screen opened');

// didChangeAppLifecycleState, at entry:
_traceCamera('lifecycle=$state');

// _initCameraAtIndex, after declaring description:
_traceCamera('opening camera=${description.name} lens=${description.lensType}');

// _runFingerWaitPhase, before clearing _isPreparingBaseline:
_traceCamera(
  'Start: baselineReady=${_fingerDetector.isPreStartBaselineReady} '
  'streamActive=$_imageStreamActive preparing=$_isPreparingBaseline',
);

// dispose, at entry (marks cleanup beginning, not native disposal completion):
_traceCamera('screen disposed');
```

In `_onCameraImage`, before `metricsFromCameraImageAsync(image)`, capture:

```dart
final planeCount = image.planes.length;
final formatGroup = image.format.group;
```

Inside its callback, immediately after `feedPreStartBaseline(metrics)`:

```dart
if ((kDebugMode || _cameraDiagnostics) && _debugMetricsCounter++ % 30 == 0) {
  _traceCamera(
    'Pre-start baseline: ready=${_fingerDetector.isPreStartBaselineReady} '
    'Y=${metrics.meanLuminance.toStringAsFixed(1)} '
    'skin=${metrics.skinRatio.toStringAsFixed(2)} '
    'planes=$planeCount fmt=$formatGroup',
  );
}
```

Immediately after `final confirmed = _fingerDetector.process(metrics)`:

```dart
if (kDebugMode || _cameraDiagnostics) {
  _debugMetricsCounter++;
  if (_debugMetricsCounter % 15 == 0) {
    _traceCamera(
      'Finger metrics: phase=${_fingerDetector.phase} '
      'Y=${metrics.meanLuminance.toStringAsFixed(1)} '
      'std=${metrics.luminanceStdDev.toStringAsFixed(1)} '
      'skin=${metrics.skinRatio.toStringAsFixed(2)} '
      'planes=$planeCount fmt=$formatGroup',
    );
  }
}
```

After restoring the snippets, run from the frontend repository and compare the
failing first practice with a working practice in the Flutter terminal:

```sh
flutter run --debug --dart-define=PROMO_MODE=true --dart-define=PPG_DIAGNOSTICS=true
```
