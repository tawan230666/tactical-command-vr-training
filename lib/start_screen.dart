import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'login_screen.dart';
import 'training/firebase_training_repository.dart';
import 'training/member_profile_repository.dart';
import 'training/models.dart';
import 'training/mission_report.dart';
import 'training/reports_screen.dart';
import 'training/training_positions.dart';
import 'training/training_bloc.dart';
import 'training/training_repository.dart';

const _bg = Color(0xFF07111D);
const _panel = Color(0xFF0F1C2A);
const _border = Color(0xFF26384A);
const _cyan = Color(0xFF5AD7FF);
const _green = Color(0xFF45D6A5);
const _amber = Color(0xFFFFC45C);
const _red = Color(0xFFFF6B7F);
const _muted = Color(0xFF91A5B8);

String _offlineLabel(OfflineReason reason) => switch (reason) {
  OfflineReason.none => 'online',
  OfflineReason.noDevice => 'no_device',
  OfflineReason.appClosed => 'app_closed',
  OfflineReason.notWorn => 'not_worn',
  OfflineReason.stale => 'stale',
};

String _elapsedLabel(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final remainingSeconds = seconds % 60;
  if (hours > 0) {
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${remainingSeconds.toString().padLeft(2, '0')}';
  }
  return '${minutes.toString().padLeft(2, '0')}:'
      '${remainingSeconds.toString().padLeft(2, '0')}';
}

class StartScreen extends StatelessWidget {
  const StartScreen({
    this.repositoryFactory,
    this.authenticate,
    this.showDemoAccount = false,
    super.key,
  });

  final TrainingRepository Function()? repositoryFactory;
  final Future<bool> Function(String email, String password)? authenticate;
  final bool showDemoAccount;

  @override
  Widget build(BuildContext context) {
    late final WidgetBuilder loginBuilder;
    late final WidgetBuilder dashboardBuilder;
    dashboardBuilder = (dashboardContext) {
      final usesFirebase = repositoryFactory == null;
      return BlocProvider(
        create: (_) => TrainingBloc(
          repositoryFactory?.call() ??
              FirebaseTrainingRepository(
                database: FirebaseDatabase.instance,
                auth: FirebaseAuth.instance,
              ),
        )..add(const TrainingStarted()),
        child: CommandDashboard(
          database: usesFirebase ? FirebaseDatabase.instance : null,
          profileRepository: usesFirebase
              ? FirebaseMemberProfileRepository(FirebaseDatabase.instance)
              : null,
          onLogout: () async {
            if (usesFirebase) await FirebaseAuth.instance.signOut();
            if (!dashboardContext.mounted) return;
            Navigator.of(dashboardContext).pushAndRemoveUntil(
              MaterialPageRoute<void>(builder: loginBuilder),
              (_) => false,
            );
          },
        ),
      );
    };
    loginBuilder = (_) => LoginScreen(
      authenticate: authenticate,
      showDemoAccount: showDemoAccount,
      dashboardBuilder: dashboardBuilder,
    );
    return MaterialApp(
      title: 'Tactical Command',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _bg,
        // Keep the login controls on their original blue theme. Dashboard
        // surfaces use their own redesigned palette below.
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF2196F3),
          surface: Color(0xFF1E1E1E),
        ),
        useMaterial3: true,
        fontFamily: 'sans-serif',
        cardTheme: const CardThemeData(elevation: 0),
        dividerTheme: const DividerThemeData(color: _border, thickness: 1),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _cyan,
            foregroundColor: _bg,
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFD9E7F2),
            side: const BorderSide(color: _border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF1B1F22),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _border),
          ),
        ),
      ),
      home: Builder(builder: loginBuilder),
    );
  }
}

class Trainee {
  const Trainee(
    this.id,
    this.name,
    this.role,
    this.heartRate,
    this.pressure,
    this.stress,
    this.status,
    this.color,
    this.bloodOxygen,
    this.bodyTemperature,
    this.latitude,
    this.longitude,
    this.floor,
    this.zone,
    this.watchBattery,
    this.signalStrength, [
    this.online = false,
    this.offlineReason = OfflineReason.noDevice,
  ]);
  final String id, name, role, pressure, status;
  final int heartRate, stress;
  final Color color;
  final int bloodOxygen, floor, watchBattery, signalStrength;
  final double bodyTemperature, latitude, longitude;
  final String zone;
  final bool online;
  final OfflineReason offlineReason;
}

enum ActivityLevel { rest, moving, running }

class TraineeProfile {
  TraineeProfile({
    required this.memberId,
    required this.name,
    required this.role,
    required this.position,
    required this.specialty,
    required this.baselineHeartRate,
    required this.age,
    required this.activity,
    this.notes = '',
  });

  final String memberId;
  String name;
  String role;
  String position;
  String specialty;
  int baselineHeartRate;
  int age;
  ActivityLevel activity;
  String notes;
}

String _activityLabel(ActivityLevel value) => switch (value) {
  ActivityLevel.rest => 'พัก/ประจำจุด',
  ActivityLevel.moving => 'เคลื่อนที่',
  ActivityLevel.running => 'วิ่ง/ปะทะ',
};

class CommandDashboard extends StatefulWidget {
  const CommandDashboard({
    required this.onLogout,
    this.profileRepository,
    this.database,
    super.key,
  });

  final Future<void> Function() onLogout;
  final MemberProfileRepository? profileRepository;
  final FirebaseDatabase? database;

  @override
  State<CommandDashboard> createState() => _CommandDashboardState();
}

