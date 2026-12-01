import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:heart_feedback/l10n/l10n.dart';
import 'package:heart_feedback/shell/app_design.dart';
import 'package:heart_feedback/shell/app_navigation.dart';

// ─────────────────────────────────────────────
// Animated scrollable trail
// ─────────────────────────────────────────────

class TrailMap extends StatefulWidget {
  final int currentSession;
  final int? activeStep;
  final int totalSessions;
  final Map<int, int> sessionScores;
  final bool experimentLabels;

  /// Steps that are not yet unlocked (show lock).
  final Set<int> lockedSteps;

  /// Extra soft glow (coach highlight), in addition to current step.
  final Set<int> highlightSteps;

  /// Keys for coach targeting (trail step → key).
  final Map<int, GlobalKey> nodeKeys;

  /// Next trail step (1–10) whose circle is the start control, if unlocked.
  final int? ctaStep;
  final String? ctaLabel;
  final VoidCallback? onCtaPressed;
  final bool ctaEnabled;

  /// Ephemeral “opens tomorrow” tip targeting this locked step.
  final int? tomorrowHintStep;
  final String? tomorrowHintText;

  /// Hidden double-tap shortcut; the parent decides whether to unlock or enter.
  final void Function(int trailStep)? onQaEnterStep;

  /// Single-tap stage selection in research administrator mode.
  final ValueChanged<int>? onSelectStep;

  const TrailMap({
    super.key,
    required this.currentSession,
    this.activeStep,
    required this.totalSessions,
    required this.sessionScores,
    this.experimentLabels = false,
    this.lockedSteps = const {},
    this.highlightSteps = const {},
    this.nodeKeys = const {},
    this.ctaStep,
    this.ctaLabel,
    this.onCtaPressed,
    this.ctaEnabled = true,
    this.tomorrowHintStep,
    this.tomorrowHintText,
    this.onQaEnterStep,
    this.onSelectStep,
  });

  @override
  State<TrailMap> createState() => TrailMapState();
}

