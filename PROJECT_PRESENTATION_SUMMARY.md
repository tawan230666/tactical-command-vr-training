# สรุปผลวิเคราะห์โปรเจกต์ Tactical Command (ฉบับเปิดโค้ดอธิบายได้ทันที)

> ข้อมูลทั้งหมดตรวจจาก Source Code หลัง Refactor (11 ต.ค. 2569) เลขบรรทัดอ้างอิงไฟล์ปัจจุบัน
> ไฟล์ประกอบ: `PROJECT_PRESENTATION_GUIDE.md` (ฉบับเต็ม), `QUICK_REVIEW_BEFORE_PRESENTATION.md` (อ่านเร็ว)

### ศัพท์ที่ใช้บ่อย
| ศัพท์ | ความหมายแบบง่าย |
|---|---|
| Widget | ชิ้นส่วน UI ของ Flutter ทุกอย่างบนจอเป็น Widget |
| StatelessWidget | Widget ที่ไม่จำค่าอะไรเอง แสดงผลตามข้อมูลที่ได้รับมา |
| StatefulWidget | Widget ที่มี State (ค่าที่เปลี่ยนได้) หรือมีทรัพยากรที่ต้องเปิด/ปิด |
| State | ข้อมูลที่เปลี่ยนได้ระหว่างใช้งาน แล้วทำให้หน้าจอเปลี่ยนตาม |
| `setState()` | บอก Flutter ว่า State เปลี่ยนแล้ว ให้เรียก `build()` วาดใหม่ |
| `initState()` | ทำงานครั้งเดียวตอนสร้างหน้า |
| `dispose()` | ทำงานตอนหน้าถูกทำลาย ใช้ปิดทรัพยากร |
| `mounted` | เช็กว่าหน้ายังอยู่บนจอไหม (ใช้หลัง `await`) |
| Bloc | ตัวกลางรับ Event จาก UI ประมวลผล แล้วส่ง State ใหม่กลับ |
| Event | "คำสั่ง" ที่ UI ส่งให้ Bloc เช่น `MissionEnded` |
| `emit()` | Bloc ส่ง State ใหม่ออกไป |
| Repository | ชั้นที่ติดต่อแหล่งข้อมูล (Firebase) แทน UI |
| Stream | ท่อข้อมูลที่ส่งค่ามาเรื่อย ๆ ตามเวลา |
| Future | ค่าที่จะได้ในอนาคต (เช่น ผลจากการโหลดข้อมูล) |
| Callback | ฟังก์ชันที่ Parent ส่งให้ Widget ลูกเรียกกลับ |

---

## 1. ภาพรวมโปรเจกต์และฟังก์ชันทั้งหมด

**Tactical Command** คือแอป Flutter สำหรับผู้บัญชาการการฝึก (ทหาร/ตำรวจ) ใช้ติดตามผู้ฝึก 4 คน (รหัส A-01 ถึง A-04) แบบเรียลไทม์ ข้อมูลชีพจรมาจากนาฬิกา Amazfit Bip 6 และส่งผ่าน **Firebase Realtime Database**

**ฟังก์ชันทั้งหมด**
1. เข้าสู่ระบบด้วย Email/Password (Firebase Authentication) และขอลิงก์ตั้งรหัสผ่านใหม่
2. แดชบอร์ดแสดงชีพจร แบตเตอรี่ การสวมนาฬิกา และสถานะออนไลน์ของผู้ฝึกแต่ละคน
3. จับเวลาภารกิจ: เริ่ม/หยุด/รีเซ็ต/นับต่อ โดยหยุดเองอัตโนมัติเมื่อนาฬิกาหลุด
4. แจ้งเตือนเมื่อชีพจร ≥ 150 BPM หรือแบตเตอรี่ ≤ 20%
5. ประเมินความเสี่ยงตามบริบท (พัก/เคลื่อนที่/วิ่ง, อายุ, ชีพจรพื้นฐาน)
6. กราฟชีพจร 30 จุดล่าสุด และแผนที่ตำแหน่งทีม (ขยายเต็มจอได้)
7. สแกน QR เพื่อจับคู่นาฬิกา (ใช้ได้เฉพาะ A-01) หรือกรอกโค้ดเอง
8. แก้ไขข้อมูลผู้ฝึกแล้วบันทึกลง Firebase
9. ปรับความคืบหน้าภารกิจ (เพิ่ม/ลด 10%, รีเซ็ต, โหมดอัตโนมัติ)
10. จบภารกิจ เขียนข้อเสนอแนะ และบันทึกรายงานลง Firebase
11. ดูรายงานย้อนหลัง กรองตามวันที่ และดูกราฟชีพจรต่ำสุด/เฉลี่ย/สูงสุดรายคน
12. ออกจากระบบ

