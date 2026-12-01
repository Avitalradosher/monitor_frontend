# Experiment

`ExperimentApi` sends participant, progress, profile, questionnaire, schedule, assessment and training-session requests to `/data/*` on the same host as video processing.

`ExperimentStore` is a ChangeNotifier with a SharedPreferences cache. The server is the source of truth; installation UUID comes from `PulseGuideProgressStore`. A failed refresh can return cached progress; saves return failure when the API fails.

`experiment_models.dart` decodes server progress including neutral `training_mode` (`ppg`/`audio`). `assessment_screen.dart` runs the same nine-trial PRE/POST sequence for both arms. `assessment_models.dart` defines the recording schedule and scoring.

PRE/POST have three count trials followed by six rhythm matches. See `../../docs/protocol.md`. SQL migrations and API setup are documented in the backend's `docs/experiment-db.md`.
