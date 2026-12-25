# CHANGELOG.md — บันทึกความคืบหน้าโปรเจกต์

รูปแบบย่อ: บอกสิ่งที่เสร็จแล้ว, วิธีที่ตรวจแล้ว, และสิ่งที่ยังไม่ได้ตรวจ/ความเสี่ยงที่ค้างอยู่

## [Unreleased] — 2026-12-24
### Added
- **รีดีไซน์ UI ทั้งเกมเป็น Style A: Classic Stud Toy / Retro Roblox Arcade:**
  - เพิ่ม `src/client/UIKit.luau` (ปุ่ม 3D มีขอบล่าง bevel lip + gloss + Hover/Press spring tween, กรอบครีม `#F8F2E4` ขอบการ์ตูน `#1C1612`, แถบหัวแดงลาย Stud, และไอคอนเวกเตอร์ Native 12 แบบแทน emoji)
  - ปรับ `GachaUIController.luau` และ `MarbleClient.client.luau` (`StatusPill`, `Scoreboard`, `MapVoteOverlay`, `Flick`/`Parry`/`Feint`/`SkillButton`, `MarbleStyleBar` 6 ช่องพร้อมไอคอนล็อก, `SpectateControlsBar`, `StudioSoloButton`) โดยคง 30Hz throttle เดิมและไม่กระทบการแก้ของเพื่อนใน Studio (Plaza `(0, 325, 480)`, Parry `cdTurns`)
  - ตรวจ Playtest ใน Studio (`0` script errors, `0` tofu boxes): แคปตรวจ `LobbyHUD`, `GachaModal` (ทั้งก่อน/หลังสุ่ม), และ `MapVoteOverlay` — แก้ `coin` icon alignment, สีลูกเต๋าขาว, และปิด `TextStroke` บนข้อความสีเข้ม (waypoints: `StyleA_ClassicStudToy_UIRedesign`, `PolishStyleA_IconsAndTextStroke`)
- **ระบบสุ่มลูกแก้ว Gacha, เหรียญ, คลัง & อัปเกรด Phase 1 (Blade Ball / Ball VS Ball style):**
  - เพิ่ม `src/shared/GachaConfig.luau`, `src/server/PlayerDataService.luau`, `src/server/GachaService.luau`, `src/client/GachaUIController.luau` และ RemoteEvent `GachaAction`
  - ตู้สุ่ม `x1` (`150`) / `x5` (`700`), Rarity 4 ระดับ (`55/30/12/3%`), Pity (`10` Epic+ / `30` Legendary), คืนเหรียญซ้ำ `50%` (`75`), อัปเกรด `Lv.1→3` (`200`/`450`), โค้ดแจกเหรียญ (`WELCOME`, `MARBLE100`)
  - เหรียญจากเกมจริง: เข้าร่วม `+25`, เป็นอี `+20`, โดนหัวใจ `+15`, ยิงแตก `+40`, ชนะรอบ `+100` พร้อมบังคับตรวจสิทธิ์ความเป็นเจ้าของฝั่ง Server
  - วาง **ตู้สุ่มลูกแก้ว Classic Stud (`GachaMachine`)** บนศาลาชั้น 1 (`Z=79.2`) พร้อมลูกแก้ว Glass หมุนในโดมใส, ป้าย Rarity บนแท่นทั้ง 5, และ `MarbleStyleBar` 6 ช่องพร้อมล็อก
  - ตรวจ Playtest ใน Studio (`0` script errors): ป้องกัน Equip ลูกที่ยังไม่ปลดล็อก, RedeemCode+กันใช้ซ้ำ, Roll1 (ได้ซ้ำคืน `75` & ได้ลูกใหม่ `CatsEye_Ocean` ปลดล็อกช่อง 2 ทันที), Upgrade `Lv.1→2`, รางวัลเข้าร่วมแมตช์ `+25`, ซ่อนแถบกาชาตอนแข่ง; แก้ tofu glyph (`🪙`/`✕` → `G`/เหรียญ/`X`) และซ่อน `hintStrip` ตอนหมุน (waypoints: `AddMarbleGachaMachineAndRarityStands`, `PolishGachaGlyphsAndHint`)