class _CommandDashboardState extends State<CommandDashboard> {
  StreamSubscription<Map<String, MemberProfileData>>? _profileSubscription;
  StreamSubscription<DatabaseEvent>? _progressSubscription;
  int _missionProgress = 0;
  bool _automaticProgress = true;
  int _lastAutomaticStep = 0;
  final profiles = [
    TraineeProfile(
      memberId: 'A-01',
      name: 'ร.ต. ธนกฤต',
      role: 'หัวหน้าทีม',
      position: 'หัวหน้าชุด',
      specialty: 'สั่งการและวางแผน',
      baselineHeartRate: 62,
      age: 30,
      activity: ActivityLevel.moving,
    ),
    TraineeProfile(
      memberId: 'A-02',
      name: 'ส.ต. ภูริณัฐ',
      role: 'หน่วยจู่โจม',
      position: 'แนวหน้า',
      specialty: 'จู่โจมระยะประชิด',
      baselineHeartRate: 68,
      age: 26,
      activity: ActivityLevel.running,
    ),
    TraineeProfile(
      memberId: 'A-03',
      name: 'ส.ต. ณัฐวุฒิ',
      role: 'สนับสนุน',
      position: 'สนับสนุน',
      specialty: 'สื่อสารและปฐมพยาบาล',
      baselineHeartRate: 65,
      age: 28,
      activity: ActivityLevel.moving,
    ),
    TraineeProfile(
      memberId: 'A-04',
      name: 'พลฯ กิตติพงษ์',
      role: 'หน่วยจู่โจม',
      position: 'ระวังหลัง',
      specialty: 'เฝ้าระวังและคุ้มกัน',
      baselineHeartRate: 64,
      age: 24,
      activity: ActivityLevel.rest,
    ),
  ];
  final trainees = const [
    Trainee(
      'A-01',
      'ร.ต. ธนกฤต',
      'หัวหน้าทีม',
      82,
      '121/79',
      34,
      'OFF • no_device',
      _muted,
      98,
      36.6,
      13.75632,
      100.50181,
      2,
      'โถงเหนือ',
      92,
      4,
    ),
    Trainee(
      'A-02',
      'ส.ต. ภูริณัฐ',
      'หน่วยจู่โจม',
      124,
      '148/94',
      82,
      'OFF • no_device',
      _muted,
      94,
      37.2,
      13.75618,
      100.50208,
      2,
      'ทางเดินกลาง',
      68,
      3,
    ),
    Trainee(
      'A-03',
      'ส.ต. ณัฐวุฒิ',
      'สนับสนุน',
      96,
      '132/84',
      55,
      'OFF • no_device',
      _muted,
      97,
      36.9,
      13.75599,
      100.50191,
      2,
      'ห้องควบคุม',
      81,
      4,
    ),
    Trainee(
      'A-04',
      'พลฯ กิตติพงษ์',
      'หน่วยจู่โจม',
      88,
      '125/81',
      41,
      'OFF • no_device',
      _muted,
      99,
      36.7,
      13.75609,
      100.50159,
      2,
      'บันไดตะวันตก',
      74,
      2,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _profileSubscription = widget.profileRepository?.watchProfiles().listen(
      (savedProfiles) {
        if (!mounted) return;
        setState(() {
          for (final profile in profiles) {
            final saved = savedProfiles[profile.memberId];
            if (saved == null) continue;
            profile
              ..name = saved.name
              ..role = saved.role
              ..position = saved.position
              ..specialty = saved.specialty
              ..baselineHeartRate = saved.baselineHeartRate
              ..age = saved.age
              ..activity = ActivityLevel.values.firstWhere(
                (value) => value.name == saved.activity,
                orElse: () => ActivityLevel.rest,
              )
              ..notes = saved.notes;
          }
        });
      },
      onError: (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('โหลดข้อมูลสมาชิกจาก Firebase ไม่สำเร็จ'),
            backgroundColor: _red,
          ),
        );
      },
    );
    _progressSubscription = widget.database
        ?.ref('missionState/current')
        .onValue
        .listen((event) {
          if (!mounted || event.snapshot.value is! Map) return;
          final value = Map<Object?, Object?>.from(event.snapshot.value as Map);
          setState(() {
            _missionProgress = ((value['progress'] as num?)?.toInt() ?? 0)
                .clamp(0, 100);
            _automaticProgress = value['automatic'] != false;
            _lastAutomaticStep =
                (value['lastAutomaticStep'] as num?)?.toInt() ?? 0;
          });
        });
  }

  @override
  void dispose() {
    _profileSubscription?.cancel();
    _progressSubscription?.cancel();
    widget.profileRepository?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TrainingBloc, TrainingState>(
      listenWhen: (previous, current) =>
          (previous.pairingMessage != current.pairingMessage &&
              current.pairingMessage.isNotEmpty) ||
          previous.savedMissionId != current.savedMissionId ||
          previous.saveError != current.saveError,
      listener: (context, state) {
        if (state.savedMissionId.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('บันทึกผลการฝึกแล้ว'),
              action: SnackBarAction(
                label: 'ดูสรุป',
                onPressed: _showSavedReports,
              ),
              backgroundColor: _green,
            ),
          );
          return;
        }
        if (state.saveError.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.saveError), backgroundColor: _red),
          );
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(state.pairingMessage),
            backgroundColor: state.pairingSucceeded ? _green : _red,
          ),
        );
      },
      builder: (context, state) {
        final automaticStep = state.elapsedSeconds ~/ 10;
        if (_automaticProgress &&
            !state.paused &&
            automaticStep > _lastAutomaticStep) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _setMissionProgress(
                _missionProgress + (automaticStep - _lastAutomaticStep),
                lastAutomaticStep: automaticStep,
              );
            }
          });
        }
        final liveTrainees = trainees.map((trainee) {
          final profile = profiles[trainees.indexOf(trainee)];
          final matches = state.readings.where((r) => r.memberId == trainee.id);
          if (matches.isEmpty) {
            return Trainee(
              trainee.id,
              profile.name,
              profile.role,
              0,
              '',
              0,
              'OFF • no_device',
              _muted,
              0,
              0,
              0,
              0,
              0,
              'ไม่มีข้อมูลตำแหน่ง',
              0,
              0,
            );
          }
          final reading = matches.first;
          final online = reading.isOnlineAt(DateTime.now());
          final offlineReason = reading.offlineReasonAt(DateTime.now());
          final (status, color) = !online
              ? ('OFF • ${_offlineLabel(offlineReason)}', _muted)
              : switch (_contextualRisk(reading, profile)) {
                  RiskLevel.normal => ('Online • ปกติ', _green),
                  RiskLevel.watch => ('Online • เฝ้าระวัง', _amber),
                  RiskLevel.critical => ('Online • ความเสี่ยงสูง', _red),
                };
          return Trainee(
            trainee.id,
            profile.name,
            profile.role,
            reading.heartRate,
            reading.pressure,
            reading.stress,
            status,
            color,
            reading.bloodOxygen,
            reading.bodyTemperature,
            reading.latitude,
            reading.longitude,
            reading.floor,
            reading.zone,
            reading.watchBattery,
            reading.signalStrength,
            online,
            offlineReason,
          );
        }).toList();
        final wide = MediaQuery.sizeOf(context).width >= 1080;
        final current = liveTrainees[state.selectedIndex];
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                _TopBar(
                  elapsed: state.elapsedSeconds,
                  paused: state.paused,
                  deviceOnline: state.deviceOnline,
                  awaitingResumeChoice: state.awaitingResumeChoice,
                  onPause: () => context.read<TrainingBloc>().add(
                    const MissionPauseToggled(),
                  ),
                  onRestart: () => context.read<TrainingBloc>().add(
                    const MissionRestarted(),
                  ),
                  onResume: () => context.read<TrainingBloc>().add(
                    const MissionResumed(),
                  ),
                  onEnd: _confirmEnd,
                  onLogout: _confirmLogout,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const Key('training-reports-button'),
                    onPressed: _showSavedReports,
                    icon: const Icon(Icons.bar_chart),
                    label: const Text('สรุปผลการฝึก / ประวัติ'),
                  ),
                ),
                Expanded(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF091522), _bg],
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        wide ? 24 : 14,
                        wide ? 22 : 14,
                        wide ? 24 : 14,
                        32,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1440),
                          child: Column(
                            children: [
                              if (wide)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 220,
                                      child: _MissionRail(
                                        trainee: current,
                                        onlineCount: liveTrainees
                                            .where((trainee) => trainee.online)
                                            .length,
                                        totalCount: liveTrainees.length,
                                        elapsedSeconds: state.elapsedSeconds,
                                        alertCount: state.alerts.length,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        children: [
                                          _MissionSnapshot(
                                            trainee: current,
                                            onlineCount: liveTrainees
                                                .where(
                                                  (trainee) => trainee.online,
                                                )
                                                .length,
                                            totalCount: liveTrainees.length,
                                            elapsedSeconds:
                                                state.elapsedSeconds,
                                            alertCount: state.alerts.length,
                                          ),
                                          const SizedBox(height: 16),
                                          _teamStrip(
                                            liveTrainees,
                                            state.selectedIndex,
                                          ),
                                          const SizedBox(height: 16),
                                          _centerPanel(
                                            current,
                                            liveTrainees,
                                            state.selectedIndex,
                                            state.elapsedSeconds,
                                            state.history,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    SizedBox(
                                      width: 340,
                                      child: _rightPanel(
                                        current,
                                        state,
                                        profiles[state.selectedIndex],
                                      ),
                                    ),
                                  ],
                                )
                              else ...[
                                _MissionSnapshot(
                                  trainee: current,
                                  onlineCount: liveTrainees
                                      .where((trainee) => trainee.online)
                                      .length,
                                  totalCount: liveTrainees.length,
                                  elapsedSeconds: state.elapsedSeconds,
                                  alertCount: state.alerts.length,
                                ),
                                const SizedBox(height: 16),
                                _teamStrip(liveTrainees, state.selectedIndex),
                                const SizedBox(height: 16),
                                _centerPanel(
                                  current,
                                  liveTrainees,
                                  state.selectedIndex,
                                  state.elapsedSeconds,
                                  state.history,
                                ),
                                const SizedBox(height: 16),
                                _rightPanel(
                                  current,
                                  state,
                                  profiles[state.selectedIndex],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _teamStrip(List<Trainee> trainees, int selected) => _Panel(
    title: 'กำลังพลในภารกิจ',
    trailing:
        'ออนไลน์ ${trainees.where((trainee) => trainee.online).length}/${trainees.length}',
    child: SizedBox(
      height: 74,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: trainees.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) => SizedBox(
          width: 245,
          child: _TraineeTile(
            trainee: trainees[index],
            selected: index == selected,
            onTap: () =>
                context.read<TrainingBloc>().add(TraineeSelected(index)),
          ),
        ),
      ),
    ),
  );

  Widget _centerPanel(
    Trainee trainee,
    List<Trainee> allTrainees,
    int selectedIndex,
    int elapsedSeconds,
    List<VitalReading> history,
  ) => Column(
    children: [
      _Bip6Overview(
        trainee: trainee,
        onPair: () => _showPairingScanner(trainee),
      ),
      const SizedBox(height: 14),
      _Panel(
        title: 'VR LIVE FEED',
        titleColor: _cyan,
        trailingWidget: const _LiveBadge(),
        padding: EdgeInsets.zero,
        child: _VrFeed(
          trainee: trainee,
          trainees: allTrainees,
          selectedIndex: selectedIndex,
          onSelected: (index) =>
              context.read<TrainingBloc>().add(TraineeSelected(index)),
          onExpand: () => _showFullMap(allTrainees, selectedIndex),
        ),
      ),
      const SizedBox(height: 14),
      _Panel(
        title: 'สัญญาณชีพแบบเรียลไทม์',
        trailing: 'อัปเดตล่าสุด: เมื่อสักครู่',
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 650;
            final cards = [
              _MetricCard(
                icon: Icons.favorite,
                label: 'อัตราการเต้นหัวใจ',
                value: trainee.online ? '${trainee.heartRate}' : '--',
                unit: 'BPM',
                color: trainee.online ? _red : _muted,
              ),
              _MetricCard(
                icon: Icons.battery_5_bar,
                label: 'แบตเตอรี่นาฬิกา',
                value: trainee.watchBattery > 0
                    ? '${trainee.watchBattery}'
                    : '--',
                unit: '%',
                color: trainee.watchBattery < 20 ? _red : _amber,
              ),
              _MetricCard(
                icon: Icons.watch_outlined,
                label: 'การสวมใส่',
                value: trainee.online
                    ? 'สวมอยู่'
                    : trainee.offlineReason == OfflineReason.notWorn
                    ? 'ถอดแล้ว'
                    : '--',
                unit: 'Wear',
                color: trainee.online ? _green : _muted,
              ),
              _MetricCard(
                icon: Icons.cloud_done_outlined,
                label: 'การเชื่อมต่อ',
                value: trainee.online ? 'Online' : 'OFF',
                unit: trainee.online
                    ? 'Firebase'
                    : _offlineLabel(trainee.offlineReason),
                color: trainee.online ? _cyan : _muted,
              ),
            ];
            return compact
                ? Column(
                    children: [
                      for (final c in cards)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: c,
                        ),
                    ],
                  )
                : Row(
                    children: [
                      for (final c in cards)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: c,
                          ),
                        ),
                    ],
                  );
          },
        ),
      ),
      const SizedBox(height: 14),
      _DeviceHealthPanel(trainees: allTrainees),
      const SizedBox(height: 14),
      _Panel(
        title: 'แนวโน้มสัญญาณชีพ',
        trailing: history.isEmpty
            ? 'รอข้อมูลจาก Zepp'
            : 'Realtime • 30 จุดล่าสุด',
        child: SizedBox(
          height: 185,
          child: _VitalChart(
            readings: history
                .where((reading) => reading.memberId == trainee.id)
                .toList(),
          ),
        ),
      ),
    ],
  );

  Widget _rightPanel(
    Trainee trainee,
    TrainingState state,
    TraineeProfile profile,
  ) => Column(
    children: [
      _Panel(
        title: 'การแจ้งเตือน',
        trailingWidget: _CountBadge(count: state.alerts.length),
        child: state.alerts.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Text('ไม่พบค่าผิดปกติ', style: TextStyle(color: _green)),
              )
            : Column(
                children: [
                  for (var i = 0; i < state.alerts.length; i++) ...[
                    _AlertCard(
                      critical:
                          state.alerts[i].reading.risk == RiskLevel.critical,
                      title: state.alerts[i].reading.risk == RiskLevel.critical
                          ? 'ความเสี่ยงสูง'
                          : 'ควรเฝ้าระวัง',
                      time: _clock(state.alerts[i].reading.recordedAt),
                      description:
                          '${state.alerts[i].reading.memberId} • ${state.alerts[i].message}',
                    ),
                    if (i != state.alerts.length - 1) const SizedBox(height: 9),
                  ],
                ],
              ),
      ),
      const SizedBox(height: 14),
      _Panel(
        title: 'รายละเอียดผู้ฝึก',
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 23,
                  backgroundColor: trainee.color.withValues(alpha: .14),
                  child: Text(
                    trainee.id.substring(2),
                    style: TextStyle(
                      color: trainee.color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trainee.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${trainee.id} • ${trainee.role}',
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _InfoRow(
              Icons.military_tech_outlined,
              'ตำแหน่งฝึก',
              profile.position,
            ),
            _InfoRow(Icons.stars_outlined, 'ความถนัด', profile.specialty),
            _InfoRow(
              Icons.directions_run_outlined,
              'กิจกรรมปัจจุบัน',
              _activityLabel(profile.activity),
            ),
            _InfoRow(
              Icons.monitor_heart_outlined,
              'ชีพจรพื้นฐาน',
              '${profile.baselineHeartRate} BPM',
            ),
            _InfoRow(
              Icons.watch_outlined,
              'นาฬิกาข้อมือ',
              trainee.online
                  ? 'Online • แบตเตอรี่ ${trainee.watchBattery}%'
                  : 'OFF • ${_offlineLabel(trainee.offlineReason)}',
            ),
            _InfoRow(
              Icons.network_cell,
              'สัญญาณ',
              trainee.online ? 'Firebase • เชื่อมต่อแล้ว' : 'ไม่ได้เชื่อมต่อ',
            ),
            _InfoRow(
              Icons.timer_outlined,
              'เวลาปฏิบัติ',
              _elapsedLabel(state.elapsedSeconds),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _editProfile(profile),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('แก้ไขข้อมูลผู้ฝึก'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _showHistory,
                icon: const Icon(Icons.rate_review_outlined, size: 18),
                label: const Text('เขียนและบันทึกข้อเสนอแนะ'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _showSavedReports,
                icon: const Icon(Icons.analytics_outlined, size: 18),
                label: const Text('ดูรายงานที่บันทึกแล้ว'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _Panel(
        title: 'สถานการณ์ปัจจุบัน',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _StatusLine('วัตถุประสงค์', 'เคลียร์พื้นที่เป้าหมาย'),
            const _StatusLine('พื้นที่', 'อาคารจำลอง B-02'),
            _StatusLine('ความคืบหน้า', '$_missionProgress%'),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: _missionProgress / 100,
              minHeight: 6,
              color: const Color(0xFF5AD7FF),
              backgroundColor: const Color(0xFF172935),
              borderRadius: const BorderRadius.all(Radius.circular(8)),
            ),
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('ปรับความคืบหน้าอัตโนมัติ'),
              subtitle: const Text(
                'เพิ่ม 1% ทุก 10 วินาทีขณะจับเวลา',
                style: TextStyle(color: _muted, fontSize: 11),
              ),
              value: _automaticProgress,
              onChanged: (value) =>
                  _setProgressMode(value, state.elapsedSeconds ~/ 10),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('decrease-progress-button'),
                  onPressed: () => _setMissionProgress(_missionProgress - 10),
                  icon: const Icon(Icons.remove),
                  label: const Text('ลด 10%'),
                ),
                OutlinedButton.icon(
                  key: const Key('increase-progress-button'),
                  onPressed: () => _setMissionProgress(_missionProgress + 10),
                  icon: const Icon(Icons.add),
                  label: const Text('เพิ่ม 10%'),
                ),
                TextButton.icon(
                  key: const Key('reset-progress-button'),
                  onPressed: () =>
                      _resetMissionProgress(state.elapsedSeconds ~/ 10),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('รีเซ็ต'),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );

  String _clock(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${time.second.toString().padLeft(2, '0')}';

  Future<void> _setMissionProgress(
    int value, {
    int? lastAutomaticStep,
  }) async {
    final progress = value.clamp(0, 100);
    setState(() {
      _missionProgress = progress;
      if (lastAutomaticStep != null) {
        _lastAutomaticStep = lastAutomaticStep;
      }
    });
    await widget.database?.ref('missionState/current').update({
      'progress': progress,
      'automatic': _automaticProgress,
      'lastAutomaticStep': _lastAutomaticStep,
      'updatedAt': ServerValue.timestamp,
    });
  }

  Future<void> _setProgressMode(bool automatic, int automaticStep) async {
    setState(() {
      _automaticProgress = automatic;
      _lastAutomaticStep = automaticStep;
    });
    await _setMissionProgress(_missionProgress);
  }

  Future<void> _resetMissionProgress(int automaticStep) async {
    _lastAutomaticStep = automaticStep;
    await _setMissionProgress(0, lastAutomaticStep: automaticStep);
  }

  RiskLevel _contextualRisk(VitalReading reading, TraineeProfile profile) {
    final estimatedMax = 220 - profile.age;
    final ratio = reading.heartRate / estimatedMax;
    return switch (profile.activity) {
      ActivityLevel.rest =>
        reading.heartRate >= profile.baselineHeartRate + 60
            ? RiskLevel.critical
            : reading.heartRate >= profile.baselineHeartRate + 35
            ? RiskLevel.watch
            : RiskLevel.normal,
      ActivityLevel.moving =>
        ratio >= .92
            ? RiskLevel.critical
            : ratio >= .82
            ? RiskLevel.watch
            : RiskLevel.normal,
      ActivityLevel.running =>
        ratio >= .97
            ? RiskLevel.critical
            : ratio >= .88
            ? RiskLevel.watch
            : RiskLevel.normal,
    };
  }

  Future<void> _editProfile(TraineeProfile profile) async {
    final name = TextEditingController(text: profile.name);
    final role = TextEditingController(text: profile.role);
    var position = profile.position;
    final specialty = TextEditingController(text: profile.specialty);
    final baseline = TextEditingController(
      text: '${profile.baselineHeartRate}',
    );
    final age = TextEditingController(text: '${profile.age}');
    final notes = TextEditingController(text: profile.notes);
    var activity = profile.activity;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _panel,
          title: const Text('แก้ไขข้อมูลและบริบทการฝึก'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const Key('profile-name-field'),
                    controller: name,
                    decoration: const InputDecoration(labelText: 'ชื่อ–ยศ'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: role,
                    decoration: const InputDecoration(
                      labelText: 'หน้าที่ในทีม',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const Key('profile-position-dropdown'),
                    initialValue: position.isEmpty ? null : position,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'ตำแหน่งฝึก'),
                    items: trainingPositions(profile.position)
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setDialogState(() => position = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: specialty,
                    decoration: const InputDecoration(labelText: 'ความถนัด'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ActivityLevel>(
                    initialValue: activity,
                    decoration: const InputDecoration(
                      labelText: 'กิจกรรมปัจจุบัน',
                    ),
                    items: ActivityLevel.values
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(_activityLabel(value)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setDialogState(() => activity = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: baseline,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'ชีพจรพื้นฐาน BPM',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: age,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'อายุ'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notes,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'หมายเหตุการฝึก',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('ยกเลิก'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('บันทึก'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      final oldName = profile.name;
      final oldRole = profile.role;
      final oldPosition = profile.position;
      final oldSpecialty = profile.specialty;
      final oldBaseline = profile.baselineHeartRate;
      final oldAge = profile.age;
      final oldActivity = profile.activity;
      final oldNotes = profile.notes;
      setState(() {
        profile.name = name.text.trim().isEmpty
            ? profile.name
            : name.text.trim();
        profile.role = role.text.trim().isEmpty
            ? profile.role
            : role.text.trim();
        profile.position = position;
        profile.specialty = specialty.text.trim().isEmpty
            ? profile.specialty
            : specialty.text.trim();
        profile.baselineHeartRate =
            (int.tryParse(baseline.text) ?? profile.baselineHeartRate).clamp(
              35,
              140,
            );
        profile.age = (int.tryParse(age.text) ?? profile.age).clamp(15, 80);
        profile.activity = activity;
        profile.notes = notes.text.trim();
      });
      try {
        await widget.profileRepository?.saveProfile(
          MemberProfileData(
            memberId: profile.memberId,
            name: profile.name,
            role: profile.role,
            position: profile.position,
            specialty: profile.specialty,
            baselineHeartRate: profile.baselineHeartRate,
            age: profile.age,
            activity: profile.activity.name,
            notes: profile.notes,
          ),
        );
        if (mounted && widget.profileRepository != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('บันทึกข้อมูลสมาชิกลง Firebase แล้ว'),
              backgroundColor: _green,
            ),
          );
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            profile
              ..name = oldName
              ..role = oldRole
              ..position = oldPosition
              ..specialty = oldSpecialty
              ..baselineHeartRate = oldBaseline
              ..age = oldAge
              ..activity = oldActivity
              ..notes = oldNotes;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('บันทึกไม่สำเร็จ ข้อมูลเดิมยังคงอยู่'),
              backgroundColor: _red,
            ),
          );
        }
      }
    }
    // showDialog completes before its reverse transition is fully removed.
    // Wait before disposing controllers still referenced by the closing route.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    name.dispose();
    role.dispose();
    specialty.dispose();
    baseline.dispose();
    age.dispose();
    notes.dispose();
  }

  Future<void> _showPairingScanner(Trainee trainee) async {
    final payload = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _QrPairingScreen(memberId: trainee.id),
      ),
    );
    if (!mounted || payload == null || payload.trim().isEmpty) return;
    context.read<TrainingBloc>().add(
      DevicePairRequested(trainee.id, payload.trim()),
    );
  }

  void _showFullMap(List<Trainee> trainees, int selectedIndex) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: _panel,
        insetPadding: const EdgeInsets.all(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980, maxHeight: 680),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
                child: Row(
                  children: [
                    const Icon(Icons.radar, color: _cyan),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'ศูนย์ติดตามตำแหน่งทีม',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'ปิดแผนที่',
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: _border),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: _TacticalMap(
                    trainees: trainees,
                    selectedIndex: selectedIndex,
                    expanded: true,
                    onSelected: (index) {
                      context.read<TrainingBloc>().add(TraineeSelected(index));
                      Navigator.pop(dialogContext);
                    },
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.touch_app_outlined,
                      color: _muted,
                      size: 16,
                    ),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'แตะจุดผู้ฝึกเพื่อเลือกและติดตามผ่านกล้อง',
                        style: TextStyle(color: _muted, fontSize: 11),
                      ),
                    ),
                    Text(
                      '${trainees.length} คนออนไลน์',
                      style: const TextStyle(color: _green, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showHistory() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'รายงานหลังภารกิจ',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              'บันทึกข้อมูลแล้ว ${context.read<TrainingBloc>().state.history.length} รายการ',
              style: const TextStyle(color: _cyan, fontSize: 12),
            ),
            const SizedBox(height: 8),
            const Text(
              'ระบบจะรวบรวมกราฟสัญญาณชีพ ระยะเวลาปฏิบัติงาน บันทึกเสียง และข้อเสนอแนะของผู้ประเมินไว้ในรายงานฉบับเดียว',
              style: TextStyle(color: _muted, height: 1.6),
            ),
            const SizedBox(height: 18),
            const Row(
              children: [
                Expanded(
                  child: _SummaryBox('จุดแข็ง', 'การสื่อสารในทีม', _green),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: _SummaryBox('ควรพัฒนา', 'การรับมือแรงกดดัน', _amber),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              minLines: 2,
              maxLines: 4,
              onChanged: (value) =>
                  context.read<TrainingBloc>().add(FeedbackChanged(value)),
              decoration: const InputDecoration(
                labelText: 'ข้อเสนอแนะของผู้ประเมิน',
                hintText: 'บันทึกจุดแข็ง จุดอ่อน และแนวทางพัฒนารอบถัดไป',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('save-feedback-button'),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  context.read<TrainingBloc>().add(const MissionEnded());
                },
                icon: const Icon(Icons.cloud_upload_outlined),
                label: const Text('บันทึกข้อเสนอแนะและรายงาน'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSavedReports() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportsScreen(
          loadReports: () async {
            final database = widget.database;
            if (database == null) return <MissionReport>[];
            final snapshot = await database.ref('missions').get();
            final data = reportMap(snapshot.value);
            return data.entries
                .where((entry) => entry.value is Map)
                .map((entry) => MissionReport.fromJson(entry.key, entry.value))
                .toList();
          },
        ),
      ),
    );
  }

  void _confirmEnd() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('สิ้นสุดภารกิจ?'),
        content: const Text(
          'ระบบจะหยุดการบันทึกและสร้างรายงานสรุปหลังภารกิจโดยอัตโนมัติ',
          style: TextStyle(color: _muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _red),
            onPressed: () {
              Navigator.pop(dialogContext);
              context.read<TrainingBloc>().add(const MissionEnded());
            },
            child: const Text('ยืนยันสิ้นสุด'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('ออกจากระบบ?'),
        content: const Text(
          'ข้อมูลภารกิจที่ยังไม่ได้กดบันทึกจะไม่ถูกส่งขึ้น Firebase',
          style: TextStyle(color: _muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('ยกเลิก'),
          ),
          FilledButton.icon(
            key: const Key('confirm-logout-button'),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.logout),
            label: const Text('ออกจากระบบ'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await widget.onLogout();
  }
}

class _QrPairingScreen extends StatefulWidget {
  const _QrPairingScreen({required this.memberId});

  final String memberId;

  @override
  State<_QrPairingScreen> createState() => _QrPairingScreenState();
}

class _QrPairingScreenState extends State<_QrPairingScreen> {
  final _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _completed = false;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_completed || capture.barcodes.isEmpty) return;
    final value = capture.barcodes.first.rawValue?.trim();
    if (value == null || value.isEmpty) return;
    _completed = true;
    _scanner.stop();
    Navigator.of(context).pop(value);
  }

  Future<void> _enterCodeManually() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('กรอก Pairing code'),
        content: TextField(
          key: const Key('manual-pairing-code-field'),
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Registration ID หรือ QR payload',
            prefixIcon: Icon(Icons.password_outlined),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('เชื่อมต่อ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || value == null || value.trim().isEmpty) return;
    _completed = true;
    await _scanner.stop();
    if (mounted) Navigator.of(context).pop(value.trim());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(
      backgroundColor: _bg,
      title: const Text('เชื่อมต่อ Amazfit Bip 6'),
      actions: [
        IconButton(
          tooltip: 'เปิดหรือปิดไฟฉาย',
          onPressed: _scanner.toggleTorch,
          icon: const Icon(Icons.flashlight_on_outlined),
        ),
        IconButton(
          tooltip: 'สลับกล้อง',
          onPressed: _scanner.switchCamera,
          icon: const Icon(Icons.cameraswitch_outlined),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _cyan.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'กำลังผูกกับ ${widget.memberId}',
                    style: const TextStyle(
                      color: _cyan,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 13),
                const Text(
                  'สแกน QR สำหรับ Pairing',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 7),
                const Text(
                  'เปิดหน้าจอ QR จากแอป companion ที่ส่งข้อมูล Bip 6 แล้ววางโค้ดให้อยู่ในกรอบ',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 12, height: 1.45),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          MobileScanner(
                            controller: _scanner,
                            onDetect: _onDetect,
                            errorBuilder: (context, error) => Container(
                              color: _panel,
                              alignment: Alignment.center,
                              padding: const EdgeInsets.all(24),
                              child: const Text(
                                'เปิดกล้องไม่ได้ กรุณาอนุญาตสิทธิ์กล้องหรือกรอกโค้ดด้วยตนเอง',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: _muted),
                              ),
                            ),
                          ),
                          const _ScannerFrame(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                key: const Key('manual-pairing-button'),
                onPressed: _enterCodeManually,
                icon: const Icon(Icons.keyboard_outlined),
                label: const Text('กรอก Pairing code ด้วยตนเอง'),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ScannerFrame extends StatelessWidget {
  const _ScannerFrame();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _cyan, width: 3),
      ),
      child: Center(
        child: Container(
          width: 220,
          height: 220,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: .7),
              width: 2,
            ),
          ),
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            width: 150,
            height: 2,
            color: _cyan,
          ),
        ),
      ),
    ),
  );
}

class _Bip6Overview extends StatelessWidget {
  const _Bip6Overview({required this.trainee, required this.onPair});

  final Trainee trainee;
  final VoidCallback onPair;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF202522), Color(0xFF151918)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: _cyan.withValues(alpha: .28)),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        final identity = Row(
          children: [
            Container(
              width: 70,
              height: 82,
              decoration: BoxDecoration(
                color: const Color(0xFF080A0B),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFF454C48), width: 2),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      trainee.online ? Icons.favorite : Icons.link_off,
                      color: trainee.online ? _red : _muted,
                      size: 19,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      trainee.online ? '${trainee.heartRate}' : '--',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Flexible(
                        child: Text(
                          'Amazfit Bip 6',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: trainee.online ? _green : _muted,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${trainee.id} • ${trainee.name}',
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    trainee.online
                        ? 'ซิงก์กับ Zepp แล้ว • ข้อมูลเป็นปัจจุบัน'
                        : 'รอการเชื่อมต่อจาก Zepp',
                    style: TextStyle(
                      color: trainee.online ? _green : _amber,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('pair-bip6-button'),
                    onPressed: trainee.id == 'A-01' ? onPair : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _cyan,
                      side: BorderSide(color: _cyan.withValues(alpha: .5)),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: Icon(
                      trainee.online ? Icons.qr_code_2 : Icons.qr_code_scanner,
                      size: 17,
                    ),
                    label: Text(
                      trainee.id != 'A-01'
                          ? 'ยังไม่ได้กำหนดอุปกรณ์'
                          : trainee.online
                          ? 'เปลี่ยนอุปกรณ์'
                          : 'สแกนเพื่อเชื่อมต่อ',
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
        final stats = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _QuickDeviceStat(
              icon: Icons.battery_5_bar,
              label: 'แบตเตอรี่',
              value: trainee.watchBattery > 0
                  ? '${trainee.watchBattery}%'
                  : '--',
            ),
            const SizedBox(width: 10),
            _QuickDeviceStat(
              icon: Icons.network_cell,
              label: 'สัญญาณ',
              value: trainee.online ? '${trainee.signalStrength}/4' : '--',
            ),
          ],
        );
        return compact
            ? Column(
                children: [identity, const SizedBox(height: 16), stats],
              )
            : Row(
                children: [
                  Expanded(child: identity),
                  stats,
                ],
              );
      },
    ),
  );
}

class _QuickDeviceStat extends StatelessWidget {
  const _QuickDeviceStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    width: 104,
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: .22),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withValues(alpha: .06)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _cyan, size: 18),
        const SizedBox(height: 9),
        Text(
          value,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: _muted, fontSize: 10)),
      ],
    ),
  );
}

class _MissionRail extends StatelessWidget {
  const _MissionRail({
    required this.trainee,
    required this.onlineCount,
    required this.totalCount,
    required this.elapsedSeconds,
    required this.alertCount,
  });

  final Trainee trainee;
  final int onlineCount;
  final int totalCount;
  final int elapsedSeconds;
  final int alertCount;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xCC0C1824),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 4, 8, 12),
          child: Text(
            'ภาพรวมภารกิจ',
            style: TextStyle(
              color: _muted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        ),
        const _RailItem(
          icon: Icons.space_dashboard_rounded,
          label: 'ศูนย์ควบคุม',
          selected: true,
        ),
        const _RailItem(
          icon: Icons.groups_2_outlined,
          label: 'กำลังพล',
        ),
        const _RailItem(
          icon: Icons.monitor_heart_outlined,
          label: 'สัญญาณชีพ',
        ),
        const _RailItem(icon: Icons.radar_outlined, label: 'ตำแหน่งทีม'),
        _RailItem(
          icon: Icons.notifications_none_rounded,
          label: 'การแจ้งเตือน',
          badge: alertCount,
        ),
        const SizedBox(height: 14),
        const Divider(),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _cyan.withValues(alpha: .12),
                _green.withValues(alpha: .05),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cyan.withValues(alpha: .18)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.shield_outlined, color: _cyan, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$onlineCount/$totalCount ออนไลน์',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              _RailData(
                label: 'ระยะเวลาภารกิจ',
                value: _elapsedLabel(elapsedSeconds),
              ),
              const SizedBox(height: 7),
              _RailData(label: 'พื้นที่', value: 'อาคาร B-02'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .035),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: trainee.color.withValues(alpha: .14),
                child: Text(
                  trainee.id.substring(2),
                  style: TextStyle(
                    color: trainee.color,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trainee.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'กำลังติดตาม • ${trainee.id}',
                      style: const TextStyle(color: _muted, fontSize: 9),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.icon,
    required this.label,
    this.selected = false,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final int badge;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 4),
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
    decoration: BoxDecoration(
      color: selected ? _cyan.withValues(alpha: .12) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: selected ? _cyan.withValues(alpha: .18) : Colors.transparent,
      ),
    ),
    child: Row(
      children: [
        Icon(icon, color: selected ? _cyan : _muted, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: selected ? const Color(0xFFEAF7FF) : _muted,
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        if (badge > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: _red,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$badge',
              style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800),
            ),
          ),
      ],
    ),
  );
}

