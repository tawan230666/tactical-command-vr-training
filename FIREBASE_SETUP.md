# การเชื่อมต่อ Firebase และอุปกรณ์จริง

ต้นแบบใช้ `SimulatedTrainingRepository` เพื่อให้สาธิตระบบได้ทันทีโดยไม่ต้องมี
แว่น VR หรือเซ็นเซอร์ เมื่อพร้อมใช้ระบบจริง ให้สร้าง implementation ของ
`TrainingRepository` แล้วเปลี่ยน provider ใน `lib/start_screen.dart`

## Firebase ที่ต้องเปิดใช้

1. สร้าง Firebase project และเพิ่ม Android/iOS app
2. รัน `flutterfire configure` เพื่อสร้าง `firebase_options.dart`
3. เปิด Authentication, Realtime Database, Cloud Firestore และ Storage
4. เก็บ video stream เป็น URL/room ID เท่านั้น ไม่ควรส่งไฟล์วิดีโอผ่าน Realtime Database

## โครงสร้างข้อมูลแนะนำ

```text
live_missions/{missionId}/members/{memberId}/vitals
  heartRate: 124
  systolic: 148
  diastolic: 94
  stress: 82
  recordedAt: server timestamp

missions/{missionId}
  startedAt, endedAt, evaluatorId, feedback, status

missions/{missionId}/vital_history/{readingId}
missions/{missionId}/alerts/{alertId}
missions/{missionId}/audio/{recordingId}
```

ภาพจากแว่น VR ควรส่งผ่าน WebRTC หรือบริการ streaming แล้วเขียนเพียง room ID
ลง Firebase ส่วนเสียงบันทึกให้ upload ไป Firebase Storage และเก็บ metadata ใน
Firestore

## เกณฑ์ความเสี่ยงในต้นแบบ

- วิกฤต: ชีพจร >= 120, systolic >= 145, diastolic >= 95 หรือ stress >= 80
- เฝ้าระวัง: ชีพจร >= 100, systolic >= 135, diastolic >= 88 หรือ stress >= 60

ค่าเหล่านี้เป็นเงื่อนไขสำหรับการสาธิต ไม่ใช่คำแนะนำทางการแพทย์ ต้องให้บุคลากร
ทางการแพทย์ของหน่วยงานรับรอง threshold ก่อนใช้งานกับผู้ฝึกจริง
