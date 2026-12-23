# Thai Marble MVP (ดีดลูกแก้ว)

เกมดีดลูกแก้วสไตล์ไทยบน Roblox (Classic Stud map + smooth glossy glass marbles)

## โครงสร้างโปรเจกต์
- `src/shared/` — `ArenaConfig`, `MapRegistry`, `SkillModels`, `StudHeart`, `StudFlickHands`
- `src/server/` — `ArenaBootstrap.server.luau`, `RoundManager`, `MarblePhysicsService`, `ArenaGridManager`, `MapManager`, `PortalService`, `TempleDogService`
- `src/client/` — `MarbleClient.client.luau`, `MarbleVFXController`, `FightIntroController`
- `assets/` — ไฟล์ต้นแบบ 3D Sculta (`.sculta`, `.glb`, `.obj`, preview `.png`, `.svg`)
- `default.project.json` — คอนฟิก Rojo
- `wally.toml` — Dependencies (`ZonePlus`, `Trove`)

## วิธีทำงานร่วมกัน (Rojo + Git)
1. Clone repo:
   ```bash
   git clone <REPO_URL>
   cd thai-marble-mvp
   ```
2. ติดตั้งแพ็กเกจ (ถ้าใช้ Wally):
   ```bash
   wally install
   ```
3. รัน Rojo sync เข้า Roblox Studio:
   ```bash
   rojo serve
   ```
4. ดึงโค้ดล่าสุด / แยก branch ก่อนแก้:
   ```bash
   git pull origin main
   git checkout -b feat/<name>
   ```

> **หมายเหตุ:** Map/Prefab ใน Roblox Studio (`ServerStorage/Maps`, `ServerStorage/MapPrefabs`) ยังเก็บอยู่ใน Place บน Cloud (`N0LAz_Chan's Place: 12222026_1`) — ถ้าแก้แมพให้ใช้ Team Create หรือส่งออก `.rbxl`/`.rbxm` เพิ่มเติม
