# คู่มือนำเสนอโปรเจกต์ Tactical Command

> เอกสารนี้เขียนจาก Source Code จริงหลัง Refactor (11 ต.ค. 2569)
> เลขบรรทัดอ้างอิงไฟล์ปัจจุบัน ถ้าแก้โค้ดเพิ่ม เลขบรรทัดอาจเลื่อน

---

## 1. บทพูดเปิดนำเสนอ (ประมาณ 1–2 นาที)

> สวัสดีครับอาจารย์ โปรเจกต์ของผมชื่อ **Tactical Command** เป็นแอป Flutter สำหรับ "ผู้บัญชาการ" หรือผู้ควบคุมการฝึกทางทหาร/ตำรวจ
>
> ปัญหาที่ต้องการแก้คือ ระหว่างการฝึก ผู้ควบคุมมองไม่เห็นว่าผู้ฝึกแต่ละคนมีภาระร่างกายสูงเกินไปหรือไม่ แอปนี้จึงรับค่าชีพจรแบบเรียลไทม์จากนาฬิกา **Amazfit Bip 6** ผ่าน **Firebase Realtime Database** แล้วแสดงบนแดชบอร์ด มีการแจ้งเตือนเมื่อค่าผิดปกติ มีจับเวลาภารกิจ และเมื่อจบภารกิจก็บันทึกรายงานพร้อมข้อเสนอแนะลง Firebase เพื่อดูย้อนหลังเป็นกราฟรายคนได้
>
> แอปมี 5 หน้าหลัก ได้แก่ หน้า Login, แดชบอร์ดบัญชาการ, หน้าสแกน QR เพื่อจับคู่นาฬิกา, หน้ารายการรายงาน และหน้ารายละเอียดรายงาน
>
> ด้านโครงสร้าง ผมแยกเป็น 3 ชั้น คือ **UI (Widget)**, **State Management ด้วย Bloc** และ **Repository** ที่คุยกับ Firebase โดย Repository เป็น interface ทำให้ตอนทดสอบสลับไปใช้ข้อมูลจำลองได้โดยไม่ต้องต่อ Firebase จริง
>
> ในโปรเจกต์มี StatefulWidget 4 ตัว และ StatelessWidget 31 ตัว ใช้ `setState` กับ State ที่อยู่เฉพาะหน้า และใช้ `TrainingBloc` กับ State ของภารกิจที่หลายส่วนของหน้าจอใช้ร่วมกัน
>
> เดี๋ยวผมจะสาธิตการทำงานและอธิบายโค้ดตามลำดับครับ

---

## 2. ภาพรวม Architecture

รูปแบบตามโค้ดจริงคือ **Layered Architecture + BLoC pattern + Repository pattern** (ไม่ใช่ Clean Architecture เต็มรูปแบบ เพราะไม่มีชั้น UseCase/Domain แยก)

```
┌───────────────────────────── Flutter App ─────────────────────────────┐
│                                                                        │
│  UI LAYER (Widgets)                                                    │
│   LoginScreen ─► CommandDashboard ─► _QrPairingScreen                  │
│                        │          └► ReportsScreen ─► MissionReportScreen
│                        │ context.read<TrainingBloc>().add(Event)       │
│                        ▼                                               │
│  STATE LAYER                                                           │
│   TrainingBloc  (Event ─► Handler ─► emit(TrainingState))              │
│   + setState() ใน State class ของแต่ละหน้า                              │
│                        │                                               │
│                        ▼                                               │
│  DATA LAYER (Repository)                                               │
│   TrainingRepository (interface)                                       │
│     ├─ FirebaseTrainingRepository   (ใช้งานจริง)                        │
│     └─ SimulatedTrainingRepository  (ใช้ใน test)                        │
│   MemberProfileRepository ─ FirebaseMemberProfileRepository            │
└────────────────────────────────┬───────────────────────────────────────┘
                                 │  firebase_auth / firebase_database
                                 ▼
                ┌──────── Firebase ────────┐
                │ Authentication           │◄── ผู้บัญชาการ: Email/Password
                │ Realtime Database        │◄── นาฬิกา: Anonymous auth
                └──────────────────────────┘
                                 ▲
                                 │ เขียน liveDevices/A-01
                   zepp_bip6/ (แอปบนนาฬิกา Amazfit Bip 6)
```

**สิ่งที่ต้องพูดให้ชัด:**
- Widget **ไม่เรียก Firebase เพื่ออ่าน vitals เอง** แต่ส่ง Event ไปให้ Bloc แล้ว Bloc เรียก Repository
- ข้อยกเว้นที่มีจริงในโค้ด: `CommandDashboard` อ่าน/เขียน `missionState/current` ตรง ๆ (`start_screen.dart:301`, `:889`) และ closure โหลดรายงานอ่าน `missions` ตรง ๆ (`start_screen.dart:1309`) ส่วนนี้ข้ามชั้น Repository (บอกเป็นข้อจำกัดได้)
- การ inject dependency: `StartScreen` รับ `repositoryFactory` และ `authenticate` เป็นพารามิเตอร์ (`start_screen.dart:50-59`) ถ้าไม่ส่ง (เหมือนใน `main.dart`) จะใช้ Firebase จริง แต่ใน test จะส่ง `SimulatedTrainingRepository.new`

---

## 3. โครงสร้างโฟลเดอร์และไฟล์

```
tt/
├── lib/
│   ├── main.dart                  จุดเริ่มแอป: init Firebase แล้ว runApp(StartScreen)
│   ├── firebase_options.dart      ค่าเชื่อม Firebase (สร้างโดย FlutterFire CLI)
│   ├── login_screen.dart          หน้า Login (StatefulWidget) + _Brand, _Glow
│   ├── start_screen.dart          MaterialApp/Theme, สร้าง Bloc, แดชบอร์ด,
│   │                              หน้าสแกน QR และ Widget ย่อยของแดชบอร์ดทั้งหมด
│   └── training/
│       ├── models.dart            VitalReading, VitalAlert, RiskLevel, OfflineReason
│       ├── training_bloc.dart     TrainingEvent (10 ชนิด), TrainingState, TrainingBloc
│       ├── training_repository.dart   interface TrainingRepository + SimulatedTrainingRepository
│       ├── firebase_training_repository.dart  อ่าน vitals / จับคู่อุปกรณ์ / บันทึกภารกิจ
│       ├── member_profile_repository.dart     โปรไฟล์ผู้ฝึก A-01..A-04 (members/)
│       ├── mission_report.dart    แปลงข้อมูล missions/ เป็น MissionReport, MemberReport
│       ├── reports_screen.dart    หน้ารายการรายงาน + หน้ารายละเอียด + กราฟแท่ง
│       └── training_positions.dart  รายการตำแหน่งฝึกสำหรับ Dropdown
├── test/
│   ├── widget_test.dart           ทดสอบ Login → Dashboard → แผนที่ → แก้โปรไฟล์ → จบภารกิจ
│   ├── training_bloc_test.dart    ทดสอบตรรกะจับเวลา/ออฟไลน์/บันทึกภารกิจของ Bloc
│   └── mission_report_test.dart   ทดสอบการแปลงรายงาน + หน้า Reports
├── zepp_bip6/                     แอป Zepp OS บนนาฬิกา (JavaScript) วัดชีพจร
├── database.rules.json            Security Rules ของ Realtime Database
├── firebase.json, .firebaserc     ตั้งค่า Firebase CLI
├── android/ ios/ web/ macos/ ...  โค้ดเฉพาะแพลตฟอร์ม (Flutter สร้างให้)
└── pubspec.yaml                   ชื่อแอป, เวอร์ชัน, dependencies
```

### Packages ที่ใช้ (`pubspec.yaml`)

| Package | หน้าที่ในโปรเจกต์ |
|---|---|
| `flutter_bloc` | `Bloc`, `BlocProvider`, `BlocConsumer`, `context.read` |
| `equatable` | เทียบ State/Event ตามค่า (`props`) ทำให้ Bloc ไม่ rebuild ถ้า State เหมือนเดิม |
| `firebase_core` | `Firebase.initializeApp` ใน `main.dart` |
| `firebase_auth` | Login, Reset password, Sign out, ตรวจ `currentUser` ตอนบันทึก |
| `firebase_database` | Realtime Database: stream `onValue`, `get`, `set`, `update`, `push` |
| `mobile_scanner` | กล้องสแกน QR ในหน้า `_QrPairingScreen` |
| `cupertino_icons` | อยู่ใน pubspec จากเทมเพลต แต่โค้ดไม่ได้ใช้ |
| `flutter_lints` (dev) | กฎ lint ที่ `flutter analyze` ใช้ |
| `flutter_test` (dev) | Unit/Widget test |

### Firebase Realtime Database paths

