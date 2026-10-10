import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tactical_command/training/mission_report.dart';
import 'package:tactical_command/training/reports_screen.dart';

Map<String, Object?> sample(int time, int bpm, {bool worn = true}) => {
  'memberId': 'A-01',
  'recordedAt': time,
  'heartRate': bpm,
  'worn': worn,
};

void main() {
  final at = DateTime(2026, 10, 9, 10).millisecondsSinceEpoch;
  MissionReport fixture() => MissionReport.fromJson('mission-1', {
    'startedAt': at,
    'endedAt': at + 60000,
    'elapsedSeconds': 60,
    'memberIds': ['A-01', 'A-02'],
    'memberProfiles': {
      'A-01': {'name': 'ผู้ฝึกหนึ่ง', 'position': 'หัวหน้าชุด'},
    },
    'vitalHistory': {
      'a': sample(at, 80),
      'b': sample(at, 80),
      'c': sample(at + 1000, 120),
      'd': sample(at + 2000, 0),
      'e': sample(at + 3000, 220, worn: false),
    },
  });

  test(
    'deduplicates device readings and excludes missing or unworn values',
    () {
      final report = fixture();
      expect(report.members.first.average, 100);
      expect(report.members.first.minimum, 80);
      expect(report.members.first.maximum, 120);
      expect(report.members.first.samples.length, 2);
      expect(report.members.last.samples, isEmpty);
      expect(report.members.first.name, 'ผู้ฝึกหนึ่ง');
    },
  );

  test('reads list histories and empty legacy reports', () {
    final report = MissionReport.fromJson('old', {
      'vitalHistory': [sample(at, 90)],
    });
    expect(report.members.single.average, 90);
    expect(report.startedAt, isNull);
    expect(
      MissionReport.fromJson('empty', {
        'vitalHistory': {'_empty': true},
        'memberProfiles': {'_empty': true},
      }).members,
      isEmpty,
    );
  });

  testWidgets('phone history opens individual graphs with missing data state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: ReportsScreen(loadReports: () async => [fixture()]),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('วันที่ 9/10/2569'), findsOneWidget);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(find.text('ผลการฝึกแต่ละคน'), findsOneWidget);
    expect(find.text('100 BPM'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('ไม่มีข้อมูลชีพจรที่ใช้สรุปได้ในครั้งนี้'),
      180,
    );
    expect(
      find.text('ไม่มีข้อมูลชีพจรที่ใช้สรุปได้ในครั้งนี้'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed load can retry and empty history is explicit', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ReportsScreen(
          loadReports: () async {
            if (attempts++ == 0) throw StateError('offline');
            return [];
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ลองใหม่'));
    await tester.pumpAndSettle();
    expect(find.text('ยังไม่มีรายงานการฝึกที่บันทึก'), findsOneWidget);
  });
}
