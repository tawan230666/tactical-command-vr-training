# Tactical Command Companion for Amazfit Bip 6

Zepp OS 5 mini app สำหรับ Bip 6 (390×450, API level 4.2)

## โหมดหน้าจอ

- **เปิดหน้าจอตลอด** ใช้ `setPageBrightTime` ระยะเวลาสูงสุด หน้าจอจะคืนค่าระบบเมื่อออกจากหน้า
- **ปิดจอได้ • ทำงานต่อ** คืนค่าเวลาปิดจอของระบบ แต่ App Service ยังคงวัดชีพจร
- ปุ่ม **ปิดหน้าจอตอนนี้** เปลี่ยนเป็น background mode ก่อนสั่งพักหน้าจอ

โหมดที่เลือกถูกเก็บด้วย local storage และ App Service ขอสิทธิ์จากผู้ใช้ครั้งแรกตามข้อกำหนด Zepp OS

## ก่อนติดตั้งจริง

1. เปลี่ยน `app.appId` ใน `app.json` เป็น App ID จาก Zepp Developer Console
2. เพิ่ม `icon.png` ขนาดตามข้อกำหนด Zepp OS ที่รากโฟลเดอร์นี้ และเพิ่ม `"icon": "icon.png"` ใน `app`
3. รัน `npm install`
4. รัน `npm run dev` เพื่อทดสอบ หรือ `npm run build` เพื่อสร้างแพ็กเกจ

หมายเหตุ: หาก Zeus CLI รุ่น `1.9.3` จาก npm แจ้ง `devicesData is not a function` นั่นเป็นปัญหา dependency ของ CLI ที่เผยแพร่ ไม่ใช่ syntax ของแอป ให้ใช้ Zepp Studio/Zeus CLI รุ่นที่ Zepp Developer Console แนะนำกับบัญชีของคุณ

App Service เก็บค่าชีพจรล่าสุดไว้ใน local storage ฝั่งนาฬิกา การส่งไป Firebase ต้องผ่าน BLE/app-side protocol ของ Zepp; ยังไม่ควรอ้างว่าส่งข้อมูลออกจากนาฬิกาจนกว่าจะกำหนด protocol และ companion service เสร็จ
