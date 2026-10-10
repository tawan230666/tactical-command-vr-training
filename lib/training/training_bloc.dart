import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'models.dart';
import 'training_repository.dart';

sealed class TrainingEvent extends Equatable {
  const TrainingEvent();
  @override
  List<Object?> get props => [];
}

class TrainingStarted extends TrainingEvent {
  const TrainingStarted();
}

class VitalsReceived extends TrainingEvent {
  const VitalsReceived(this.readings);
  final List<VitalReading> readings;
  @override
  List<Object?> get props => [readings];
}

class TraineeSelected extends TrainingEvent {
  const TraineeSelected(this.index);
  final int index;
  @override
  List<Object?> get props => [index];
}

class MissionPauseToggled extends TrainingEvent {
  const MissionPauseToggled();
}

class MissionRestarted extends TrainingEvent {
  const MissionRestarted();
}

class MissionResumed extends TrainingEvent {
  const MissionResumed();
}

class MissionEnded extends TrainingEvent {
  const MissionEnded();
}

class FeedbackChanged extends TrainingEvent {
  const FeedbackChanged(this.feedback);
  final String feedback;
  @override
  List<Object?> get props => [feedback];
}

class MissionTicked extends TrainingEvent {
  const MissionTicked();
}

class DevicePairRequested extends TrainingEvent {
  const DevicePairRequested(this.memberId, this.qrPayload);
  final String memberId;
  final String qrPayload;
  @override
  List<Object?> get props => [memberId, qrPayload];
}

class TrainingState extends Equatable {
  const TrainingState({
    this.readings = const [],
    this.history = const [],
    this.alerts = const [],
    this.selectedIndex = 0,
    this.elapsedSeconds = 0,
    this.paused = true,
    this.deviceOnline = false,
    this.awaitingResumeChoice = false,
    this.ended = false,
    this.feedback = '',
    this.pairing = false,
    this.pairingSucceeded = false,
    this.pairingMessage = '',
    this.saving = false,
    this.saveError = '',
    this.savedMissionId = '',
  });

  final List<VitalReading> readings;
  final List<VitalReading> history;
  final List<VitalAlert> alerts;
  final int selectedIndex;
  final int elapsedSeconds;
  final bool paused;
  final bool deviceOnline;
  final bool awaitingResumeChoice;
  final bool ended;
  final String feedback;
  final bool pairing;
  final bool pairingSucceeded;
  final String pairingMessage;
  final bool saving;
  final String saveError;
  final String savedMissionId;

  TrainingState copyWith({
    List<VitalReading>? readings,
    List<VitalReading>? history,
    List<VitalAlert>? alerts,
    int? selectedIndex,
    int? elapsedSeconds,
    bool? paused,
    bool? deviceOnline,
    bool? awaitingResumeChoice,
    bool? ended,
    String? feedback,
    bool? pairing,
    bool? pairingSucceeded,
    String? pairingMessage,
    bool? saving,
    String? saveError,
    String? savedMissionId,
  }) => TrainingState(
    readings: readings ?? this.readings,
    history: history ?? this.history,
    alerts: alerts ?? this.alerts,
    selectedIndex: selectedIndex ?? this.selectedIndex,
    elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
    paused: paused ?? this.paused,
    deviceOnline: deviceOnline ?? this.deviceOnline,
    awaitingResumeChoice: awaitingResumeChoice ?? this.awaitingResumeChoice,
    ended: ended ?? this.ended,
    feedback: feedback ?? this.feedback,
    pairing: pairing ?? this.pairing,
    pairingSucceeded: pairingSucceeded ?? this.pairingSucceeded,
    pairingMessage: pairingMessage ?? this.pairingMessage,
    saving: saving ?? this.saving,
    saveError: saveError ?? this.saveError,
    savedMissionId: savedMissionId ?? this.savedMissionId,
  );

  @override
  List<Object?> get props => [
    readings,
    history,
    alerts,
    selectedIndex,
    elapsedSeconds,
    paused,
    deviceOnline,
    awaitingResumeChoice,
    ended,
    feedback,
    pairing,
    pairingSucceeded,
    pairingMessage,
    saving,
    saveError,
    savedMissionId,
  ];
}

