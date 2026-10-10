import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import 'models.dart';
import 'training_repository.dart';

class FirebaseTrainingRepository implements TrainingRepository {
  FirebaseTrainingRepository({
    required FirebaseDatabase database,
    required FirebaseAuth auth,
  }) : this._(database, auth);

  FirebaseTrainingRepository._(this._database, this._auth);

  final FirebaseDatabase _database;
  final FirebaseAuth _auth;
  final _controller = StreamController<List<VitalReading>>.broadcast();
  StreamSubscription<DatabaseEvent>? _liveSubscription;
  StreamSubscription<DatabaseEvent>? _registrationSubscription;
  Timer? _freshnessTimer;
  List<VitalReading> _latest = const [];

  @override
  Stream<List<VitalReading>> watchVitals() {
    _liveSubscription ??= _database.ref('liveDevices').onValue.listen(
      (event) {
        _latest = _parseReadings(event.snapshot.value);
        _emit();
      },
      onError: _controller.addError,
    );
    _registrationSubscription ??= _database
        .ref('deviceRegistrations')
        .onValue
        .listen((event) => _pairA01(event.snapshot.value));
    _freshnessTimer ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => _emit(),
    );
    return _controller.stream;
  }

  List<VitalReading> _parseReadings(Object? value) {
    if (value is! Map) return const [];
    final readings = <VitalReading>[];
    for (final entry in value.entries) {
      if (entry.value is! Map) continue;
      final data = Map<Object?, Object?>.from(entry.value as Map);
      final timestamp = _asInt(data['lastSeen']);
      readings.add(
        VitalReading(
          memberId: '${data['memberId'] ?? entry.key}',
          heartRate: _asInt(data['heartRate']),
          systolic: _asInt(data['systolic']),
          diastolic: _asInt(data['diastolic']),
          stress: _asInt(data['stress']),
          bloodOxygen: _asInt(data['bloodOxygen']),
          bodyTemperature: _asDouble(data['bodyTemperature']),
          latitude: _asDouble(data['latitude']),
          longitude: _asDouble(data['longitude']),
          floor: _asInt(data['floor']),
          zone: '${data['zone'] ?? 'ยังไม่มีตำแหน่ง'}',
          watchBattery: _asInt(data['battery']),
          signalStrength: _asInt(data['signalStrength']).clamp(0, 4),
          recordedAt: timestamp > 0
              ? DateTime.fromMillisecondsSinceEpoch(timestamp)
              : DateTime.fromMillisecondsSinceEpoch(0),
          deviceId: '${data['deviceId'] ?? ''}',
          worn: data['worn'] == true,
          appActive: data['appActive'] != false,
        ),
      );
    }
    return readings;
  }

  int _asInt(Object? value) => value is num ? value.toInt() : 0;
  double _asDouble(Object? value) => value is num ? value.toDouble() : 0;

  @override
  Future<void> pairDevice(String memberId, String qrPayload) async {
    final registrationId = _registrationIdFromQr(qrPayload);
    if (registrationId == null || registrationId.isEmpty) {
      throw const FormatException('QR code ไม่ถูกต้องหรือหมดอายุ');
    }
    final snapshot = await _database
        .ref('deviceRegistrations/$registrationId')
        .get();
    if (!snapshot.exists || snapshot.value is! Map) {
      throw const FormatException('ไม่พบอุปกรณ์ที่ลงทะเบียน');
    }
    final registration = Map<Object?, Object?>.from(snapshot.value as Map);
    if (registration['memberId'] != memberId ||
        registration['deviceId'] != 'bip6-01') {
      throw const FormatException('QR นี้ไม่ใช่ Bip 6 ของผู้ฝึกที่เลือก');
    }
    await _database.ref('deviceBindings/$memberId').set(registrationId);
  }

  String? _registrationIdFromQr(String payload) {
    final value = payload.trim();
    final uri = Uri.tryParse(value);
    if (uri != null && uri.queryParameters['registrationId'] != null) {
      return uri.queryParameters['registrationId'];
    }
    try {
      final json = jsonDecode(value);
      if (json is Map && json['registrationId'] is String) {
        return json['registrationId'] as String;
      }
    } on FormatException {
      // รองรับ QR แบบ registration id ล้วนสำหรับการกรอกโค้ดด้วยตนเอง
    }
    return RegExp(r'^[A-Za-z0-9_-]{8,128}$').hasMatch(value) ? value : null;
  }

  Future<void> _pairA01(Object? value) async {
    if (_auth.currentUser == null || value is! Map || value.isEmpty) return;
    final binding = await _database.ref('deviceBindings/A-01').get();
    if (binding.exists) return;
    for (final entry in value.entries) {
      if (entry.value is! Map) continue;
      final registration = Map<Object?, Object?>.from(entry.value as Map);
      if (registration['memberId'] == 'A-01' &&
          registration['deviceId'] == 'bip6-01') {
        await _database.ref('deviceBindings/A-01').set('${entry.key}');
        return;
      }
    }
  }

  void _emit() {
    if (!_controller.isClosed) _controller.add(List.unmodifiable(_latest));
  }

  @override
  Future<String> saveMission(
    List<VitalReading> history,
    String feedback, {
    required int elapsedSeconds,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('กรุณาเข้าสู่ระบบก่อนบันทึกภารกิจ');
    final mission = _database.ref('missions').push();
    final missionId = mission.key;
    if (missionId == null) throw StateError('ไม่สามารถสร้างรหัสภารกิจได้');
    final memberIds = <String>{
      'A-01',
      'A-02',
      'A-03',
      'A-04',
      ...history.map((reading) => reading.memberId),
    }.toList()..sort();
    final readings = <String, Object?>{};
    for (var index = 0; index < history.length; index++) {
      readings[index.toString().padLeft(6, '0')] = history[index].toJson();
    }
    final membersSnapshot = await _database.ref('members').get();
    final memberProfiles = <String, Object?>{};
    if (membersSnapshot.value is Map) {
      final members = Map<Object?, Object?>.from(membersSnapshot.value as Map);
      for (final memberId in memberIds) {
        final profile = members[memberId];
        if (profile is Map) {
          memberProfiles[memberId] = Map<Object?, Object?>.from(profile);
        }
      }
    }
    await mission.set({
      'id': missionId,
      'evaluatorId': user.uid,
      'feedback': feedback.trim(),
      'status': 'completed',
      'startedAt': history.isEmpty
          ? ServerValue.timestamp
          : history.first.recordedAt.millisecondsSinceEpoch,
      'endedAt': ServerValue.timestamp,
      'elapsedSeconds': elapsedSeconds,
      'readingCount': history.length,
      'memberIds': memberIds,
      'memberProfiles': memberProfiles.isEmpty
          ? {'_empty': true}
          : memberProfiles,
      // Realtime Database removes empty maps. Keep an explicit marker so an
      // intentionally empty mission still has a valid, inspectable history.
      'vitalHistory': readings.isEmpty ? {'_empty': true} : readings,
    });
    return missionId;
  }

  @override
  Future<void> dispose() async {
    _freshnessTimer?.cancel();
    await _liveSubscription?.cancel();
    await _registrationSubscription?.cancel();
    await _controller.close();
  }
}