class TrailMapState extends State<TrailMap>
    with TickerProviderStateMixin, WidgetsBindingObserver, RouteAware {
  late AnimationController _pulseController;
  late AnimationController _fireflyController;
  late AnimationController _bubbleController;
  int? _bubbleStep;
  final _scroll = ScrollController();
  bool _needsFocus = true;
  double _topPad = 0;
  ModalRoute<void>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of<void>(context);
    if (_route != route) {
      appRouteObserver.unsubscribe(this);
      _route = route;
      if (route != null) appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() => _focusCurrent();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _focusCurrent();
  }

  void _focusCurrent() {
    if (mounted) setState(() => _needsFocus = true);
  }

  @override
  void didUpdateWidget(covariant TrailMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentSession != widget.currentSession ||
        oldWidget.activeStep != widget.activeStep ||
        (!oldWidget.ctaEnabled && widget.ctaEnabled)) _needsFocus = true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _fireflyController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _bubbleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appRouteObserver.unsubscribe(this);
    _scroll.dispose();
    _pulseController.dispose();
    _fireflyController.dispose();
    _bubbleController.dispose();
    super.dispose();
  }

  double _nodeX(int index, double width) {
    const double center = 0.5;
    const double offset = 0.10;
    final double shift = (index % 2 == 0) ? -offset : offset;
    return width * (center + shift);
  }

  double _nodeY(int index, double segmentHeight) =>
      _topPad + index * segmentHeight;

  void _toggleScoreBubble(int trailStep) {
    final score = widget.sessionScores[trailStep];
    if (score == null) return;
    if (_bubbleStep == trailStep) {
      setState(() => _bubbleStep = null);
      return;
    }
    setState(() => _bubbleStep = trailStep);
    _bubbleController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final int totalNodes = widget.totalSessions;
    const double segmentHeight = 160.0;
    return LayoutBuilder(builder: (context, viewport) {
      final pad = viewport.maxHeight / 2;
      if (_topPad != pad) _needsFocus = true;
      _topPad = pad;
      final totalHeight = segmentHeight * (totalNodes - 1) + viewport.maxHeight;
      if (_needsFocus) {
        _needsFocus = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scroll.hasClients) return;
          final step = ((widget.activeStep ?? (widget.currentSession + 1)) - 1)
              .clamp(0, totalNodes - 1);
          _scroll.jumpTo((step * segmentHeight)
              .clamp(0.0, _scroll.position.maxScrollExtent));
        });
      }
      return SingleChildScrollView(
        controller: _scroll,
        reverse: true,
        padding: EdgeInsets.zero,
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _pulseController,
            _fireflyController,
            _bubbleController,
          ]),
          builder: (context, _) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : MediaQuery.sizeOf(context).width;
                return SizedBox(
                  height: totalHeight,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _ForestBackgroundPainter(),
                        ),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _TrailPainter(
                            topPad: _topPad,
                            totalNodes: totalNodes,
                            currentSession: widget.currentSession,
                            activeStep: widget.activeStep,
                            segmentHeight: segmentHeight,
                            totalHeight: totalHeight,
                            pulseValue: _pulseController.value,
                            sessionScores: widget.sessionScores,
                            experimentLabels: widget.experimentLabels,
                            lockedSteps: widget.lockedSteps,
                            highlightSteps: widget.highlightSteps,
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _FireflyPainter(
                            phase: _fireflyController.value,
                            totalHeight: totalHeight,
                          ),
                        ),
                      ),
                      ..._stepHitTargets(
                        totalNodes: totalNodes,
                        width: width,
                        segmentHeight: segmentHeight,
                      ),
                      if (_bubbleStep != null)
                        _scoreBubble(
                          trailStep: _bubbleStep!,
                          totalNodes: totalNodes,
                          width: width,
                          segmentHeight: segmentHeight,
                        ),
                      if (widget.ctaStep != null &&
                          widget.ctaLabel != null &&
                          widget.onCtaPressed != null)
                        _besideNodeCta(
                          trailStep: widget.ctaStep!,
                          totalNodes: totalNodes,
                          width: width,
                          segmentHeight: segmentHeight,
                        ),
                      if (widget.tomorrowHintStep != null &&
                          widget.tomorrowHintText != null)
                        _tomorrowHintBubble(
                          trailStep: widget.tomorrowHintStep!,
                          totalNodes: totalNodes,
                          width: width,
                          segmentHeight: segmentHeight,
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      );
    });
  }

  Widget _besideNodeCta({
    required int trailStep,
    required int totalNodes,
    required double width,
    required double segmentHeight,
  }) {
    final i = totalNodes - trailStep;
    return Positioned(
      left: _nodeX(i, width) - 36,
      top: _nodeY(i, segmentHeight) - 36,
      width: 72,
      height: 72,
      child: Semantics(
        key: ValueKey('trail-start-$trailStep'),
        button: true,
        enabled: widget.ctaEnabled,
        label: widget.ctaLabel,
        child: Tooltip(
            message: widget.ctaLabel ?? '',
            child: Material(
              color: Colors.transparent,
              child: InkResponse(
                radius: 36,
                onTap: widget.ctaEnabled ? widget.onCtaPressed : null,
                child: const Center(
                    child: Icon(Icons.play_arrow_rounded,
                        color: Color(0xFF1A2E1A), size: 40)),
              ),
            )),
      ),
    );
  }

  Widget _tomorrowHintBubble({
    required int trailStep,
    required int totalNodes,
    required double width,
    required double segmentHeight,
  }) {
    final i = totalNodes - trailStep;
    final x = _nodeX(i, width);
    final y = _nodeY(i, segmentHeight);
    final nodeOnLeft = x < width * 0.5;
    const gap = 28.0;

    final bubble = TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - t)),
          child: child,
        ),
      ),
      child: Container(
        constraints:
            BoxConstraints(maxWidth: math.min(168, width * 0.6 - gap - 12)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF142214).withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFB8E0C0), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          widget.tomorrowHintText!,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFFE8F5D8),
            fontSize: AppType.secondary,
            height: 1.3,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );

    if (nodeOnLeft) {
      return Positioned(left: x + gap, top: y - 28, child: bubble);
    }
    return Positioned(right: width - x + gap, top: y - 28, child: bubble);
  }

  Widget _scoreBubble({
    required int trailStep,
    required int totalNodes,
    required double width,
    required double segmentHeight,
  }) {
    final score = widget.sessionScores[trailStep];
    if (score == null) return const SizedBox.shrink();

    final i = totalNodes - trailStep;
    final x = _nodeX(i, width);
    final y = _nodeY(i, segmentHeight);
    final onLeft = x < width * 0.5;
    final t = Curves.easeOutBack.transform(_bubbleController.value);
    final dx = onLeft ? 28.0 * t : -28.0 * t;
    final opacity = t.clamp(0.0, 1.0);
    final label = context.l10n.trailSessionScoreBubble(trailStep, score);

    return Positioned(
      left: onLeft ? x + 18 : null,
      right: onLeft ? null : (width - x + 18),
      top: y - 22,
      child: Opacity(
        opacity: opacity,
        child: Transform.translate(
          offset: Offset(dx, -8 * (1 - t)),
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: BoxConstraints(maxWidth: width * 0.6 - 60),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1A2E1A).withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF7BBF50), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFFD4E8B0),
                  fontSize: AppType.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _stepHitTargets({
    required int totalNodes,
    required double width,
    required double segmentHeight,
  }) {
    const hit = 52.0;
    final targets = <Widget>[];
    final qa = widget.onQaEnterStep != null;

    for (var i = 0; i < totalNodes; i++) {
      final trailStep = totalNodes - i;
      if (trailStep < 1 || trailStep > widget.totalSessions) continue;

      final hasScore = widget.sessionScores[trailStep] != null;
      final completedOrCurrent = trailStep <= widget.currentSession;
      final hasKey = widget.nodeKeys.containsKey(trailStep);
      final interactive =
          widget.onSelectStep != null || qa || (completedOrCurrent && hasScore);

      // Always place anchors for coach keys; only interactive when allowed.
      if (!interactive && !hasKey && trailStep != widget.currentSession + 1)
        continue;

      final x = _nodeX(i, width);
      final y = _nodeY(i, segmentHeight);
      final key = widget.nodeKeys[trailStep];
      targets.add(
        Positioned(
          left: x - hit / 2,
          top: y - hit / 2,
          width: hit,
          height: hit,
          child: KeyedSubtree(
            key: key ?? ValueKey('trail-node-$trailStep'),
            child: interactive
                ? GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onSelectStep != null
                        ? () => widget.onSelectStep!(trailStep)
                        : completedOrCurrent && hasScore
                            ? () => _toggleScoreBubble(trailStep)
                            : null,
                    onDoubleTap:
                        qa ? () => widget.onQaEnterStep!(trailStep) : null,
                    child: const SizedBox.expand(),
                  )
                : const SizedBox.expand(),
          ),
        ),
      );
    }
    return targets;
  }
}