## [Unreleased] — 2026-12-23
### Added
- **Lobby ศาลาไม้ Classic Stud 2 ชั้น (NDS-style spectator lobby):** `LobbyTowerService.luau` + วงจร Avatar↔ลูกแก้วใน `RoundManager`, กล้องเดินเล่น/ส่องมุมใกล้ใน `MarbleClient`, `LobbyIntermissionDuration=6`. ตรวจ Playtest: เกิดบนศาลา, ขึ้นบันได, เปลี่ยนลายที่แท่น (ลูกแก้วตรงลาย), ลงสนามถอด Avatar, ลูกแก้วแตก→กลับศาลา, ศาลาไม่หายตอนสลับแมพ (waypoints: `ClassicStudThaiSalaLobby`, `PolishSalaPedestalAndBoardSpacing`)
- **PrimarySchoolyard Map & SchoolBallService (ซิงก์จาก Studio ลง `src/`):**
  - ซิงก์แมพที่ 3 `PrimarySchoolyard` (`ลานโรงเรียนประถม`) และ `src/server/SchoolBallService.luau` จาก Studio เข้า `src/` แบบ 1:1
- **Documentation for collaboration & AI memory:**
  - เพิ่ม `AGENTS.md` สรุปกติกา, สไตล์ Stud/Glass, โครงสร้าง 15 ไฟล์, RemoteEvents, สกิล 5 ลาย, keybinds, และ gotchas
  - เพิ่ม `CHANGELOG.md` (ไฟล์นี้)
  - อัปเดต `README.md` ชี้ทางเข้าสำหรับเพื่อนและ AI ของเพื่อน
- **GitHub / Rojo baseline (`a59f60b`):**
  - Mirror โค้ดทั้ง 15 สคริปต์จาก Roblox Studio ลง `src/` แบบ 1:1
  - เพิ่ม `.gitignore`, `default.project.json`, `wally.toml`, และต้นแบบ Sculta ใน `assets/`
- **5 Anime-Inspired Marble Skills (DMCA-safe):**
  - ปั้นโมเดล Classic Stud 5 ชุดใน Sculta (`assets/skills/`, watertight `WT=ok`, `NM=0`, `0` lint warnings) + วาง prefab ใน Studio `ServerStorage.MapPrefabs.SkillModels`
  - เพิ่ม `src/shared/SkillModels.luau` และ `ActivateSkill` RemoteEvent
  - เชื่อม `CrimsonDrive`, `TidalCurve`, `GoldenAegis`, `JadeBrake`, `VoidVortex` เข้ากับ `ArenaConfig`, `MarblePhysicsService`, `RoundManager`, `MarbleVFXController`, และ `MarbleClient` (cooldown `2` เทิร์น, ปุ่มสกิล `ViewportFrame`, `Q` สลับโค้ง, `MarbleStyleBar`)
  - ตรวจ Playtest ใน Studio: `0` console errors, VFX cleanup เหลือ `0`, ครบทั้ง 5 สกิล (waypoint: `AnimeMarbleSkills5Styles`)
- **Multi-map, Parry & Feint (อยู่ใน Studio Place & mirror ลง `src/` แล้ว):**
  - `MapRegistry`, `MapManager` (`ThaiTempleYard` + `TempleDogService`, `ClassicTempleMVP` + `PortalService`)
  - ระบบ `Parry` (`E` นอกเทิร์น) และ `Feint` (`F`)

