/// Saved reports are parsed defensively to support older Firebase records.
Map<String, dynamic> reportMap(Object? value) => value is Map
    ? value.map((key, value) => MapEntry('$key', value))
    : <String, dynamic>{};

Iterable<dynamic> reportValues(Object? value) => value is Map
    ? value.values
    : value is List
    ? value
    : const [];

int reportInt(Object? value) => value is num ? value.toInt() : 0;

class HeartSample {
  const HeartSample(this.at, this.bpm);
  final DateTime at;
  final int bpm;
}

class MemberReport {
  MemberReport(this.id, this.name, this.position, this.samples);
  final String id, name, position;
  final List<HeartSample> samples;
  double get average => samples.isEmpty
      ? 0
      : samples.fold<int>(0, (sum, s) => sum + s.bpm) / samples.length;
  int get minimum => samples.map((s) => s.bpm).reduce((a, b) => a < b ? a : b);
  int get maximum => samples.map((s) => s.bpm).reduce((a, b) => a > b ? a : b);
}

class MissionReport {
  MissionReport({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.elapsedSeconds,
    required this.feedback,
    required this.members,
  });
  final String id, feedback;
  final DateTime? startedAt, endedAt;
  final int elapsedSeconds;
  final List<MemberReport> members;

  /// Training date: start time, or end time for records without a start.
  DateTime? get date => startedAt ?? endedAt;

  factory MissionReport.fromJson(String id, Object? value) {
    final data = reportMap(value);
    DateTime? date(String key) {
      final ms = reportInt(data[key]);
      return ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
    }

    final profiles = reportMap(data['memberProfiles']);
    final ids = <String>{
      ...reportValues(data['memberIds']).whereType<String>(),
      ...profiles.keys.where((id) => id != '_empty'),
    };
    final readings = <String, Map<int, HeartSample>>{};
    for (final raw in reportValues(data['vitalHistory'])) {
      final row = reportMap(raw);
      final memberId = '${row['memberId'] ?? ''}';
      if (memberId.isEmpty) continue;
      ids.add(memberId);
      final bpm = reportInt(row['heartRate']);
      final time = reportInt(row['recordedAt']);
      // Repeated device snapshots must not overweight the average.
      if (bpm <= 0 ||
          bpm > 250 ||
          time <= 0 ||
          row['worn'] == false ||
          row['appActive'] == false) {
        continue;
      }
      readings.putIfAbsent(memberId, () => {})[time] = HeartSample(
        DateTime.fromMillisecondsSinceEpoch(time),
        bpm,
      );
    }
    final sortedIds = ids.toList()..sort();
    return MissionReport(
      id: id,
      startedAt: date('startedAt'),
      endedAt: date('endedAt'),
      elapsedSeconds: reportInt(data['elapsedSeconds']),
      feedback: '${data['feedback'] ?? ''}'.trim(),
      members: sortedIds.map((id) {
        final profile = reportMap(profiles[id]);
        final samples = readings[id]?.values.toList() ?? <HeartSample>[];
        samples.sort((a, b) => a.at.compareTo(b.at));
        return MemberReport(
          id,
          '${profile['name'] ?? id}',
          '${profile['position'] ?? profile['role'] ?? 'ไม่ระบุตำแหน่ง'}',
          samples,
        );
      }).toList(),
    );
  }
}