// ─────────────────────────────────────────────
// Forest background — static, painted once
// ─────────────────────────────────────────────

class _ForestBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Sky gradient: near-black at top → deep forest green at bottom
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF040C04),
          Color(0xFF091509),
          Color(0xFF0F2010),
          Color(0xFF1A2E1A),
        ],
        stops: [0.0, 0.25, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), skyPaint);

    final rng = math.Random(42);

    // Layer 1 — far trees: tiny, very dark, spaced across full height
    for (int i = 0; i < 22; i++) {
      final double x = rng.nextBool()
          ? rng.nextDouble() * size.width * 0.20
          : size.width * 0.80 + rng.nextDouble() * size.width * 0.20;
      final double y = rng.nextDouble() * size.height;
      _drawTree(canvas, x, y, 0.30 + rng.nextDouble() * 0.20,
          const Color(0xFF0C1A0C), rng);
    }

    // Layer 2 — mid trees: medium size, slightly brighter
    for (int i = 0; i < 22; i++) {
      final double x = rng.nextBool()
          ? rng.nextDouble() * size.width * 0.23
          : size.width * 0.77 + rng.nextDouble() * size.width * 0.23;
      final double y = rng.nextDouble() * size.height;
      _drawTree(canvas, x, y, 0.48 + rng.nextDouble() * 0.30,
          const Color(0xFF183214), rng);
    }

    // Layer 3 — close trees: large, hugging the edges
    for (int i = 0; i < 14; i++) {
      final double x = rng.nextBool()
          ? rng.nextDouble() * size.width * 0.14
          : size.width * 0.86 + rng.nextDouble() * size.width * 0.14;
      final double y = rng.nextDouble() * size.height;
      _drawTree(canvas, x, y, 0.85 + rng.nextDouble() * 0.55,
          const Color(0xFF233D19), rng);
    }

    // Mist bands — soft horizontal glow at a few depths
    _drawMist(canvas, size, 0.20);
    _drawMist(canvas, size, 0.48);
    _drawMist(canvas, size, 0.73);
    _drawMist(canvas, size, 0.91);

    // Forest floor — dark gradient at the very bottom
    final floorPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [
          const Color(0xFF060F06).withOpacity(0.95),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, size.height - 90, size.width, 90));
    canvas.drawRect(
        Rect.fromLTWH(0, size.height - 90, size.width, 90), floorPaint);
  }

  void _drawMist(Canvas canvas, Size size, double yFrac) {
    final double y = size.height * yFrac;
    final mistPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.transparent,
          const Color(0xFF7BA05B).withOpacity(0.055),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, y - 28, size.width, 56));
    canvas.drawRect(Rect.fromLTWH(0, y - 28, size.width, 56), mistPaint);
  }

  void _drawTree(Canvas canvas, double x, double y, double scale,
      Color baseColor, math.Random rng) {
    // Trunk
    canvas.drawRect(
      Rect.fromCenter(
          center: Offset(x, y + 6 * scale),
          width: 4 * scale,
          height: 14 * scale),
      Paint()
        ..color = const Color(0xFF120A04)
        ..style = PaintingStyle.fill,
    );

    final double h = 44 * scale;
    final double w = 26 * scale;
    final paint = Paint()
      ..color = baseColor
      ..style = PaintingStyle.fill;

    // Three layered canopy triangles (bottom to top)
    for (int layer = 0; layer < 3; layer++) {
      final double layerY = y - layer * h * 0.25;
      final double lw = w * (1.0 - layer * 0.10);
      final path = Path()
        ..moveTo(x, layerY - h * (0.38 + layer * 0.06))
        ..lineTo(x - lw * 0.5, layerY + h * 0.13)
        ..lineTo(x + lw * 0.5, layerY + h * 0.13)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ─────────────────────────────────────────────
// Trail path and nodes
// ─────────────────────────────────────────────

class _TrailPainter extends CustomPainter {
  final double topPad;
  final int totalNodes;
  final int currentSession;
  final int? activeStep;
  final double segmentHeight;
  final double totalHeight;
  final double pulseValue; // 0.0–1.0 for current-node pulse animation
  final Map<int, int> sessionScores;
  final bool experimentLabels;
  final Set<int> lockedSteps;
  final Set<int> highlightSteps;

  _TrailPainter({
    required this.topPad,
    required this.totalNodes,
    required this.currentSession,
    this.activeStep,
    required this.segmentHeight,
    required this.totalHeight,
    required this.pulseValue,
    required this.sessionScores,
    this.experimentLabels = false,
    this.lockedSteps = const {},
    this.highlightSteps = const {},
  });

  double _nodeX(int index, double width) {
    const double center = 0.5;
    const double offset = 0.10;
    final double shift = (index % 2 == 0) ? -offset : offset;
    return width * (center + shift);
  }

  double _nodeY(int index) => topPad + index * segmentHeight;

  @override
  void paint(Canvas canvas, Size size) {
    // ── Glow pass for completed segments ──
    final glowPaint = Paint()
      ..color = const Color(0xFF5CB83A).withOpacity(0.35)
      ..strokeWidth = 16
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);

    for (int i = 0; i < totalNodes - 1; i++) {
      final int fromSession = totalNodes - i;
      final int toSession = totalNodes - (i + 1);
      if (fromSession <= currentSession && toSession <= currentSession) {
        canvas.drawLine(
          Offset(_nodeX(i, size.width), _nodeY(i)),
          Offset(_nodeX(i + 1, size.width), _nodeY(i + 1)),
          glowPaint,
        );
      }
    }

    // ── Dashed path (completed brighter, future dim) ──
    final completedPathPaint = Paint()
      ..color = const Color(0xFF7BBF50)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final futurePathPaint = Paint()
      ..color = const Color(0xFF2E4220)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < totalNodes - 1; i++) {
      final int fromSession = totalNodes - i;
      final bool completed = fromSession <= currentSession;
      _drawDashedLine(
        canvas,
        completed ? completedPathPaint : futurePathPaint,
        Offset(_nodeX(i, size.width), _nodeY(i)),
        Offset(_nodeX(i + 1, size.width), _nodeY(i + 1)),
      );
    }

    // ── Nodes (exactly the 10 trail steps; bottom = step 1) ──
    final int nextStep =
        activeStep ?? (currentSession < totalNodes ? currentSession + 1 : -1);
    for (int i = 0; i < totalNodes; i++) {
      final Offset pos = Offset(_nodeX(i, size.width), _nodeY(i));
      final int nodeSessionIndex = totalNodes - i;
      final bool isCompleted = nodeSessionIndex <= currentSession;
      final bool isCurrent = nodeSessionIndex == nextStep;
      final bool locked =
          lockedSteps.contains(nodeSessionIndex) && !isCompleted;
      final bool highlight =
          highlightSteps.contains(nodeSessionIndex) || isCurrent;

      _drawNode(
        canvas,
        size.width,
        pos,
        isCompleted,
        isCurrent,
        nodeSessionIndex,
        locked: locked,
        highlight: highlight,
      );
    }
  }

  void _drawDashedLine(Canvas canvas, Paint paint, Offset from, Offset to) {
    const double dashLen = 8;
    const double gapLen = 5;
    final double dx = to.dx - from.dx;
    final double dy = to.dy - from.dy;
    final double dist = math.sqrt(dx * dx + dy * dy);
    final double ux = dx / dist;
    final double uy = dy / dist;

    double traveled = 0;
    bool drawing = true;
    while (traveled < dist) {
      final double segEnd =
          math.min(traveled + (drawing ? dashLen : gapLen), dist);
      if (drawing) {
        canvas.drawLine(
          Offset(from.dx + ux * traveled, from.dy + uy * traveled),
          Offset(from.dx + ux * segEnd, from.dy + uy * segEnd),
          paint,
        );
      }
      traveled = segEnd;
      drawing = !drawing;
    }
  }

  void _drawNode(
    Canvas canvas,
    double canvasWidth,
    Offset pos,
    bool isCompleted,
    bool isCurrent,
    int sessionIndex, {
    bool locked = false,
    bool highlight = false,
  }) {
    final double radius = isCurrent && !locked
        ? 32
        : isCurrent || highlight
            ? 24
            : 18;

    // Animated pulse rings for current / coach-highlighted node
    // (including when the next step is still locked for 24h)
    if (highlight) {
      for (int ring = 0; ring < 2; ring++) {
        final double delay = ring * 0.4;
        final double t = ((pulseValue + delay) % 1.0);
        final double pulseRadius = radius + 6 + t * 20;
        final double opacity = (1 - t) * 0.45;
        canvas.drawCircle(
          pos,
          pulseRadius,
          Paint()
            ..color = const Color(0xFF5CB83A).withOpacity(opacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }

      // Soft glow behind the node
      canvas.drawCircle(
        pos,
        radius + 10,
        Paint()
          ..color = const Color(0xFF5CB83A).withOpacity(0.20)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }

    // Drop shadow
    canvas.drawCircle(
      pos + const Offset(0, 3),
      radius,
      Paint()
        ..color =
            Colors.black.withOpacity(isCurrent || highlight ? 0.45 : 0.25),
    );

    // Fill
    Color fillColor;
    if (locked) {
      fillColor = const Color(0xFF1A2418);
    } else if (isCurrent || highlight) {
      fillColor = const Color(0xFFEAF7C5);
    } else if (isCompleted) {
      fillColor = const Color(0xFF4E9030);
    } else {
      fillColor = const Color(0xFF243520);
    }
    canvas.drawCircle(pos, radius, Paint()..color = fillColor);

    // Border ring
    canvas.drawCircle(
      pos,
      radius,
      Paint()
        ..color = locked
            ? (isCurrent || highlight
                ? const Color(0xFF6CC840)
                : const Color(0xFF556B45))
            : isCurrent || highlight
                ? const Color(0xFF6CC840)
                : isCompleted
                    ? const Color(0xFF7BBF50)
                    : const Color(0xFF344F24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isCurrent || highlight ? 3.0 : 1.5,
    );

    // Content — locks on all not-yet-open steps (including glowing next)
    if (locked) {
      final lockPaint = Paint()
        ..color = const Color(0xFF9BB07A)
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke;
      canvas.drawArc(
          Rect.fromCenter(
              center: pos + const Offset(0, -4), width: 10, height: 12),
          math.pi,
          math.pi,
          false,
          lockPaint);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: pos + const Offset(0, 3), width: 16, height: 12),
              const Radius.circular(2)),
          lockPaint);
      canvas.drawLine(
          pos + const Offset(0, 1), pos + const Offset(0, 5), lockPaint);
    } else if (isCompleted && !isCurrent) {
      _drawCheckmark(canvas, pos, radius);
    } else if (!isCurrent) {
      _drawText(
        canvas,
        pos,
        _nodeLabel(sessionIndex),
        isCurrent || highlight
            ? const Color(0xFF1A2E1A)
            : const Color(0xFF4A6A35),
        isCurrent || highlight ? 14 : 11,
        isCurrent || highlight ? FontWeight.w700 : FontWeight.w500,
      );
    }
  }

  String _nodeLabel(int sessionIndex) => '$sessionIndex';

  void _drawCheckmark(Canvas canvas, Offset pos, double radius) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final double r = radius * 0.45;
    final path = Path()
      ..moveTo(pos.dx - r * 0.9, pos.dy)
      ..lineTo(pos.dx - r * 0.15, pos.dy + r * 0.75)
      ..lineTo(pos.dx + r, pos.dy - r * 0.65);
    canvas.drawPath(path, paint);
  }

  void _drawText(Canvas canvas, Offset pos, String text, Color color,
      double fontSize, FontWeight weight) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _TrailPainter old) =>
      old.topPad != topPad ||
      old.totalHeight != totalHeight ||
      old.currentSession != currentSession ||
      old.activeStep != activeStep ||
      old.pulseValue != pulseValue ||
      old.sessionScores != sessionScores ||
      old.experimentLabels != experimentLabels ||
      old.lockedSteps != lockedSteps ||
      old.highlightSteps != highlightSteps;
}

