import 'dart:async';
import 'dart:math';

import 'models.dart';

abstract interface class TrainingRepository {
  Stream<List<VitalReading>> watchVitals();
  Future<void> pairDevice(String memberId, String qrPayload);
  Future<String> saveMission(
    List<VitalReading> history,
    String feedback, {
    required int elapsedSeconds,
  });
  Future<void> dispose();
}

/// ใช้สาธิตต้นแบบโดยมี contract เดียวกับ repository ที่เชื่อม Firebase จริง
class SimulatedTrainingRepository implements TrainingRepository {
  SimulatedTrainingRepository({Random? random}) : _random = random ?? Random();

  final Random _random;
  final _controller = StreamController<List<VitalReading>>.broadcast();
  Timer? _timer;
  int _tick = 0;

  @override
  Stream<List<VitalReading>> watchVitals() {
    _controller.onCancel = () => _timer?.cancel();
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _emit());
    Future.microtask(_emit);
    return _controller.stream;
  }

  void _emit() {
    if (_controller.isClosed) return;
    _tick++;
    final now = DateTime.now();
    final pulse = (_tick % 18) < 10 ? 122 : 113;
    _controller.add([
      _reading(
        'A-01',
        82,
        121,
        79,
        34,
        98,
        36.6,
        13.75632,
        100.50181,
        92,
        4,
        'โถงเหนือ',
        now,
      ),
      _reading(
        'A-02',
        pulse,
        148,
        94,
        82,
        94,
        37.2,
        13.75618,
        100.50208,
        68,
        3,
        'ทางเดินกลาง',
        now,
      ),
      _reading(
        'A-03',
        96,
        132,
        84,
        55 + (_tick % 9),
        97,
        36.9,
        13.75599,
        100.50191,
        81,
        4,
        'ห้องควบคุม',
        now,
      ),
      _reading(
        'A-04',
        88,
        125,
        81,
        41,
        99,
        36.7,
        13.75609,
        100.50159,
        74,
        2,
        'บันไดตะวันตก',
        now,
      ),
    ]);
  }

  VitalReading _reading(
    String id,
    int heart,
    int sys,
    int dia,
    int stress,
    int oxygen,
    double temperature,
    double latitude,
    double longitude,
    int battery,
    int signal,
    String zone,
    DateTime at,
  ) {
    int jitter(int value, int range) =>
        value + _random.nextInt(range * 2 + 1) - range;
    return VitalReading(
      memberId: id,
      heartRate: jitter(heart, 2),
      systolic: jitter(sys, 2),
      diastolic: jitter(dia, 1),
      stress: jitter(stress, 2).clamp(0, 100),
      bloodOxygen: jitter(oxygen, 1).clamp(90, 100),
      bodyTemperature: temperature + (_random.nextDouble() - .5) * .1,
      latitude: latitude + sin(_tick * .08) * .000008,
      longitude: longitude + cos(_tick * .08) * .000008,
      floor: 2,
      zone: zone,
      watchBattery: (battery - (_tick ~/ 180)).clamp(5, 100),
      signalStrength: signal,
      recordedAt: at,
      deviceId: 'simulated-$id',
      worn: true,
    );
  }

  @override
  Future<void> pairDevice(String memberId, String qrPayload) async {
    if (memberId.isEmpty || qrPayload.trim().isEmpty) {
      throw const FormatException('QR code ไม่ถูกต้อง');
    }
  }

  @override
  Future<String> saveMission(
    List<VitalReading> history,
    String feedback, {
    required int elapsedSeconds,
  }) async {
    // FirebaseTrainingRepository จะเขียน history, feedback และ metadata ณ จุดนี้
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return 'demo-${DateTime.now().millisecondsSinceEpoch}';
  }

  @override
  Future<void> dispose() async {
    _timer?.cancel();
    await _controller.close();
  }
}
