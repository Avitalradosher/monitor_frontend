import 'package:heart_feedback/shell/app_design.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:heart_feedback/calibration/pulse_guide_assets.dart';
import 'package:heart_feedback/l10n/l10n.dart';
import 'package:heart_feedback/shell/app_colors.dart';

/// Step illustration used on recording screens (idle / finger-wait).
class RecordingStepIllustration extends StatelessWidget {
  final String assetPath;
  final double height;

  const RecordingStepIllustration({
    super.key,
    required this.assetPath,
    this.height = 220,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: brightenGuideImage(
        Image.asset(
          assetPath,
          height: height,
          width: double.infinity,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

/// Small step 3 image for bad-reading notes.
class BadReadingStepHint extends StatelessWidget {
  final double height;
  final double? width;

  const BadReadingStepHint({super.key, this.height = 110, this.width});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: brightenGuideImage(
        Image.asset(
          PulseGuideAssets.step3,
          height: height,
          width: width,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

Future<void> showBadReadingNote(
  BuildContext context, {
  String? actionLabel,
}) {
  final l10n = context.l10n;
  final label = actionLabel ?? l10n.tryAgain;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: Colors.grey[900],
      contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.readingError,
              style: const TextStyle(
                color: Colors.white,
                fontSize: AppType.body,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            const BadReadingStepHint(width: 260),
            const SizedBox(height: 12),
            Text(
              l10n.badReadingDialogBody,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: AppType.secondary,
                height: 1.35,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(label),
        ),
      ],
    ),
  );
}

/// Circular camera preview for recording screens.
class RecordingCornerPreview extends StatelessWidget {
  final CameraController controller;
  final double size;

  const RecordingCornerPreview({
    super.key,
    required this.controller,
    this.size = 96,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
            color: AppColors.accent.withValues(alpha: 0.7), width: 2.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipOval(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: controller.value.previewSize?.height ?? size,
            height: controller.value.previewSize?.width ?? size,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }
}

/// Camera preview above the step illustration (not overlapping).
class RecordingGuideWithPreview extends StatelessWidget {
  final String assetPath;
  final CameraController? controller;
  final double imageHeight;
  final double previewSize;

  const RecordingGuideWithPreview({
    super.key,
    required this.assetPath,
    this.controller,
    this.imageHeight = 175,
    this.previewSize = 96,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (controller != null) ...[
          RecordingCornerPreview(controller: controller!, size: previewSize),
          const SizedBox(height: 22),
        ],
        RecordingStepIllustration(
          assetPath: assetPath,
          height: imageHeight,
        ),
      ],
    );
  }
}

class RecordingProcessingBody extends StatelessWidget {
  const RecordingProcessingBody({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('⏳', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 28),
            const CircularProgressIndicator(color: Colors.white),
            const SizedBox(height: 28),
            Text(
              message,
              style:
                  const TextStyle(color: Colors.white, fontSize: AppType.body),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class RecordingCaptureBody extends StatelessWidget {
  const RecordingCaptureBody({
    super.key,
    required this.caption,
    required this.previewController,
    required this.guideImageHeight,
    required this.previewSize,
    required this.isRecording,
    required this.isAwaitingFinger,
    required this.showWrongCameraHint,
    required this.heartFrame,
  });

  final String caption;
  final CameraController? previewController;
  final double guideImageHeight;
  final double previewSize;
  final bool isRecording;
  final bool isAwaitingFinger;
  final bool showWrongCameraHint;
  final int heartFrame;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (!isRecording) ...[
          RecordingGuideWithPreview(
            assetPath: isAwaitingFinger
                ? PulseGuideAssets.step3
                : PulseGuideAssets.step2,
            controller: previewController,
            imageHeight: guideImageHeight,
            previewSize: previewSize,
          ),
          const SizedBox(height: 20),
          Text(
            caption,
            style: TextStyle(
              color:
                  showWrongCameraHint ? AppColors.accentMuted : Colors.white70,
              fontSize: AppType.body,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
        ],
        if (isRecording)
          Column(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 800),
                transitionBuilder: (child, animation) =>
                    FadeTransition(opacity: animation, child: child),
                child: Image.asset(
                  'assets/heart$heartFrame.png',
                  key: ValueKey<int>(heartFrame),
                  width: 100,
                  height: 100,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        if (isAwaitingFinger) ...[
          if (!showWrongCameraHint) ...[
            const CircularProgressIndicator(color: Colors.white54),
            const SizedBox(height: 24),
          ],
        ],
      ],
    );
  }
}
