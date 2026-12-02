# CameraX for Heart Monitor

Runtime sources from Flutter's [camera_android_camerax 0.7.6+1](https://pub.dev/packages/camera_android_camerax/versions/0.7.6%2B1), with the upstream license retained.

Heart Monitor calls `prepareForVideoRecording()` on Android before enabling the torch. The preparation binds preview, image analysis and recording together. Unsupported combinations restore the original preview configuration. On a shared session, stopping frame analysis closes unused frames without copying their pixels. Starting and stopping recording keep both use cases bound. The shared mode is only kept after the first analysis frame arrives.

Build with `--dart-define=ANDROID_SEPARATE_CAMERA_SESSION=true` to exercise the original recording path.
