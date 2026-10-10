import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tactical_command/training/models.dart';
import 'package:tactical_command/training/training_bloc.dart';
import 'package:tactical_command/training/training_repository.dart';

class _Repository implements TrainingRepository {
  final controller = StreamController<List<VitalReading>>.broadcast();
  List<VitalReading>? savedHistory;
  String? savedFeedback;
  int? savedElapsedSeconds;

  @override
  Stream<List<VitalReading>> watchVitals() => controller.stream;

  @override
  Future<void> pairDevice(String memberId, String qrPayload) async {}

  @override
  Future<String> saveMission(
    List<VitalReading> history,
    String feedback, {
    required int elapsedSeconds,
  }) async {
    savedHistory = history;
    savedFeedback = feedback;
    savedElapsedSeconds = elapsedSeconds;
    return 'mission-test';
  }

  @override
  Future<void> dispose() => controller.close();
}

VitalReading _reading({required bool active}) => VitalReading(
  memberId: 'A-01',
  heartRate: 82,
  systolic: 0,
  diastolic: 0,
  stress: 0,
  bloodOxygen: 0,
  bodyTemperature: 0,
  latitude: 0,
  longitude: 0,
  floor: 0,
  zone: 'ไม่มีข้อมูลตำแหน่ง',
  watchBattery: 80,
  signalStrength: 4,
  recordedAt: DateTime.now(),
  deviceId: 'bip6-01',
  worn: true,
  appActive: active,
);

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  test('mission timer can start before a watch connects', () async {
    final repository = _Repository();
    final bloc = TrainingBloc(repository)..add(const TrainingStarted());
    await _flush();

    bloc.add(const MissionPauseToggled());
    await _flush();
    bloc.add(const MissionTicked());
    await _flush();

    expect(bloc.state.paused, isFalse);
    expect(bloc.state.elapsedSeconds, 1);
    await bloc.close();
  });

  test('offline pauses and reconnect waits for resume or restart', () async {
    final repository = _Repository();
    final bloc = TrainingBloc(repository)..add(const TrainingStarted());
    await _flush();

    repository.controller.add([_reading(active: true)]);
    await _flush();
    expect(bloc.state.deviceOnline, isTrue);
    expect(bloc.state.paused, isFalse);

    bloc.add(const MissionTicked());
    await _flush();
    expect(bloc.state.elapsedSeconds, 1);

    repository.controller.add([_reading(active: false)]);
    await _flush();
    expect(bloc.state.deviceOnline, isFalse);
    expect(bloc.state.paused, isTrue);
    expect(bloc.state.awaitingResumeChoice, isTrue);

    repository.controller.add([_reading(active: true)]);
    await _flush();
    expect(bloc.state.deviceOnline, isTrue);
    expect(bloc.state.paused, isTrue);

    bloc.add(const MissionResumed());
    await _flush();
    expect(bloc.state.paused, isFalse);
    expect(bloc.state.elapsedSeconds, 1);

    repository.controller.add([_reading(active: false)]);
    await _flush();
    repository.controller.add([_reading(active: true)]);
    await _flush();
    bloc.add(const MissionRestarted());
    await _flush();
    expect(bloc.state.elapsedSeconds, 0);
    expect(bloc.state.paused, isTrue);
    expect(bloc.state.awaitingResumeChoice, isFalse);

    await bloc.close();
  });

  test('ending a mission persists its complete report', () async {
    final repository = _Repository();
    final bloc = TrainingBloc(repository)..add(const TrainingStarted());
    await _flush();

    repository.controller.add([_reading(active: true)]);
    await _flush();
    repository.controller.add([_reading(active: true)]);
    bloc.add(const FeedbackChanged('ทำงานเป็นทีมได้ดี'));
    bloc.add(const MissionTicked());
    await _flush();

    bloc.add(const MissionEnded());
    await _flush();

    expect(repository.savedHistory, isNotEmpty);
    expect(repository.savedFeedback, 'ทำงานเป็นทีมได้ดี');
    expect(repository.savedElapsedSeconds, 1);
    expect(bloc.state.ended, isTrue);
    expect(bloc.state.savedMissionId, 'mission-test');
    expect(bloc.state.saving, isFalse);

    final oldHistory = bloc.state.history;
    repository.controller.add([_reading(active: true)]);
    await _flush();
    expect(bloc.state.history, oldHistory);
    bloc.add(const MissionPauseToggled());
    await _flush();
    expect(bloc.state.history, isEmpty);
    expect(bloc.state.elapsedSeconds, 0);
    expect(bloc.state.feedback, isEmpty);
    expect(bloc.state.savedMissionId, isEmpty);
    expect(bloc.state.ended, isFalse);
    expect(bloc.state.paused, isFalse);
    await bloc.close();
  });
}