| Path | ใครเขียน | ใครอ่าน | ไฟล์ที่เกี่ยวข้อง |
|---|---|---|---|
| `liveDevices/A-01` | นาฬิกา (anonymous) | `watchVitals()` | `firebase_training_repository.dart:28` |
| `deviceRegistrations/{uid}` | นาฬิกา | `pairDevice`, `_pairA01` | `:35`, `:89`, `:120` |
| `deviceBindings/A-01` | แอปผู้บัญชาการ | Security Rules | `:100`, `:129` |
| `members/A-0x` | หน้าแก้โปรไฟล์ | Dashboard + saveMission | `member_profile_repository.dart:79`, `:94` |
| `missions/{pushId}` | `saveMission` | `ReportsScreen` | `firebase_training_repository.dart:147`, `start_screen.dart:1309` |
| `missionState/current` | ปุ่มความคืบหน้า | Dashboard | `start_screen.dart:301`, `:889` |

Security Rules (`database.rules.json`) กำหนดว่า อ่าน/เขียนได้เฉพาะผู้ที่ login ด้วย password ส่วนนาฬิกาที่ login แบบ anonymous เขียน `liveDevices/A-01` ได้ก็ต่อเมื่อ `deviceBindings/A-01` เท่ากับ uid ของตัวเอง

---

## 4. หน้าจอทั้งหมดและการใช้งาน

แอปมี **5 หน้า (Route)** และ **dialog/bottom sheet 6 ตัว**

| # | หน้า | คลาส | ไฟล์ | หน้าที่ |
|---|---|---|---|---|
| 1 | Login | `LoginScreen` | `login_screen.dart:29` | กรอกอีเมล/รหัสผ่าน, ลืมรหัสผ่าน |
| 2 | แดชบอร์ดบัญชาการ | `CommandDashboard` | `start_screen.dart:201` | จับเวลา, ดูชีพจร, แผนที่, แจ้งเตือน, โปรไฟล์, ความคืบหน้า |
| 3 | สแกน QR จับคู่นาฬิกา | `_QrPairingScreen` | `start_screen.dart:1377` | เปิดกล้องสแกน QR หรือกรอกโค้ดเอง |
| 4 | รายการรายงาน | `ReportsScreen` | `reports_screen.dart:19` | รายการภารกิจที่บันทึก, กรองตามวันที่ |
| 5 | รายละเอียดรายงาน | `MissionReportScreen` | `reports_screen.dart:199` | กราฟชีพจรต่ำสุด/เฉลี่ย/สูงสุดรายคน |

Dialog / Sheet (เปิดซ้อนบนแดชบอร์ด):
1. แผนที่ขยาย `_showFullMap` (`start_screen.dart:1156`)
2. แก้ไขข้อมูลผู้ฝึก `_editProfile` (`:935`)
3. ข้อเสนอแนะหลังภารกิจ (Bottom sheet) `_showFeedbackSheet` (`:1234`)
4. ยืนยันสิ้นสุดภารกิจ `_confirmEnd` (`:1321`)
5. ยืนยันออกจากระบบ `_confirmLogout` (`:1349`)
6. กรอก Pairing code เอง `_enterCodeManually` (`:1408`)

**แดชบอร์ด** ปรับ layout ตามขนาดจอ: กว้าง ≥ 1080px จะแสดง 3 คอลัมน์ (`_MissionRail` | กลาง | ขวา) ถ้าแคบจะเรียงลงล่างคอลัมน์เดียว (`start_screen.dart:414`, `:487-525`)

---

## 5. StatelessWidget และ StatefulWidget ทั้งหมด

### ตัวเลขสรุป (นับจาก class declaration จริง)

| ประเภท | จำนวน |
|---|---|
| StatefulWidget | **4** (`LoginScreen`, `CommandDashboard`, `_QrPairingScreen`, `ReportsScreen`) |
| State class คู่กัน | **4** (`_LoginScreenState`, `_CommandDashboardState`, `_QrPairingScreenState`, `_ReportsScreenState`) |
| StatelessWidget | **31** (login 2 + reports 4 + start_screen 25) |
| CustomPainter (ไม่ใช่ Widget) | 3 (`_MapPainter`, `_VrScenePainter`, `_ChartPainter`) |
| Built-in ที่ใช้แบบ "มี state" | `StatefulBuilder` (dialog แก้โปรไฟล์), `FutureBuilder` (ReportsScreen), `BlocConsumer`, `BlocProvider` |

> คลาสอย่าง `Trainee`, `TraineeProfile`, `VitalReading`, `MissionReport` เป็น **Model** ไม่ใช่ Widget

### ตาราง Widget ทั้งหมด

| Widget | ประเภท | ไฟล์:บรรทัด | หน้าที่ | State ที่เกี่ยวข้อง | เชื่อมต่อกับ |
|---|---|---|---|---|---|
| `LoginScreen` | Stateful (หน้า) | login_screen.dart:29 | ฟอร์มเข้าสู่ระบบ | `_loading`, `_obscure`, `_remember`, controllers | FirebaseAuth, `dashboardBuilder` |
| `_Brand` | Stateless | login_screen.dart:359 | โลโก้และชื่อระบบ | – | ใช้ใน LoginScreen |
| `_Glow` | Stateless | login_screen.dart:399 | วงกลมเรืองแสงพื้นหลัง | รับ `color`, `size` | ใช้ใน LoginScreen |
| `StartScreen` | Stateless (root) | start_screen.dart:49 | สร้าง `MaterialApp`, Theme, route login/dashboard, `BlocProvider` | – | main.dart, LoginScreen, CommandDashboard |
| `CommandDashboard` | Stateful (หน้า) | start_screen.dart:201 | แดชบอร์ดหลัก | `profiles`, `_missionProgress`, `_automaticProgress`, `_lastAutomaticStep`, subscriptions + `TrainingState` จาก Bloc | TrainingBloc, Firebase, Widget ย่อยเกือบทั้งหมด |
| `_QrPairingScreen` | Stateful (หน้า) | start_screen.dart:1377 | สแกน QR | `_scanner`, `_completed` | `mobile_scanner`, ส่งค่ากลับด้วย `pop` |
| `_ScannerFrame` | Stateless | start_screen.dart:1556 | กรอบเล็ง QR | – | _QrPairingScreen |
| `_Bip6Overview` | Stateless | start_screen.dart:1590 | การ์ดนาฬิกา + ปุ่มสแกน | รับ `trainee`, callback `onPair` | _centerPanel |
| `_QuickDeviceStat` | Stateless | start_screen.dart:1745 | กล่องแบต/สัญญาณ | – | _Bip6Overview |
| `_MissionRail` | Stateless | start_screen.dart:1781 | แถบซ้าย (จอกว้าง) | รับ counts, elapsed | build ของ Dashboard |
| `_RailItem` | Stateless | start_screen.dart:1931 | เมนูในแถบซ้าย (แสดงผลอย่างเดียว) | `badge` | _MissionRail |
| `_RailData` | Stateless | start_screen.dart:1986 | แถว label/value | – | _MissionRail |
| `_MissionSnapshot` | Stateless | start_screen.dart:2006 | หัวข้อภารกิจ + สถิติ | รับ counts | build ของ Dashboard |
| `_SnapshotStat` | Stateless | start_screen.dart:2113 | กล่องสถิติ | – | _MissionSnapshot |
| `_TopBar` | Stateless | start_screen.dart:2171 | แถบบน: เวลา, ปุ่มเริ่ม/หยุด/รีเซ็ต/จบ/ออก | รับค่าจาก `TrainingState` + 5 callbacks | ส่ง Event เข้า Bloc ผ่าน callback |
| `_Panel` | Stateless | start_screen.dart:2322 | กรอบการ์ดมีหัวข้อ (ใช้ซ้ำมาก) | รับ `child` | หลายจุด |
| `_TraineeTile` | Stateless | start_screen.dart:2389 | การ์ดผู้ฝึกแต่ละคน | `selected`, `onTap` | `_teamStrip` → `TraineeSelected` |
| `_VrFeed` | Stateless | start_screen.dart:2462 | ภาพจำลอง VR + มินิแมป | `onSelected`, `onExpand` | _centerPanel |
| `_TacticalMap` | Stateless | start_screen.dart:2540 | แผนที่ตำแหน่งผู้ฝึก | `onSelected`, `expanded` | _VrFeed, dialog แผนที่ |
| `_DeviceHealthPanel` | Stateless | start_screen.dart:2782 | สถานะนาฬิกาทุกคน | – | _centerPanel |
| `_SignalBars` | Stateless | start_screen.dart:2856 | แท่งสัญญาณ 4 ขีด | `strength` | _DeviceHealthPanel |
| `_MetricCard` | Stateless | start_screen.dart:2888 | การ์ดค่าชีพจร/แบต/สวมใส่/เชื่อมต่อ | – | _centerPanel |
| `_VitalChart` | Stateless | start_screen.dart:2943 | กราฟเส้นชีพจร 30 จุดล่าสุด | `readings` | ใช้ `_ChartPainter` |
| `_AlertCard` | Stateless | start_screen.dart:3061 | การ์ดแจ้งเตือน | `critical` | _rightPanel |
| `_InfoRow` | Stateless | start_screen.dart:3130 | แถวข้อมูลผู้ฝึก | – | _rightPanel |
| `_StatusLine` | Stateless | start_screen.dart:3156 | แถวสถานการณ์ | – | _rightPanel |
| `_LiveBadge` | Stateless | start_screen.dart:3179 | ป้าย LIVE | – | _VrFeed, _Panel |
| `_MiniBadge` | Stateless | start_screen.dart:3207 | ป้ายข้อความเล็ก | – | _VrFeed |
| `_CountBadge` | Stateless | start_screen.dart:3224 | ตัวเลขจำนวนแจ้งเตือน | `count` | _rightPanel |
| `_SummaryBox` | Stateless | start_screen.dart:3238 | กล่องจุดแข็ง/ควรพัฒนา | – | Bottom sheet ข้อเสนอแนะ |
| `ReportsScreen` | Stateful (หน้า) | reports_screen.dart:19 | รายการรายงาน | `_reports` (Future), `_date` | `loadReports` callback, FutureBuilder |
| `MissionReportScreen` | Stateless (หน้า) | reports_screen.dart:199 | รายละเอียดรายงาน | รับ `report` | _MemberCard |
| `_MemberCard` | Stateless | reports_screen.dart:246 | การ์ดผลรายคน | `member` | _Bar, _Timeline |
| `_Bar` | Stateless | reports_screen.dart:302 | กราฟแท่ง BPM | `value` | _MemberCard, _Timeline |
| `_Timeline` | Stateless | reports_screen.dart:340 | ค่าเฉลี่ย 8 ช่วงเวลา | `samples` | _MemberCard |