class TrainingBloc extends Bloc<TrainingEvent, TrainingState> {
  TrainingBloc(this.repository) : super(const TrainingState()) {
    on<TrainingStarted>(_onStarted);
    on<VitalsReceived>(_onVitals);
    on<TraineeSelected>(
      (event, emit) => emit(state.copyWith(selectedIndex: event.index)),
    );
    on<MissionPauseToggled>(
      (event, emit) {
        if (state.saving) return;
        if (state.ended) {
          emit(
            state.copyWith(
              paused: false,
              ended: false,
              elapsedSeconds: 0,
              history: const [],
              feedback: '',
              savedMissionId: '',
              saveError: '',
              awaitingResumeChoice: false,
            ),
          );
          return;
        }
        if (state.awaitingResumeChoice && state.deviceOnline) return;
        emit(
          state.copyWith(
            paused: !state.paused,
            ended: false,
          ),
        );
      },
    );
    on<MissionRestarted>((event, emit) {
      if (state.saving) return;
      emit(
        state.copyWith(
          elapsedSeconds: 0,
          paused: true,
          awaitingResumeChoice: false,
          history: const [],
          ended: false,
          feedback: '',
          savedMissionId: '',
          saveError: '',
        ),
      );
    });
    on<MissionResumed>((event, emit) {
      if (!state.deviceOnline || state.ended || state.saving) return;
      emit(state.copyWith(paused: false, awaitingResumeChoice: false));
    });
    on<MissionTicked>((event, emit) {
      if (!state.paused && !state.ended) {
        emit(state.copyWith(elapsedSeconds: state.elapsedSeconds + 1));
      }
    });
    on<FeedbackChanged>(
      (event, emit) => emit(state.copyWith(feedback: event.feedback)),
    );
    on<MissionEnded>(_onEnded);
    on<DevicePairRequested>(_onPairDevice);
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => add(const MissionTicked()),
    );
  }

  final TrainingRepository repository;
  StreamSubscription<List<VitalReading>>? _subscription;
  late final Timer _ticker;

  Future<void> _onStarted(
    TrainingStarted event,
    Emitter<TrainingState> emit,
  ) async {
    await _subscription?.cancel();
    _subscription = repository.watchVitals().listen(
      (data) => add(VitalsReceived(data)),
    );
  }

  void _onVitals(VitalsReceived event, Emitter<TrainingState> emit) {
    final now = DateTime.now();
    final a01 = event.readings.where((reading) => reading.memberId == 'A-01');
    final deviceOnline = a01.isNotEmpty && a01.first.isOnlineAt(now);
    final wentOffline = state.deviceOnline && !deviceOnline;
    final firstConnection =
        !state.deviceOnline &&
        deviceOnline &&
        state.elapsedSeconds == 0 &&
        !state.awaitingResumeChoice;
    final reconnected =
        !state.deviceOnline && deviceOnline && state.elapsedSeconds > 0;
    final newAlerts = event.readings
        .where(
          (r) =>
              r.isOnlineAt(now) &&
              (r.risk != RiskLevel.normal || r.watchBattery <= 20),
        )
        .map(
          (r) => VitalAlert(
            reading: r,
            message: _alertMessage(r),
          ),
        )
        .toList();
    final seen = state.history
        .map((r) => '${r.memberId}:${r.recordedAt.millisecondsSinceEpoch}')
        .toSet();
    final updatedHistory = state.paused || state.ended || state.saving
        ? state.history
        : [
            ...state.history,
            ...event.readings.where(
              (r) =>
                  r.isOnlineAt(now) &&
                  seen.add(
                    '${r.memberId}:${r.recordedAt.millisecondsSinceEpoch}',
                  ),
            ),
          ];
    emit(
      state.copyWith(
        readings: event.readings,
        history: updatedHistory,
        alerts: newAlerts,
        deviceOnline: deviceOnline,
        paused: state.ended || state.saving
            ? true
            : wentOffline
            ? true
            : firstConnection
            ? false
            : state.paused,
        awaitingResumeChoice: wentOffline
            ? state.elapsedSeconds > 0
            : reconnected
            ? true
            : state.awaitingResumeChoice,
      ),
    );
  }

  String _alertMessage(VitalReading reading) {
    final causes = <String>[];
    if (reading.heartRate >= 150) {
      causes.add('ภาระหัวใจสูง ${reading.heartRate} BPM');
    }
    if (reading.watchBattery <= 20) {
      causes.add('แบตเตอรี่เหลือ ${reading.watchBattery}%');
    }
    return causes.isEmpty ? 'ค่ามีแนวโน้มสูง ควรเฝ้าระวัง' : causes.join(' • ');
  }

  Future<void> _onEnded(MissionEnded event, Emitter<TrainingState> emit) async {
    if (state.saving || state.ended) return;
    emit(
      state.copyWith(
        saving: true,
        paused: true,
        saveError: '',
        savedMissionId: '',
      ),
    );
    try {
      final missionId = await repository.saveMission(
        state.history,
        state.feedback,
        elapsedSeconds: state.elapsedSeconds,
      );
      emit(
        state.copyWith(
          ended: true,
          paused: true,
          saving: false,
          savedMissionId: missionId,
        ),
      );
    } on Object {
      emit(
        state.copyWith(
          saving: false,
          saveError:
              'บันทึกภารกิจไม่สำเร็จ กรุณาตรวจสอบอินเทอร์เน็ตแล้วลองใหม่',
        ),
      );
    }
  }

  Future<void> _onPairDevice(
    DevicePairRequested event,
    Emitter<TrainingState> emit,
  ) async {
    emit(
      state.copyWith(
        pairing: true,
        pairingSucceeded: false,
        pairingMessage: '',
      ),
    );
    try {
      await repository.pairDevice(event.memberId, event.qrPayload);
      emit(
        state.copyWith(
          pairing: false,
          pairingSucceeded: true,
          pairingMessage: 'เชื่อมต่อ Amazfit Bip 6 สำเร็จ',
        ),
      );
    } on Object catch (error) {
      emit(
        state.copyWith(
          pairing: false,
          pairingSucceeded: false,
          pairingMessage: error is FormatException
              ? error.message.toString()
              : 'เชื่อมต่อไม่สำเร็จ กรุณาลองใหม่',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    _ticker.cancel();
    await _subscription?.cancel();
    await repository.dispose();
    return super.close();
  }
}
