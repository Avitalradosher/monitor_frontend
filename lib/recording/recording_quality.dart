enum RecordingQuality { notReading, good, bad, unknown }

/// Interprets the measurement flags shared by calibration and study flows.
RecordingQuality parseRecordingQuality(Map<String, dynamic>? result) {
  if (result == null || result['not_reading'] == true) {
    return RecordingQuality.notReading;
  }
  return switch (result['quality_label']?.toString()) {
    'good' => RecordingQuality.good,
    'bad' => RecordingQuality.bad,
    _ => RecordingQuality.unknown,
  };
}
