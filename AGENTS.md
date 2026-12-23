# AGENTS.md — บริบทโปรเจกต์สำหรับ AI & ผู้ร่วมพัฒนา

> อ่านไฟล์นี้ก่อนแก้โค้ดทุกครั้ง เพื่อไม่ให้หลุดกติกา, โครงสร้าง, หรือทำระบบที่เชื่อมกับ Roblox Studio พัง

## 1. ภาพรวมโปรเจกต์
- **ชื่อโปรเจกต์:** Thai Marble MVP (เกมดีดลูกแก้ว + สกิลสไตล์อนิเมะบน Roblox)
- **GitHub:** `https://github.com/not-rtthpn/Marble-Anime-Roblox.git` (branch `main`)
- **Roblox Studio Place:** `N0LAz_Chan's Place: 12222026_1` (`placeId: 105063576689838`, `universeId: 10792850406`)
- **Workflow:** Rojo (`default.project.json`) + Wally (`ZonePlus ^3.2.0`, `Trove ^1.3.0`) + Git

## 2. กฎออกแบบ & ข้อห้าม (ห้ามละเมิด)
1. **Visual Style:** ฉาก, ขอบ, พร็อป, และโมเดลสกิล/หัวใจ/มือดีดทั้งหมดเป็น **Classic Roblox Stud** (`Plastic`, `TopSurface = Studs`, `BottomSurface = Inlet`) — **ยกเว้นลูกแก้ว** ที่เป็นทรงกลมผิวเงาเรียบ (`Glass`)
2. **ลิขสิทธิ์ (DMCA-Safe):** ใช้ชื่อสกิล, ไอคอน, เอฟเฟกต์, และเสียงที่คิดขึ้นเองทั้งหมด **ห้าม** ใส่ชื่ออนิเมะ, ชื่อตัวละคร, หรือชื่อท่าเฉพาะจากอนิเมะในเกม/โค้ด/UI
3. **Avatar-free Camera:** `Players.CharacterAutoLoads = false` ผู้เล่นคือลูกแก้วมุมมองบุคคลที่ 3
4. **กติกาหลัก:**
   - ผู้เล่น `2–6` คน/แมตช์ (`MinPlayersToStart = 2`, `MaxPlayersPerMatch = 6`; Studio มี `RequestStudioSolo` เสกบอท 2 ตัว)
   - ชนะแบบ **เหลือคนสุดท้าย (Last-Man-Standing)** เมื่อ `#alive == 1` เท่านั้น (ไม่มี `PointsToWinRound`)
   - **เป็นอี (`isHunter`):** ลงหลุมก่อนเพื่อเป็นอีไล่ชนคนอื่น; ถ้ายิงพลาดหรือหมดเวลา `isHunter` จะหลุด (`false`) และต้องกลับมาลงหลุมใหม่ก่อนถึงจะไล่ยิงต่อได้
   - **หัวใจ (`MaxHearts = 3`):** ไม่ใช่อีมี 3 ดวง โดนอีชนครบ 3 ครั้งจะแตก (`Shatter` VFX)
5. **Studio ↔ Rojo Sync:** ไฟล์ใน `src/` mirror ตรงกับ Roblox Studio 1:1 — **ห้าม** เขียนทับทั้งไฟล์จากเวอร์ชันเก่าโดยไม่เช็ก Studio ก่อน เพราะ Place บน Cloud เก็บ `ServerStorage/Maps`, `ServerStorage/MapPrefabs`, และ `ServerStorage/MapPrefabs/SkillModels` ที่ไม่ได้อยู่ใน Git
6. **Clean Engineering:** แก้ให้น้อยและตรงจุดที่สุด (YAGNI), ใช้ของเดิม/API มาตรฐาน, อย่าลดการตรวจสอบฝั่งเซิร์ฟเวอร์, และตั้ง `ChangeHistoryService:SetWaypoint` ทุกครั้งหลังแก้ใน Studio `Edit` mode

## 3. โครงสร้างไฟล์ (17 Luau Scripts)
แมปตาม `default.project.json`:
- `ReplicatedStorage/Shared` (`src/shared/`):
  - `ArenaConfig.luau` — ค่าคงที่ฟิสิกส์/กริด/กติกา, `MarbleStyles`, `MarbleSkills`, `SFXAssets`, `InnerHoleSlots`, `ComputeEffectivePitchRad()`
  - `MapRegistry.luau` — รายชื่อแมพ (`ThaiTempleYard` + `TempleDog`, `PrimarySchoolyard` + `SchoolBall`, `ClassicTempleMVP` + `CornerPortals`) และ preset Lighting
  - `SkillModels.luau` — ตัวสร้าง/ปรับรายละเอียด 3D Stud skill models (`detail` toggle)
  - `StudHeart.luau` — โมเดลหัวใจ Classic Stud แบบไร้กรอบ (Sculta)
  - `StudFlickHands.luau` — โมเดลมือดีดลูกแก้วไทย Classic Stud (Sculta)
