import 'dart:async';

/// Watches frame delivery and analysis during an active finger-detection attempt.
class CameraFrameWatchdog {
  static const _noFrameTimeout = Duration(seconds: 4);
  static const _failureLimit = 2;

  final _sinceFrame = Stopwatch();
  Timer? _timer;
  void Function()? _onFailure;
  int _consecutiveFailures = 0;

  void start(void Function() onFailure) {
    stop();
    _onFailure = onFailure;
    _sinceFrame.start();
    _timer = Timer(_noFrameTimeout, _checkFrameDelivery);
  }

  void frameReceived() {
    if (_onFailure != null) _sinceFrame.reset();
  }

  void analysisFinished({required bool succeeded}) {
    if (_onFailure == null) return;
    if (succeeded) {
      _consecutiveFailures = 0;
    } else if (++_consecutiveFailures >= _failureLimit) {
      _reportFailure();
    }
  }

  void _checkFrameDelivery() {
    final remaining = _noFrameTimeout - _sinceFrame.elapsed;
    if (remaining <= Duration.zero) {
      _reportFailure();
    } else {
      _timer = Timer(remaining, _checkFrameDelivery);
    }
  }

  void _reportFailure() {
    final onFailure = _onFailure;
    stop();
    onFailure?.call();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _sinceFrame
      ..stop()
      ..reset();
    _onFailure = null;
    _consecutiveFailures = 0;
  }
}
