import 'package:heart_feedback/prep/appreciation_questionnaire_screen.dart';
import 'package:heart_feedback/game/trail_map.dart';
import 'package:heart_feedback/game/score_reveal_screen.dart';
import 'package:heart_feedback/shell/app_design.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:heart_feedback/experiment/assessment_screen.dart';
import 'package:heart_feedback/experiment/experiment_models.dart';
import 'package:heart_feedback/experiment/experiment_store.dart';
import 'package:heart_feedback/l10n/l10n.dart';
import 'package:heart_feedback/game/trail_unlock_store.dart';
import 'package:heart_feedback/protocols/control_protocol_flow_screen.dart';
import 'package:heart_feedback/protocols/protocol_flow_screen.dart';
import 'package:heart_feedback/protocols/protocol_models.dart';
import 'package:heart_feedback/protocols/protocol_round_footer.dart';
import 'package:heart_feedback/shell/qa_skip.dart';

export 'trail_map.dart' show TrailMap, TrailMapState;

/// Forest trail progress screen — shown between training sessions.
/// [currentSession]: 0 = before first session, 10 = after last session
class ForestTrailScreen extends StatelessWidget {
  final int currentSession; // 0–10
  final VoidCallback onContinue;
  final int totalSessions;

  const ForestTrailScreen({
    Key? key,
    required this.currentSession,
    required this.onContinue,
    this.totalSessions = 10,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final bool isFinished = currentSession >= totalSessions;
    final l10n = context.l10n;

    return Scaffold(
      backgroundColor: const Color(0xFF0A1A0A),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(isFinished, l10n),
            Expanded(
              child: TrailMap(
                currentSession: currentSession,
                totalSessions: totalSessions,
                sessionScores: const {},
              ),
            ),
            _buildFooter(context, isFinished, l10n),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool isFinished, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isFinished ? l10n.youReachedTheEnd : l10n.yourJourney,
            style: const TextStyle(
              color: Color(0xFFD4E8B0),
              fontSize: AppType.title,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isFinished
                ? l10n.allSessionsCompleted(totalSessions)
                : l10n.sessionOfTotal(currentSession + 1, totalSessions),
            style: const TextStyle(
              color: Color(0xFF7BA05B),
              fontSize: AppType.secondary,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    bool isFinished,
    AppLocalizations l10n,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: onContinue,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF5C9E3A),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 0,
          ),
          child: Text(
            isFinished
                ? l10n.finish
                : l10n.continueToSession(currentSession + 1),
            style: const TextStyle(
              fontSize: AppType.secondary,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Home widget — persists progress across launches
// ─────────────────────────────────────────────

class ForestTrailHome extends StatefulWidget {
  /// When true, trail is hosted under the prep shell (no back-to-menu).
  final bool embedded;
  final Widget Function(bool highlightTiming)? bottomBarBuilder;
  final GlobalKey? timingIconKey;
  final String? researchAdminTrainingMode;

  const ForestTrailHome({
    Key? key,
    this.embedded = false,
    this.bottomBarBuilder,
    this.timingIconKey,
    this.researchAdminTrainingMode,
  }) : super(key: key);

  @override
  State<ForestTrailHome> createState() => _ForestTrailHomeState();
}

class _ForestTrailHomeState extends State<ForestTrailHome> {
  static const _scoresKey = 'experiment_trail_scores_v1';
  static const int _totalSteps = 10;

  Map<int, int> _sessionScores = {};
  Map<int, DateTime> _completedAt = {};
  int? _selectedStep;
  bool _loading = true;
  bool _busy = false;

  /// 0 = inactive, 1..3 = coach bubble index.
  int _coachIndex = 0;
  Timer? _unlockCountdownTimer;

  final GlobalKey _step1Key = GlobalKey();
  final GlobalKey _step2Key = GlobalKey();
  final GlobalKey _mapKey = GlobalKey();

  ExperimentProgress? get _progress => ExperimentStore.instance.progress;

  bool get _isResearchAdmin => widget.researchAdminTrainingMode != null;
  bool get _showCoach =>
      !_isResearchAdmin &&
      _progress?.needsAfterQuestionnaire != true &&
      _coachIndex > 0;

  @override
  void didUpdateWidget(covariant ForestTrailHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.researchAdminTrainingMode != null) != _isResearchAdmin) {
      _selectedStep = null;
    }
  }

  @override
  void initState() {
    super.initState();
    ExperimentStore.instance.addListener(_onStoreChanged);
    QaOverrides.instance.addListener(_onStoreChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    _unlockCountdownTimer?.cancel();
    ExperimentStore.instance.removeListener(_onStoreChanged);
    QaOverrides.instance.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _bootstrap() async {
    await QaOverrides.instance.load();
    await ExperimentStore.instance.loadCached();
    await _loadLocalScores();
    _completedAt = await TrailUnlockStore.instance.loadCompletedAt();
    final coachDone = await TrailCoachStore.instance.isDone();
    if (mounted) {
      setState(() {
        _loading = false;
        if (!coachDone) _coachIndex = 1;
      });
    }
    await ExperimentStore.instance.bootstrap();
    if (mounted) setState(() {});
  }

  Future<void> _loadLocalScores() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _sessionScores = _decodeScores(prefs.getString(_scoresKey));
    });
  }

  Map<int, int> _decodeScores(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (key, value) => MapEntry(int.parse(key), (value as num).toInt()),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveTrailStepScore(int trailStep, int score) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = Map<int, int>.from(_sessionScores)..[trailStep] = score;
    final encoded = jsonEncode(
      updated.map((key, value) => MapEntry(key.toString(), value)),
    );
    await prefs.setString(_scoresKey, encoded);
    if (mounted) setState(() => _sessionScores = updated);
  }

  String _effectiveTrainingMode(ExperimentProgress progress) {
    return widget.researchAdminTrainingMode ??
        QaOverrides.instance.effectiveTrainingMode(progress.trainingMode);
  }

  Future<void> _markStepDoneLocally(int step) async {
    await TrailUnlockStore.instance.markStepCompleted(step);
    _completedAt = await TrailUnlockStore.instance.loadCompletedAt();
    if (mounted) setState(() {});
  }

  String? _countdownLabel(int step, Set<int> lockedSteps) {
    final remaining = lockedSteps.contains(step)
        ? TrailUnlockStore.instance.remainingUntilUnlock(
            step,
            completedAt: _completedAt,
          )
        : null;
    if (remaining == null) {
      _unlockCountdownTimer?.cancel();
      _unlockCountdownTimer = null;
      return null;
    }
    _unlockCountdownTimer ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
    final seconds = (remaining.inMilliseconds / 1000).ceil();
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return '${twoDigits(seconds ~/ 3600)}:'
        '${twoDigits(seconds ~/ 60 % 60)}:${twoDigits(seconds % 60)}';
  }

  Future<void> _replayScore(int step) async {
    final score = _sessionScores[step];
    if (_busy || _showCoach || score == null ||
        trainingSessionForTrailStep(step) == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (scoreContext) => ScoreRevealScreen(
          roundScore: score,
          showBackToMenu: true,
          onBackToMenu: () => Navigator.of(scoreContext).pop(),
        ),
      ),
    );
  }

  bool _isUnlocked(int step) {
    if (_isResearchAdmin) return step >= 1 && step <= _totalSteps;
    final completed = _progress?.completedTrailSteps ?? 0;
    return TrailUnlockStore.instance.isStepUnlocked(
      step,
      completedAt: _completedAt,
      completedTrailSteps: completed,
      qaBypass: qaTrailNavigationEnabled && _selectedStep == step,
    );
  }

  Future<void> _runTrailStep(int step) async {
    if (_busy) return;
    if (_showCoach) return;
    final progress = _progress;
    if (progress == null) return;
    if (!_isUnlocked(step)) {
      final left = TrailUnlockStore.instance.remainingUntilUnlock(
        step,
        completedAt: _completedAt,
      );
      if (mounted && left != null) {
        final hours = left.inHours;
        final mins = left.inMinutes % 60;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.trailStepLockedHours(hours, mins)),
          ),
        );
      }
      return;
    }