class _RailData extends StatelessWidget {
  const _RailData({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(label, style: const TextStyle(color: _muted, fontSize: 9)),
      ),
      Text(
        value,
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
      ),
    ],
  );
}

class _MissionSnapshot extends StatelessWidget {
  const _MissionSnapshot({
    required this.trainee,
    required this.onlineCount,
    required this.totalCount,
    required this.elapsedSeconds,
    required this.alertCount,
  });

  final Trainee trainee;
  final int onlineCount;
  final int totalCount;
  final int elapsedSeconds;
  final int alertCount;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 4, 2, 16),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 720;
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'MISSION B-02',
                  style: TextStyle(
                    color: _cyan,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
                Text('•', style: TextStyle(color: _border, fontSize: 10)),
                Text(
                  'ศูนย์ควบคุมการฝึก',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            const Text(
              'ภารกิจเคลียร์พื้นที่เป้าหมาย',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              'กำลังติดตาม ${trainee.name} • ${trainee.zone}',
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        );
        final stats = Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _SnapshotStat(
              icon: Icons.groups_2_outlined,
              label: 'กำลังพล',
              value: '$onlineCount/$totalCount',
              color: _green,
            ),
            _SnapshotStat(
              icon: Icons.timer_outlined,
              label: 'เวลาภารกิจ',
              value: _elapsedLabel(elapsedSeconds),
              color: _cyan,
            ),
            _SnapshotStat(
              icon: Icons.notifications_none_rounded,
              label: 'แจ้งเตือน',
              value: '$alertCount',
              color: alertCount == 0 ? _green : _red,
            ),
          ],
        );
        final content = compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [heading, const SizedBox(height: 16), stats],
              )
            : Row(
                children: [
                  Expanded(child: heading),
                  stats,
                ],
              );
        return Column(
          children: [
            content,
            const SizedBox(height: 16),
            const Divider(height: 1),
          ],
        );
      },
    ),
  );
}

