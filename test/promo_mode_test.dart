import 'package:heart_feedback/prep/prep_icon_bar.dart';
import 'package:heart_feedback/game/score_reveal_screen.dart';
import 'package:heart_feedback/promo/promo_monitor_screen.dart';
import 'package:heart_feedback/protocols/protocol_round_footer.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:heart_feedback/calibration/pulse_reading_tutorial_screen.dart';
import 'package:heart_feedback/promo/promo_config.dart';
import 'package:heart_feedback/promo/signal_playback.dart';
import 'package:heart_feedback/recording/recording_screens.dart';
import 'package:heart_feedback/shell/app_colors.dart';
import 'prep_design_test.dart' show host;

Map<String, dynamic> sample(String quality) => {
      'clean_signal': List.generate(331, (i) => math.sin(i / 5)),
      'real_peaks': [0.5, 1.5, 2.5],
      'fps': 30,
      'duration': 10,
      'quality_label': quality,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/camera'),
        (_) async => throw PlatformException(code: 'CameraAccessDenied'));
    messenger.setMockMessageHandler(
        'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
        (_) async => const StandardMessageCodec().encodeMessage([null]));
    for (final name in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events'
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(name), (_) async => null);
    }
    messenger.setMockMethodCallHandler(
        const MethodChannel('xyz.luan/audioplayers'), (call) async {
      if (call.method == 'create') {
        final id = (call.arguments as Map)['playerId'];
        messenger.setMockMethodCallHandler(
            MethodChannel('xyz.luan/audioplayers/events/$id'),
            (_) async => null);
      }
      return null;
    });
  });
  testWidgets('promo menu previews a chosen score and returns to menu',
      (tester) async {
    await tester.pumpWidget(host(Scaffold(
      bottomNavigationBar: PrepIconBar(
        onProfile: () {},
        onCamera: () {},
        onQuality: () {},
        onTiming: () {},
      ),
    )));
    final button = find.byTooltip('Score preview');
    if (!promoMode) {
      expect(button, findsNothing);
      return;
    }
    await tester.tap(button);
    await tester.pumpAndSettle();
    tester.widget<Slider>(find.byType(Slider)).onChanged!(97);
    await tester.pump();
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<ScoreRevealScreen>(find.byType(ScoreRevealScreen))
            .roundScore,
        97);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(ScoreRevealScreen), findsNothing);
    expect(button, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('accent and recording mode configuration', () {
    expect(AppColors.accent, const Color(0xFF55C5CC));
    expect(const LearnPracticeRecordingScreen().maxSessionSecondsOverride,
        promoMode ? 13 : null);
  });
  test('playback retains full signal and aligns peaks with entry edge', () {
    final signal = ReplaySignal.fromData(sample('bad'));
    expect(signal.samples.length, 331);
    expect(signal.duration, 11);
    final painter =
        ScrollingSignalPainter(signal: signal, time: 1.5, windowSeconds: 5);
    expect(painter.xForTime(1.5, 300), 300);
    expect(painter.xForTime(0, 300), 210);
  });
  testWidgets('third good recording shows full result before completion',
      (tester) async {
    await tester.pumpWidget(host(const PulseReadingTutorialScreen(
        mode: PulseReadingTutorialMode.practice)));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byType(ProtocolPrimaryButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      final recording = find.byType(LearnPracticeRecordingScreen);
      Navigator.of(tester.element(recording)).pop(sample('good'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
    }
    if (promoMode) {
      expect(find.byType(SignalPlayback), findsOneWidget);
      expect(find.byIcon(Icons.fingerprint), findsNWidgets(3));
      expect(
          tester.widget<Icon>(find.byIcon(Icons.fingerprint).first).size, 48);
      await tester.tap(find.text('Continue'));
      await tester.pump();
    }
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('bad reading retains scrolling signal and retry details',
      (tester) async {
    await tester.pumpWidget(host(const PulseReadingTutorialScreen(
        mode: PulseReadingTutorialMode.practice)));
    await tester.tap(find.byType(ProtocolPrimaryButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    Navigator.of(tester.element(find.byType(LearnPracticeRecordingScreen)))
        .pop(sample('bad'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
        find.byType(SignalPlayback), promoMode ? findsOneWidget : findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('monitor restart waits for complete playback', (tester) async {
    await tester.pumpWidget(host(
        SignalPlayback(signal: ReplaySignal([0, 1, 0], [], 1), monitor: true)));
    expect(find.byType(FilledButton), findsNothing);
    await tester.pump(const Duration(seconds: 9));
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull);
    await tester.tap(find.text('Restart'));
    await tester.pump();
    expect(find.byType(FilledButton), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'promo entry records twenty net seconds then replays without assessment',
      (tester) async {
    await tester.pumpWidget(host(const PromoMonitorScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final recording = tester
        .widget<ProtocolRecordingScreen>(find.byType(ProtocolRecordingScreen));
    expect(recording.maxSessionSecondsOverride, 23);
    expect(recording.countingBeeps, isFalse);
    Navigator.of(tester.element(find.byType(ProtocolRecordingScreen)))
        .pop(sample('good'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<SignalPlayback>(find.byType(SignalPlayback)).monitor,
        isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('experiment_progress_v1'), isNull);
    expect(prefs.getString('trail_step_completed_at_v1'), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