**Architecture:** แยก 3 ชั้น
```
UI (Widgets) ──Event──► TrainingBloc ──► Repository ──► Firebase (Auth + Realtime Database)
     ▲                       │
     └──── State ใหม่ ◄──────┘
```

**จุดเริ่มต้นของแอป:** `lib/main.dart:7` เรียก `Firebase.initializeApp` แล้ว `runApp(const StartScreen())`

**ไฟล์หลัก**
| ไฟล์ | หน้าที่ |
|---|---|
| `lib/main.dart` | จุดเริ่มแอป |
| `lib/login_screen.dart` | หน้า Login |
| `lib/start_screen.dart` | MaterialApp, สร้าง Bloc, แดชบอร์ด, หน้า QR, Widget ย่อยของแดชบอร์ด |
| `lib/training/training_bloc.dart` | Event, State, TrainingBloc |
| `lib/training/firebase_training_repository.dart` | อ่านชีพจร, จับคู่นาฬิกา, บันทึกภารกิจ |
| `lib/training/training_repository.dart` | interface + ข้อมูลจำลองสำหรับ test |
| `lib/training/member_profile_repository.dart` | โปรไฟล์ผู้ฝึก (`members/`) |
| `lib/training/reports_screen.dart` | หน้ารายงาน 2 หน้า |
| `lib/training/mission_report.dart` | แปลงข้อมูลรายงาน |
| `lib/training/models.dart` | Model `VitalReading`, `VitalAlert` |
| `database.rules.json` | กฎความปลอดภัยของฐานข้อมูล |

**Packages:** `flutter_bloc` (Bloc), `equatable` (เทียบ State ตามค่า), `firebase_core`, `firebase_auth`, `firebase_database`, `mobile_scanner` (กล้องสแกน QR) ส่วน `cupertino_icons` มากับ template และไม่ได้ใช้

---

## 2. StatelessWidget ทั้งหมด: 31 คลาส

| # | Widget | ไฟล์:บรรทัด | หน้าที่ |
|---|---|---|---|
| 1 | `_Brand` | login_screen.dart:359 | โลโก้และชื่อระบบบนหน้า Login |
| 2 | `_Glow` | login_screen.dart:399 | วงกลมเรืองแสงพื้นหลัง |
| 3 | `StartScreen` | start_screen.dart:49 | Widget แรกของแอป: MaterialApp, Theme, สร้าง Bloc |
| 4 | `_ScannerFrame` | start_screen.dart:1556 | กรอบเล็ง QR |
| 5 | `_Bip6Overview` | start_screen.dart:1590 | การ์ดนาฬิกา + ปุ่มสแกนจับคู่ |
| 6 | `_QuickDeviceStat` | start_screen.dart:1745 | กล่องแบตเตอรี่/สัญญาณ |
| 7 | `_MissionRail` | start_screen.dart:1781 | แถบซ้าย (แสดงเฉพาะจอกว้าง) |
| 8 | `_RailItem` | start_screen.dart:1931 | รายการเมนูในแถบซ้าย |
| 9 | `_RailData` | start_screen.dart:1986 | แถวข้อมูลในแถบซ้าย |
| 10 | `_MissionSnapshot` | start_screen.dart:2006 | หัวข้อภารกิจ + สถิติรวม |
| 11 | `_SnapshotStat` | start_screen.dart:2113 | กล่องสถิติ 1 ช่อง |
| 12 | `_TopBar` | start_screen.dart:2171 | แถบบน: เวลา, ปุ่มเริ่ม/หยุด/รีเซ็ต/จบ/ออก |
| 13 | `_Panel` | start_screen.dart:2322 | กรอบการ์ดมีหัวข้อ (ใช้ซ้ำหลายที่) |
| 14 | `_TraineeTile` | start_screen.dart:2389 | การ์ดผู้ฝึกแต่ละคน (แตะเพื่อเลือก) |
| 15 | `_VrFeed` | start_screen.dart:2462 | ภาพจำลอง VR + มินิแมป |
| 16 | `_TacticalMap` | start_screen.dart:2540 | แผนที่ตำแหน่งผู้ฝึก |
| 17 | `_DeviceHealthPanel` | start_screen.dart:2782 | สถานะนาฬิกาของทุกคน |
| 18 | `_SignalBars` | start_screen.dart:2856 | แท่งสัญญาณ 4 ขีด |
| 19 | `_MetricCard` | start_screen.dart:2888 | การ์ดค่าชีพจร/แบต/สวมใส่/เชื่อมต่อ |
| 20 | `_VitalChart` | start_screen.dart:2943 | กราฟเส้นชีพจร |
| 21 | `_AlertCard` | start_screen.dart:3061 | การ์ดแจ้งเตือน |
| 22 | `_InfoRow` | start_screen.dart:3130 | แถวข้อมูลผู้ฝึก |
| 23 | `_StatusLine` | start_screen.dart:3156 | แถวสถานการณ์ภารกิจ |
| 24 | `_LiveBadge` | start_screen.dart:3179 | ป้าย LIVE |
| 25 | `_MiniBadge` | start_screen.dart:3207 | ป้ายข้อความเล็ก |
| 26 | `_CountBadge` | start_screen.dart:3224 | ตัวเลขจำนวนแจ้งเตือน |
| 27 | `_SummaryBox` | start_screen.dart:3238 | กล่องจุดแข็ง/ควรพัฒนา |
| 28 | `MissionReportScreen` | reports_screen.dart:199 | **หน้า**รายละเอียดรายงาน |
| 29 | `_MemberCard` | reports_screen.dart:246 | การ์ดผลรายคน |
| 30 | `_Bar` | reports_screen.dart:302 | กราฟแท่ง BPM |
| 31 | `_Timeline` | reports_screen.dart:340 | ค่าเฉลี่ยชีพจร 8 ช่วงเวลา |

