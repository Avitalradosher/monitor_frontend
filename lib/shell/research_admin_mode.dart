import 'package:shared_preferences/shared_preferences.dart';

class ResearchAdminMode {
  ResearchAdminMode._();
  static final instance = ResearchAdminMode._();

  static const _key = 'research_admin_training_mode';
  String? _trainingMode;

  String? get trainingMode => _trainingMode;
  bool get isActive => _trainingMode != null;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_key);
    _trainingMode = stored == 'ppg' || stored == 'audio' ? stored : null;
  }

  Future<bool> setTrainingMode(String mode) async {
    if (mode != 'ppg' && mode != 'audio') return false;
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, mode)) return false;
    _trainingMode = mode;
    return true;
  }

  Future<bool> exit() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_key)) return false;
    _trainingMode = null;
    return true;
  }
}
