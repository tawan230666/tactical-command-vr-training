import 'package:equatable/equatable.dart';

enum RiskLevel { normal, watch, critical }

enum OfflineReason { none, noDevice, appClosed, notWorn, stale }

class VitalReading extends Equatable {
  const VitalReading({
    required this.memberId,
    required this.heartRate,
    required this.systolic,
    required this.diastolic,
    required this.stress,
    required this.bloodOxygen,
    required this.bodyTemperature,
    required this.latitude,
    required this.longitude,
    required this.floor,
    required this.zone,
    required this.watchBattery,
    required this.signalStrength,
    required this.recordedAt,
    this.deviceId = '',
    this.worn = true,
    this.appActive = true,
  });

  final String memberId;
  final int heartRate;
  final int systolic;
  final int diastolic;
  final int stress;
  final int bloodOxygen;
  final double bodyTemperature;
  final double latitude;
  final double longitude;
  final int floor;
  final String zone;
  final int watchBattery;
  final int signalStrength;
  final DateTime recordedAt;
  final String deviceId;
  final bool worn;
  final bool appActive;

  bool isOnlineAt(DateTime now) =>
      appActive &&
      worn &&
      now.difference(recordedAt) <= const Duration(seconds: 30);

  OfflineReason offlineReasonAt(DateTime now) {
    if (!appActive) return OfflineReason.appClosed;
    if (!worn) return OfflineReason.notWorn;
    if (now.difference(recordedAt) > const Duration(seconds: 30)) {
      return OfflineReason.stale;
    }
    return OfflineReason.none;
  }

  String get pressure => '$systolic/$diastolic';

  RiskLevel get risk {
    // Heart rate alone represents physical load, not emotion. Context-aware
    // evaluation (rest/moving/running + personal baseline) is applied by UI.
    if (heartRate >= 180) {
      return RiskLevel.critical;
    }
    if (heartRate >= 150) {
      return RiskLevel.watch;
    }
    return RiskLevel.normal;
  }

  Map<String, Object?> toJson() => {
    'memberId': memberId,
    'heartRate': heartRate,
    'systolic': systolic,
    'diastolic': diastolic,
    'stress': stress,
    'bloodOxygen': bloodOxygen,
    'bodyTemperature': bodyTemperature,
    'latitude': latitude,
    'longitude': longitude,
    'floor': floor,
    'zone': zone,
    'watchBattery': watchBattery,
    'signalStrength': signalStrength,
    'recordedAt': recordedAt.millisecondsSinceEpoch,
    'deviceId': deviceId,
    'worn': worn,
    'appActive': appActive,
  };

  @override
  List<Object> get props => [
    memberId,
    heartRate,
    systolic,
    diastolic,
    stress,
    bloodOxygen,
    bodyTemperature,
    latitude,
    longitude,
    floor,
    zone,
    watchBattery,
    signalStrength,
    recordedAt,
    deviceId,
    worn,
    appActive,
  ];
}

class TrainingMember extends Equatable {
  const TrainingMember({
    required this.id,
    required this.name,
    required this.role,
  });
  final String id;
  final String name;
  final String role;

  @override
  List<Object> get props => [id, name, role];
}

class VitalAlert extends Equatable {
  const VitalAlert({required this.reading, required this.message});
  final VitalReading reading;
  final String message;

  @override
  List<Object> get props => [reading, message];
}