    setState(() => _busy = true);
    try {
      if (isPreTrailStep(step)) {
        final saved = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => const AssessmentScreen(phase: 'pre'),
          ),
        );
        if (saved == true) {
          await _markStepDoneLocally(step);
          await ExperimentStore.instance.refresh();
        }
        return;
      }

      if (isPostTrailStep(step)) {
        final saved = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => const AssessmentScreen(phase: 'post'),
          ),
        );
        if (saved == true && mounted) await _markStepDoneLocally(step);
        return;
      }

      final sessionNumber = trainingSessionForTrailStep(step);
      if (sessionNumber == null) return;

      final useAudio = _effectiveTrainingMode(progress) == 'audio';
      final sessionResult = await Navigator.push<ProtocolSessionResult>(
        context,
        MaterialPageRoute(
          builder: (_) => useAudio
              ? ControlProtocolFlowScreen(
                  returnScoreToCaller: true,
                  sessionNumber: sessionNumber,
                )
              : ProtocolFlowScreen(
                  returnScoreToCaller: true,
                  sessionNumber: sessionNumber,
                ),
        ),
      );
      if (!mounted || sessionResult == null) return;

      final remote = await ExperimentStore.instance.saveTrainingSession(
        sessionNumber: sessionNumber,
        score: sessionResult.score,
        measurements: sessionResult.measurements,
        durationSeconds: sessionResult.durationSeconds,
      );
      if (remote != null && mounted) {
        await _saveTrailStepScore(step, sessionResult.score);
        if (mounted) await _markStepDoneLocally(step);
      } else if (mounted) {
        final l10n = context.l10n;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.experimentSessionSaveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startNextStep() async {
    final progress = _progress;
    if (progress == null || (progress.isCompleted && _selectedStep == null))
      return;
    await _runTrailStep(_selectedStep ?? progress.trailStep.clamp(1, 10));
  }

  Future<void> _advanceCoach() async {
    if (_coachIndex >= 3) {
      await TrailCoachStore.instance.markDone();
      if (mounted) setState(() => _coachIndex = 0);
      return;
    }
    setState(() => _coachIndex += 1);
  }

  void _selectTrailStep(int trailStep) {
    if (_busy || _showCoach) return;
    final progress = _progress;
    if (progress == null) return;
    if (trailStep < 1 || trailStep > _totalSteps) return;
    setState(() => _selectedStep = trailStep);
  }

  String _footerLabel(AppLocalizations l10n, ExperimentProgress? progress) {
    if (progress == null || (progress.isCompleted && _selectedStep == null))
      return l10n.allDone;
    return l10n.startSession;
  }

  String _qaModeLabel(ExperimentProgress? progress) {
    if (progress == null) return '';
    final override = QaOverrides.instance.trainingModeOverride;
    final effective = _effectiveTrainingMode(progress);
    final arm = effective == 'audio' ? 'control (audio)' : 'regular (ppg)';
    if (override == null) return 'QA arm: $arm · server';
    return 'QA arm: $arm · forced';
  }

  List<PopupMenuEntry<VoidCallback>> _qaModeMenuEntries() {
    return [
      qaSkipItem(
        'Use server assignment',
        () => QaOverrides.instance.setTrainingModeOverride(null),
      ),
      qaSkipItem(
        'Force regular (PPG)',
        () => QaOverrides.instance.setTrainingModeOverride('ppg'),
      ),
      qaSkipItem(
        'Force control (audio)',
        () => QaOverrides.instance.setTrainingModeOverride('audio'),
      ),
    ];
  }

  Set<int> _coachHighlightSteps() {
    return switch (_coachIndex) {
      1 => {1},
      2 => {2},
      _ => {},
    };
  }

  GlobalKey? _coachTargetKey() {
    return switch (_coachIndex) {
      1 => _step1Key,
      2 => _step2Key,
      3 => widget.timingIconKey,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF5C9E3A)),
        ),
      );
    }

    final progress = _progress;
    if (progress?.needsAfterQuestionnaire == true && !_isResearchAdmin) {
      _unlockCountdownTimer?.cancel();
      _unlockCountdownTimer = null;
      return _FinalQuestionnaireHome(key: ValueKey(progress!.trialId));
    }
    final completed = progress?.completedTrailSteps ?? 0;
    final bool isFinished =
        progress?.isCompleted == true && _selectedStep == null;
    final l10n = context.l10n;
    final nextStep =
        _selectedStep ?? (isFinished ? -1 : (completed + 1).clamp(1, 10));
    final locked = <int>{};
    for (var s = 1; s <= 10; s++) {
      if (!_isUnlocked(s) && s > completed) locked.add(s);
    }
    final nextLocked = nextStep > 0 && locked.contains(nextStep);
    final countdownStep = completed + 1;
    final countdown = _countdownLabel(countdownStep, locked);
    final highlightTiming = _showCoach && _coachIndex == 3;
    final bottomBar = widget.bottomBarBuilder?.call(highlightTiming);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Column(
            children: [
              // Black upper chrome: status bar + header as one stripe
              ColoredBox(
                color: Colors.black,
                child: SafeArea(
                  bottom: false,
                  child: AbsorbPointer(
                    absorbing: _showCoach,
                    child: _buildHeader(isFinished, completed, l10n, progress),
                  ),
                ),
              ),
              if (progress?.needsAfterQuestionnaire == true)
                TextButton(
                  onPressed: _busy ? null : () => _openFinalQuestionnaire(context),
                  child: Text(l10n.researchQuestionnaireResumeAfter),
                ),
              // Green map only — CTA sits beside the current trail node
              Expanded(
                child: ColoredBox(
                  key: _mapKey,
                  color: const Color(0xFF0A1A0A),
                  child: AbsorbPointer(
                    absorbing: _showCoach,
                    child: TrailMap(
                      currentSession: completed,
                      activeStep: _selectedStep,
                      totalSessions: _totalSteps,
                      sessionScores: _sessionScores,
                      experimentLabels: false,
                      lockedSteps: locked,
                      highlightSteps: _showCoach ? _coachHighlightSteps() : {},
                      onReplayScore: _replayScore,
                      nodeKeys: {1: _step1Key, 2: _step2Key},
                      ctaStep: (!isFinished && nextStep > 0 && !nextLocked)
                          ? nextStep
                          : null,
                      ctaLabel: progress == null
                          ? l10n.tryAgain
                          : _busy
                          ? l10n.saving
                          : _footerLabel(l10n, progress),
                      ctaEnabled: !_busy && progress != null,
                      onCtaPressed: _onPrimaryPressed,
                      countdownStep: countdownStep,
                      countdownLabel: countdown,
                      onSelectStep: _isResearchAdmin ? _selectTrailStep : null,
                      onQaEnterStep:
                          !_isResearchAdmin && qaTrailNavigationEnabled
                          ? _selectTrailStep
                          : null,
                    ),
                  ),
                ),
              ),
              // Black bottom chrome — menu only
              if (bottomBar != null)
                AbsorbPointer(absorbing: _showCoach, child: bottomBar),
            ],
          ),
          if (_showCoach) _buildCoachOverlay(l10n),
        ],
      ),
    );
  }

  Widget _buildCoachOverlay(AppLocalizations l10n) {
    final text = switch (_coachIndex) {
      1 => l10n.trailCoachBubble1,
      2 => l10n.trailCoachBubble2,
      _ => l10n.trailCoachBubble3,
    };
    final targetKey = _coachTargetKey();

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.45),
              ),
            ),
          ),
          _CoachAnchoredBubble(
            targetKey: targetKey,
            text: text,
            buttonLabel: _coachIndex >= 3 ? l10n.finish : l10n.nextAction,
            onNext: _advanceCoach,
            preferAbove: true,
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    bool isFinished,
    int completed,
    AppLocalizations l10n,
    ExperimentProgress? progress,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (!widget.embedded)
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Color(0xFF7BA05B)),
                  tooltip: l10n.backToMenu,
                  onPressed: () => Navigator.pop(context),
                ),
              Expanded(
                child: Text(
                  isFinished ? l10n.youReachedTheEnd : l10n.yourJourney,
                  style: const TextStyle(
                    color: Color(0xFFD4E8B0),
                    fontSize: AppType.title,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              if (qaSkipEnabled)
                QaSkipMenuButton(entries: _qaModeMenuEntries()),
            ],
          ),
          Padding(
            padding: EdgeInsets.only(left: widget.embedded ? 8 : 48),
            child: Text(
              isFinished
                  ? l10n.allSessionsCompleted(_totalSteps)
                  : l10n.experimentStepsDone(completed, _totalSteps),
              style: const TextStyle(
                color: Color(0xFF7BA05B),
                fontSize: AppType.secondary,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          if (qaSkipEnabled) ...[
            const SizedBox(height: 6),
            Padding(
              padding: EdgeInsets.only(left: widget.embedded ? 8 : 48),
              child: Text(
                _qaModeLabel(progress),
                style: const TextStyle(
                  color: Colors.orangeAccent,
                  fontSize: AppType.secondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _onPrimaryPressed() async {
    if (_busy) return;
    if (_progress == null) {
      setState(() => _busy = true);
      try {
        await ExperimentStore.instance.bootstrap();
        if (_progress == null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.experimentBootstrapFailed)),
          );
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    await _startNextStep();
  }
}

Future<void> _openFinalQuestionnaire(BuildContext context) async {
  await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => const AppreciationQuestionnaireScreen(phase: 'after'),
    ),
  );
}

class _FinalQuestionnaireHome extends StatefulWidget {
  const _FinalQuestionnaireHome({super.key});

  @override
  State<_FinalQuestionnaireHome> createState() => _FinalQuestionnaireHomeState();
}

class _FinalQuestionnaireHomeState extends State<_FinalQuestionnaireHome> {
  late Future<Map<String, dynamic>?> _draft =
      ExperimentStore.instance.researchQuestionnaire('after');

  Future<void> _open() async {
    await _openFinalQuestionnaire(context);
    if (!mounted) return;
    final draft = ExperimentStore.instance.researchQuestionnaire('after');
    setState(() {
      _draft = draft;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<Map<String, dynamic>?>(
          future: _draft,
          builder: (context, snapshot) {
            final draft = snapshot.data;
            final inProgress = (draft?['answers'] as Map?)?.isNotEmpty == true ||
                ((draft?['section_index'] as int?) ?? 0) > 0;
            return ProtocolCenteredScrollBody(
              scrollAction: true,
              action: ProtocolPrimaryButton(
                label: inProgress
                    ? l10n.researchQuestionnaireResumeAfter
                    : l10n.researchQuestionnaireStartAfter,
                onPressed: _open,
              ),
              child: Text(
                inProgress
                    ? l10n.researchQuestionnaireAfterInProgress
                    : l10n.researchQuestionnaireAfterPending,
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Speech bubble anchored above/below a [GlobalKey] target, with a thin
/// outline and a pointer toward the highlighted object.
class _CoachAnchoredBubble extends StatefulWidget {
  final GlobalKey? targetKey;
  final String text;
  final String buttonLabel;
  final VoidCallback onNext;
  final bool preferAbove;

  const _CoachAnchoredBubble({
    required this.targetKey,
    required this.text,
    required this.buttonLabel,
    required this.onNext,
    this.preferAbove = true,
  });

  @override
  State<_CoachAnchoredBubble> createState() => _CoachAnchoredBubbleState();
}

class _CoachAnchoredBubbleState extends State<_CoachAnchoredBubble> {
  Offset? _anchor;
  Size? _targetSize;
  bool _placeAbove = true;
  final _bubbleKey = GlobalKey();
  double _bubbleHeight = 170;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didUpdateWidget(covariant _CoachAnchoredBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetKey != widget.targetKey ||
        oldWidget.text != widget.text) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    }
  }

  void _measure() {
    if (!mounted) return;
    final bubbleBox =
        _bubbleKey.currentContext?.findRenderObject() as RenderBox?;
    if (bubbleBox != null && bubbleBox.hasSize)
      _bubbleHeight = bubbleBox.size.height;
    final key = widget.targetKey;
    final ctx = key?.currentContext;
    if (ctx == null) {
      setState(() {
        _anchor = null;
        _targetSize = null;
        _placeAbove = widget.preferAbove;
      });
      return;
    }
    final box = ctx.findRenderObject() as RenderBox?;
    final stackBox = context.findRenderObject() as RenderBox?;
    if (box == null || stackBox == null || !box.hasSize || !stackBox.hasSize) {
      return;
    }
    final topLeft = box.localToGlobal(Offset.zero, ancestor: stackBox);
    final size = box.size;
    final center = topLeft + Offset(size.width / 2, size.height / 2);
    setState(() {
      _anchor = center;
      _targetSize = size;
      _placeAbove = widget.preferAbove;
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final anchor = _anchor ?? Offset(size.width / 2, size.height * 0.35);
    final targetSize = _targetSize ?? const Size(48, 48);
    final placeAbove = _placeAbove;

    final bubbleMaxW = math.min(300.0, size.width - 32);
    final bubbleMaxH = math.min(320.0, size.height - 64);
    final bubble = Container(
      key: _bubbleKey,
      constraints: BoxConstraints(maxWidth: bubbleMaxW, maxHeight: bubbleMaxH),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF142214),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFB8E0C0), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
              child: SingleChildScrollView(
                  child: Text(
            widget.text,
            style: const TextStyle(
              color: Color(0xFFE8F5D8),
              fontSize: AppType.secondary,
              height: 1.35,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ))),
          const SizedBox(height: 12),
          TextButton(
            onPressed: widget.onNext,
            style: TextButton.styleFrom(
              foregroundColor: Colors.black,
              backgroundColor: const Color(0xFF5C9E3A),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: Text(
              widget.buttonLabel,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    // Soft glow ring around the pointed target
    final glowLeft = anchor.dx - targetSize.width / 2 - 10;
    final glowTop = anchor.dy - targetSize.height / 2 - 10;

    return Stack(
      children: [
        Positioned(
          left: glowLeft.clamp(0, size.width - targetSize.width - 20),
          top: glowTop.clamp(0, size.height - targetSize.height - 20),
          child: IgnorePointer(
            child: Container(
              width: targetSize.width + 20,
              height: targetSize.height + 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF7CFF9A).withValues(alpha: 0.55),
                    blurRadius: 22,
                    spreadRadius: 4,
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: (anchor.dx - bubbleMaxW / 2)
              .clamp(16, size.width - bubbleMaxW - 16),
          top: placeAbove
              ? (anchor.dy - targetSize.height / 2 - _bubbleHeight - 18)
                  .clamp(16, size.height - _bubbleHeight - 32)
              : (anchor.dy + targetSize.height / 2 + 18)
                  .clamp(16, size.height - _bubbleHeight - 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!placeAbove)
                CustomPaint(
                  size: const Size(18, 10),
                  painter: _BubblePointerPainter(pointUp: true),
                ),
              bubble,
              if (placeAbove)
                CustomPaint(
                  size: const Size(18, 10),
                  painter: _BubblePointerPainter(pointUp: false),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BubblePointerPainter extends CustomPainter {
  final bool pointUp;

  _BubblePointerPainter({required this.pointUp});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (pointUp) {
      path
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..close();
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0)
        ..close();
    }
    final fill = Paint()..color = const Color(0xFF142214);
    final stroke = Paint()
      ..color = const Color(0xFFB8E0C0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant _BubblePointerPainter old) =>
      old.pointUp != pointUp;
}
