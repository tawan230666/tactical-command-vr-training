import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tactical_command/start_screen.dart';
import 'package:tactical_command/training/training_repository.dart';

void main() {
  testWidgets('email field accepts uppercase letters and at sign', (
    tester,
  ) async {
    await tester.pumpWidget(
      StartScreen(
        repositoryFactory: SimulatedTrainingRepository.new,
        authenticate: (email, password) async => false,
      ),
    );

    const email = 'Commander@Test.Example';
    await tester.enterText(find.byKey(const Key('username-field')), email);

    final field = tester.widget<TextFormField>(
      find.byKey(const Key('username-field')),
    );
    expect(field.controller?.text, email);
  });

  testWidgets('shows the tactical dashboard and confirms mission end', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      StartScreen(
        repositoryFactory: SimulatedTrainingRepository.new,
        authenticate: (email, password) async =>
            email == 'commander@example.com' && password == '123456',
        showDemoAccount: true,
      ),
    );

    expect(find.text('เข้าสู่ระบบ'), findsOneWidget);
    expect(find.text('เข้าสู่ศูนย์บัญชาการ'), findsOneWidget);
    await tester.tap(find.byKey(const Key('demo-account-button')));
    await tester.tap(find.byKey(const Key('login-button')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('MISSION CONTROL'), findsOneWidget);
    expect(find.text('ศูนย์ควบคุมการฝึก'), findsOneWidget);
    expect(find.text('VR LIVE FEED'), findsOneWidget);
    expect(find.text('สัญญาณชีพแบบเรียลไทม์'), findsOneWidget);
    expect(find.text('ไม่พบค่าผิดปกติ'), findsOneWidget);
    expect(find.text('แผนที่ทีม • ชั้น 2'), findsOneWidget);
    expect(find.text('แบตเตอรี่นาฬิกา'), findsOneWidget);
    expect(find.text('การสวมใส่'), findsOneWidget);
    expect(find.text('การเชื่อมต่อ'), findsOneWidget);
    expect(find.text('ออกซิเจนในเลือด'), findsNothing);
    expect(find.text('อุณหภูมิร่างกาย'), findsNothing);
    expect(find.byKey(const Key('map-marker-A-01')), findsOneWidget);
    expect(find.text('สถานะนาฬิกาและการเชื่อมต่อ'), findsOneWidget);

    await tester.tap(find.byKey(const Key('expand-map-button')));
    await tester.pumpAndSettle();
    expect(find.text('ศูนย์ติดตามตำแหน่งทีม'), findsOneWidget);
    expect(find.text('4 คนออนไลน์'), findsOneWidget);
    await tester.tap(find.byTooltip('ปิดแผนที่'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('map-marker-A-01')));
    await tester.pump();
    expect(find.text('เวลาปฏิบัติ'), findsOneWidget);
    expect(find.textContaining('แบตเตอรี่'), findsWidgets);

    await tester.ensureVisible(find.text('แก้ไขข้อมูลผู้ฝึก'));
    await tester.tap(find.text('แก้ไขข้อมูลผู้ฝึก'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-position-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('พลปืนเล็ก').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('บันทึก'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('พลปืนเล็ก'), findsOneWidget);

    await tester.tap(find.byKey(const Key('end-mission-button')));
    await tester.pumpAndSettle();
    expect(find.text('สิ้นสุดภารกิจ?'), findsOneWidget);
    expect(find.text('ยืนยันสิ้นสุด'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