### Fixed
- **Performance / Lag Fix:** ย้ายอนิเมชันแท่นลูกแก้ว+ลูกแก้วในตู้กาชาจาก Server Heartbeat ไปทำฝั่ง Client (30Hz เฉพาะตอนกล้องห่างศาลา < 105 Studs, `serverOrbMoved = 0`), ลด `StyleStands` (`detail = false`, `323 → 200` ชิ้น), เปลี่ยน `GachaMachine.GlassDome` เป็น `SmoothPlastic`, ปิด `CastShadow` บน `Outer_Diorama`/`Arena_Boundaries`/`Arena_Grid`/พร็อปเล็ก (`396 → 143` ใน `Edit`), throttle `ViewportFrame` 30Hz, และ cache/skip Raycast ใน `MarblePhysicsService` เมื่อ `vel.Y` ไม่เข้าช่วง clamp (waypoints: `OptimizeSalaAndShadows`, `RebuildOptimizedLobbySala`)
- **Hunter Hole Re-Entry Bug:** แก้เคสเป็นอีแล้วยิงพลาด กลับไปลงหลุมแล้วไม่กลับเป็นอี (`IsMarbleInHole()`, รอ `holeTimer` ใน `AreAllMarblesStopped()`, synchronous `_scoredCallback`, ไม่ latch `st.scored` ถาวร, ล้างสถานะตอนขึ้น hover / ออกจากหลุม) — waypoint: `FixHoleReEntryHunterBug`

### Changed
- **Last-Man-Standing Win Rule:** ลบ `PointsToWinRound = 5` ออก ชนะเมื่อเหลือผู้เล่นรอดคนสุดท้าย (`#alive == 1`) เท่านั้น — waypoint: `LastManStandingWinRule`

### Earlier Milestones (ก่อนรวมเข้า Git)
- ลาน Modular 5×5 Stud Grid (`12×12 Stud`/แผ่น) + สลับ `Tile_Hole` ใน Inner 3×3
- Avatar-free third-person marble camera (`CharacterAutoLoads = false`)
- หลอดแรงแนวตั้ง, เส้นเล็งประ (dashed preview), ปรับองศาหัวลูกแก้ว `W`/`S`
- Cutscene เปิดตัวเรียงแถว (`FightIntroController`)
- เสียงลูกแก้วกระทบ + โมเดลมือดีดไทย Classic Stud (`StudFlickHands`)
- ระบบหัวใจ 3 ดวง + `StudHeart` ไร้กรอบ + animation ลูกแก้วแตก (`Shatter`)

### Not Yet Verified / Known Risks
- **Sala close-up spectate (`V` / ◀ ▶):** เขียนแล้วแต่ยังไม่ได้จับภาพกล้องมุมใกล้ในแมตช์สด; ยังไม่ได้เทสหลายคนบนศาลาพร้อมกัน และ UI บนมือถือ
- **Sala close-up spectate (V / ◀ ▶):** ตรรกะเขียนแล้วแต่ยังไม่ได้จับภาพกล้องมุมใกล้ในแมตช์สดกับผู้เล่นจริง; ยังไม่ได้เทสหลายคนบนศาลาพร้อมกัน, ปุ่ม/ป้ายบนมือถือ
- **Mobile narrow screen:** ยังไม่ได้ตรวจ layout ของ `SkillButton` / `CurveDirectionButton` / `MarbleStyleBar` บนจอแคบ (เช่น iPhone SE)
- **Real 2–6 player multi-client:** ยังไม่ได้ทดสอบคนจริงพร้อมกัน (`VoidVortex` ดูดหลายคน, ตกหลุมพร้อมกันหลายคน, ลำดับ `GoldenAegis` + `Parry`)
- **Visual feel:** ยังรอรีวิวความโค้ง `TidalCurve` และขนาด/แสง VFX ในมุมมองผู้เล่นจริง
- **Cloud Place assets:** แมพและ prefab ใน `ServerStorage` ไม่อยู่ใน Git ต้อง Save/Publish หรือส่งออก `.rbxm`/`.rbxl` เพิ่มเมื่อแก้ใน Studio
- **Minor cleanup:** ไฟล์ภาพเก่า `assets/StudHeart_Front.png` และ `assets/ThaiFlickHands_BackPOV.png` อาจลบได้ภายหลังหากไม่ใช้งาน