**สรุปตามไฟล์:** login_screen.dart 2, start_screen.dart 25, reports_screen.dart 4

**ไม่นับเป็น Widget:** `_MapPainter` (start_screen.dart:2685), `_VrScenePainter` (:2718), `_ChartPainter` (:2978) เป็น `CustomPainter` ที่ใช้วาดภาพ ส่วน `Trainee`, `TraineeProfile`, `VitalReading` เป็น Model

**ทำไมเป็น Stateless:** Widget กลุ่มนี้รับข้อมูลผ่าน constructor (เป็น field แบบ `final`) แล้วแสดงผลอย่างเดียว ถ้าต้องส่งการกระทำของผู้ใช้กลับขึ้นไป จะใช้ callback เช่น `_TopBar.onPause`, `_TraineeTile.onTap` หรือ `_TacticalMap.onSelected` เมื่อข้อมูลเปลี่ยน Parent จะสร้าง Widget นั้นใหม่ด้วยค่าใหม่

---

## 3. StatefulWidget ทั้งหมด: 4 คลาส (มี State class คู่กัน 4 คลาส)

| # | StatefulWidget → State | ไฟล์:บรรทัด | ตัวแปร State | ทำไมต้อง Stateful |
|---|---|---|---|---|
| 1 | `LoginScreen` → `_LoginScreenState` | login_screen.dart:29 / :45 | `_formKey`, `_username`, `_password`, `_obscure`, `_remember`, `_loading` (6 ตัว) | ปุ่มซ่อน/แสดงรหัสผ่านกับ spinner ต้องเปลี่ยนตามการกด และมี `TextEditingController` ที่ต้อง dispose |
| 2 | `CommandDashboard` → `_CommandDashboardState` | start_screen.dart:201 / :217 | `_profileSubscription`, `_progressSubscription`, `_missionProgress`, `_automaticProgress`, `_lastAutomaticStep`, `profiles` (6 ตัว) | ต้องเปิด/ปิด Stream จาก Firebase ตามช่วงชีวิตของหน้า และโปรไฟล์/ความคืบหน้าเปลี่ยนได้ |
| 3 | `_QrPairingScreen` → `_QrPairingScreenState` | start_screen.dart:1377 / :1386 | `_scanner`, `_completed` (2 ตัว) | ต้องสร้างกล้อง (`MobileScannerController`) ครั้งเดียวและปิดตอนออก **หน้านี้ไม่มี setState** |
| 4 | `ReportsScreen` → `_ReportsScreenState` | reports_screen.dart:19 / :26 | `_reports` (Future), `_date` (2 ตัว) | ต้องเก็บ Future ไว้ไม่ให้โหลดซ้ำทุก build และต้องจำวันที่ที่เลือกกรอง |

