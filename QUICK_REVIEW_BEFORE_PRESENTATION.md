# ทบทวนด่วนก่อนนำเสนอ (อ่าน 10–15 นาที)

> รายละเอียดเต็ม + เลขบรรทัดอยู่ใน `PROJECT_PRESENTATION_GUIDE.md`

## 1. ระบบนี้ทำอะไร (พูดใน 3 ประโยค)
- แอป Flutter สำหรับ **ผู้บัญชาการการฝึก** ติดตามชีพจร/แบตเตอรี่/การสวมนาฬิกาของผู้ฝึก 4 คน (A-01..A-04) แบบเรียลไทม์
- ข้อมูลมาจากนาฬิกา **Amazfit Bip 6** ผ่าน **Firebase Realtime Database** มีการแจ้งเตือน จับเวลาภารกิจ จับคู่นาฬิกาด้วย QR
- จบภารกิจแล้วบันทึกรายงาน + ข้อเสนอแนะลง Firebase ดูย้อนหลังเป็นกราฟรายคนได้

## 2. ตัวเลขที่ต้องจำ

| เรื่อง | คำตอบ |
|---|---|
| หน้าจอ (Route) | **5** — Login, CommandDashboard, QR Pairing, Reports, Report Detail |
| Dialog/Sheet | 6 — แผนที่, แก้โปรไฟล์, ข้อเสนอแนะ, ยืนยันจบ, ยืนยันออก, กรอกโค้ด |
| StatefulWidget | **4** — `LoginScreen`, `CommandDashboard`, `_QrPairingScreen`, `ReportsScreen` |
| State class | **4** — `_LoginScreenState`, `_CommandDashboardState`, `_QrPairingScreenState`, `_ReportsScreenState` |
| StatelessWidget | **31** — login 2, reports 4, start_screen 25 |
| Bloc Event | 10 ชนิด, TrainingState 16 ฟิลด์ |
| Test | 9 test ผ่านทั้งหมด, `flutter analyze` 0 issue |

## 3. State ถูกจัดการอย่างไร
- **TrainingBloc** (`lib/training/training_bloc.dart`) = State ของภารกิจที่หลายส่วนใช้ร่วมกัน: เวลา, vitals, history, alerts, ผู้ฝึกที่เลือก, สถานะบันทึก/จับคู่
  - UI ส่ง Event: `context.read<TrainingBloc>().add(MissionEnded())`
  - Bloc เปลี่ยน State: `emit(state.copyWith(...))`
  - UI ฟัง: `BlocConsumer` → `builder` วาดใหม่, `listener` แสดง SnackBar
- **setState** = State เฉพาะหน้า: loading/ซ่อนรหัสผ่าน (Login), โปรไฟล์/ความคืบหน้า (Dashboard), วันที่กรอง (Reports)
- **FutureBuilder** โหลดรายงาน, **StatefulBuilder** ใน dialog แก้โปรไฟล์
- **ไม่ใช้** Provider/Riverpod/Cubit/ChangeNotifier/ValueNotifier/StreamBuilder

Lifecycle ที่ใช้: `initState` (Dashboard subscribe Firebase, Reports โหลดครั้งแรก), `dispose` (Login controllers, Dashboard subscriptions, QR กล้อง), `mounted` หลัง await, `Bloc.close()` ปิด timer/stream **ไม่มี** didChangeDependencies/didUpdateWidget

## 4. Navigation ทำงานอย่างไร
```
main → StartScreen(MaterialApp) → LoginScreen
  └─ pushReplacement → CommandDashboard (+ BlocProvider)
        ├─ push<String> → _QrPairingScreen ── pop(qr) ──► กลับ
        ├─ push → ReportsScreen ── push → MissionReportScreen
        └─ logout: signOut + pushAndRemoveUntil → LoginScreen
```
- ใช้ `Navigator` + `MaterialPageRoute` ไม่มี named routes/GoRouter/BottomNav
- ส่งข้อมูลไป: constructor / ส่งกลับ: `pop(value)`

## 5. ฐานข้อมูลและ Packages
- **Firebase Auth**: ผู้บัญชาการ = Email/Password, นาฬิกา = Anonymous
- **Realtime Database paths**: `liveDevices`, `deviceRegistrations`, `deviceBindings`, `members`, `missions`, `missionState/current`
- **Security Rules**: `database.rules.json`
- Packages: `flutter_bloc`, `equatable`, `firebase_core`, `firebase_auth`, `firebase_database`, `mobile_scanner` (+ `cupertino_icons` จาก template ไม่ได้ใช้)

## 6. 10 ฟังก์ชันสำคัญที่ควรรู้