- `ServerScriptService/Server` (`src/server/`):
  - `ArenaBootstrap.server.luau` — สร้าง `ReplicatedStorage/Remotes`, ปิด `CharacterAutoLoads`, init services, เริ่ม `RoundManager.Start`
  - `RoundManager.luau` — State machine ของรอบ, โหวตแมพ, Lag phase, Turn, Hunter/Hearts, สกิล, Parry/Feint, studio solo bots
  - `MarblePhysicsService.luau` — ฟิสิกส์ลูกแก้วฝั่งเซิร์ฟเวอร์ (`NetworkOwner = nil`), Y-clamp กันสะดุดรอยต่อ, `IsMarbleInHole()`, จัดการแรงดีด/โค้ง/เบรก/ดูด
  - `ArenaGridManager.luau` — สลับ `Tile_Hole` ใน Inner 3×3 (`X, Z ∈ {-12, 0, 12}`), ย้าย Tile ที่พักไว้ `ServerStorage.ActiveMapParkedTiles`
  - `MapManager.luau` — โหลด/สลับแมพเป็น `Workspace.ActiveMap` (fallback `Map_ThaiMarble_MVP`) และปรับ Lighting
  - `PortalService.luau` — ประตูมิติ 4 มุมบนแมพ `ClassicTempleMVP`
  - `LobbyTowerService.luau` — ศาลาไม้ Classic Stud 2 ชั้น (`Workspace/Lobby_ViewingTower`, `Z=44..84`, พื้นชั้น 1 `Y=18`, ชั้น 2 `Y=28.5`) สร้างจากโค้ด, 6 จุดเกิด Avatar, แท่นเลือกลูกแก้ว 5 แท่น (`ProximityPrompt` [E]), ป้ายสถานะสด/กติกา, `SpawnInLobby`/`DespawnFromLobby` (Avatar ↔ ลูกแก้ว)
  - `SchoolBallService.luau` — ลูกบอลพลาสติกกลิ้งผ่านสนามบนแมพ `PrimarySchoolyard`
  - `TempleDogService.luau` — หมาวัดนอนขวางสนามบนแมพ `ThaiTempleYard` (`TempleDogCooldown = 60`)
- `StarterPlayer/StarterPlayerScripts` (`src/client/`):
  - `MarbleClient.client.luau` — กล้อง, HUD, หลอดแรงแนวตั้ง, เส้นเล็งประ/โค้ง, ปุ่มสกิล (`ViewportFrame`), `MarbleStyleBar`, input มือถือ/คีย์บอร์ด
  - `MarbleVFXController.luau` — VFX สกิลทั้ง 5 + `PlayPortal`, `PlayParryReady`, `PlayParryResult`, `PlayFeint` + cleanup
  - `FightIntroController.luau` — Cutscene เรียงแถวก่อนเริ่มรอบ
- `assets/` — ต้นแบบ 3D จาก Sculta (`.sculta`, `.glb`, `.obj`, preview `.png`, `.svg`) รวมถึง `assets/skills/`

## 4. RemoteEvents (`ReplicatedStorage/Remotes`)
สร้างใน `ArenaBootstrap.server.luau`:
`RequestFlick`, `UpdateAimPose`, `GameStateUpdate`, `MarbleSFX`, `MarbleVFX`, `VoteMap`, `RequestStudioSolo`, `RequestParry`, `RequestFeint`, `ActivateSkill`

## 5. สกิล 5 ลายลูกแก้ว (ผูก 1:1, `SkillCooldownTurns = 2`)
| ลายลูกแก้ว (`MarbleStyles`) | Skill ID | ชื่อไทย | Trigger | ผลหลัก |
| :--- | :--- | :--- | :--- | :--- |
| `CatsEye_Ruby` | `CrimsonDrive` | คริมสันไดรฟ์ | `PreFlick` | พุ่งตรงไม่ย้อย เร็ว+ชนแรง |
| `CatsEye_Ocean` | `TidalCurve` | คลื่นปั่นโค้ง | `PreFlick` | ปั่นโค้งอ้อมสิ่งกีดขวาง (`Q` สลับซ้าย/ขวา) |
| `Milky_Clambroth` | `GoldenAegis` | เกราะทองคำ | `Instant` | กันดาเมจจากอี 1 ครั้ง + สะท้อนกลับ |
| `Emerald_Swirl` | `JadeBrake` | หยกเบรกสั่งตาย | `MidFlight` | กดซ้ำกลางทาง หยุดลูกสนิททันที |
| `Indian_Lutz` | `VoidVortex` | หลุมดำดูด | `MidFlight` | ดูดลูกศัตรูในรัศมี `11.5 Stud` |
| `Sunset_Tangerine` | `CrimsonDrive` (fallback) | คริมสันไดรฟ์ | `PreFlick` | ใช้สกิลเดียวกับ Ruby |