**หน้าที่ของตัวแปรแต่ละตัว**
- `_formKey`: ใช้สั่ง validate ทั้งฟอร์ม
- `_username` / `_password`: เก็บข้อความที่ผู้ใช้พิมพ์
- `_obscure`: ซ่อนหรือแสดงรหัสผ่าน
- `_remember`: ค่าของ checkbox (ยังไม่ได้นำไปใช้ต่อ)
- `_loading`: ปิดปุ่มและแสดง spinner ระหว่างรอผล
- `_profileSubscription`: ฟัง `members/` จาก Firebase
- `_progressSubscription`: ฟัง `missionState/current`
- `_missionProgress`: ความคืบหน้า 0–100%
- `_automaticProgress`: เปิดหรือปิดโหมดเพิ่มความคืบหน้าอัตโนมัติ
- `_lastAutomaticStep`: กันไม่ให้นับขั้นอัตโนมัติซ้ำ
- `profiles`: โปรไฟล์ของ A-01 ถึง A-04
- `_scanner`: ตัวควบคุมกล้อง
- `_completed`: กันไม่ให้ส่งค่าหรือ pop ซ้ำ
- `_reports`: ผลการโหลดรายงาน (เป็น Future)
- `_date`: วันที่ที่ใช้กรอง (null หมายถึงแสดงทุกวัน)

> **State หลักของภารกิจไม่ได้อยู่ใน StatefulWidget** แต่อยู่ใน `TrainingState` (training_bloc.dart:68) ซึ่งมี 16 ฟิลด์ เช่น `elapsedSeconds`, `paused`, `readings`, `history`, `alerts`, `selectedIndex`, `saving`

---

## 4. แผนผัง Navigation

```
main.dart:7  runApp(StartScreen)
   │
   ▼
StartScreen (MaterialApp home)                     start_screen.dart:140
   │
   ▼
[1] LoginScreen
   │  login สำเร็จ → Navigator.pushReplacement     login_screen.dart:86
   ▼
[2] CommandDashboard  (อยู่ใน BlocProvider<TrainingBloc>)   start_screen.dart:67
   │
   ├─► กด "สแกนเพื่อเชื่อมต่อ" → Navigator.push<String>    start_screen.dart:1144
   │      [3] _QrPairingScreen
   │      └── สแกนเจอ → Navigator.pop(ค่า QR) → กลับ [2]   start_screen.dart:1405
   │
   ├─► กด "สรุปผลการฝึก / ประวัติ" หรือ "ดูรายงานที่บันทึกแล้ว"
   │   หรือปุ่ม "ดูสรุป" บน SnackBar → Navigator.push        start_screen.dart:1303
   │      [4] ReportsScreen
   │      └── แตะรายการ → Navigator.push                   reports_screen.dart:176
   │             [5] MissionReportScreen  ── Back → [4] ── Back → [2]
   │
   ├─► showDialog: แผนที่เต็ม (:1156), แก้โปรไฟล์ (:946),
   │              ยืนยันจบภารกิจ (:1322), ยืนยันออกจากระบบ (:1350)
   ├─► showModalBottomSheet: ข้อเสนอแนะหลังภารกิจ (:1235)
   │
   └─► ออกจากระบบ → signOut → Navigator.pushAndRemoveUntil   start_screen.dart:81-86
          → [1] LoginScreen (ล้างทุกหน้าในประวัติ)
```

| คำสั่ง | ความหมาย | ใช้ที่ |
|---|---|---|
| `pushReplacement` | เปิดหน้าใหม่แทนหน้าเดิม (กด Back แล้วไม่กลับหน้าเดิม) | Login → Dashboard |
| `push` | เปิดหน้าใหม่ซ้อนด้านบน | Reports, Report detail, QR |
| `pop(value)` | ปิดหน้าและส่งค่ากลับไป | QR ส่งค่าที่สแกนได้กลับมา |
| `pushAndRemoveUntil` | เปิดหน้าใหม่และล้างหน้าเก่าทั้งหมด | Logout |

