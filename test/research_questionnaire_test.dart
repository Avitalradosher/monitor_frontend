import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heart_feedback/experiment/assessment_screen.dart';
import 'package:heart_feedback/experiment/experiment_store.dart';
import 'package:heart_feedback/game/forest_trail_screen.dart';
import 'package:heart_feedback/prep/appreciation_questionnaire_screen.dart';
import 'package:heart_feedback/prep/questionnaire_body_map.dart';
import 'package:heart_feedback/shell/research_admin_mode.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prep_design_test.dart' show host;

Map<String, dynamic> progress({bool pending = false}) => {
      'participant_code': 'P001',
      'trial_id': 9,
      'status': pending ? 'post_assessment' : 'pre_assessment',
      'current_session': pending ? 8 : 0,
      'trail_step': pending ? 10 : 1,
      'has_pre_assessment': pending,
      'has_post_assessment': pending,
      'needs_after_questionnaire': pending,
      'completed_session_numbers': pending ? [1, 2, 3, 4, 5, 6, 7, 8] : [],
      'training_mode': 'ppg',
    };

Map<String, dynamic> response(
    int section, Map<String, dynamic> answers, bool submitted) {
  return {
    'version': 1,
    'available': true,
    'submitted': submitted,
    'participant_code': 'P001',
    'recorded_at': '2026-12-01T00:00:00Z',
    'section_index': section,
    'answers': answers,
    'sections': [
      for (var i = 1; i <= 2; i++)
        {
          'id': 'test$i',
          'title': 'שאלון $i',
          'title_en': 'Questionnaire $i',
          'instructions': <String>[],
          'instructions_en': <String>[],
          'fields': [
            {
              'key': 'test$i',
              'type': 'scale',
              'label': 'שאלה $i',
              'label_en': 'Question $i',
              'min': 0,
              'max': 1,
            },
          ],
        },
    ],
  };
}