**Widget หลัก (หน้า):** LoginScreen, CommandDashboard, _QrPairingScreen, ReportsScreen, MissionReportScreen
**Widget ประกอบหน้า (Container ใหญ่):** StartScreen (root), _TopBar, _MissionRail, _MissionSnapshot, _Bip6Overview, _VrFeed, _TacticalMap, _DeviceHealthPanel, _VitalChart
**Component ย่อยที่ใช้ซ้ำ:** _Panel, _MetricCard, _InfoRow, _StatusLine, _AlertCard, _TraineeTile, badges, _Bar ฯลฯ

> หมายเหตุ: ใน CommandDashboard มี method `_teamStrip`, `_centerPanel`, `_rightPanel` ที่คืน Widget (ไม่ใช่คลาส) ทำแบบนี้เพราะต้องใช้ `context`, `setState` และ method อื่นของ State โดยตรง

---

### 5.1 StatefulWidget ทีละตัว

#### (1) `LoginScreen` → `_LoginScreenState` (`login_screen.dart:29`, `:45`)
1. **ทำไม Stateful:** ต้องจำค่าที่เปลี่ยนระหว่างใช้งาน เช่น กำลังโหลด, ซ่อน/แสดงรหัสผ่าน และต้องถือ `TextEditingController` ซึ่งต้อง dispose
2. **ตัวแปร State:**
   - `_formKey` (`GlobalKey<FormState>`) เรียก `validate()` ทั้งฟอร์ม
   - `_username`, `_password` (`TextEditingController`) อ่านค่าที่พิมพ์
   - `_obscure` ซ่อน/แสดงรหัสผ่าน
   - `_remember` สถานะ checkbox (ตอนนี้ยังไม่ได้นำไปใช้ต่อ ดูข้อจำกัด)
   - `_loading` ปิดปุ่ม + แสดง spinner ระหว่างตรวจสอบ
3. **setState:** `_fillDemo` (`:63`) หลังเติมข้อความ demo, `_login` (`:69` ตั้ง loading=true, `:76` loading=false เมื่อผิด), ปุ่มตา (`:235`), checkbox (`:264`)
4. **initState:** ไม่มี (controllers สร้างตอนประกาศ field)
5. **dispose:** มี (`:54`) dispose controller 2 ตัว ถ้าไม่ทำจะเกิด memory leak เพราะ controller มี listener ค้าง
6. **Lifecycle อื่น:** ไม่มี `didChangeDependencies`/`didUpdateWidget` แต่ใช้ `mounted` (`:73`, `:115`, `:120`) กันใช้ `context` หลัง `await` ถ้าหน้าถูกปิดไปแล้ว
7. **อะไร rebuild:** `build()` ของ `_LoginScreenState` ทั้งฟอร์ม ส่วน `const _Brand()` และ `const _Glow(...)` เป็น instance const เดิม Flutter จึงข้ามการ rebuild ส่วนนั้น
8. **ถ้าเปลี่ยนเป็น Stateless:** ปุ่มตาและ spinner จะไม่เปลี่ยน (เรียก setState ไม่ได้) และ controller จะถูกสร้างใหม่ทุกครั้งที่ build ทำให้ข้อความที่พิมพ์หายและไม่มีที่ dispose

#### (2) `CommandDashboard` → `_CommandDashboardState` (`start_screen.dart:201`, `:217`)
1. **ทำไม Stateful:** มี State เฉพาะหน้า (โปรไฟล์ที่แก้ไขได้, ความคืบหน้าภารกิจ) และต้องเปิด/ปิด StreamSubscription ของ Firebase ตาม lifecycle
2. **ตัวแปร State:**
   - `_profileSubscription` ฟัง `members/` จาก Firebase
   - `_progressSubscription` ฟัง `missionState/current`
   - `_missionProgress` (0–100) ความคืบหน้า
   - `_automaticProgress` เปิด/ปิดโหมดเพิ่มอัตโนมัติ
   - `_lastAutomaticStep` ขั้น (ทุก 10 วินาที) ล่าสุดที่นับไปแล้ว กันนับซ้ำ
   - `profiles` (List<TraineeProfile>) โปรไฟล์ A-01..A-04 ค่าเริ่มต้น (`:223`)
   - State ของภารกิจ (เวลา, readings, alerts ฯลฯ) **ไม่อยู่ที่นี่** แต่อยู่ใน `TrainingBloc`
3. **setState:** `initState` เมื่อ Firebase ส่งโปรไฟล์ใหม่ (`:272`) และ progress ใหม่ (`:307`), `_setMissionProgress` (`:883`), `_setProgressMode` (`:898`), `_editProfile` เมื่อบันทึก (`:1068`) และ rollback เมื่อพลาด (`:1112`)
4. **initState (`:267`):** subscribe 2 stream ข้างบน ต้องทำใน initState เพราะทำครั้งเดียวตอนสร้างหน้า ถ้าทำใน build จะ subscribe ซ้ำทุกครั้งที่ rebuild
5. **dispose (`:318`):** cancel ทั้ง 2 subscription + `profileRepository.dispose()` ถ้าไม่ cancel stream จะยังเรียก callback หลังหน้าปิด (กันไว้ด้วย `if (!mounted) return`) และเสีย memory/network
6. **Lifecycle อื่น:** ไม่มี didChangeDependencies/didUpdateWidget แต่ใช้ `WidgetsBinding.instance.addPostFrameCallback` (`:365`) เพื่อเลื่อนการ setState ไปหลังเฟรม (ห้าม setState ระหว่าง build)
7. **อะไร rebuild:** `setState` → `build()` → `BlocConsumer.builder` ทำงานใหม่ด้วย state ปัจจุบัน และเมื่อ Bloc emit state ใหม่ (ทุกวินาทีจาก ticker) ก็ rebuild เฉพาะ builder ของ `BlocConsumer`
8. **ถ้าเปลี่ยนเป็น Stateless:** ไม่มีที่ cancel subscription และแก้โปรไฟล์/ความคืบหน้าแล้ว UI ไม่อัปเดต ยกเว้นจะย้าย State เหล่านี้ไปไว้ใน Bloc ทั้งหมด

#### (3) `_QrPairingScreen` → `_QrPairingScreenState` (`start_screen.dart:1377`, `:1386`)
1. **ทำไม Stateful:** ต้องถือ `MobileScannerController` (กล้อง) ซึ่งต้องสร้างครั้งเดียวและปิดกล้องตอนออก **ไม่ได้ใช้ setState เลย** เหตุผลหลักคือ lifecycle ของทรัพยากร
2. **ตัวแปร:** `_scanner` (กล้อง, จำกัดเฉพาะ QR และไม่ส่งค่าซ้ำ), `_completed` กันส่งค่าซ้ำ/pop สองครั้ง
3. **setState:** ไม่มี (`_completed` ไม่กระทบ UI)
4. **initState:** ไม่มี
5. **dispose (`:1394`):** `_scanner.dispose()` ถ้าไม่ทำ กล้องอาจค้างเปิดและกินแบตเตอรี่
6. **Lifecycle อื่น:** ใช้ `mounted` หลัง `await` (`:1437`, `:1440`)
7. **อะไร rebuild:** ไม่มีการ rebuild จาก state ตัวเอง ภาพกล้องอัปเดตภายใน `MobileScanner`
8. **ถ้าเป็น Stateless:** controller จะถูกสร้างใหม่ทุก build และไม่มีที่ dispose

