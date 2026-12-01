import 'package:flutter/material.dart';
import 'package:heart_feedback/game/score_reveal_screen.dart';
import 'package:heart_feedback/l10n/l10n.dart';

/// Standalone filming preview. Never completes a session or saves a score.
Future<void> openPromoScorePreview(BuildContext context) async {
  final hebrew = context.l10n.localeName.startsWith('he');
  var score = 100;
  final selected = await showDialog<int>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(hebrew ? 'תצוגה מקדימה של הציון' : 'Score preview'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$score%', style: const TextStyle(fontSize: 32)),
            Slider(
              value: score.toDouble(),
              min: 0,
              max: 100,
              divisions: 100,
              label: '$score%',
              onChanged: (value) => setState(() => score = value.round()),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(hebrew ? 'ביטול' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, score),
            child: Text(hebrew ? 'הצגה' : 'Preview'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted || selected == null) return;
  await Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (previewContext) => ScoreRevealScreen(
      roundScore: selected,
      showBackToMenu: true,
      onBackToMenu: () => Navigator.of(previewContext).pop(),
    ),
  ));
}