| # | ฟังก์ชัน | ไฟล์ | ทำอะไร |
|---|---|---|---|
| 1 | `main()` | main.dart:7 | init Firebase → `runApp(StartScreen())` |
| 2 | `StartScreen.build` / `dashboardBuilder` | start_screen.dart:62 | สร้าง MaterialApp + BlocProvider + logout |
| 3 | `_LoginScreenState._login()` | login_screen.dart:66 | validate → Firebase signIn → pushReplacement |
| 4 | `FirebaseTrainingRepository.watchVitals()` | firebase_training_repository.dart:27 | ฟัง `liveDevices` → Stream ทุก 1 วินาที |
| 5 | `TrainingBloc._onVitals()` | training_bloc.dart:245 | ออนไลน์/ออฟไลน์, เริ่ม/หยุดเวลา, alerts, history |
| 6 | `TrainingBloc._onEnded()` | training_bloc.dart:318 | บันทึกภารกิจ, จัดการ error |
| 7 | `FirebaseTrainingRepository.saveMission()` | firebase_training_repository.dart:140 | `missions.push().set({...})` |
| 8 | `_CommandDashboardState._contextualRisk()` | start_screen.dart:910 | ประเมินความเสี่ยงตามกิจกรรม/อายุ |
| 9 | `_CommandDashboardState._editProfile()` | start_screen.dart:935 | dialog แก้โปรไฟล์ + บันทึก + rollback |
| 10 | `MissionReport.fromJson()` | mission_report.dart:48 | แปลง/กรองข้อมูลรายงาน |

## 7. 15 คำถามที่มีโอกาสถูกถามมากที่สุด

1. **ทำไม LoginScreen เป็น Stateful?** มี `_loading`, `_obscure` ที่เปลี่ยน UI และ TextEditingController ที่ต้อง dispose
2. **ทำไม `_TopBar` เป็น Stateless ทั้งที่เวลาเดิน?** รับเวลาจาก Parent, Bloc emit ใหม่ทุกวินาที → BlocConsumer สร้าง `_TopBar` ใหม่
3. **`_QrPairingScreen` ไม่มี setState ทำไม Stateful?** ต้อง dispose `MobileScannerController` (กล้อง)
4. **ทำไมใช้ initState ใน Dashboard?** subscribe Firebase ครั้งเดียว ถ้าใส่ใน build จะ subscribe ซ้ำทุก rebuild
5. **ถ้าไม่มี dispose?** stream/controller ค้าง → memory leak, กล้องไม่ปิด
6. **กดปุ่ม "สิ้นสุดภารกิจ" เรียกอะไร?** `_confirmEnd()` → `add(MissionEnded())` → `_onEnded` → `saveMission()` → Firebase `missions/` → SnackBar "บันทึกผลการฝึกแล้ว"
7. **ข้อมูลชีพจรมาจากไหน?** นาฬิกาเขียน `liveDevices/A-01` → `watchVitals()` → Bloc `VitalsReceived`
8. **State ของหน้า Dashboard อยู่ที่ไหน?** ภารกิจ → `TrainingBloc`, โปรไฟล์/progress → `_CommandDashboardState`
9. **เมื่อข้อมูลเปลี่ยน ทำไม UI เปลี่ยน?** Bloc `emit` state ใหม่ (Equatable ต่างจากเดิม) → `BlocConsumer.builder` ถูกเรียก → rebuild
10. **Login → Dashboard ใช้อะไร?** `pushReplacement` กด Back ไม่กลับ Login
11. **ส่งข้อมูลกลับจากหน้า QR?** `Navigator.pop(value)` + `await Navigator.push<String>()`
12. **ถ้าฐานข้อมูลเชื่อมไม่ได้?** vitals เก่าเกิน 30 วิ = ออฟไลน์ → หยุดเวลา, บันทึกพลาด → SnackBar แดง history ไม่หาย, รายงานโหลดพลาด → ปุ่มลองใหม่
13. **ทำไมใช้ Repository interface?** สลับ Firebase ↔ ข้อมูลจำลองใน test ได้ Bloc ไม่ผูก Firebase
14. **ทดสอบอย่างไร?** `flutter test` 9 test: widget flow, Bloc logic, report parsing ใช้ `SimulatedTrainingRepository`
15. **ข้อจำกัด?** start_screen.dart ใหญ่, จับคู่ได้เฉพาะ A-01, ข้อความ "N คนออนไลน์" ในแผนที่นับคนทั้งหมด, checkbox "จดจำ" ยังไม่ทำงาน, บางจุดเรียก Firebase จาก UI ตรง ๆ

## 8. คำพูดสั้น ๆ ที่ใช้ได้เสมอ
- "Stateless = แสดงผลตามข้อมูลที่ได้รับ, Stateful = มีข้อมูลที่เปลี่ยนเองหรือมีทรัพยากรต้องปิด"
- "Widget ส่ง Event → Bloc ประมวลผลและเรียก Repository → emit State → UI rebuild"
- "ผมเก็บ State ไว้ที่เดียว (single source of truth) Widget ลูกรับผ่าน constructor แล้วส่งกลับด้วย callback"
