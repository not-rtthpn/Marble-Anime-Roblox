# Thai Marble MVP (ดีดลูกแก้ว + สกิลอนิเมะ)

เกมดีดลูกแก้วสไตล์ไทยบน Roblox — ฉากและโมเดลทั้งหมดเป็น **Classic Roblox Stud**, ลูกแก้วเป็น **Glass** ผิวเงาเรียบ, พร้อมสกิล 5 แบบที่ผูกกับลายลูกแก้ว (ตั้งชื่อแบบ original เพื่อเลี่ยงปัญหาลิขสิทธิ์)

> **สำหรับเพื่อนและ AI ของเพื่อน:** อ่าน [AGENTS.md](./AGENTS.md) ก่อนเริ่มแก้โค้ดทุกครั้ง และดูประวัติการเปลี่ยนแปลง/สิ่งที่ยังไม่ได้เทสใน [CHANGELOG.md](./CHANGELOG.md)

## อ่านอะไรก่อน (Onboarding)
| ไฟล์ | ไว้ทำอะไร |
| :--- | :--- |
| [AGENTS.md](./AGENTS.md) | กติกาเกม, สไตล์ภาพ, แผนผัง 17 สคริปต์, RemoteEvents, สกิล 5 ลาย, keybinds, และข้อควรระวัง |
| [CHANGELOG.md](./CHANGELOG.md) | บันทึกสิ่งที่ทำเสร็จแล้ว, บั๊กที่แก้แล้ว, และรายการที่ยังไม่ได้เทสจริง |
| [default.project.json](./default.project.json) | การแมปโฟลเดอร์ Rojo เข้า Roblox Studio |
| [wally.toml](./wally.toml) | Dependencies (`ZonePlus`, `Trove`) |

### Prompt เริ่มต้นให้ AI ของเพื่อน
คัดลอกข้อความนี้ส่งให้ AI ตอนเปิดโปรเจกต์ครั้งแรก:
```text
อ่าน AGENTS.md, CHANGELOG.md และ README.md ก่อนเริ่มงาน
ยึดกฎ Stud map / Glass marble, Last-Man-Standing, DMCA-safe naming
และตรวจสอบการ sync ระหว่าง src/ กับ Roblox Studio ก่อนแก้ไฟล์ใหญ่ทุกครั้ง
```

## โครงสร้างโปรเจกต์
- `src/shared/` — `ArenaConfig`, `MapRegistry`, `SkillModels`, `StudHeart`, `StudFlickHands`
- `src/server/` — `ArenaBootstrap.server.luau`, `RoundManager`, `MarblePhysicsService`, `ArenaGridManager`, `MapManager`, `PortalService`, `SchoolBallService`, `TempleDogService`
- `src/client/` — `MarbleClient.client.luau`, `LobbyController`, `MarbleVFXController`, `FightIntroController`
- `assets/` — ไฟล์ต้นแบบ 3D Sculta (`.sculta`, `.glb`, `.obj`, preview `.png`, `.svg`) และ `assets/skills/`

## วิธีทำงานร่วมกัน (Rojo + Git)
1. Clone repo:
   ```bash
   git clone https://github.com/not-rtthpn/Marble-Anime-Roblox.git
   cd Marble-Anime-Roblox
   ```
2. ติดตั้งแพ็กเกจ (ถ้าใช้ Wally):
   ```bash
   wally install
   ```
3. รัน Rojo sync เข้า Roblox Studio:
   ```bash
   rojo serve
   ```
4. ดึงโค้ดล่าสุดและแยก branch ก่อนแก้ทุกครั้ง:
   ```bash
   git pull origin main
   git checkout -b feat/<name>
   ```
5. หลังทำเสร็จ:
   - อัปเดต `CHANGELOG.md` (ระบุสิ่งที่เปลี่ยน + สิ่งที่ยังไม่ได้เทส)
   - ถ้าแก้กฎ/โครงสร้าง/RemoteEvent/สกิล ให้อัปเดต `AGENTS.md` ด้วย
   - Commit ด้วยรูปแบบสั้นชัด เช่น `feat: ...`, `fix: ...`, `docs: ...` แล้ว push เปิด PR

## Controls หลัก (PC)
- `A` / `D` — หมุนทิศเล็ง
- `W` / `S` — ปรับมุมเงย/ก้มหัวลูกแก้ว
- `Space` — ชาร์จและดีด
- `E` — ใช้สกิล (เทิร์นตัวเอง) / `Parry` (นอกเทิร์น)
- `R` — ใช้สกิล
- `Q` — สลับโค้งซ้าย/ขวา (`TidalCurve`)
- `F` — `Feint` (หลอกดีด)
- `V` — สลับมุมกล้อง มุมสูง / มุมเล็ง

> **หมายเหตุ:** Map/Prefab ใน Roblox Studio (`ServerStorage/Maps`, `ServerStorage/MapPrefabs`, `ServerStorage/MapPrefabs/SkillModels`) เก็บอยู่ใน Place บน Cloud (`N0LAz_Chan's Place: 12222026_1`) — ถ้าแก้แมพหรือโมเดลใน Studio ให้ใช้ Team Create หรือส่งออก `.rbxl`/`.rbxm` และจดลง `CHANGELOG.md` เสมอ
