# Game and progress

`forest_trail_screen.dart` renders the ten-step journey and orchestrates server progress: PRE, sessions 1–8, POST. It launches `AssessmentScreen`, `ProtocolFlowScreen`, or `ControlProtocolFlowScreen`; Training mode follows the server assignment. In debug or `QA_SKIP=true` builds, a hidden double-tap selects any step, moves the glow to it, unlocks it, and reveals its normal Start control. Start launches the selected step without completing earlier steps. Unlocks last only while this trail screen is mounted and do not rewrite completion timestamps. Normal builds retain the 24-hour gates. Session results are saved through `ExperimentStore` before advancing server progress.

`session_score.dart` contains the shared count/confidence calculation. `score_reveal_screen.dart` presents scores. `signal_chart_painter.dart` is used by calibration practice. `trail_unlock_store.dart` supports local trail state.

Tests cover count scoring, protocol models, and assessment models. See `../experiment/README.md` for persistence and `../../docs/protocol.md` for the protocol.

`PROMO_MODE=true` replaces trail step 1 with capture and monitor replay without assessment persistence, and enables hidden step selection. See [`../promo/README.md`](../promo/README.md).