## 6. Keybinds (PC / Gamepad)
- `A`/`D` (`Left`/`Right`): หมุนทิศเล็ง
- `W`/`S` (`Up`/`Down`): ปรับองศาเงย/ก้มหัวลูกแก้ว (`MinPitchDeg = -10` ถึง `MaxPitchDeg = 24`)
- `Space` (`ButtonA`/`ButtonR2`): ชาร์จ/ปล่อยแรงดีด
- `E` (`ButtonX`): เทิร์นตัวเอง = ใช้สกิล (`triggerSkill`), เทิร์นนอกรอบ = `Parry` (`40%`, CD `30s`, window `3.5s`)
- `R`: ใช้สกิล (`triggerSkill`)
- `Q` (`ButtonY`): สลับโค้งซ้าย/ขวา (`TidalCurve`)
- `F`: `Feint` (หลอกดีด, CD `2.2s`)
- `V`: สลับมุมกล้อง มุมสูง / มุมเล็ง

## 7. Gotchas & ข้อควรระวังสำคัญ
- **ActiveMap vs Legacy:** ใช้ `MapManager.GetActiveMap()` เสมอ (`Workspace.ActiveMap` fallback `Map_ThaiMarble_MVP`) อย่าระบุ path ตายตัว
- **Hole Re-Entry Bug (แก้แล้ว อย่าทำพัง):** ห้าม latch `st.scored = true` ถาวรเมื่อ callback คืน `false` — `AreAllMarblesStopped()` ต้องรอ `st.holeTimer > 0 and not st.scored` และ `SetMarbleHover(..., true)` / `pos.Y >= -0.55` ต้องรีเซ็ต `st.scored`/`holeTimer`/`ScoredInHole`
- **Playtest Cache ใน Studio:** หลังแก้สคริปต์ใน `Edit` mode ให้หยุดและเริ่ม Playtest ใหม่ทุกครั้งเพื่อให้รันโค้ดล่าสุด
- **Studio Assets:** Prefab สกิล (`ServerStorage.MapPrefabs.SkillModels`) และแมพ (`ServerStorage.Maps`) อยู่ใน Roblox Cloud Place — ถ้าเพิ่ม/แก้โมเดลใน Studio ให้จดลง `CHANGELOG.md`
- **Sculta Lint:** แยกชิ้นสมมาตรซ้าย/ขวาที่ไม่ได้ติดกันเพื่อกัน `FLOATING_SHELL` และ overlap จุดต่อแหวนเล็กน้อย (`0.01–0.02`) เพื่อกัน `GRAZING_GAP`

## 8. สิ่งที่ควรเช็กก่อนปิดงาน
- Playtest ใน Studio ไม่มี error ใน Console และปิด Playtest กลับสู่ `Edit` mode
- เก็บไฟล์ที่ยังไม่เทสจริง (เช่น จอมือถือแคบ iPhone SE, multi-client 2–6 คนจริง) ไว้ในสรุปและอัปเดต `CHANGELOG.md`
- อย่าลืม **Save/Publish to Cloud** ใน Roblox Studio และ commit/push โค้ดผ่าน Git

## 9. Lobby ศาลา (Natural Disaster Survival style)
- ผู้เล่นที่ไม่ได้ลงสนาม/ลูกแก้วแตก (หน่วง 1.5s)/รอคิว = Avatar เดินบนศาลา; ผู้ที่ลงสนามถูก `Character:Destroy()` และใช้กล้องลูกแก้วเดิม
- `CharacterAutoLoads=false` ต้องคงไว้ — เซิร์ฟเวอร์คุม `LoadCharacterAsync` ผ่าน `LobbyTowerService` เท่านั้น
- Client: `MarbleClient` ปล่อย `CameraType.Custom` เมื่อมี Avatar บนศาลา; ปุ่ม `👁️ ส่องผู้เล่นมุมใกล้ [V]` + `◀ ▶ 🏛️ กลับศาลา` เมื่อมีแมตช์สด
- ศาลาสร้างใหม่จากโค้ดทุกเริ่มเซิร์ฟเวอร์ (`BuildTower`) — แก้รูปทรงที่ `LobbyTowerService.luau` ไม่ใช่ใน Studio