#### (4) `ReportsScreen` → `_ReportsScreenState` (`reports_screen.dart:19`, `:26`)
1. **ทำไม Stateful:** ต้องเก็บ `Future` ไว้ไม่ให้โหลดใหม่ทุก build และเก็บวันที่ที่เลือกกรอง
2. **ตัวแปร:** `_reports` (`late Future<List<MissionReport>>`), `_date` (วันที่กรอง หรือ null = ทุกวัน)
3. **setState:** ปุ่ม refresh/ลองใหม่ `setState(_reload)` (`:46`, `:64`), เลือกวันที่ (`:121`), ล้างตัวกรอง (`:127`)
4. **initState (`:30`):** เรียก `_reload()` ครั้งแรก เหตุผลคือถ้าเรียก `loadReports()` ใน build จะยิง Firebase ใหม่ทุกครั้งที่ rebuild
5. **dispose:** ไม่มี เพราะไม่มี controller/subscription
6. **Lifecycle อื่น:** ใช้ `mounted` หลัง `await showDatePicker` (`:120`)
7. **อะไร rebuild:** ทั้ง Scaffold และ `FutureBuilder` จะเห็น future ใหม่ แสดง loading แล้วแสดงผล
8. **ถ้าเป็น Stateless:** กรองวันที่ไม่ได้ และถ้าสร้าง future ใน build จะโหลดซ้ำทุกครั้งที่ rebuild

### 5.2 StatelessWidget (อธิบายเป็นกลุ่ม)

ทุกตัวมีลักษณะร่วมคือ **ไม่มี mutable state ของตัวเอง แสดงผลจากข้อมูลที่ Parent ส่งมาผ่าน constructor (`final` fields)** ถ้าข้อมูลต้องเปลี่ยน Parent (CommandDashboard / Bloc) จะ rebuild แล้วส่งค่าใหม่ลงมา

| กลุ่ม | Widget | รับข้อมูลอะไร | Callback กลับ Parent |
|---|---|---|---|
| Root | `StartScreen` | `repositoryFactory`, `authenticate`, `showDemoAccount` | ไม่มี (สร้าง closure `onLogout` ให้ Dashboard) |
| หน้าแสดงผล | `MissionReportScreen` | `MissionReport report` | ไม่มี |
| ควบคุม | `_TopBar` | `elapsed`, `paused`, `deviceOnline`, `awaitingResumeChoice` | `onPause`, `onRestart`, `onResume`, `onEnd`, `onLogout` |
| เลือกผู้ฝึก | `_TraineeTile`, `_TacticalMap`, `_VrFeed` | `Trainee`/list, `selected(Index)` | `onTap`, `onSelected(int)`, `onExpand` |
| อุปกรณ์ | `_Bip6Overview` | `Trainee` | `onPair` |
| แสดงข้อมูลล้วน | `_MissionRail`, `_MissionSnapshot`, `_DeviceHealthPanel`, `_MetricCard`, `_VitalChart`, `_AlertCard`, `_InfoRow`, `_StatusLine`, `_SnapshotStat`, `_QuickDeviceStat`, `_RailItem`, `_RailData`, `_SignalBars`, `_SummaryBox`, `_MemberCard`, `_Bar`, `_Timeline` | ค่าที่จะแสดง | ไม่มี |
| ตกแต่ง | `_Brand`, `_Glow`, `_ScannerFrame`, `_LiveBadge`, `_MiniBadge`, `_CountBadge`, `_Panel` | สี/ข้อความ/child | ไม่มี |

คำตอบ 6 ข้อสำหรับ Stateless ทุกตัว:
1. **ทำไม Stateless:** หน้าที่คือ "วาดตามข้อมูลที่ได้รับ" ไม่ต้องจำอะไรเอง
2. **รับข้อมูลผ่าน:** constructor (ดูตารางด้านบน)
3. **รับจาก Parent:** ใช่ ส่วนใหญ่มาจาก `CommandDashboard` ที่แปลง `TrainingState` เป็น `Trainee`
4. **Callback:** มีในกลุ่มควบคุม/เลือก (ใช้ `VoidCallback`/`ValueChanged<int>`) แล้ว Parent ส่ง Event เข้า Bloc
5. **ถ้าต้องการให้ข้อมูลเปลี่ยน:** เปลี่ยนที่แหล่ง (Bloc emit / setState ใน Parent) แล้ว Parent rebuild และส่งค่าใหม่ลงมา (**lifting state up**)
6. **ทำไมไม่ต้องมี mutable state:** State อยู่ที่จุดเดียว (single source of truth) ทำให้ Widget ทดสอบง่าย ใช้ซ้ำได้ และใช้ `const` ได้

### 5.3 State Management ที่ใช้จริง

| เทคนิค | ใช้หรือไม่ | ที่ไหน |
|---|---|---|
| **Bloc** (`flutter_bloc`) | ✅ | `TrainingBloc` (`training_bloc.dart:162`) |
| `BlocProvider` | ✅ | `start_screen.dart:67` |
| `BlocConsumer` (builder + listener) | ✅ | `start_screen.dart:327` |
| `setState` | ✅ | 4 State class |
| `FutureBuilder` | ✅ | `reports_screen.dart:51` |
| `StatefulBuilder` | ✅ | dialog แก้โปรไฟล์ `start_screen.dart:948` |
| `StreamSubscription` / `StreamController.broadcast` | ✅ | Dashboard, Bloc, Repository |
| Cubit | ❌ ไม่มี | – |
| Provider / Riverpod | ❌ ไม่มี (BlocProvider ภายในใช้ package provider แต่โค้ดเราไม่ได้เรียกตรง) | – |
| ChangeNotifier / ValueNotifier | ❌ ไม่มี | – |
| StreamBuilder | ❌ ไม่มี | – |

---

## 6. State Management และ Lifecycle ละเอียด

### TrainingBloc (`lib/training/training_bloc.dart`)

**TrainingState** (`:68`) เป็น immutable + `Equatable` มีฟิลด์ 16 ตัว เปลี่ยนค่าด้วย `copyWith` (`:105`)

| ฟิลด์ | ความหมาย |
|---|---|
| `readings` | ค่าล่าสุดของทุกนาฬิกา |
| `history` | ค่าทั้งหมดที่บันทึกระหว่างจับเวลา (ไม่ซ้ำ) → ใช้กราฟและบันทึกรายงาน |
| `alerts` | รายการแจ้งเตือนปัจจุบัน |
| `selectedIndex` | ผู้ฝึกที่เลือก (0–3) |
| `elapsedSeconds`, `paused`, `ended` | สถานะการจับเวลา |
| `deviceOnline`, `awaitingResumeChoice` | นาฬิกา A-01 ออนไลน์ไหม / รอให้เลือกว่าจะนับต่อหรือไม่หลังหลุด |
| `feedback` | ข้อความข้อเสนอแนะ |
| `pairing`, `pairingSucceeded`, `pairingMessage` | สถานะจับคู่ QR |
| `saving`, `saveError`, `savedMissionId` | สถานะบันทึกภารกิจ |

**Events ทั้ง 10 ชนิด และ handler** (ลงทะเบียนที่ `:164-224`)

| Event | มาจาก | ผลลัพธ์ |
|---|---|---|
| `TrainingStarted` | `BlocProvider.create` (`start_screen.dart:74`) | `_onStarted` subscribe `repository.watchVitals()` |
| `VitalsReceived` | stream ของ repository | `_onVitals` คำนวณออนไลน์/แจ้งเตือน/ประวัติ |
| `MissionTicked` | `Timer.periodic` 1 วินาที (`:225`) | `elapsedSeconds + 1` ถ้าไม่ pause |
| `MissionPauseToggled` | ปุ่ม ▶/⏸ ใน `_TopBar` | สลับ pause (ถ้าจบไปแล้ว = เริ่มภารกิจใหม่) |
| `MissionRestarted` | ปุ่มรีเซ็ต | เวลา=0, ล้าง history |
| `MissionResumed` | ปุ่มนับต่อ (หลังนาฬิกากลับมา) | `paused=false` |
| `TraineeSelected(index)` | แตะการ์ด/จุดบนแผนที่ | เปลี่ยน `selectedIndex` |
| `FeedbackChanged(text)` | พิมพ์ใน bottom sheet | เก็บ `feedback` |
| `MissionEnded` | ยืนยันจบ / ปุ่มบันทึกข้อเสนอแนะ | `_onEnded` เรียก `saveMission` |
| `DevicePairRequested` | หลังสแกน QR | `_onPairDevice` เรียก `pairDevice` |

**Lifecycle ของ Bloc:** สร้างใน `BlocProvider.create` เมื่อเข้าแดชบอร์ด และเมื่อ route แดชบอร์ดถูกเอาออก (logout) `BlocProvider` จะเรียก `close()` (`:387`) ซึ่ง cancel ticker, subscription และ `repository.dispose()`

### เมื่อ State เปลี่ยน ทำไม UI เปลี่ยนตาม
1. Bloc `emit(newState)`
2. `Equatable` เทียบกับ state เดิม ถ้าเท่ากันจะไม่แจ้ง
3. `BlocConsumer.builder` (`start_screen.dart:360`) ถูกเรียกพร้อม state ใหม่ → สร้าง Widget tree ใหม่
4. `listener` (`:333`) ถูกเรียกเฉพาะเมื่อ `listenWhen` (`:328`) เป็นจริง ใช้แสดง SnackBar (side effect) โดยไม่ต้องสร้าง UI ใหม่
5. Flutter เทียบ Widget tree ใหม่กับเก่า แล้วอัปเดตเฉพาะ Element/RenderObject ที่เปลี่ยน

---

