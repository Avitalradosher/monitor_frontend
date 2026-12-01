import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heart_feedback/calibration/pulse_guide_step_image.dart';
import 'package:heart_feedback/experiment/experiment_store.dart';
import 'package:heart_feedback/shell/profile_screen.dart';
import 'package:heart_feedback/shell/research_admin_mode.dart';
import 'package:heart_feedback/shell/selection_screen.dart';
import 'package:heart_feedback/game/forest_trail_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prep_design_test.dart' show host;

Map<String, dynamic> progress(String mode) => {
      'participant_code': 'P001',
      'trial_id': 9,
      'status': 'training',
      'current_session': 2,
      'trail_step': 4,
      'has_pre_assessment': true,
      'has_post_assessment': false,
      'completed_session_numbers': [1, 2],
      'training_mode': mode,
    };

void main() {
  test('first profile save bootstraps and keeps the server group', () async {
    SharedPreferences.setMockInitialValues({});
    final paths = <String>[];
    await http.runWithClient(() async {
      final saved = await ExperimentStore.instance.updateParticipantProfile(
          firstName: 'QA',
          lastName: 'Tester',
          phone: '0500000000');
      expect(saved, isTrue);
      expect(paths.indexOf('/data/bootstrap'),
          lessThan(paths.indexOf('/data/participants/me')));
      expect(ExperimentStore.instance.progress!.trainingMode, 'audio');
      final prefs = await SharedPreferences.getInstance();
      expect(
          jsonDecode(
              prefs.getString('experiment_progress_v1')!)['training_mode'],
          'audio');
    },
        () => MockClient((request) async {
              paths.add(request.url.path);
              if (request.url.path == '/') return http.Response('OK', 200);
              if (request.method == 'PATCH') {
                expect(jsonDecode(request.body), isNot(contains('training_mode')));
                return http.Response(jsonEncode(progress('audio')), 200);
              }
              return http.Response(jsonEncode(progress('audio')), 200);
            }));
  });

  testWidgets('profile admin activation persists only after server approval',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'experiment_progress_v1': jsonEncode(progress('audio')),
    });
    final admin = ResearchAdminMode.instance;
    await admin.load();
    await ExperimentStore.instance.loadCached();
    var responseCode = 401;
    await http.runWithClient(() async {
      await tester.pumpWidget(host(const ProfileScreen()));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('research-admin-group')), findsNothing);

      Future<void> submit() async {
        final entry = find.text('Research administrator only');
        await tester.scrollUntilVisible(entry, 250,
            scrollable: find.byType(Scrollable).first);
        await tester.tap(entry);
        await tester.pumpAndSettle();
        final input = find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField));
        expect(tester.widget<TextField>(input).obscureText, isTrue);
        await tester.enterText(input, 'test-password');
        await tester.tap(find.text('Activate'));
        await tester.pumpAndSettle();
      }

      await submit();
      expect(admin.isActive, isFalse);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      responseCode = 503;
      await submit();
      expect(admin.isActive, isFalse);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      responseCode = 200;
      await submit();
      expect(admin.trainingMode, 'audio');
      final toggle = find.byKey(const ValueKey('research-admin-group'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await admin.load();
      expect(admin.trainingMode, 'ppg');
      expect(ExperimentStore.instance.progress!.trainingMode, 'audio');
      final exit = find.text('Exit administrator mode');
      await tester.ensureVisible(exit);
      await tester.tap(exit);
      await tester.pumpAndSettle();
      await admin.load();
      expect(admin.isActive, isFalse);
    }, () => MockClient((request) async {
      expect(request.url.path, '/data/research-admin/activate');
      expect(jsonDecode(request.body)['password'], 'test-password');
      return http.Response(jsonEncode({'is_research_admin': true}), responseCode);
    }));
  });

  testWidgets('admin can leave preparation unfinished and return to it',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final admin = ResearchAdminMode.instance;
    await admin.load();
    final serverProgress = jsonEncode(progress('ppg'));
    await http.runWithClient(() async {
      await tester.pumpWidget(host(const SelectionScreen()));
      await tester.pumpAndSettle();
      final start = find.byType(ElevatedButton);
      expect(tester.widget<ElevatedButton>(start).onPressed, isNull);

      await admin.setTrainingMode('ppg');
      await tester.pumpWidget(host(const SelectionScreen(key: ValueKey('admin'))));
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(start).onPressed, isNotNull);
      await tester.tap(start);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ForestTrailHome), findsOneWidget);
      await tester.tap(find.text('Back to preparation'));
      await tester.pump();
      expect(find.byType(ForestTrailHome), findsNothing);
      await admin.exit();
    }, () => MockClient((request) async => http.Response(serverProgress, 200)));
  });

  for (final language in ['en', 'he']) {
    testWidgets('$language image overview is a square with a Done action',
        (tester) async {
      var finished = false;
      await tester.pumpWidget(host(
          Scaffold(
              body: PulseGuideInstructionsPager(
            finale: PulseGuideInstructionsFinale.comics,
            onFinished: () => finished = true,
          )),
          language: language));
      for (var i = 0; i < 4; i++) {
        await tester.drag(
            find.byType(PageView), Offset(language == 'he' ? 700 : -700, 0));
        await tester.pumpAndSettle();
      }
      final grid = find.byType(GridView);
      expect(grid, findsOneWidget);
      final images = find.descendant(of: grid, matching: find.byType(Image));
      expect(images, findsNWidgets(4));
      expect(tester.getTopLeft(images.at(0)).dy,
          tester.getTopLeft(images.at(1)).dy);
      expect(tester.getTopLeft(images.at(2)).dy,
          tester.getTopLeft(images.at(3)).dy);
      expect(tester.getTopLeft(images.at(0)).dy,
          lessThan(tester.getTopLeft(images.at(2)).dy));
      final size = tester.getSize(grid);
      expect(size.width, closeTo(size.height, 1));
      expect(find.text(language == 'he' ? 'סיום' : 'Done'), findsOneWidget);
      await tester.tap(find.byType(ElevatedButton));
      expect(finished, isTrue);
    });
  }
}