ไม่มีการใช้ Named Routes, GoRouter, BottomNavigationBar หรือ IndexedStack

---

## 5. State Management, setState(), initState(), dispose() และการเชื่อมต่อข้อมูล

### 5.1 TrainingBloc (State หลักของภารกิจ)
- สร้างที่ `BlocProvider` (start_screen.dart:67) และส่ง `TrainingStarted` ทันที (:74)
- ลงทะเบียน Event ทั้ง 10 ตัวที่ training_bloc.dart:164-224
- ตั้ง `Timer` ให้ส่ง `MissionTicked` ทุก 1 วินาที (training_bloc.dart:225)
- UI ส่ง Event ด้วย `context.read<TrainingBloc>().add(...)` เช่นที่ start_screen.dart:445
- UI ฟัง State ใหม่ด้วย `BlocConsumer` (start_screen.dart:327)
  - `builder` (:360) วาด UI ใหม่ทุกครั้งที่มี State ใหม่
  - `listener` (:333) แสดง SnackBar เมื่อ `listenWhen` (:328) เป็นจริง
- ปิด Bloc ด้วย `close()` (training_bloc.dart:387) ซึ่งจะ cancel timer และ stream แล้ว dispose repository

**ลำดับการทำงานเมื่อมีข้อมูลใหม่:** UI ส่ง Event → handler ใน Bloc ทำงาน → `emit(state.copyWith(...))` → `Equatable` เทียบว่า State ต่างจากเดิมไหม → ถ้าต่าง `builder` จะถูกเรียก → UI วาดใหม่

### 5.2 setState()
| ที่ | บรรทัด | เพราะอะไร |
|---|---|---|
| Login `_fillDemo` | login_screen.dart:63 | เติมบัญชีทดสอบ |
| Login `_login` | :69, :76 | เปิด/ปิด loading |
| ปุ่มตา / checkbox | :235, :264 | ซ่อนรหัสผ่าน / จดจำ |
| Dashboard รับโปรไฟล์ | start_screen.dart:272 | Firebase ส่งโปรไฟล์ใหม่มา |
| Dashboard รับ progress | :307 | Firebase ส่งความคืบหน้าใหม่มา |
| `_setMissionProgress` / `_setProgressMode` | :883, :898 | กดปุ่มปรับความคืบหน้า |
| `_editProfile` | :1068 (บันทึก), :1112 (คืนค่าเดิม) | แก้โปรไฟล์ |
| Reports | reports_screen.dart:46, :64, :121, :127 | โหลดใหม่ / เลือกวันที่ / ล้างตัวกรอง |

### 5.3 initState() และ dispose()
| หน้า | initState | dispose |
|---|---|---|
| LoginScreen | ไม่มี | login_screen.dart:54 dispose controller 2 ตัว |
| CommandDashboard | start_screen.dart:267 subscribe `members/` และ `missionState/current` | :318 cancel 2 subscription + dispose repository |
| _QrPairingScreen | ไม่มี | start_screen.dart:1394 ปิดกล้อง |
| ReportsScreen | reports_screen.dart:30 โหลดรายงานครั้งแรก | ไม่มี (ไม่มีอะไรต้องปิด) |

ไม่มีการใช้ `didChangeDependencies` หรือ `didUpdateWidget` แต่ใช้ `mounted` ตรวจหลัง `await` ทุกจุด เช่น login_screen.dart:73 และ start_screen.dart:1150

### 5.4 การเชื่อมต่อข้อมูล (Firebase Realtime Database)
| Path | อ่าน/เขียน | ไฟล์:บรรทัด |
|---|---|---|
| `liveDevices` | อ่านแบบ Stream (ข้อมูลชีพจร) | firebase_training_repository.dart:28 |
| `deviceRegistrations` | อ่าน (จับคู่นาฬิกา) | :36, :90 |
| `deviceBindings/A-01` | เขียน (ผูกนาฬิกา) | :100, :129 |
| `missions` | เขียน (บันทึกภารกิจ) / อ่าน (รายงาน) | :147 / start_screen.dart:1309 |
| `members` | อ่านแบบ Stream / เขียน | member_profile_repository.dart:79 / :94 |
| `missionState/current` | อ่านแบบ Stream / update | start_screen.dart:302 / :889 |

**Authentication:** login ใช้ `signInWithEmailAndPassword` (login_screen.dart:93) ลืมรหัสผ่านใช้ `sendPasswordResetEmail` (:114) และออกจากระบบใช้ `signOut` (start_screen.dart:81)