## 7. Navigation ทุกเส้นทาง

ใช้ **Navigator 1.0 แบบ imperative** (`MaterialPageRoute`) ไม่มี named routes, GoRouter, BottomNavigationBar หรือ IndexedStack

### Navigation Diagram

```
main.dart
  └─ runApp(StartScreen)                         start_screen.dart:49
       └─ MaterialApp(home: Builder(loginBuilder))   :140
            └─ [1] LoginScreen
                  │ login สำเร็จ → Navigator.pushReplacement        login_screen.dart:86
                  ▼
               [2] CommandDashboard (ภายใน BlocProvider<TrainingBloc>)
                  ├─ ปุ่ม "สแกนเพื่อเชื่อมต่อ" → push<String>(fullscreenDialog)  :1144
                  │     └─ [3] _QrPairingScreen ── pop(qrValue) ──► กลับ Dashboard
                  ├─ ปุ่ม "สรุปผลการฝึก / ประวัติ" / "ดูรายงานที่บันทึกแล้ว" / SnackBar "ดูสรุป"
                  │     → push                                       :1303
                  │     └─ [4] ReportsScreen
                  │           └─ แตะการ์ด → push                    reports_screen.dart:176
                  │                 └─ [5] MissionReportScreen ── Back ──► [4] ── Back ──► [2]
                  ├─ showDialog: แผนที่ / แก้โปรไฟล์ / ยืนยันจบ / ยืนยันออก
                  ├─ showModalBottomSheet: ข้อเสนอแนะ
                  └─ ออกจากระบบ → signOut → pushAndRemoveUntil(LoginScreen)   start_screen.dart:83
                        └─ [1] LoginScreen (stack ถูกล้างหมด)
```

### รายละเอียดแต่ละหน้า

| หน้า | เข้าจาก | ปุ่ม/ฟังก์ชัน | ส่งข้อมูลเข้า | กด Back | เปลี่ยนหน้าอัตโนมัติ |
|---|---|---|---|---|---|
| [1] Login | เปิดแอป / logout | `MaterialApp.home`, `onLogout` | `dashboardBuilder`, `authenticate`, `showDemoAccount` | ออกจากแอป (เป็นหน้าเดียวใน stack) | login สำเร็จ → Dashboard |
| [2] Dashboard | Login | `_login()` → `pushReplacement` | `onLogout`, `database`, `profileRepository` + Bloc จาก `BlocProvider` | ออกจากแอป เพราะ Login ถูกแทนที่ไปแล้ว | ไม่มี |
| [3] QR | Dashboard | `_showPairingScanner` | `memberId` | กลับ Dashboard (ค่าที่ได้ = null → ไม่ทำอะไร) | สแกนเจอ → `pop(value)` อัตโนมัติ |
| [4] Reports | Dashboard | `_showSavedReports` | `loadReports` (function) | กลับ Dashboard | ไม่มี |
| [5] Report detail | Reports | `onTap` ของ ListTile | `MissionReport report` | กลับ Reports | ไม่มี |

**การส่งข้อมูลกลับ:** `_QrPairingScreen` ใช้ `Navigator.pop(value)` แล้วฝั่ง Dashboard `await Navigator.push<String>(...)` ได้ค่า QR กลับมา (`start_screen.dart:1144-1153`)

**ทำไม Bloc ยังอยู่ตอนเปิดหน้า Reports:** หน้า Reports ถูก push ซ้อนบน Dashboard ทำให้ Dashboard (และ BlocProvider) ยังอยู่ใน stack การจับเวลาและรับข้อมูลจึงยังทำงานต่อ

### Data Flow Diagram (ภาพรวม)

```
 Amazfit Bip 6 ──(Zepp app)──► Firebase RTDB: liveDevices/A-01
                                        │ onValue stream
                                        ▼
                     FirebaseTrainingRepository.watchVitals()
                     (parse → List<VitalReading>, re-emit ทุก 1 วินาที)
                                        │ Stream
                                        ▼
                      TrainingBloc ──► VitalsReceived ──► _onVitals
                                        │ emit(TrainingState)
                                        ▼
                      BlocConsumer (CommandDashboard)
                     readings + profiles ──► List<Trainee> (liveTrainees)
                                        │ constructor
                                        ▼
            _TopBar  _TraineeTile  _MetricCard  _VitalChart  _AlertCard ...

 ผู้บัญชาการกด "สิ้นสุดภารกิจ" ──► MissionEnded ──► saveMission()
                                        ──► Firebase: missions/{id}
                                        ──► ReportsScreen อ่านกลับมาแสดง
```

---

## 8. การทำงานของฟังก์ชันหลัก (User Action → UI Rebuild)

### 8.1 เข้าสู่ระบบ
```
User กด "เข้าสู่ศูนย์บัญชาการ" (Key 'login-button')
→ LoginScreen._login()                                  login_screen.dart:66
→ _formKey.currentState!.validate()  (ตรวจอีเมลด้วย _emailPattern, รหัส ≥ 6 ตัว)
→ setState(_loading = true)  → ปุ่มเป็น spinner
→ _authenticateWithFirebase()                            :91
→ FirebaseAuth.signInWithEmailAndPassword
→ สำเร็จ: true / FirebaseAuthException: false
→ if (!mounted) return
→ false: setState(_loading=false) + SnackBar แดง
→ true : Navigator.pushReplacement(dashboardBuilder)    :86
```

### 8.2 รับสัญญาณชีพแบบเรียลไทม์
```
นาฬิกาเขียน liveDevices/A-01
→ watchVitals(): _database.ref('liveDevices').onValue.listen   firebase_training_repository.dart:28
→ _parseReadings() แปลง Map → VitalReading (ค่าผิดชนิด = 0)    :46
→ _emit() ใส่ StreamController.broadcast
   (+ Timer 1 วินาที re-emit เพื่อให้ "ค่าเก่าเกิน 30 วินาที" กลายเป็นออฟไลน์ได้)
→ TrainingBloc._onStarted listen → add(VitalsReceived)        training_bloc.dart:235
→ _onVitals()                                                  :245
   • deviceOnline = A-01 isOnlineAt(now)
   • เชื่อมครั้งแรก → เริ่มจับเวลาอัตโนมัติ
   • หลุดกลางภารกิจ → paused + awaitingResumeChoice
   • alerts = HR ≥ 150 หรือแบต ≤ 20%
   • history เพิ่มเฉพาะตอนจับเวลา และกันค่าซ้ำด้วย key memberId:recordedAt
→ emit(state.copyWith(...))
→ BlocConsumer.builder: map profiles + readings → liveTrainees  start_screen.dart:374
   • สีสถานะใช้ _contextualRisk() ตามกิจกรรม/อายุ/ชีพจรพื้นฐาน  :910
→ UI rebuild: การ์ด, กราฟ, แผนที่, แจ้งเตือน
```

### 8.3 จับคู่นาฬิกาด้วย QR
```
User กด "สแกนเพื่อเชื่อมต่อ" ใน _Bip6Overview (ใช้ได้เฉพาะ A-01)   start_screen.dart:1689
→ onPair → _showPairingScanner(trainee)                              :1143
→ Navigator.push<String>(_QrPairingScreen)
→ MobileScanner.onDetect → _onDetect → _scanner.stop() → pop(value)  :1399
→ กลับมา: context.read<TrainingBloc>().add(DevicePairRequested(id, payload))
→ _onPairDevice: emit(pairing=true)                                  training_bloc.dart:353
→ repository.pairDevice()                                            firebase_training_repository.dart:84
   • แยก registrationId จาก URL ?registrationId= / JSON / ข้อความล้วน
   • อ่าน deviceRegistrations/{id} ตรวจ memberId == A-01 และ deviceId == bip6-01
   • เขียน deviceBindings/A-01 = registrationId
→ emit(pairingMessage = สำเร็จ หรือข้อความ error)
→ BlocConsumer.listener → SnackBar เขียว/แดง                          start_screen.dart:353
```

### 8.4 จบภารกิจและบันทึกรายงาน
```
User กด "สิ้นสุดภารกิจ" → _confirmEnd() dialog → "ยืนยันสิ้นสุด"      start_screen.dart:1321
  (หรือ "เขียนและบันทึกข้อเสนอแนะ" → _showFeedbackSheet → พิมพ์ = FeedbackChanged → กดบันทึก)
→ add(MissionEnded)
→ _onEnded: ถ้ากำลังบันทึก/จบแล้ว → ไม่ทำซ้ำ                         training_bloc.dart:318
→ emit(saving=true, paused=true)
→ repository.saveMission(history, feedback, elapsedSeconds)          firebase_training_repository.dart:140
   • ต้อง login อยู่ (currentUser != null)
   • ref('missions').push() สร้าง id
   • อ่าน members/ เก็บสำเนาโปรไฟล์ ณ เวลานั้น
   • set({...vitalHistory, memberProfiles, startedAt, endedAt: ServerValue.timestamp...})
→ สำเร็จ: emit(ended=true, savedMissionId) → SnackBar "บันทึกผลการฝึกแล้ว" + ปุ่ม "ดูสรุป"
→ ล้มเหลว: emit(saveError) → SnackBar แดง (history ยังอยู่ กดบันทึกใหม่ได้)
```

