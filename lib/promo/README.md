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
- Trail step 1 opens the PRE assessment, including in promo mode.
- Playback pauses in the background. Device audio latency and actual camera
  recording must be checked on a phone. A response without a signal offers Retry;
  no synthetic waveform substitutes for missing capture data.

Tests: `flutter test --dart-define=PROMO_MODE=true test/promo_mode_test.dart`.
Run the same file without the define to check normal tutorial behavior.
