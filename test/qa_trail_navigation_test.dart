import 'package:heart_feedback/protocols/protocol_flow_screen.dart';
import 'package:heart_feedback/protocols/control_protocol_flow_screen.dart';
import 'package:heart_feedback/protocols/protocol_models.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heart_feedback/game/forest_trail_screen.dart';
import 'package:heart_feedback/game/trail_unlock_store.dart';
import 'package:heart_feedback/shell/qa_skip.dart';
import 'prep_design_test.dart' show host;

void main() {
  test('QA retains normal cooldown until explicitly bypassed', () {
    final store = TrailUnlockStore.instance;
    final completedAt = {1: DateTime.now().toUtc()};
    expect(
        store.isStepUnlocked(2,
            completedAt: completedAt, completedTrailSteps: 1, qaBypass: false),
        isFalse);
    expect(
        store.isStepUnlocked(2,
            completedAt: completedAt, completedTrailSteps: 1, qaBypass: true),
        isTrue);
    expect(
        store.isStepUnlocked(3,
            completedAt: completedAt, completedTrailSteps: 1, qaBypass: false),
        isFalse);
    expect(qaSkipEnabled, isFalse);
    expect(qaTrailNavigationEnabled, isTrue);
  });

  testWidgets('locked node responds only to double tap without QA chrome',
      (tester) async {
    final opened = <int>[];
    await tester.pumpWidget(host(Scaffold(
        body: TrailMap(
      currentSession: 1,
      totalSessions: 2,
      sessionScores: const {},
      lockedSteps: const {2},
      onQaEnterStep: opened.add,
    ))));
    await tester.pump();
    final node = find.byKey(const ValueKey('trail-node-2'));
    await tester.tap(node);
    await tester.pump(const Duration(milliseconds: 350));
    expect(opened, isEmpty);
    await tester.tap(node);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(node);
    await tester.pump();
    expect(opened, [2]);
    expect(find.byType(Tooltip), findsNothing);
    expect(find.textContaining('QA'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('double tap unlocks current step in place and reveals Start',
      (tester) async {
    final completedAt =
        jsonEncode({'1': DateTime.now().toUtc().toIso8601String()});
    final progress = {
      'participant_code': 'DEMO',
      'trial_id': 1,
      'status': 'training',
      'current_session': 1,
      'trail_step': 2,
      'has_pre_assessment': true,
      'has_post_assessment': false,
      'completed_session_numbers': <int>[],
      'training_mode': 'ppg',
    };
    SharedPreferences.setMockInitialValues({
      'experiment_progress_v1': jsonEncode(progress),
      'trail_step_completed_at_v1': completedAt,
      'trail_coach_done_v1': true,
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(host(const ForestTrailHome()));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      var map = tester.widget<TrailMap>(find.byType(TrailMap));
      expect(map.lockedSteps, contains(2));
      expect(map.ctaStep, isNull);
      final node = find.byKey(map.nodeKeys[2]!);
      await tester.tap(node);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(node);
      await tester.pump(const Duration(milliseconds: 350));
      map = tester.widget<TrailMap>(find.byType(TrailMap));
      expect(map.lockedSteps, isNot(contains(2)));
      expect(map.lockedSteps, contains(3));
      expect(map.ctaStep, 2);
      expect(find.textContaining('QA'), findsNothing);
      // Jump ahead without finishing either the current or intervening steps.
      final futureNode = find.byKey(const ValueKey('trail-node-5'));
      await tester.ensureVisible(futureNode);
      await tester.pump();
      await tester.tap(futureNode);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(futureNode);
      await tester.pump(const Duration(milliseconds: 350));
      map = tester.widget<TrailMap>(find.byType(TrailMap));
      expect(map.activeStep, 5);
      expect(map.ctaStep, 5);
      expect(map.currentSession, 1);
      expect(map.lockedSteps, isNot(contains(5)));
      expect(map.lockedSteps, containsAll([2, 3, 4, 6]));
      map.onCtaPressed!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final session =
          tester.widget<ProtocolFlowScreen>(find.byType(ProtocolFlowScreen));
      expect(session.sessionNumber, 4);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('trail_step_completed_at_v1'), completedAt);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient(
            (request) async => http.Response(jsonEncode(progress), 200)));
  });

  testWidgets('admin selects any step after completion and uses the override',
      (tester) async {
    final progress = {
      'participant_code': 'DEMO',
      'trial_id': 1,
      'status': 'completed',
      'current_session': 8,
      'trail_step': 10,
      'has_pre_assessment': true,
      'has_post_assessment': true,
      'completed_session_numbers': [1, 2, 3, 4, 5, 6, 7, 8],
      'training_mode': 'ppg',
    };
    SharedPreferences.setMockInitialValues({
      'experiment_progress_v1': jsonEncode(progress),
    });
    final sessionWrites = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(host(
          const ForestTrailHome(researchAdminTrainingMode: 'audio')));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      var map = tester.widget<TrailMap>(find.byType(TrailMap));
      expect(map.lockedSteps, isEmpty);
      final node = find.byKey(const ValueKey('trail-node-5'));
      await tester.ensureVisible(node);
      await tester.pump();
      await tester.tap(node);
      await tester.pump(const Duration(milliseconds: 350));
      map = tester.widget<TrailMap>(find.byType(TrailMap));
      expect(map.ctaStep, 5);
      map.onCtaPressed!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final session = tester.widget<ControlProtocolFlowScreen>(
          find.byType(ControlProtocolFlowScreen));
      expect(session.sessionNumber, 4);
      Navigator.of(tester.element(find.byType(ControlProtocolFlowScreen))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(sessionWrites, isEmpty);

      tester.widget<TrailMap>(find.byType(TrailMap)).onCtaPressed!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      Navigator.of(tester.element(find.byType(ControlProtocolFlowScreen)))
          .pop(const ProtocolSessionResult(score: 75));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(sessionWrites.single['session_number'], 4);
      expect(sessionWrites.single['score'], 75);
      await tester.pumpWidget(const SizedBox());
    }, () => MockClient((request) async {
      if (request.url.path == '/data/sessions') {
        sessionWrites.add(jsonDecode(request.body) as Map<String, dynamic>);
      }
      return http.Response(jsonEncode(progress), 200);
    }));
  });

}