---

## 6. ฟังก์ชันสำคัญที่เปิดให้อาจารย์ดูได้

| # | ฟังก์ชัน | ไฟล์:บรรทัด | ทำอะไร |
|---|---|---|---|
| 1 | `main()` | lib/main.dart:7 | เริ่ม Firebase แล้วเปิดแอป |
| 2 | `StartScreen.build()` | lib/start_screen.dart:62 | สร้าง MaterialApp, BlocProvider และ logout |
| 3 | `_login()` | lib/login_screen.dart:66 | ตรวจฟอร์ม → login → เปลี่ยนหน้า |
| 4 | `_authenticateWithFirebase()` | lib/login_screen.dart:91 | เรียก Firebase Auth |
| 5 | `_resetPassword()` | lib/login_screen.dart:103 | ส่งอีเมลรีเซ็ตรหัสผ่าน |
| 6 | `_CommandDashboardState.initState()` | lib/start_screen.dart:267 | subscribe Firebase |
| 7 | `_CommandDashboardState.build()` | lib/start_screen.dart:326 | BlocConsumer + layout |
| 8 | สร้าง `liveTrainees` | lib/start_screen.dart:374 | รวมโปรไฟล์ + ค่าชีพจร → ข้อมูลที่ UI ใช้ |
| 9 | `_contextualRisk()` | lib/start_screen.dart:910 | ประเมินความเสี่ยงตามบริบท |
| 10 | `_editProfile()` | lib/start_screen.dart:935 | dialog แก้โปรไฟล์ + บันทึก + คืนค่าเดิม |
| 11 | `_showPairingScanner()` | lib/start_screen.dart:1143 | เปิดหน้า QR และรับค่ากลับ |
| 12 | `_showFeedbackSheet()` | lib/start_screen.dart:1234 | bottom sheet ข้อเสนอแนะ |
| 13 | `_showSavedReports()` | lib/start_screen.dart:1302 | เปิดหน้า Reports และโหลด `missions` |
| 14 | `_confirmEnd()` / `_confirmLogout()` | lib/start_screen.dart:1321 / :1349 | ยืนยันจบภารกิจ / ออกจากระบบ |
| 15 | `_onDetect()` | lib/start_screen.dart:1399 | สแกน QR ได้แล้ว pop ค่ากลับ |
| 16 | `TrainingBloc` constructor | lib/training/training_bloc.dart:163 | ลงทะเบียน Event และ Timer |
| 17 | `_onVitals()` | lib/training/training_bloc.dart:245 | ตรวจออนไลน์, เวลา, แจ้งเตือน, ประวัติ |
| 18 | `_onEnded()` | lib/training/training_bloc.dart:318 | บันทึกภารกิจ |
| 19 | `_onPairDevice()` | lib/training/training_bloc.dart:353 | จับคู่นาฬิกา |
| 20 | `watchVitals()` | lib/training/firebase_training_repository.dart:27 | ฟังข้อมูลชีพจรแบบ Stream |
| 21 | `pairDevice()` | lib/training/firebase_training_repository.dart:84 | ตรวจ QR และเขียน `deviceBindings` |
| 22 | `saveMission()` | lib/training/firebase_training_repository.dart:140 | เขียน `missions/{id}` |
| 23 | `MissionReport.fromJson()` | lib/training/mission_report.dart:48 | แปลงและกรองข้อมูลรายงาน |
| 24 | `_ReportsScreenState.initState()` + `FutureBuilder` | lib/training/reports_screen.dart:30, :51 | โหลดรายงานและแสดงผล |
| 25 | `isOnlineAt()` | lib/training/models.dart | ถือว่าออนไลน์เมื่อสวมนาฬิกา แอปเปิดอยู่ และข้อมูลไม่เก่ากว่า 30 วินาที |

---

## 7. สรุปการ Refactor

