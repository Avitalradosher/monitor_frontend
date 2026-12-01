import 'package:flutter/material.dart';
import 'package:heart_feedback/l10n/l10n.dart';
import 'package:heart_feedback/recording/recording_screens.dart';
import 'promo_config.dart';
import 'signal_playback.dart';

/// Presentation capture and replay only; never saves an assessment result.
class PromoMonitorScreen extends StatefulWidget {
  const PromoMonitorScreen({super.key});
  @override
  State<PromoMonitorScreen> createState() => _PromoMonitorScreenState();
}

class _PromoMonitorScreenState extends State<PromoMonitorScreen> {
  ReplaySignal? _signal;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _record());
  }

  Future<void> _record() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
        MaterialPageRoute(
            builder: (_) => const ProtocolRecordingScreen(
                maxSessionSeconds: promoMonitorNetSeconds + 3,
                recordingNumber: 1,
                totalRounds: 1,
                countingBeeps: false)));
    if (!mounted) return;
    if (result == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _signal = ReplaySignal.fromData(result));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(),
        body: Center(
            child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _signal == null
              ? const CircularProgressIndicator()
              : _signal!.samples.length < 2
                  ? FilledButton(
                      onPressed: _record, child: Text(context.l10n.tryAgain))
                  : SignalPlayback(signal: _signal!, monitor: true),
        )),
      );
}
