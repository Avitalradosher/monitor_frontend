import 'dart:math';

import 'package:heart_feedback/game/session_score.dart';
import 'package:heart_feedback/protocols/protocol_models.dart';

const List<int> assessmentCountNetSecs = [25, 35, 45];
const int assessmentCountTrialCount = 3;
const int assessmentMatchTrialCount = 6;
const int assessmentTotalSteps =
    assessmentCountTrialCount + assessmentMatchTrialCount;
const int assessmentMatchNetSec = 20;
const double assessmentMatchStartOffsetBpm = 15;

/// One count+confidence trial (steps 1–3).
class AssessmentTrialResult {
  final int netStableSec;
  final Map<String, dynamic> sessionData;
  final int guessedBeats;
  final double confidencePercent;

  const AssessmentTrialResult({
    required this.netStableSec,
    required this.sessionData,
    required this.guessedBeats,
    required this.confidencePercent,
  });

  int get actualPeaks => peaksCountFromSession(sessionData);

  double get countScoreFraction => computeCountScoreOnly(
        guessedBeats: guessedBeats,
        actualBeats: actualPeaks,
        confidencePercent: confidencePercent,
      );
}

/// One slider-matching trial (steps 4–9).
class AssessmentMatchResult {
  final Map<String, dynamic> sessionData;
  final double measuredHrBpm;
  final double startBpm;
  final double matchedBpm;

  const AssessmentMatchResult({
    required this.sessionData,
    required this.measuredHrBpm,
    required this.startBpm,
    required this.matchedBpm,
  });

  double get hrError => (matchedBpm - measuredHrBpm).abs();

  double get accuracyFraction => hrAccuracyFromError(hrError);
}

/// Three +1 and three −1 signs, shuffled — applied as ±[assessmentMatchStartOffsetBpm].
List<int> buildMatchStartOffsetSigns([Random? random]) {
  final r = random ?? Random();
  final signs = <int>[1, 1, 1, -1, -1, -1]..shuffle(r);
  return signs;
}

double matchStartBpm(double measuredHrBpm, int offsetSign) {
  final start = measuredHrBpm + offsetSign * assessmentMatchStartOffsetBpm;
  return start.clamp(40.0, 150.0);
}

/// HeartbeatScore 0–100 = mean count+confidence score across count trials.
double heartbeatScoreFromTrials(List<AssessmentTrialResult> trials) {
  if (trials.isEmpty) return 0;
  final sum = trials.fold<double>(0, (acc, t) => acc + t.countScoreFraction);
  return ((sum / trials.length) * 100).clamp(0.0, 100.0);
}

/// QuestionnaireScore 0–100 = mean slider match accuracy across match trials.
double questionnaireScoreFromMatches(List<AssessmentMatchResult> matches) {
  if (matches.isEmpty) return 0;
  final sum = matches.fold<double>(0, (acc, m) => acc + m.accuracyFraction);
  return ((sum / matches.length) * 100).clamp(0.0, 100.0);
}