| ไฟล์ | ก่อน | หลัง | สิ่งที่แก้ |
|---|---|---|---|
| `lib/start_screen.dart` | 3382 | 3259 (−123) | ลบ list `trainees` 74 บรรทัดที่ใช้แค่ `.id`, ลบฟิลด์ `Trainee` ที่ไม่มีใครอ่าน 5 ตัว, เปลี่ยน constructor เป็น named parameters, รวม layout จอกว้าง/แคบที่ซ้ำกัน, เปลี่ยนชื่อ `_showHistory` เป็น `_showFeedbackSheet` |
| `lib/login_screen.dart` | 417 | 415 (−2) | รวม regex อีเมลและ InputDecoration ที่ซ้ำไว้ที่เดียว |
| `lib/training/models.dart` | 137 | 123 (−14) | ลบคลาส `TrainingMember` ที่ไม่มีการใช้ |
| `lib/training/reports_screen.dart` | 386 | 379 (−7) | ใช้ `.date` แทนโค้ด `startedAt ?? endedAt` ที่ซ้ำกัน |
| `lib/training/mission_report.dart` | 98 | 101 (+3) | เพิ่ม getter `date` |
| **รวม `lib/`** | **5381** | **5238 (−143)** | |

**ผลการทดสอบ**
- ✅ `flutter analyze`: ไม่มี issue ทั้งก่อนและหลังแก้
- ✅ `flutter test`: ผ่าน 9/9 ทั้งก่อนและหลังแก้
- ✅ `flutter build apk --debug`: สำเร็จ ได้ไฟล์ `build/app/outputs/flutter-apk/app-debug.apk`
- ❌ **ยังไม่ได้ทดสอบบน Emulator** เพราะเครื่องไม่มี emulator หรืออุปกรณ์เชื่อมอยู่ จึงยังไม่ได้ลองกับ Firebase จริงและกล้องจริง
- ลองแก้ constructor ของ `FirebaseTrainingRepository` แล้วติด lint จึงย้อนกลับเป็นแบบเดิม
- ไม่ได้แก้ pubspec, Firebase config, Security Rules หรือโครงสร้าง Bloc และยังไม่ได้ commit

**ข้อจำกัดที่พบแต่ไม่ได้แก้ (ตามที่ตกลงไว้)**
- dialog แผนที่แสดง "N คนออนไลน์" โดยนับจากคนทั้งหมด (start_screen.dart:1221)
- checkbox "จดจำการเข้าสู่ระบบ" ยังไม่มีผล
- จับคู่นาฬิกาได้เฉพาะ A-01
- บางจุดเรียก Firebase จาก UI โดยตรง (`missionState`, `missions`)
- `start_screen.dart` ยังยาวมาก

---

## 8. คำถามที่อาจารย์น่าจะถามมากที่สุด 20 ข้อ

**1. มี StatelessWidget และ StatefulWidget กี่ตัว?**
Stateless 31 ตัว และ Stateful 4 ตัว (มี State class 4 ตัว) ดูหัวข้อ 2–3 ของเอกสารนี้

**2. ทำไม LoginScreen เป็น StatefulWidget?**
เพราะมี `_loading` กับ `_obscure` ที่ต้องเปลี่ยนตามการกด และมี controller ที่ต้อง dispose → login_screen.dart:45-58

**3. ถ้าเปลี่ยน LoginScreen เป็น StatelessWidget จะได้ไหม?**
ไม่ได้ เพราะเรียก `setState` ไม่ได้ และ controller จะถูกสร้างใหม่ทุกครั้งที่ build ทำให้ข้อความที่พิมพ์หาย

**4. หน้า QR ไม่มี setState ทำไมยังเป็น StatefulWidget?**
เพราะต้องปิดกล้องใน `dispose()` → start_screen.dart:1394 StatefulWidget ไม่ได้มีไว้แค่ใช้ setState แต่ยังใช้จัดการช่วงชีวิตของทรัพยากรด้วย

**5. `_TopBar` แสดงเวลาที่เดินทุกวินาที ทำไมเป็น Stateless?**
`_TopBar` ไม่ได้นับเวลาเอง แต่รับค่า `elapsed` มาจาก Bloc ผ่าน Parent → start_screen.dart:440 เมื่อ Bloc emit State ใหม่ `_TopBar` ก็ถูกสร้างใหม่ด้วยค่าใหม่

**6. ทำไมต้องใช้ initState()?**
เพื่อ subscribe Firebase เพียงครั้งเดียว → start_screen.dart:267 ถ้าทำใน `build()` จะ subscribe ซ้ำทุกครั้งที่วาดใหม่ ซึ่งเกิดทุกวินาที

