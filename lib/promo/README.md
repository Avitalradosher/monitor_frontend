# Promo mode

Run from the frontend root:

```sh
flutter run --release --dart-define=PROMO_MODE=true
```

`PROMO_MODE` is separate from `QA_SKIP`; it also enables hidden double-tap trail
selection, so filming does not require completion of previous steps.

- Quality practice records 10 net seconds (plus the existing 3-second warmup and
  1-second tail). Normal and QA-only builds retain 5 net seconds.
- Both good and bad result screens replay every returned signal sample through a
  five-second viewport at 75% speed, with global amplitude scaling. Quality
  playback loops silently; results retain their actual quality label and hints.
- Fingerprints are 48px in promo mode. The third successful result retains the
  signal and three filled fingerprints; Continue opens tutorial completion.
- Trail step 1 replaces the assessment with a 20-net-second recording, then a
  clean monitor replay. The 100px heart crossfades every 1.5 seconds, independently
  of the peaks, above a 190px trace with a 52px gap. Each detected peak
  triggers a beep when entering at the right edge. After the final samples leave
  the viewport, Restart appears and replays the same recording.
- Monitor replay never saves or completes a pre-assessment. Leave and double-tap
  another trail step to continue filming. Other actual session saves are unchanged.
- Playback pauses in the background. Device audio latency and actual camera
  recording must be checked on a phone. A response without a signal offers Retry;
  no synthetic waveform substitutes for missing capture data.

Tests: `flutter test --dart-define=PROMO_MODE=true test/promo_mode_test.dart`.
Run the same file without the define to check normal tutorial behavior.

The promo bottom menu includes an image icon for Score preview. Choose any whole
score from 0 to 100, then Preview to run the existing image-unblur reveal. The back
arrow returns to the menu after the animation. Previewing does not save a score
or complete a trail step, and the button is absent from normal/QA-only builds.