// ─────────────────────────────────────────────
// Fireflies — animated floating glowing dots
// ─────────────────────────────────────────────

class _FireflyPainter extends CustomPainter {
  final double phase; // 0.0–1.0, repeating
  final double totalHeight;

  _FireflyPainter({required this.phase, required this.totalHeight});

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(77);

    for (int i = 0; i < 18; i++) {
      // Each firefly has a fixed base position and unique phase offset
      final double baseXFrac = 0.22 + rng.nextDouble() * 0.56;
      final double baseYFrac = rng.nextDouble();
      final double phaseOffset = rng.nextDouble() * 2 * math.pi;
      final double speedMult = 0.4 + rng.nextDouble() * 0.9;
      final double driftRadius = 10 + rng.nextDouble() * 16;

      final double t = phase * 2 * math.pi * speedMult + phaseOffset;
      final double x = size.width * baseXFrac + driftRadius * math.sin(t);
      final double y =
          size.height * baseYFrac + driftRadius * math.cos(t * 0.65 + 1.1);

      // Brightness pulses independently
      final double brightness = (math.sin(t * 1.4 + phaseOffset * 0.7) + 1) / 2;
      if (brightness < 0.08) continue;

      final double dotRadius = 1.2 + brightness * 2.0;
      final double opacity = 0.12 + brightness * 0.60;

      // Soft outer glow
      canvas.drawCircle(
        Offset(x, y),
        dotRadius + 4,
        Paint()
          ..color = const Color(0xFFCCFF66).withOpacity(opacity * 0.28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );

      // Bright core
      canvas.drawCircle(
        Offset(x, y),
        dotRadius,
        Paint()..color = const Color(0xFFEEFF99).withOpacity(opacity),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FireflyPainter old) => old.phase != phase;
}