### 8.5 แก้ไขข้อมูลผู้ฝึก
```
User กด "แก้ไขข้อมูลผู้ฝึก" → _editProfile(profile)                   start_screen.dart:935
→ สร้าง TextEditingController ให้แต่ละช่อง
→ showDialog + StatefulBuilder (setDialogState สำหรับ Dropdown)
→ กด "บันทึก" → pop(true)
→ เก็บค่าเดิม → setState() เปลี่ยนค่า (optimistic update, จำกัด BPM 35–140, อายุ 15–80)
→ profileRepository.saveProfile() → members/{id}.set(...)             member_profile_repository.dart:93
→ สำเร็จ: SnackBar เขียว / ล้มเหลว: setState คืนค่าเดิม + SnackBar แดง
→ รอ 350ms ให้ animation ปิด dialog จบ แล้ว dispose controllers
```

### 8.6 ความคืบหน้าภารกิจ
```
ปุ่ม "เพิ่ม/ลด 10%" / "รีเซ็ต" / Switch อัตโนมัติ
→ _setMissionProgress()                                              start_screen.dart:878
→ setState(_missionProgress) → update missionState/current ใน Firebase
→ ทุกเครื่องที่ฟัง missionState/current (initState :301) ได้ค่าใหม่ → setState
โหมดอัตโนมัติ: ใน builder ถ้า elapsedSeconds/10 > _lastAutomaticStep → addPostFrameCallback → +1%  :361-372
```

### 8.7 ดูรายงานย้อนหลัง
```
User กด "สรุปผลการฝึก / ประวัติ" → _showSavedReports()               start_screen.dart:1302
→ push ReportsScreen(loadReports: closure)
→ initState → _reload() → loadReports() → ref('missions').get()       :1309
→ MissionReport.fromJson() กรองค่าไม่ถูกต้อง (≤0, >250, ถอดนาฬิกา, ปิดแอป, เวลาซ้ำ)  mission_report.dart:48
→ FutureBuilder: loading → error(ปุ่มลองใหม่) → empty → ListView
→ แตะรายการ → push MissionReportScreen → _MemberCard → _Bar (ต่ำสุด/เฉลี่ย/สูงสุด) + _Timeline (8 ช่วง)
```

### 8.8 ออกจากระบบ
```
ปุ่ม logout → _confirmLogout() → ยืนยัน → widget.onLogout()           start_screen.dart:1349
→ FirebaseAuth.signOut()                                             :81
→ pushAndRemoveUntil(LoginScreen, (_) => false)                      :83
→ Dashboard ถูกเอาออก → State.dispose() + TrainingBloc.close()
```

### การจัดการข้อผิดพลาด (Error Handling)

| จุด | วิธีจัดการ | ไฟล์ |
|---|---|---|
| Login ผิด | catch `FirebaseAuthException` → SnackBar | login_screen.dart:98 |
| Reset password | ตรวจรูปแบบอีเมล + catch → SnackBar | login_screen.dart:103 |
| ข้อมูลจาก Firebase ผิดชนิด | `_asInt`/`_asDouble` คืน 0, `is! Map` ข้าม | firebase_training_repository.dart:80 |
| QR ผิด | โยน `FormatException` พร้อมข้อความไทย → Bloc แสดงข้อความนั้น | :86-98, training_bloc.dart:373 |
| บันทึกภารกิจไม่สำเร็จ | `on Object` → `saveError` → SnackBar | training_bloc.dart:342 |
| บันทึกโปรไฟล์ไม่สำเร็จ | rollback ค่าเดิม + SnackBar | start_screen.dart:1110 |
| โหลดโปรไฟล์ไม่สำเร็จ | `onError` → SnackBar | start_screen.dart:291 |
| โหลดรายงานไม่สำเร็จ | `FutureBuilder.hasError` → ปุ่มลองใหม่ | reports_screen.dart:57 |
| เปิดกล้องไม่ได้ | `errorBuilder` + ปุ่มกรอกโค้ดเอง | start_screen.dart:1517 |
| ใช้ context หลัง await | ตรวจ `mounted` ทุกจุด | หลายไฟล์ |
| ข้อมูลรายงานเก่า/ไม่ครบ | `reportMap`/`reportValues` รองรับทั้ง Map และ List | mission_report.dart:2-12 |

---

## 9. Source Code สำคัญ อธิบายทีละบรรทัด

### 9.1 `lib/main.dart`
```dart
Future<void> main() async {                         // async เพราะต้อง await Firebase
  WidgetsFlutterBinding.ensureInitialized();        // ต้องเรียกก่อนใช้ plugin (Firebase) ก่อน runApp
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform, // เลือกค่าตามแพลตฟอร์มจาก firebase_options.dart
  );
  runApp(const StartScreen());                      // Widget แรกของแอป (ไม่ส่ง repositoryFactory = ใช้ Firebase จริง)
}
```

### 9.2 สร้าง Bloc ให้แดชบอร์ด (`start_screen.dart:65-90`)
```dart
dashboardBuilder = (dashboardContext) {
  final usesFirebase = repositoryFactory == null;      // ไม่มี factory = โหมดใช้งานจริง
  return BlocProvider(
    create: (_) => TrainingBloc(                       // สร้าง Bloc ครั้งเดียวต่อการเข้าแดชบอร์ด
      repositoryFactory?.call() ??                     // test: SimulatedTrainingRepository
          FirebaseTrainingRepository(...),             // จริง: Firebase
    )..add(const TrainingStarted()),                   // สั่งเริ่มฟัง vitals ทันที
    child: CommandDashboard(
      database: usesFirebase ? FirebaseDatabase.instance : null,
      onLogout: () async { ... pushAndRemoveUntil(loginBuilder) },
    ),
  );
};
```
`BlocProvider` ทำให้ Widget ทุกตัวใต้ `CommandDashboard` เรียก `context.read<TrainingBloc>()` ได้ และปิด Bloc ให้เองเมื่อออกจากหน้า

### 9.3 `_login()` (`login_screen.dart:66-89`)
```dart
Future<void> _login() async {
  FocusScope.of(context).unfocus();                    // ซ่อนคีย์บอร์ด
  if (!_formKey.currentState!.validate()) return;      // รัน validator ทุกช่อง ผิด = หยุด
  setState(() => _loading = true);                     // rebuild: ปุ่มเป็น spinner และกดซ้ำไม่ได้
  final authenticated = widget.authenticate != null    // มีฟังก์ชันจาก test ไหม
      ? await widget.authenticate!(...)
      : await _authenticateWithFirebase();             // ใช้ Firebase จริง
  if (!mounted) return;                                // หน้าถูกปิดระหว่างรอ → ห้ามใช้ context
  if (!authenticated) {
    setState(() => _loading = false);                  // คืนปุ่ม
    ScaffoldMessenger.of(context).showSnackBar(...);   // แจ้ง error
    return;
  }
  Navigator.of(context).pushReplacement(               // แทนที่หน้า Login (กด Back ไม่กลับมา Login)
    MaterialPageRoute<void>(builder: widget.dashboardBuilder),
  );
}
```

### 9.4 `_onEnded` (`training_bloc.dart:318-351`)
```dart
Future<void> _onEnded(MissionEnded event, Emitter<TrainingState> emit) async {
  if (state.saving || state.ended) return;             // กันกดซ้ำ / บันทึกซ้ำ
  emit(state.copyWith(saving: true, paused: true, ...));  // หยุดเวลา + บอก UI ว่ากำลังบันทึก
  try {
    final missionId = await repository.saveMission(    // เรียกชั้น Data (ไม่รู้ว่าเป็น Firebase หรือ mock)
      state.history, state.feedback,
      elapsedSeconds: state.elapsedSeconds,
    );
    emit(state.copyWith(ended: true, saving: false, savedMissionId: missionId));
  } on Object {                                        // ทุก error
    emit(state.copyWith(saving: false, saveError: 'บันทึกภารกิจไม่สำเร็จ ...'));
  }
}
```

### 9.5 `watchVitals()` (`firebase_training_repository.dart:27-44`)
```dart
Stream<List<VitalReading>> watchVitals() {
  _liveSubscription ??= _database.ref('liveDevices').onValue.listen(  // ??= กัน subscribe ซ้ำ
    (event) { _latest = _parseReadings(event.snapshot.value); _emit(); },
    onError: _controller.addError,                     // ส่ง error ต่อเข้า stream
  );
  _registrationSubscription ??= ...listen((e) => _pairA01(e.snapshot.value)); // จับคู่ A-01 อัตโนมัติ
  _freshnessTimer ??= Timer.periodic(                  // ส่งค่าเดิมซ้ำทุก 1 วินาที
    const Duration(seconds: 1), (_) => _emit(),        // เพื่อให้ตรวจ "ข้อมูลเก่าเกิน 30 วิ" ได้
  );
  return _controller.stream;                           // broadcast stream
}
```

