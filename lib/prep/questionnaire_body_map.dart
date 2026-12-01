import 'package:flutter/material.dart';
import 'package:heart_feedback/l10n/l10n.dart';

class QuestionnaireBodyMap extends StatefulWidget {
  const QuestionnaireBodyMap({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final Map<String, dynamic>? value;
  final bool enabled;
  final ValueChanged<Map<String, dynamic>?> onChanged;

  @override
  State<QuestionnaireBodyMap> createState() => _QuestionnaireBodyMapState();
}

class _QuestionnaireBodyMapState extends State<QuestionnaireBodyMap> {
  bool _mostPainful = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Offset point(Object? raw) {
      final values = raw as List;
      return Offset(
          (values[0] as num).toDouble(), (values[1] as num).toDouble());
    }

    final areas = ((widget.value?['areas'] as List?) ?? []).map(point).toList();
    final rawWorst = widget.value?['worst'];
    final worst = rawWorst == null ? null : point(rawWorst);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text(l10n.researchQuestionnairePainAreas),
              selected: !_mostPainful,
              onSelected: widget.enabled
                  ? (_) => setState(() => _mostPainful = false)
                  : null,
            ),
            ChoiceChip(
              label: Text(l10n.researchQuestionnaireWorstPain),
              selected: _mostPainful,
              onSelected: widget.enabled
                  ? (_) => setState(() => _mostPainful = true)
                  : null,
            ),
            TextButton(
              onPressed: areas.isNotEmpty && widget.enabled
                  ? () => widget.onChanged(null)
                  : null,
              child: Text(l10n.researchQuestionnaireClearMap),
            ),
          ],
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: AspectRatio(
            aspectRatio: 307 / 240,
            child: LayoutBuilder(
              builder: (context, bounds) {
                final size = bounds.biggest;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: !widget.enabled
                      ? null
                      : (event) {
                          final local = Offset(
                            (event.localPosition.dx / size.width)
                                .clamp(0.0, 1.0),
                            (event.localPosition.dy / size.height)
                                .clamp(0.0, 1.0),
                          );
                          final nearby = areas
                              .indexWhere((p) => (p - local).distance < 0.035);
                          var nextWorst = worst;
                          if (_mostPainful) {
                            if (nearby >= 0) {
                              nextWorst = areas[nearby];
                            } else if (areas.length < 100) {
                              areas.add(local);
                              nextWorst = local;
                            }
                          } else if (nearby >= 0) {
                            if (areas.removeAt(nearby) == worst)
                              nextWorst = null;
                          } else if (areas.length < 100) {
                            areas.add(local);
                          }
                          widget.onChanged(areas.isEmpty
                              ? null
                              : {
                                  'areas': [
                                    for (final p in areas) [p.dx, p.dy]
                                  ],
                                  if (nextWorst != null)
                                    'worst': [nextWorst.dx, nextWorst.dy],
                                });
                        },
                  child: ClipRect(
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: size.width * 268 / 307,
                          child: Image.asset('assets/bpi_body_map.png',
                              fit: BoxFit.fill),
                        ),
                        for (final p in areas)
                          Positioned(
                            left: p.dx * size.width - 10,
                            top: p.dy * size.height - 10,
                            child: Icon(
                              p == worst ? Icons.close : Icons.circle,
                              size: 20,
                              color: Colors.red.shade800,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