class _SnapshotStat extends StatelessWidget {
  const _SnapshotStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 126,
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xFF0E1D2A),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _border),
    ),
    child: Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 17),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 9),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.elapsed,
    required this.paused,
    required this.deviceOnline,
    required this.awaitingResumeChoice,
    required this.onPause,
    required this.onRestart,
    required this.onResume,
    required this.onEnd,
    required this.onLogout,
  });
  final int elapsed;
  final bool paused;
  final bool deviceOnline;
  final bool awaitingResumeChoice;
  final VoidCallback onPause, onRestart, onResume, onEnd, onLogout;
  @override
  Widget build(BuildContext context) {
    final min = (elapsed ~/ 60).toString().padLeft(2, '0');
    final sec = (elapsed % 60).toString().padLeft(2, '0');
    final compact = MediaQuery.sizeOf(context).width < 720;
    return Container(
      height: 72,
      padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 24),
      decoration: const BoxDecoration(
        color: Color(0xF20A141E),
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_cyan, Color(0xFF1689D4)],
              ),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.radar_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          if (!compact)
            const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MISSION CONTROL',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  'TACTICAL TRAINING SYSTEM',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 9,
                    letterSpacing: 1.8,
                  ),
                ),
              ],
            ),
          const Spacer(),
          Icon(Icons.circle, color: deviceOnline ? _green : _muted, size: 8),
          const SizedBox(width: 6),
          if (!compact)
            Text(
              deviceOnline
                  ? paused
                        ? 'พร้อมเริ่มภารกิจ'
                        : 'กำลังจับเวลา'
                  : paused
                  ? 'นาฬิกา Offline • เริ่มเวลาได้'
                  : 'กำลังจับเวลา • รอ Zepp',
              style: TextStyle(
                color: deviceOnline && !paused ? _green : _amber,
                fontSize: 12,
              ),
            ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .045),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Text(
              '$min:$sec',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 10),
          if (awaitingResumeChoice && deviceOnline) ...[
            IconButton(
              key: const Key('resume-old-timer-button'),
              onPressed: onResume,
              tooltip: 'นับเวลาต่อจากเดิม',
              icon: const Icon(Icons.play_arrow, size: 20),
            ),
          ] else
            IconButton(
              key: const Key('mission-timer-toggle'),
              onPressed: onPause,
              tooltip: paused ? 'เริ่มจับเวลา' : 'หยุดชั่วคราว',
              icon: Icon(paused ? Icons.play_arrow : Icons.pause, size: 20),
            ),
          IconButton(
            key: const Key('restart-timer-button'),
            onPressed: onRestart,
            tooltip: 'รีเซ็ตเวลาเป็น 00:00',
            icon: const Icon(Icons.restart_alt, size: 20),
          ),
          const SizedBox(width: 4),
          FilledButton.icon(
            key: const Key('end-mission-button'),
            onPressed: onEnd,
            style: FilledButton.styleFrom(
              backgroundColor: _red,
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 18,
                vertical: 14,
              ),
            ),
            icon: const Icon(Icons.stop_circle_outlined, size: 18),
            label: Text(compact ? 'สิ้นสุด' : 'สิ้นสุดภารกิจ'),
          ),
          const SizedBox(width: 4),
          IconButton(
            key: const Key('logout-button'),
            onPressed: onLogout,
            tooltip: 'ออกจากระบบ',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.child,
    this.trailing,
    this.trailingWidget,
    this.padding = const EdgeInsets.all(14),
    this.titleColor,
  });
  final String title;
  final Widget child;
  final String? trailing;
  final Widget? trailingWidget;
  final EdgeInsets padding;
  final Color? titleColor;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF12202D), Color(0xFF0D1822)],
      ),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _border),
      boxShadow: const [
        BoxShadow(
          color: Color(0x26000000),
          blurRadius: 24,
          offset: Offset(0, 12),
        ),
      ],
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 13),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .7,
                  ),
                ),
              ),
              if (trailing != null)
                Text(
                  trailing!,
                  style: const TextStyle(color: _muted, fontSize: 10),
                ),
              ?trailingWidget,
            ],
          ),
        ),
        const Divider(height: 1, color: _border),
        Padding(padding: padding, child: child),
      ],
    ),
  );
}