**7. ถ้าไม่มี dispose() จะเกิดอะไรขึ้น?**
Stream ยังรับข้อมูลต่อหลังปิดหน้าทำให้เกิด memory leak และกล้องอาจไม่ปิด → start_screen.dart:318, :1394 และ login_screen.dart:54

**8. setState() ทำงานอย่างไร?**
เปลี่ยนค่าใน callback แล้วบอก Flutter ว่าหน้านี้ต้องวาดใหม่ จากนั้น `build()` จะถูกเรียกในเฟรมถัดไป ตัวอย่าง: login_screen.dart:69

**9. State ของหน้า Dashboard อยู่ที่ไหน?**
State ของภารกิจอยู่ใน `TrainingState` ของ Bloc (training_bloc.dart:68) ส่วนโปรไฟล์และความคืบหน้าอยู่ใน `_CommandDashboardState` (start_screen.dart:217)

**10. เมื่อข้อมูลเปลี่ยน ทำไม UI ถึงเปลี่ยนตาม?**
เพราะ Bloc `emit` State ใหม่ แล้ว `BlocConsumer.builder` ถูกเรียกเพื่อวาดใหม่ → start_screen.dart:327, :360

**11. กดปุ่ม "สิ้นสุดภารกิจ" แล้วเรียกฟังก์ชันไหน?**
`_confirmEnd()` (start_screen.dart:1321) → `MissionEnded` → `_onEnded()` (training_bloc.dart:318) → `saveMission()` (firebase_training_repository.dart:140) → SnackBar แจ้งผล

**12. ข้อมูลชีพจรมาจากไหน?**
นาฬิกาเขียนลง `liveDevices/A-01` → `watchVitals()` (firebase_training_repository.dart:28) → `VitalsReceived` → `_onVitals()` (training_bloc.dart:245)

**13. Login แล้วไป Dashboard ด้วยคำสั่งอะไร?**
`Navigator.pushReplacement` (login_screen.dart:86) ทำให้กด Back แล้วไม่กลับมาหน้า Login

**14. ส่งข้อมูลระหว่างหน้าอย่างไร?**
ส่งไปผ่าน constructor เช่น `MissionReportScreen(report: r)` (reports_screen.dart:176) และส่งกลับด้วย `pop(value)` (start_screen.dart:1405) แล้วรับด้วย `await push<String>` (:1144)

**15. Logout ทำงานอย่างไร?**
`signOut()` แล้วเรียก `pushAndRemoveUntil` → start_screen.dart:80-87 หน้า Dashboard ถูกทำลาย และ Bloc ถูก `close()`

**16. ถ้าฐานข้อมูลเชื่อมต่อไม่ได้ ระบบทำอย่างไร?**
- ข้อมูลชีพจรเก่าเกิน 30 วินาทีจะถือว่าออฟไลน์ และเวลาภารกิจหยุดเอง
- บันทึกภารกิจไม่สำเร็จ → SnackBar แดง (training_bloc.dart:342) โดย history ไม่หาย
- โหลดรายงานไม่สำเร็จ → มีปุ่มลองใหม่ (reports_screen.dart:57)
- บันทึกโปรไฟล์ไม่สำเร็จ → คืนค่าเดิม (start_screen.dart:1110)

**17. ทำไมต้องเช็ก `mounted`?**
หลัง `await` หน้าอาจถูกปิดไปแล้ว ถ้ายังใช้ `context` จะ error → login_screen.dart:73

**18. การแจ้งเตือนเกิดเมื่อไร?**
เมื่อผู้ฝึกออนไลน์อยู่ และชีพจร ≥ 150 หรือแบตเตอรี่ ≤ 20% → training_bloc.dart:257

**19. ทำไมใช้ Repository แบบ interface?**
เพื่อให้ Bloc ไม่ผูกกับ Firebase ตอน test จึงใช้ `SimulatedTrainingRepository` แทนได้ → training_repository.dart:6, :18

**20. ทดสอบระบบอย่างไร?**
ใช้ `flutter test` รัน 9 test ใน `test/`:
- `widget_test.dart` ทดสอบ flow Login → Dashboard → แผนที่ → แก้โปรไฟล์ → จบภารกิจ
- `training_bloc_test.dart` ทดสอบตรรกะจับเวลาและออฟไลน์
- `mission_report_test.dart` ทดสอบการแปลงรายงานและหน้า Reports

ทุกผลผ่านหมด และใช้ข้อมูลจำลองแทน Firebase