### 9.6 `ReportsScreen` + FutureBuilder (`reports_screen.dart:26-60`)
```dart
late Future<List<MissionReport>> _reports;  // เก็บ Future ไว้ใน State
DateTime? _date;                            // วันที่กรอง

void initState() { super.initState(); _reload(); }    // โหลดครั้งเดียวตอนสร้าง
void _reload() { _reports = widget.loadReports(); }   // ใช้ widget.xxx เข้าถึงค่าจาก StatefulWidget

body: FutureBuilder<List<MissionReport>>(
  future: _reports,
  builder: (context, snapshot) {
    if (snapshot.connectionState != ConnectionState.done) return spinner;  // กำลังโหลด
    if (snapshot.hasError) return ข้อความ + ปุ่ม 'ลองใหม่' (setState(_reload));
    ... แสดงรายการ
  },
)
```

---

## 10. จุดเด่นและข้อจำกัด

### จุดเด่น
- แยกชั้น UI / Bloc / Repository ชัดเจน และสลับ Firebase เป็นข้อมูลจำลองเพื่อทดสอบได้ (Dependency Injection ผ่าน constructor)
- State ของภารกิจเป็น immutable + Equatable ทำให้ทดสอบ Bloc ได้ง่าย (`test/training_bloc_test.dart`)
- รองรับการหลุดของนาฬิกา: หยุดเวลาอัตโนมัติ แล้วให้ผู้ใช้เลือกนับต่อหรือรีเซ็ต
- ประเมินความเสี่ยงตามบริบท (พัก/เคลื่อนที่/วิ่ง, อายุ, ชีพจรพื้นฐาน) ใน `_contextualRisk`
- รายงานกรองข้อมูลผิดปกติและค่าซ้ำ ไม่ให้ค่าเฉลี่ยเพี้ยน
- มี Security Rules จำกัดสิทธิ์อ่าน/เขียนตามประเภทผู้ใช้
- Responsive layout และใช้ `mounted` ป้องกัน error หลัง async
- `flutter analyze` ไม่มี issue และ test ผ่าน 9/9

### ข้อจำกัดที่ยังมีอยู่ (ตอบอย่างตรงไปตรงมาถ้าถูกถาม)
1. `start_screen.dart` ยังยาวมาก (~3,260 บรรทัด) ควรแยกไฟล์ในอนาคต
2. ข้อความ "N คนออนไลน์" ใน dialog แผนที่ใช้ `trainees.length` (จำนวนทั้งหมด) ไม่ได้นับเฉพาะคนออนไลน์ (`start_screen.dart:1221`)
3. Checkbox "จดจำการเข้าสู่ระบบ" (`_remember`) เปลี่ยนค่าได้แต่ยังไม่ได้ใช้ (Firebase Auth จำ session เองอยู่แล้วบน Android)
4. แอปเปิดที่หน้า Login เสมอ ยังไม่ตรวจ `FirebaseAuth.currentUser` เพื่อข้าม Login
5. การแจ้งเตือนใน Bloc ใช้เกณฑ์คงที่ (HR ≥ 150) แต่สีบนการ์ดใช้ `_contextualRisk` ทำให้สองส่วนอาจไม่ตรงกัน
6. จับคู่นาฬิกาได้เฉพาะ A-01 กับ `bip6-01` (ทั้งในโค้ดและ Security Rules)
7. กล่อง "จุดแข็ง/ควรพัฒนา" ใน bottom sheet เป็นข้อความตายตัว และช่องข้อเสนอแนะไม่มี controller (เปิด sheet ใหม่ช่องจะว่าง แม้ค่าใน Bloc ยังอยู่)
8. Stream ของ vitals ใน Bloc และ progress ใน Dashboard ไม่มี `onError` (ถ้า Rules ปฏิเสธจะไม่มีข้อความบนจอ) และ `_setMissionProgress` ไม่มี try/catch
9. ความคืบหน้าอัตโนมัติถูกกระตุ้นจากใน `build()` ผ่าน `addPostFrameCallback` (ทำงานได้ แต่ไม่ใช่รูปแบบที่ดีที่สุด ควรย้ายไป Bloc)
10. `missionState` และการโหลด `missions` เรียก Firebase จาก UI ตรง ๆ ไม่ผ่าน Repository
11. ภาพ VR และแผนที่เป็นภาพจำลองที่วาดด้วย CustomPainter ไม่ใช่กล้องจริง
12. แอปบนนาฬิกา (`zepp_bip6/README.md`) ระบุเองว่าโปรโตคอลส่งข้อมูลจากนาฬิกาไป Firebase ยังไม่สมบูรณ์

---

## 11. คำถามจำลองจากอาจารย์ (35 ข้อ)

### หมวด A: StatelessWidget และ StatefulWidget

**Q1. โปรเจกต์มี StatefulWidget กี่ตัว อะไรบ้าง**
4 ตัว: `LoginScreen` (login_screen.dart:29), `CommandDashboard` (start_screen.dart:201), `_QrPairingScreen` (start_screen.dart:1377), `ReportsScreen` (reports_screen.dart:19) และมี State class คู่กัน 4 ตัว

**Q2. มี StatelessWidget กี่ตัว**
31 ตัว: login_screen 2, reports_screen 4, start_screen 25 (ดูตารางหัวข้อ 5) ไม่นับ CustomPainter 3 ตัวเพราะไม่ใช่ Widget

**Q3. ทำไม LoginScreen ต้องเป็น StatefulWidget**
มี `_loading`, `_obscure` ที่เปลี่ยนแล้ว UI ต้องเปลี่ยน และถือ `TextEditingController` ที่ต้อง dispose (login_screen.dart:45-58)

**Q4. ถ้าเปลี่ยน LoginScreen เป็น Stateless จะได้ไหม**
ไม่ได้ เพราะเรียก `setState` ไม่ได้ (ปุ่มตา, spinner) และ controller จะถูกสร้างใหม่ทุก build ข้อความที่พิมพ์จะหาย

**Q5. `_QrPairingScreen` ไม่มี setState ทำไมยังเป็น Stateful**
เพราะต้องสร้าง `MobileScannerController` ครั้งเดียวและ `dispose()` ปิดกล้องตอนออก (start_screen.dart:1387-1397) Stateful ไม่ได้มีไว้แค่ setState แต่มีไว้จัดการ lifecycle ด้วย

**Q6. ทำไม `_TopBar` เป็น Stateless ทั้งที่เวลาเปลี่ยนทุกวินาที**
`_TopBar` ไม่ได้เก็บเวลาเอง แต่รับ `elapsed` จาก Parent (start_screen.dart:440) เมื่อ Bloc emit เวลาใหม่ `BlocConsumer` rebuild แล้วสร้าง `_TopBar` ใหม่ด้วยค่าใหม่

**Q7. `MissionReportScreen` เป็นหน้าเต็มแต่เป็น Stateless ทำไม**
แค่แสดง `MissionReport` ที่ส่งมาทาง constructor (reports_screen.dart:199) ไม่มีอะไรเปลี่ยนระหว่างดู ส่วนที่ขยาย/ยุบได้ใช้ `ExpansionTile` ซึ่งเก็บ state เอง

**Q8. Stateless ส่งข้อมูลกลับ Parent อย่างไร**
ผ่าน callback เช่น `_TraineeTile.onTap`, `_TacticalMap.onSelected(int)`, `_TopBar.onPause` แล้ว Parent ส่ง Event เข้า Bloc (start_screen.dart:555-558)

**Q9. `const` ช่วยอะไร**
Widget const เป็น instance เดียวกันทุกครั้ง Flutter จึงข้ามการ rebuild ได้ เช่น `const _Brand()` ใน LoginScreen

### หมวด B: setState() และ Lifecycle

**Q10. ทำไมต้องใช้ initState() ใน CommandDashboard**
เพื่อ subscribe stream โปรไฟล์และ progress **ครั้งเดียว** ตอนสร้างหน้า (start_screen.dart:267-315) ถ้าทำใน build จะ subscribe ซ้ำทุก rebuild (ทุกวินาที)

**Q11. ถ้าไม่มี dispose() ใน CommandDashboard จะเกิดอะไร**
Subscription ยังทำงานหลังหน้าปิด → memory leak และยังรับข้อมูลจาก Firebase ไม่หยุด (start_screen.dart:318-323)

**Q12. ถ้าไม่ dispose TextEditingController**
ทรัพยากรค้าง (listener) เกิด memory leak, Flutter debug จะเตือนได้ (login_screen.dart:54-58)

**Q13. setState ทำอะไรจริง ๆ**
เรียก callback เปลี่ยนค่า แล้ว mark Element ว่า "dirty" เฟรมถัดไป Flutter เรียก `build()` ใหม่ของ State นั้น

**Q14. ทำไมต้องเช็ก `mounted`**
หลัง `await` หน้าอาจถูกปิดแล้ว ถ้าเรียก `setState` หรือใช้ `context` จะ error (login_screen.dart:73, start_screen.dart:1059, :1150)

**Q15. ทำไมใช้ addPostFrameCallback ในการเพิ่ม progress อัตโนมัติ**
ห้ามเรียก setState ระหว่าง build จึงเลื่อนไปทำหลังเฟรมวาดเสร็จ (start_screen.dart:365)