class _TraineeTile extends StatelessWidget {
  const _TraineeTile({
    required this.trainee,
    required this.selected,
    required this.onTap,
  });
  final Trainee trainee;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: selected ? _cyan.withValues(alpha: .1) : Colors.transparent,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? _cyan.withValues(alpha: .7) : _border,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: trainee.color.withValues(alpha: .12),
              child: Text(
                trainee.id.substring(2),
                style: TextStyle(
                  color: trainee.color,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trainee.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    trainee.online
                        ? '${trainee.heartRate} BPM • ${trainee.status}'
                        : trainee.status,
                    style: TextStyle(color: trainee.color, fontSize: 10),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: selected ? _cyan : _muted,
              size: 16,
            ),
          ],
        ),
      ),
    ),
  );
}

class _VrFeed extends StatelessWidget {
  const _VrFeed({
    required this.trainee,
    required this.trainees,
    required this.selectedIndex,
    required this.onSelected,
    required this.onExpand,
  });
  final Trainee trainee;
  final List<Trainee> trainees;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onExpand;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 16 / 8.3,
    child: Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _VrScenePainter()),
        Positioned(
          top: 13,
          left: 14,
          child: Row(
            children: [
              const _LiveBadge(),
              const SizedBox(width: 8),
              _MiniBadge('${trainee.id} • ${trainee.name}'),
            ],
          ),
        ),
        const Positioned(
          top: 13,
          right: 14,
          child: _MiniBadge('CAM 01  •  1080P'),
        ),
        Positioned(
          right: 14,
          bottom: 13,
          width: 220,
          height: 142,
          child: _TacticalMap(
            trainees: trainees,
            selectedIndex: selectedIndex,
            onSelected: onSelected,
            onExpand: onExpand,
          ),
        ),
        const Positioned(
          left: 14,
          bottom: 13,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'อาคารจำลอง B-02 • ชั้น 2',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 3),
              Text(
                'มุมมองบุคคลที่หนึ่ง',
                style: TextStyle(color: Color(0xFFB5C2CC), fontSize: 10),
              ),
            ],
          ),
        ),
        const Center(
          child: Icon(
            Icons.center_focus_strong,
            color: Color(0x77FFFFFF),
            size: 42,
          ),
        ),
      ],
    ),
  );
}

