# WORKLOG — claude-v

บันทึกการทำงานของโปรเจ็กต์ `claude-v` (Claude Code for Termux)

## วิธีใช้ (อ่านก่อนทุกครั้ง — HARD RULE 17 ใน AGENTS.md)

- ทุกครั้งที่ตรวจแก้โปรเจ็กต์ claude-v ต้อง **อ่านไฟล์นี้ก่อนเริ่มงาน** และ **เพิ่มรายการใหม่ที่ท้ายไฟล์เมื่อจบงาน** เสมอ (เก่าสุดอยู่บน, ใหม่สุดอยู่ท้าย — append only)
- แต่ละรายการต้องมีครบ 5 หัวข้อ: 1. วันที่ 2. สถานะโปรเจ็ค 3. งานที่ทำ 4. สิ่งที่เปลี่ยนแปลง 5. อื่นๆ
- หัวข้อ 1. วันที่ ให้ระบุวันที่และช่วงเวลาทำงาน (เริ่ม–สิ้นสุด) ด้วย
- บันทึกเฉพาะสิ่งที่ทดสอบและเห็นผลจริง ห้ามคาดเดา (ตาม HARD RULE 7 ใน AGENTS.md)
- ห้ามแก้ไขหรือลบรายการเก่า
- HARD RULE 17: ต้องอ่าน WORKLOG.md ก่อนทำงานแต่ละครั้ง

---

## รายการที่ 1

### 1. วันที่
- 2026-12-15, ช่วงเวลาทำงานโดยประมาณ 17:42–18:30 (+07)

### 2. สถานะโปรเจ็ค
- ไฟล์ครบตาม AGENTS.md: README.md, install.sh, uninstall.sh, assets/shim-v.c, .gitignore, LICENSE, AGENTS.md (และเพิ่ม WORKLOG.md รอบนี้)
- commit ล่าสุดก่อนเริ่มงาน: d293cba (refactor: match the working Termux shim and short entrypoints)
- git status สะอาดก่อนเริ่มงาน, remote: https://github.com/As-ok99/claude-v.git (HTTPS)
- รุ่นเป้าหมาย: 2.1.220 / tag v2.1.220, platform linux-arm64

### 3. งานที่ทำ
- ตรวจสอบสถานะโปรเจ็กต์ทั้งหมด (ls -la, git log, git status, git remote -v, gh auth status)
- รัน PHASE 3 ครบทุกข้อตาม AGENTS.md: sh -n ทั้งสองสคริปต์ ผ่าน, wc -l ภายใต้งบบรรทัด, grep checks ทุกตัวผ่าน, ไม่พบ secrets
- ทดสอบ build shim ด้วย clang -nostdlib -fPIC -shared -O2 ผ่าน (N19) แล้วลบไฟล์ทดสอบ
- ตรวจพบว่า claude ยังไม่ได้ติดตั้งบนเครื่อง (command -v claude → ไม่พบ) จึงรัน claude --version ไม่ได้ในรอบนี้

### 4. สิ่งที่เปลี่ยนแปลง
- README.md: เพิ่มหมายเหตุการทดสอบจริงบนอุปกรณ์ (2026-12-15) ต่อท้ายหัวข้อ Version status
- WORKLOG.md: สร้างไฟล์ใหม่ (รายการที่ 1 คือรายการนี้)
- AGENTS.md: เพิ่ม WORKLOG.md ใน FILES (ข้อ 8), เพิ่ม HARD RULES ข้อ 17, เพิ่มขั้นตอนอ่าน WORKLOG.md ใน PHASE 0, ปรับ PHASE 0 ข้อ 7 และ PHASE 5 ให้อ่าน/บันทึก WORKLOG.md เสมอ

### 5. อื่นๆ
- ยังไม่ได้ commit/push การเปลี่ยนแปลงรอบนี้ (รอผู้ใช้ยืนยัน)
- ไม่มี git tag ใน repo ตามที่ตรวจพบ (git tag -l ว่าง)
- ผลตรวจ PHASE 3 สรุป: 2.1.220 ใน install.sh จำนวน 1 ครั้ง, ไม่มี local/pipefail, ไม่มี curl|sh, ไม่มี .sha256 hardcode, Good signature 1 ครั้ง, pre-patch 2 ครั้ง, GNUPGHOME 4 ครั้ง, pidfd_open 2 ครั้ง

---

## รายการที่ 2 (รอบทำงานจริง)

### 1. วันที่
- 2026-12-15, ช่วงเวลาทำงานโดยประมาณ 18:30–19:15 (+07)

### 2. สถานะโปรเจ็ค
- repo: https://github.com/As-ok99/claude-v (HTTPS, main branch)
- commit ก่อนทำงาน: d293cba
- Preflight: gh auth status = As-ok99 ✓, aarch64 ✓, Seccomp: 2 ✓, claude ไม่มีใน PATH ✓
- ไฟล์ครบ: README.md 270, install.sh 302, uninstall.sh 115, shim 97, WORKLOG.md ใหม่

### 3. งานที่ทำ
- PHASE 0: พบว่าไฟล์อื่นๆ ไม่มี, /system/etc/resolv.conf ไม่มีอยู่, glibc resolver มี symlink ➜ $PREFIX/etc/resolv.conf
- git config user.name = As-ok99, user.email = asok99.ok@my.com (ไม่มีการแก้ไข)
- PHASE 2.1: รัน `./install.sh` ติดตั้งจริง (รอบที่ 1) ✅
- PHASE 2.3: ทดสอบ `claude --version` → 2.1.220 ✅
- PHASE 2.4: ทดสอบ `claude -p 'hi'` → Not logged in (ไม่มี exit 159 หรือ Bad system call) ✅
- PHASE 2.5: รัน `./uninstall.sh` ถอนการติดตั้ง ✅
- PHASE 2.6: ตรวจสอบแล้ว claude ไม่มีใน PATH, .claude/ ยังอยู่ (ไม่ได้ removed), .local/lib/claude-v/ ขนาด 0

### 4. สิ่งที่เปลี่ยนแปลง
- WORKLOG.md: เพิ่มรายการเลข 2 (รอบทำงานจริง) ที่นี้ (append only ครั้งแรก)
- AGENTS.md: ไม่มีการแก้ไขเพิ่ม (แต่ README.md มีการอัปเดตแล้วในขณะแรก)
- git status: ไฟล์ทั้งหมดคอมมิทใหม่ (WORKLOG.md, AGENTS.md, README.md มีการแก้ไข)

### 5. อื่นๆ
- Checksum ของ claude.pre-patch ตรงกับ manifest: 159e4a51d796f3bf14677577100f7efb845611b1ceaf0c30cbd8d4650d942185 ✅
- ไฟล์ที่ติดตั้ง: claude (271MB), claude.pre-patch (271MB), shim-v.so (3.6KB) ✅
- ปัญหาใดๆ ไม่พบ ทั้ง Installation และ Uninstall ทำงานเป็นทางการ ✅
- พร้อม commit และ push สู่ remote: https://github.com/As-ok99/claude-v.git