void main() {
  testWidgets('English draft preserves a zero, resumes, and submits',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'experiment_progress_v1': jsonEncode(progress()),
    });
    await ExperimentStore.instance.loadCached();
    var draft = response(0, {}, false);
    var writes = 0;
    var failNextSave = true;
    await http.runWithClient(() async {
      await tester.pumpWidget(host(Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const AppreciationQuestionnaireScreen(phase: 'before'),
              ),
            ),
            child: const Text('Open questionnaire'),
          ),
        ),
      )));
      Future<void> open() async {
        await tester.tap(find.text('Open questionnaire'));
        await tester.pumpAndSettle();
      }

      await open();
      expect(find.text('Part 1 of 2'), findsOneWidget,
          reason: tester
              .widgetList<Text>(find.byType(Text))
              .map((t) => t.data)
              .join(' | '));
      expect(find.text('Question 1'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(writes, 0);
      final zero = find.widgetWithText(ChoiceChip, '0');
      await tester.tap(zero);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(
          find.text('Could not save your answers. Try again.'), findsOneWidget);
      expect(tester.widget<ChoiceChip>(zero).selected, isTrue);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Part 2 of 2'), findsOneWidget);
      expect((draft['answers'] as Map)['test1'], 0);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await open();
      expect(find.text('Part 2 of 2'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, '1'));
      await tester.tap(find.text('Submit questionnaires'));
      await tester.pumpAndSettle();
      expect(find.text('Open questionnaire'), findsOneWidget);
      expect(ExperimentStore.instance.progress!.hasBeforeQuestionnaire, isTrue);
      expect(draft['answers'], {'test1': 0, 'test2': 1});
      expect(writes, 3);
    },
        () => MockClient((request) async {
              expect(request.url.path, '/data/research-questionnaires');
              if (request.method == 'PUT') {
                writes++;
                if (failNextSave) {
                  failNextSave = false;
                  return http.Response('', 503);
                }
                final body = jsonDecode(request.body) as Map<String, dynamic>;
                draft = response(
                  body['section_index'] as int,
                  body['answers'] as Map<String, dynamic>,
                  body['submit'] == true,
                );
              }
              return http.Response(jsonEncode(draft), 200,
                  headers: {'content-type': 'application/json; charset=utf-8'});
            }));
  });

  testWidgets('final questionnaire is separate and saves partial progress on exit',
      (tester) async {
    final pending = progress(pending: true);
    SharedPreferences.setMockInitialValues({
      'experiment_progress_v1': jsonEncode(pending),
      'trail_coach_done_v1': true,
    });
    var draft = response(0, {}, false);
    await http.runWithClient(() async {
      await tester.pumpWidget(host(const ForestTrailHome()));
      await tester.pumpAndSettle();
      expect(find.byType(TrailMap), findsNothing);
      expect(find.text('Final questionnaire still to complete'), findsOneWidget);
      await tester.tap(find.text('Start the final questionnaire'));
      await tester.pumpAndSettle();
      expect(find.byType(AssessmentScreen), findsNothing);
      expect(find.text('Part 1 of 2'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, '0'));
      await tester.pump();
      await tester.tap(find.text('Save and exit'));
      await tester.pumpAndSettle();
      expect(draft['answers'], {'test1': 0});
      expect(find.text('Final questionnaire in progress'), findsOneWidget);
      expect(draft['section_index'], 0);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(host(const ForestTrailHome()));
      await tester.pumpAndSettle();
      expect(find.byType(TrailMap), findsNothing);
      expect(find.text('Final questionnaire in progress'), findsOneWidget);
      await tester.tap(find.text('Continue to the final questionnaires'));
      await tester.pumpAndSettle();
      expect(find.text('Part 1 of 2'), findsOneWidget);
      expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '0'))
          .selected, isTrue);
      expect(find.byType(AssessmentScreen), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              if (request.url.path == '/data/research-questionnaires') {
                if (request.method == 'PUT') {
                  final body = jsonDecode(request.body) as Map<String, dynamic>;
                  expect(body['phase'], 'after');
                  expect(body['submit'], isFalse);
                  draft = response(
                    body['section_index'] as int,
                    body['answers'] as Map<String, dynamic>,
                    false,
                  );
                } else {
                  expect(request.url.queryParameters['phase'], 'after');
                }
                return http.Response(jsonEncode(draft), 200,
                    headers: {'content-type': 'application/json; charset=utf-8'});
              }
              return http.Response(jsonEncode(pending), 200);
            }));
  });

  testWidgets('Hebrew questionnaire content uses RTL', (tester) async {
    SharedPreferences.setMockInitialValues({
      'experiment_progress_v1': jsonEncode(progress()),
    });
    await ExperimentStore.instance.loadCached();
    await http.runWithClient(() async {
      await tester.pumpWidget(host(
        const AppreciationQuestionnaireScreen(phase: 'before'),
        language: 'he',
      ));
      await tester.pumpAndSettle();
      expect(find.text('חלק 1 מתוך 2'), findsOneWidget);
      final question = tester.element(find.text('שאלה 1'));
      expect(Directionality.of(question), TextDirection.rtl);
    },
        () => MockClient((_) async => http.Response(
              jsonEncode(response(0, {}, false)),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            )));
  });

  testWidgets('research administrator can preview sections without saving',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'experiment_progress_v1': jsonEncode(progress()),
      'research_admin_training_mode': 'ppg',
    });
    final admin = ResearchAdminMode.instance;
    await admin.load();
    addTearDown(admin.exit);
    await ExperimentStore.instance.loadCached();
    final requests = <String>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(host(Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            child: const Text('Open preview'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const AppreciationQuestionnaireScreen(phase: 'before'),
              ),
            ),
          ),
        ),
      )));
      await tester.tap(find.text('Open preview'));
      await tester.pumpAndSettle();
      expect(find.text('Part 1 of 2'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Part 2 of 2'), findsOneWidget);
      expect(find.text('Submit questionnaires'), findsNothing);
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();
      expect(find.text('Open preview'), findsOneWidget);
      expect(requests, ['GET']);
      expect(
          ExperimentStore.instance.progress!.hasBeforeQuestionnaire, isFalse);
    },
        () => MockClient((request) async {
              requests.add(request.method);
              expect(request.url.queryParameters['preview'], 'true');
              return http.Response(
                jsonEncode(response(0, {}, false)),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }));
  });

  testWidgets('body map saves multiple areas and one most painful point',
      (tester) async {
    Map<String, dynamic>? marks;
    await tester.pumpWidget(host(Scaffold(
      body: StatefulBuilder(
        builder: (context, setState) => QuestionnaireBodyMap(
          value: marks,
          enabled: true,
          onChanged: (value) => setState(() => marks = value),
        ),
      ),
    )));
    final image = find.byType(Image);
    final size = tester.getSize(image);
    final origin = tester.getTopLeft(image);
    final first = origin + Offset(size.width * .26, size.height * .46);
    final second = origin + Offset(size.width * .70, size.height * .56);
    await tester.tapAt(first);
    await tester.pump();
    await tester.tapAt(second);
    await tester.pump();
    expect(marks!['areas'], hasLength(2));
    await tester.tap(find.text('Mark the most painful area'));
    await tester.pump();
    final shiftedOrigin = tester.getTopLeft(image);
    await tester
        .tapAt(shiftedOrigin + Offset(size.width * .26, size.height * .46));
    await tester.pump();
    expect(marks!['worst'], (marks!['areas'] as List).first);
    await tester.tap(find.text('Clear marks'));
    await tester.pump();
    expect(marks, isNull);
  });
}