class _TacticalMap extends StatelessWidget {
  const _TacticalMap({
    required this.trainees,
    required this.selectedIndex,
    required this.onSelected,
    this.onExpand,
    this.expanded = false,
  });

  final List<Trainee> trainees;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback? onExpand;
  final bool expanded;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final markerSize = expanded ? 36.0 : 22.0;
      final headerHeight = expanded ? 48.0 : 27.0;
      return Container(
        decoration: BoxDecoration(
          color: const Color(0xE609151E),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: _cyan.withValues(alpha: .65)),
          boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12)],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _MapPainter())),
            Positioned(
              top: expanded ? 14 : 7,
              left: expanded ? 16 : 9,
              child: Row(
                children: [
                  Icon(
                    Icons.map_outlined,
                    color: _cyan,
                    size: expanded ? 20 : 13,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'แผนที่ทีม • ชั้น 2',
                    style: TextStyle(
                      fontSize: expanded ? 14 : 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: expanded ? 8 : 1,
              right: expanded ? 10 : 3,
              child: onExpand == null
                  ? const Icon(Icons.navigation, color: _muted, size: 18)
                  : IconButton(
                      key: const Key('expand-map-button'),
                      visualDensity: VisualDensity.compact,
                      tooltip: 'ขยายแผนที่',
                      onPressed: onExpand,
                      icon: const Icon(
                        Icons.open_in_full,
                        color: _cyan,
                        size: 15,
                      ),
                    ),
            ),
            for (var i = 0; i < trainees.length; i++)
              Positioned(
                left:
                    _mapPosition(trainees[i]).dx *
                        (constraints.maxWidth - markerSize - 20) +
                    10,
                top:
                    _mapPosition(trainees[i]).dy *
                        (constraints.maxHeight -
                            markerSize -
                            headerHeight -
                            10) +
                    headerHeight,
                child: Tooltip(
                  message: '${trainees[i].id} • ${trainees[i].zone}',
                  child: GestureDetector(
                    key: Key('map-marker-${trainees[i].id}'),
                    onTap: () => onSelected(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: i == selectedIndex ? markerSize + 5 : markerSize,
                      height: i == selectedIndex ? markerSize + 5 : markerSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: trainees[i].color.withValues(alpha: .22),
                        border: Border.all(
                          color: trainees[i].color,
                          width: i == selectedIndex ? 2.5 : 1.5,
                        ),
                        boxShadow: i == selectedIndex
                            ? [
                                BoxShadow(
                                  color: trainees[i].color.withValues(
                                    alpha: .35,
                                  ),
                                  blurRadius: 12,
                                ),
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        trainees[i].id.substring(2),
                        style: TextStyle(
                          color: trainees[i].color,
                          fontSize: expanded ? 12 : 8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  static Offset _mapPosition(Trainee trainee) {
    const minLat = 13.75590;
    const maxLat = 13.75640;
    const minLng = 100.50150;
    const maxLng = 100.50215;
    final x = ((trainee.longitude - minLng) / (maxLng - minLng)).clamp(
      0.0,
      1.0,
    );
    final y = (1 - (trainee.latitude - minLat) / (maxLat - minLat)).clamp(
      0.0,
      1.0,
    );
    return Offset(x, y);
  }
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = _cyan.withValues(alpha: .09)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, 25), Offset(x, size.height), grid);
    }
    for (double y = 25; y < size.height; y += 22) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final wall = Paint()
      ..color = const Color(0xFF607989).withValues(alpha: .45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final plan = Path()
      ..moveTo(12, 38)
      ..lineTo(size.width - 12, 38)
      ..lineTo(size.width - 12, size.height - 10)
      ..lineTo(12, size.height - 10)
      ..close()
      ..moveTo(size.width * .42, 38)
      ..lineTo(size.width * .42, size.height * .68)
      ..moveTo(size.width * .7, size.height * .56)
      ..lineTo(size.width - 12, size.height * .56);
    canvas.drawPath(plan, wall);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _VrScenePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF263743), Color(0xFF0C1921)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bg);
    final line = Paint()
      ..color = const Color(0xFF71828B).withValues(alpha: .35)
      ..strokeWidth = 2;
    final horizon = size.height * .48;
    canvas.drawLine(Offset(0, horizon), Offset(size.width, horizon), line);
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height)
        ..lineTo(size.width * .38, horizon)
        ..lineTo(size.width * .62, horizon)
        ..lineTo(size.width, size.height),
      Paint()..color = const Color(0xFF17272F),
    );
    for (var i = 0; i < 7; i++) {
      final x = i * size.width / 6;
      canvas.drawLine(
        Offset(x, size.height),
        Offset(size.width / 2, horizon),
        line,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * .09,
        size.height * .18,
        size.width * .18,
        size.height * .3,
      ),
      Paint()..color = const Color(0xFF1B303B),
    );
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * .72,
        size.height * .12,
        size.width * .2,
        size.height * .36,
      ),
      Paint()..color = const Color(0xFF172A34),
    );
    canvas.drawCircle(
      Offset(size.width * .79, size.height * .32),
      size.height * .055,
      Paint()..color = _amber.withValues(alpha: .45),
    );
    final scan = Paint()..color = Colors.white.withValues(alpha: .025);
    for (double y = 0; y < size.height; y += 5) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), scan);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DeviceHealthPanel extends StatelessWidget {
  const _DeviceHealthPanel({required this.trainees});
  final List<Trainee> trainees;

  @override
  Widget build(BuildContext context) => _Panel(
    title: 'สถานะนาฬิกาและการเชื่อมต่อ',
    trailing: 'ซิงก์ข้อมูลทุก 1 วินาที',
    child: LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth < 650
            ? constraints.maxWidth
            : (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 9,
          children: [
            for (final trainee in trainees)
              SizedBox(
                width: cardWidth,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF101E29),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.watch_outlined,
                        color: trainee.color,
                        size: 20,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${trainee.id} • ${trainee.zone}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              trainee.online
                                  ? 'Online • แบตฯ ${trainee.watchBattery}%'
                                  : 'OFF • ${_offlineLabel(trainee.offlineReason)}',
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _SignalBars(
                        strength: trainee.online ? trainee.signalStrength : 0,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _SignalBars extends StatelessWidget {
  const _SignalBars({required this.strength});
  final int strength;

  @override
  Widget build(BuildContext context) {
    final color = strength <= 1
        ? _red
        : strength == 2
        ? _amber
        : _green;
    return Semantics(
      label: 'ระดับสัญญาณ $strength จาก 4',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 1; i <= 4; i++)
            Container(
              width: 3,
              height: 4.0 + i * 2.5,
              margin: const EdgeInsets.only(left: 2),
              decoration: BoxDecoration(
                color: i <= strength ? color : _border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
  });
  final IconData icon;
  final String label, value, unit;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .055),
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: color.withValues(alpha: .22)),
    ),
    child: Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: _muted, fontSize: 10)),
              const SizedBox(height: 3),
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: TextStyle(
                        color: color,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextSpan(
                      text: '  $unit',
                      style: const TextStyle(color: _muted, fontSize: 9),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _VitalChart extends StatelessWidget {
  const _VitalChart({required this.readings});

  final List<VitalReading> readings;

  @override
  Widget build(BuildContext context) {
    final points = readings.length > 30
        ? readings.sublist(readings.length - 30)
        : readings;
    if (points.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.monitor_heart_outlined, color: _muted, size: 28),
            SizedBox(height: 8),
            Text(
              'เริ่มภารกิจเพื่อบันทึกกราฟแบบเรียลไทม์',
              style: TextStyle(color: _muted, fontSize: 11),
            ),
          ],
        ),
      );
    }
    return Semantics(
      label: 'กราฟชีพจรแบบเรียลไทม์ ${points.last.heartRate} BPM',
      child: CustomPaint(
        size: Size.infinite,
        painter: _ChartPainter(points),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter(this.readings);

  final List<VitalReading> readings;

  @override
  void paint(Canvas canvas, Size s) {
    const left = 34.0;
    const top = 12.0;
    const bottom = 24.0;
    final chartWidth = s.width - left - 8;
    final chartHeight = s.height - top - bottom;
    final grid = Paint()
      ..color = _border
      ..strokeWidth = 1;
    for (var i = 0; i < 5; i++) {
      final y = top + i * chartHeight / 4;
      canvas.drawLine(
        Offset(left, y),
        Offset(s.width, y),
        grid,
      );
    }

    const minBpm = 40.0;
    const maxBpm = 180.0;
    final labelPainter = TextPainter(textDirection: TextDirection.ltr);
    for (final bpm in [180, 145, 110, 75, 40]) {
      labelPainter.text = TextSpan(
        text: '$bpm',
        style: const TextStyle(color: _muted, fontSize: 9),
      );
      labelPainter.layout();
      final ratio = (maxBpm - bpm) / (maxBpm - minBpm);
      labelPainter.paint(
        canvas,
        Offset(left - labelPainter.width - 7, top + chartHeight * ratio - 5),
      );
    }

    double xAt(int index) => readings.length == 1
        ? left + chartWidth
        : left + chartWidth * index / (readings.length - 1);
    double yAt(int bpm) {
      final normalized = ((bpm - minBpm) / (maxBpm - minBpm)).clamp(0.0, 1.0);
      return top + chartHeight * (1 - normalized);
    }

    final path = Path();
    for (var i = 0; i < readings.length; i++) {
      final point = Offset(xAt(i), yAt(readings[i].heartRate));
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = _red.withValues(alpha: .16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = _red
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final last = Offset(xAt(readings.length - 1), yAt(readings.last.heartRate));
    canvas.drawCircle(last, 5, Paint()..color = _panel);
    canvas.drawCircle(last, 3.5, Paint()..color = _red);
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) =>
      oldDelegate.readings != readings;
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.critical,
    required this.title,
    required this.time,
    required this.description,
  });
  final bool critical;
  final String title, time, description;
  @override
  Widget build(BuildContext context) {
    final c = critical ? _red : _amber;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                critical
                    ? Icons.warning_amber_rounded
                    : Icons.monitor_heart_outlined,
                color: c,
                size: 18,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: c,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(time, style: const TextStyle(color: _muted, fontSize: 9)),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            description,
            style: const TextStyle(
              color: Color(0xFFB6C2CB),
              fontSize: 11,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'ตรวจสอบรายละเอียด  →',
            style: TextStyle(
              color: c,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.icon, this.label, this.value);
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Icon(icon, color: _muted, size: 17),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: _muted, fontSize: 11)),
        const Spacer(),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _StatusLine extends StatelessWidget {
  const _StatusLine(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Text(label, style: const TextStyle(color: _muted, fontSize: 11)),
        const Spacer(),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: _red.withValues(alpha: .16),
      borderRadius: BorderRadius.circular(5),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, color: _red, size: 7),
        SizedBox(width: 5),
        Text(
          'LIVE',
          style: TextStyle(
            color: _red,
            fontSize: 9,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
      ],
    ),
  );
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: .55),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 9, color: Color(0xFFD6E0E6)),
    ),
  );
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});
  final int count;
  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 10,
    backgroundColor: _red,
    child: Text(
      '$count',
      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
    ),
  );
}

class _SummaryBox extends StatelessWidget {
  const _SummaryBox(this.title, this.text, this.color);
  final String title, text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: color.withValues(alpha: .25)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(color: color, fontSize: 11)),
        const SizedBox(height: 5),
        Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}
