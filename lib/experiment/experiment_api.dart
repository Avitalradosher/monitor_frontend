import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:heart_feedback/recording/stage_measurement.dart';
import 'package:heart_feedback/experiment/experiment_models.dart';
import 'package:heart_feedback/recording/backend_connection.dart';
import 'package:heart_feedback/recording/process_video_client.dart';
import 'package:http/http.dart' as http;

/// HTTPS client for experiment /data/* endpoints (same host as process_video).
class ExperimentApi {
  ExperimentApi._();
  static final ExperimentApi instance = ExperimentApi._();

  static const Duration _timeout = Duration(seconds: 45);

  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse('$processVideoApiBase$path')
        .replace(queryParameters: query);
  }

  Future<ExperimentProgress?> bootstrap(String clientInstallId) async {
    if (!BackendConnection.isRecentlyWarm) {
      await BackendConnection.establishConnectionInBackground();
    }
    try {
      final response = await http
          .post(
            _uri('/data/bootstrap'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'client_install_id': clientInstallId}),
          )
          .timeout(_timeout);
      return _decodeProgress(response);
    } catch (e) {
      debugPrint('experiment bootstrap failed: $e');
      return null;
    }
  }

  Future<bool> activateResearchAdmin(
      String clientInstallId, String password) async {
    try {
      final response = await http
          .post(
            _uri('/data/research-admin/activate'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(
                {'client_install_id': clientInstallId, 'password': password}),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) return false;
      final data = jsonDecode(response.body);
      return data is Map<String, dynamic> && data['is_research_admin'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<ExperimentProgress?> fetchProgress(String clientInstallId) async {
    try {
      final response = await http
          .get(
            _uri('/data/progress', {'client_install_id': clientInstallId}),
          )
          .timeout(_timeout);
      return _decodeProgress(response);
    } catch (e) {
      debugPrint('experiment progress failed: $e');
      return null;
    }
  }

  Future<ExperimentProgress?> saveAssessment({
    required String clientInstallId,
    required int trialId,
    required String phase,
    double? heartbeatScore,
    double? questionnaireScore,
    List<StageMeasurement> measurements = const [],
  }) async {
    try {
      final response = await http
          .post(
            _uri('/data/assessments'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'client_install_id': clientInstallId,
              'trial_id': trialId,
              'phase': phase,
              'require_baseline': true,
              if (heartbeatScore != null) 'heartbeat_score': heartbeatScore,
              if (questionnaireScore != null)
                'questionnaire_score': questionnaireScore,
              'measurements': measurements.map((m) => m.toJson()).toList(),
            }),
          )
          .timeout(_timeout);
      return _decodeProgress(response);
    } catch (e) {
      debugPrint('experiment saveAssessment failed: $e');
      return null;
    }
  }

  Future<ExperimentProgress?> saveSession({
    required String clientInstallId,
    required int trialId,
    required int sessionNumber,
    required int score,
    double? accuracy,
    List<StageMeasurement> measurements = const [],
    double? durationSeconds,
  }) async {
    try {
      final response = await http
          .post(
            _uri('/data/sessions'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'client_install_id': clientInstallId,
              'trial_id': trialId,
              'session_number': sessionNumber,
              'score': score,
              if (accuracy != null) 'accuracy': accuracy,
              'measurements': measurements.map((m) => m.toJson()).toList(),
              if (durationSeconds != null) 'duration_seconds': durationSeconds,
              'completed_at': DateTime.now().toUtc().toIso8601String(),
            }),
          )
          .timeout(_timeout);
      return _decodeProgress(response);
    } catch (e) {
      debugPrint('experiment saveSession failed: $e');
      return null;
    }
  }

  Future<ExperimentProgress?> updateParticipantProfile({
    required String clientInstallId,
    String? firstName,
    String? lastName,
    String? phone,
    String? name,
    int? age,
  }) async {
    try {
      final response = await http
          .patch(
            _uri('/data/participants/me'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'client_install_id': clientInstallId,
              if (firstName != null) 'first_name': firstName,
              if (lastName != null) 'last_name': lastName,
              if (phone != null) 'phone': phone,
              if (name != null) 'name': name,
              if (age != null) 'age': age,
            }),
          )
          .timeout(_timeout);
      return _decodeProgress(response);
    } catch (e) {
      debugPrint('experiment updateParticipantProfile failed: $e');
      return null;
    }
  }

  Future<ExperimentProgress?> saveAppreciation({
    required String clientInstallId,
    required int trialId,
    required String phase,
    required List<Map<String, dynamic>> answers,
  }) async {
    try {
      final response = await http
          .post(
            _uri('/data/appreciations'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'client_install_id': clientInstallId,
              'trial_id': trialId,
              'phase': phase,
              'answers': answers,
            }),
          )
          .timeout(_timeout);
      return _decodeProgress(response);
    } catch (e) {
      debugPrint('experiment saveAppreciation failed: $e');
      return null;
    }
  }

  Future<ExperimentProgress?> saveSessionSchedule({
    required String clientInstallId,
    required int trialId,
    required List<Map<String, dynamic>> slots,
  }) async {
    try {
      final response = await http
          .put(
            _uri('/data/session-schedule'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'client_install_id': clientInstallId,
              'trial_id': trialId,
              'slots': slots,
            }),
          )
          .timeout(_timeout);
      return _decodeProgress(response);
    } catch (e) {
      debugPrint('experiment saveSessionSchedule failed: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> researchQuestionnaire({
    required String clientInstallId,
    required int trialId,
    required String phase,
    Map<String, dynamic>? draft,
    bool preview = false,
  }) async {
    try {
      const path = '/data/research-questionnaires';
      final request = draft == null
          ? http.get(
              _uri(path, {
                'trial_id': '$trialId',
                'phase': phase,
                if (preview) 'preview': 'true',
              }),
              headers: {'X-Client-Install-Id': clientInstallId},
            )
          : http.put(
              _uri(path),
              headers: {
                'Content-Type': 'application/json',
                'X-Client-Install-Id': clientInstallId,
              },
              body: jsonEncode({'trial_id': trialId, 'phase': phase, ...draft}),
            );
      final response = await request.timeout(_timeout);
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  ExperimentProgress? _decodeProgress(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      debugPrint('experiment API request failed: HTTP ${response.statusCode}');
      return null;
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) return null;
    return ExperimentProgress.fromJson(Map<String, dynamic>.from(decoded));
  }
}
