import 'dart:async';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:heart_feedback/shell/app_colors.dart';

/// Full signal replay. Peaks use seconds relative to the trimmed signal origin.
class ReplaySignal {
  final List<double> samples;
  final List<double> peaks;
  final double duration;
  ReplaySignal(this.samples, this.peaks, this.duration);

  factory ReplaySignal.fromData(Map<String, dynamic> data) {
    final samples = (data['clean_signal'] as List? ?? [])
        .map((v) => (v as num).toDouble())
        .toList();
    final fps = (data['fps'] as num?)?.toDouble();
    final start = (data['signal_start_sec'] as num?)?.toDouble();
    final end = (data['signal_end_sec'] as num?)?.toDouble();
    final fallback = start != null && end != null
        ? end - start
        : (data['duration'] as num?)?.toDouble() ?? 1;
    final duration =
        fps != null && fps.isFinite && fps > 0 && samples.length > 1
            ? (samples.length - 1) / fps
            : fallback;
    final span = duration.isFinite && duration > 0 ? duration : 1.0;
    final peaks = (data['real_peaks'] as List? ?? [])
        .map((v) => (v as num).toDouble())
        .where((v) => v.isFinite && v >= 0 && v <= span)
        .toList()
      ..sort();
    return ReplaySignal(samples, peaks, span);
  }
}

class SignalPlayback extends StatefulWidget {
  final ReplaySignal signal;
  final bool monitor;
  const SignalPlayback({super.key, required this.signal, this.monitor = false});
  @override
  State<SignalPlayback> createState() => _SignalPlaybackState();
}

class _SignalPlaybackState extends State<SignalPlayback>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const windowSeconds = 5.0;
  static const speed = 0.75;
  late final AnimationController _clock;
  AudioPlayer? _audio;
  int _nextPeak = 0;
  bool _resume = false;
  double get _time => _clock.value * (widget.signal.duration + windowSeconds);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.monitor) _audio = AudioPlayer();
    _clock = AnimationController(
        vsync: this,
        duration: Duration(
            milliseconds:
                ((widget.signal.duration + windowSeconds) / speed * 1000)
                    .round()))
      ..addListener(_tick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && !widget.monitor) {
          _nextPeak = 0;
          _clock.forward(from: 0);
        }
      })
      ..forward();
  }

  void _tick() {
    // A peak sounds exactly when it enters at the right-hand edge.
    while (_nextPeak < widget.signal.peaks.length &&
        widget.signal.peaks[_nextPeak] <= _time) {
      if (_audio != null) {
        unawaited(_audio!
            .play(AssetSource('beep.wav'), volume: 0.75)
            .catchError((Object _) {}));
      }
      _nextPeak++;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_resume) _clock.forward();
      _resume = false;
    } else {
      _resume = _resume || _clock.isAnimating;
      _clock.stop();
      _audio?.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.dispose();
    _audio?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _clock,
        builder: (context, _) =>
            Column(mainAxisSize: MainAxisSize.min, children: [
          if (widget.monitor) ...[
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 800),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: Image.asset(
                'assets/heart${(_time / speed / 1.5).floor() % 6}.png',
                key: ValueKey((_time / speed / 1.5).floor() % 6),
                width: 100,
                height: 100,
              ),
            ),
            const SizedBox(height: 52),
          ],
          SizedBox(
              height: widget.monitor ? 190 : 140,
              width: double.infinity,
              child: CustomPaint(
                  painter: ScrollingSignalPainter(
                      signal: widget.signal,
                      time: _time,
                      windowSeconds: windowSeconds))),
          if (widget.monitor) ...[
            const SizedBox(height: 32),
            SizedBox(
                height: 48,
                child: _clock.isCompleted
                    ? FilledButton(
                        onPressed: _clock.isCompleted
                            ? () {
                                _nextPeak = 0;
                                _clock.forward(from: 0);
                              }
                            : null,
                        child: Text(
                            Localizations.localeOf(context).languageCode == 'he'
                                ? 'הפעלה מחדש'
                                : 'Restart'))
                    : null),
          ],
        ]),
      );
}

class ScrollingSignalPainter extends CustomPainter {
  final ReplaySignal signal;
  final double time;
  final double windowSeconds;
  ScrollingSignalPainter(
      {required this.signal, required this.time, required this.windowSeconds});
  double xForTime(double seconds, double width) =>
      (seconds - time + windowSeconds) / windowSeconds * width;
  @override
  void paint(Canvas canvas, Size size) {
    if (signal.samples.length < 2) return;
    final finite = signal.samples.where((v) => v.isFinite);
    if (finite.isEmpty) return;
    final low = finite.reduce(math.min), high = finite.reduce(math.max);
    final range = math.max(high - low, 1e-6);
    final path = Path();
    bool connected = false;
    for (var i = 0; i < signal.samples.length; i++) {
      final value = signal.samples[i];
      if (!value.isFinite) {
        connected = false;
        continue;
      }
      final x = xForTime(
          i * signal.duration / (signal.samples.length - 1), size.width);
      final y = size.height * (0.94 - 0.88 * (value - low) / range);
      if (!connected) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      connected = true;
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ScrollingSignalPainter old) =>
      old.time != time ||
      old.signal != signal ||
      old.windowSeconds != windowSeconds;
}