**Q16. ทำไม `_editProfile` รอ 350ms ก่อน dispose controller**
`showDialog` คืนค่าก่อนแอนิเมชันปิดจบ ถ้า dispose ทันที TextField ที่ยังวาดอยู่จะใช้ controller ที่ถูก dispose แล้ว (comment ที่ start_screen.dart:1132)

**Q17. มีการใช้ didChangeDependencies / didUpdateWidget ไหม**
ไม่มีในโปรเจกต์ ใช้แค่ `initState`, `build`, `dispose` และ `mounted`

### หมวด C: Navigation

**Q18. Login แล้วไป Dashboard ใช้คำสั่งอะไร ทำไม**
`Navigator.pushReplacement` (login_screen.dart:86) แทนที่หน้า Login ทำให้กด Back แล้วไม่กลับมาหน้า Login

**Q19. Logout ทำอย่างไร**
`signOut()` แล้ว `pushAndRemoveUntil(..., (_) => false)` ล้าง stack ทั้งหมด (start_screen.dart:80-87) Dashboard ถูกทำลาย Bloc ถูก close

**Q20. ส่งข้อมูลจากหน้า QR กลับมา Dashboard อย่างไร**
`Navigator.pop(context, value)` (start_screen.dart:1405) แล้วฝั่ง Dashboard `await Navigator.push<String>()` ได้ค่ากลับ (:1144)

**Q21. ส่งข้อมูลไปหน้า MissionReportScreen อย่างไร**
ผ่าน constructor `MissionReportScreen(report: r)` (reports_screen.dart:176-181)

**Q22. ใช้ Named routes หรือ GoRouter ไหม**
ไม่ใช้ ใช้ `MaterialPageRoute` ตรง ๆ เพราะแอปมีแค่ 5 หน้าและส่ง object ผ่าน constructor ได้ง่าย

**Q23. หน้า Reports เชื่อมกับ Firebase อย่างไรโดยไม่ import Firebase**
Dashboard ส่งฟังก์ชัน `loadReports` เข้าไป (start_screen.dart:1305-1315) ReportsScreen แค่เรียกฟังก์ชันนั้น ทำให้ test ส่งข้อมูลปลอมได้

### หมวด D: Backend / Database / API

**Q24. ข้อมูลชีพจรมาจากไหน**
นาฬิกาเขียน `liveDevices/A-01` ใน Firebase Realtime Database แอปฟังด้วย `onValue` ใน `watchVitals()` (firebase_training_repository.dart:28)

**Q25. ทำไมเลือก Realtime Database**
ต้องการ push ข้อมูลแบบเรียลไทม์ทุกวินาทีด้วย stream `onValue` โครงสร้างข้อมูลเป็น tree ง่าย ๆ

**Q26. ถ้าฐานข้อมูลเชื่อมต่อไม่ได้ ระบบทำอย่างไร**
- Vitals: ไม่มีค่าใหม่ → timer 1 วินาทียัง re-emit ค่าเดิม → เกิน 30 วินาทีถือว่าออฟไลน์ (`isOnlineAt`, models.dart) → หยุดเวลาอัตโนมัติ
- บันทึกภารกิจ: error → `saveError` → SnackBar แดง history ไม่หาย (training_bloc.dart:342)
- โหลดรายงาน: FutureBuilder แสดงข้อความ + ปุ่มลองใหม่ (reports_screen.dart:57)
- บันทึกโปรไฟล์: rollback (start_screen.dart:1110)

**Q27. ข้อมูลภารกิจที่บันทึกมีอะไรบ้าง**
`id, evaluatorId, feedback, status, startedAt, endedAt, elapsedSeconds, readingCount, memberIds, memberProfiles, vitalHistory` (firebase_training_repository.dart:172-190)

**Q28. ทำไมมี `{'_empty': true}`**
Realtime Database ลบ Map ว่างทิ้ง จึงใส่ marker ให้ภารกิจที่ไม่มีข้อมูลยังมี field อยู่ (comment ที่ :187)

**Q29. ป้องกันคนอื่นเขียนข้อมูลอย่างไร**
`database.rules.json`: ต้อง login, commander ต้องใช้ provider password, นาฬิกาเขียน `liveDevices/A-01` ได้เฉพาะถ้า `deviceBindings/A-01 == auth.uid`

### หมวด E: Business Logic

**Q30. การแจ้งเตือนเกิดเมื่อไร**
ใน `_onVitals` เมื่อออนไลน์และ HR ≥ 150 หรือแบต ≤ 20% (training_bloc.dart:257-269, `risk` ใน models.dart)

**Q31. `_contextualRisk` ต่างจาก `risk` อย่างไร**
`risk` ใช้เกณฑ์คงที่ ส่วน `_contextualRisk` (start_screen.dart:910) ใช้กิจกรรม: พัก = เทียบชีพจรพื้นฐาน +35/+60, เคลื่อนที่/วิ่ง = เทียบ % ของ 220−อายุ

**Q32. ทำไมนาฬิกาหลุดแล้วไม่นับเวลาต่อเอง**
`_onVitals` ตั้ง `paused=true` และ `awaitingResumeChoice=true` เมื่อหลุด ให้ผู้บัญชาการเลือกกดนับต่อ (`MissionResumed`) หรือรีเซ็ต (training_bloc.dart:290-303)

**Q33. กันค่าซ้ำใน history อย่างไร**
ใช้ Set key `memberId:recordedAt` (training_bloc.dart:270-284) เพราะ repository re-emit ค่าเดิมทุกวินาที

### หมวด F: Architecture

**Q34. State ของหน้านี้อยู่ที่ไหน**
State ของภารกิจ (เวลา, vitals, แจ้งเตือน, บันทึก) อยู่ใน `TrainingBloc` ส่วน State ที่ใช้เฉพาะหน้า (โปรไฟล์, progress) อยู่ใน `_CommandDashboardState` ใช้ทั้งสองแบบตามขอบเขตของข้อมูล

**Q35. ทำไมใช้ Repository แบบ interface**
`TrainingRepository` (training_repository.dart:6) ทำให้ Bloc ไม่ผูกกับ Firebase ตอน test จึงใช้ `SimulatedTrainingRepository` ได้ (test/widget_test.dart:13)

### หมวด G: Error Handling และการทดสอบ

**Q36. มีการทดสอบอะไรบ้าง**
9 test: widget test ทั้ง flow (Login → Dashboard → แผนที่ → แก้โปรไฟล์ → จบภารกิจ), Bloc test (จับเวลาก่อนนาฬิกาต่อ, ออฟไลน์/ต่อใหม่, บันทึกรายงาน), report test (แปลงข้อมูลเก่า/ใหม่, หน้า Reports, retry) รันด้วย `flutter test`

**Q37. ทดสอบโดยไม่ต่อ Firebase ได้อย่างไร**
ส่ง `repositoryFactory: SimulatedTrainingRepository.new` และ `authenticate` ปลอมเข้า `StartScreen` (test/widget_test.dart:12-15) เมื่อ `usesFirebase == false` จะส่ง `database: null` ให้ Dashboard

---

## 12. รายงาน Refactor (Phase 5)

Baseline: commit `0f6ae69` (git-dir `.git-tactical`) ก่อนแก้ `flutter analyze` = 0 issue, `flutter test` = 9/9 ผ่าน

| ไฟล์ | ก่อน | หลัง | สิ่งที่แก้ | ทำไมปลอดภัย |
|---|---|---|---|---|
| `lib/start_screen.dart` | 3382 | 3259 | ลบ const list `trainees` 74 บรรทัด (ใช้แค่ `.id`) → map จาก `profiles` ตรง ๆ, ลบฟิลด์ `Trainee` ที่ไม่มีใครอ่าน 5 ตัว, เปลี่ยน constructor 18 positional args เป็น named, รวม layout กว้าง/แคบที่ซ้ำ, คำนวณ onlineCount ครั้งเดียว, ลบพารามิเตอร์ที่ไม่ใช้ของ `_centerPanel`, เปลี่ยนชื่อ `_showHistory` → `_showFeedbackSheet` | ID/ลำดับ A-01..A-04 เหมือนเดิม, ค่าที่แสดงเหมือนเดิม, compiler ตรวจชนิด named args, test UI ผ่าน |
| `lib/login_screen.dart` | 417 | 415 | regex อีเมลซ้ำ 2 ที่ → `_emailPattern`, InputDecoration ซ้ำ → `_fieldDecoration()` | ค่า decoration เหมือนเดิมทุก property |
| `lib/training/models.dart` | 137 | 123 | ลบ `TrainingMember` | grep ทั้ง lib/test ไม่มีการใช้ |
| `lib/training/mission_report.dart` | 98 | 101 | เพิ่ม getter `date` | อ่านง่ายขึ้น ตรรกะเดิม |
| `lib/training/reports_screen.dart` | 386 | 379 | แทน `startedAt ?? endedAt` 6 จุดด้วย `.date` | ผลเหมือนเดิม |
| **รวม lib/** | **5381** | **5238** | **−143 บรรทัด** | analyze 0 issue, test 9/9 ผ่าน |

ลองแก้ constructor ของ `FirebaseTrainingRepository` แล้วติด lint `prefer_initializing_formals` จึง **ย้อนกลับ** เป็นแบบเดิม
