import 'package:heart_feedback/experiment/assessment_models.dart';
import 'package:heart_feedback/game/session_score.dart';
import 'package:heart_feedback/prep/session_reminder_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('assessment counts in fixed order before six matches', () {
    expect(assessmentCountNetSecs, [25, 35, 45]);
    expect(assessmentCountTrialCount, assessmentCountNetSecs.length);
    expect(assessmentMatchTrialCount, 6);
    expect(assessmentTotalSteps, 9);
  });

  test('assessment reminders use five minutes and training uses two', () {
    expect([
      for (var step = 1; step <= 10; step++) durationMinutesForTrailStep(step)
    ], [
      5,
      2,
      2,
      2,
      2,
      2,
      2,
      2,
      2,
      5
    ]);
  });

  test('match start signs are three higher and three lower', () {
    final signs = buildMatchStartOffsetSigns();
    expect(signs.length, 6);
    expect(signs.where((s) => s == 1).length, 3);
    expect(signs.where((s) => s == -1).length, 3);
  });

  test('matchStartBpm applies ±15 and clamps', () {
    expect(matchStartBpm(72, 1), 87);
    expect(matchStartBpm(72, -1), 57);
    expect(matchStartBpm(40, -1), 40);
    expect(matchStartBpm(150, 1), 150);
  });

  test('heartbeat score averages count scores', () {
    final trials = [
      AssessmentTrialResult(
        netStableSec: 25,
        sessionData: {'peaks_count': 20},
        guessedBeats: 20,
        confidencePercent: 100,
      ),
      AssessmentTrialResult(
        netStableSec: 25,
        sessionData: {'peaks_count': 30},
        guessedBeats: 30,
        confidencePercent: 100,
      ),
    ];
    final expected = ((computeCountScoreOnly(
                  guessedBeats: 20,
                  actualBeats: 20,
                  confidencePercent: 100,
                ) +
                computeCountScoreOnly(
                  guessedBeats: 30,
                  actualBeats: 30,
                  confidencePercent: 100,
                )) /
            2) *
        100;
    expect(heartbeatScoreFromTrials(trials), closeTo(expected, 0.01));
  });

  test('questionnaire score averages match accuracy', () {
    final matches = [
      const AssessmentMatchResult(
        sessionData: {},
        measuredHrBpm: 72,
        startBpm: 57,
        matchedBpm: 72,
      ),
      const AssessmentMatchResult(
        sessionData: {},
        measuredHrBpm: 72,
        startBpm: 87,
        matchedBpm: 82,
      ),
    ];
    // Perfect + |82-72|/110 error
    final a1 = 1.0;
    final a2 = (1.0 - 10.0 / 110.0);
    expect(
      questionnaireScoreFromMatches(matches),
      closeTo(((a1 + a2) / 2) * 100, 0.01),
    );
  });
}
