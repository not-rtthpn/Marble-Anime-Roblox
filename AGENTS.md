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
   - ผู้เล่น `2–6` คน/แมตช์ (`MinPlayersToStart = 2`, `MaxPlayersPerMatch = 6`; `RequestStudioSolo` เปิดให้ทั้ง Studio และ Public ใช้เล่นกับบอท 2 ตัวได้เมื่อคนในเซิร์ฟเวอร์ `< 2` และอยู่หน้า `Lobby`)
   - ชนะแบบ **เหลือคนสุดท้าย (Last-Man-Standing)** เมื่อ `#alive == 1` เท่านั้น (ไม่มี `PointsToWinRound`)
   - **เป็นอี (`isHunter`):** ลงหลุมก่อนเพื่อเป็นอีไล่ชนคนอื่น; ถ้ายิงพลาดหรือหมดเวลา `isHunter` จะหลุด (`false`) และต้องกลับมาลงหลุมใหม่ก่อนถึงจะไล่ยิงต่อได้
   - **หัวใจ (`MaxHearts = 3`):** ไม่ใช่อีมี 3 ดวง โดนอีชนครบ 3 ครั้งจะแตก (`Shatter` VFX)
5. **Studio ↔ Rojo Sync:** ไฟล์ใน `src/` mirror ตรงกับ Roblox Studio 1:1 — **ห้าม** เขียนทับทั้งไฟล์จากเวอร์ชันเก่าโดยไม่เช็ก Studio ก่อน เพราะ Place บน Cloud เก็บ `ServerStorage/Maps`, `ServerStorage/MapPrefabs`, และ `ServerStorage/MapPrefabs/SkillModels` ที่ไม่ได้อยู่ใน Git
6. **Clean Engineering:** แก้ให้น้อยและตรงจุดที่สุด (YAGNI), ใช้ของเดิม/API มาตรฐาน, อย่าลดการตรวจสอบฝั่งเซิร์ฟเวอร์, และตั้ง `ChangeHistoryService:SetWaypoint` ทุกครั้งหลังแก้ใน Studio `Edit` mode

## 3. โครงสร้างไฟล์ (32 Luau Scripts)
แมปตาม `default.project.json`:
- `ReplicatedFirst` (`src/first/`):
  - `RemoveDefaultSplash.client.luau` — ลบหน้าโหลดเริ่มต้นของ Roblox
- `ReplicatedStorage/Shared` (`src/shared/`):
  - `ArenaConfig.luau` — ค่าคงที่ฟิสิกส์/กริด/กติกา, `PangyaBar`, `MarbleStyles` (14 ลาย), `MarbleSkills`, `SFXAssets`, `InnerHoleSlots`, `ComputeEffectivePitchRad()`
  - `GachaConfig.luau` — Rarity (`Common 55%`, `Rare 30%`, `Epic 12%`, `Legendary 3%`), ราคา (`150/700`), Pity (`10/30`), รางวัลเหรียญ, อัปเกรด `Lv.1–3`, โค้ด (`WELCOME`, `MARBLE100`, `THUNDER`, `WAVE2`, `BETATESTER`), `DailyQuests` (3 ภารกิจ/วัน UTC)
  - `MapRegistry.luau` — รายชื่อแมพ (`ThaiTempleYard` + `TempleDog`, `PrimarySchoolyard` + `SchoolBall`, `ClassicTempleMVP` + `CornerPortals`) และ preset Lighting
  - `SkillModels.luau` — ตัวสร้าง/ปรับรายละเอียด 3D Stud skill models ทั้ง Wave 1 & Wave 2 (`Create`, `SetPivot`, `SetTransparency`, `Destroy`)
  - `StudHeart.luau` — โมเดลหัวใจ Classic Stud แบบไร้กรอบ (Sculta)
  - `StudExclamation.luau` — โมเดลเครื่องหมายตกใจ (`!`) Classic Stud บนหัวคนเป็นอี (Sculta)
  - `StudFlickHands.luau` — โมเดลมือดีดลูกแก้วไทย Classic Stud (Sculta)
- `ServerScriptService/Server` (`src/server/`):
  - `ArenaBootstrap.server.luau` — สร้าง `ReplicatedStorage/Remotes`, ปิด `CharacterAutoLoads`, init services, เริ่ม `RoundManager.Start`
  - `PlayerDataService.luau` — ข้อมูลผู้เล่นฝั่งเซิร์ฟเวอร์ (`Coins`, `OwnedMarbles`, `EquippedStyle`, `PetMarbles`, `MarbleLevels`, `Pity`, `Wins`, `Kills`, `RedeemedCodes`, `DailyQuestDate`/`DailyProgress`/`DailyClaimed`) ผ่าน `DataStoreService` key `"User_<userId>"` (fallback `"u_<userId>"`) + retry 3 รอบ + `BindToClose`
  - `AnalyticsTracker.luau` — wrapper `AnalyticsService:LogOnboardingFunnelStepEvent` 5 จุด (dedupe ต่อ session + `pcall`)
  - `LeaderboardService.luau` — Top-8 Wins & Kills ผ่าน `OrderedDataStore` (`ThaiMarble_LB_Wins_v1`, `ThaiMarble_LB_Kills_v1`) รีเฟรชทุก 60s + fallback รายชื่อในเซิร์ฟเวอร์
  - `GachaService.luau` — ตู้สุ่ม `x1/x5`, Pity, คืนเหรียญซ้ำ `50%`, ตรวจสิทธิ์ `Equip`, `TogglePet`, อัปเกรด `Lv.1–3`, `ClaimQuest`, Redeem Code + `SaveNow`
  - `RoundManager.luau` — State machine ของรอบ, โหวตแมพ, Lag phase, Turn, Pangya accuracy deviation, Hunter/Hearts, สกิล 14 ตัว, Parry/Feint, รางวัลเหรียญ, studio solo bots
  - `MarblePhysicsService.luau` — ฟิสิกส์ลูกแก้วฝั่งเซิร์ฟเวอร์ (`NetworkOwner = nil`), Y-clamp กันสะดุดรอยต่อ, `IsMarbleInHole()`, จัดการแรงดีด/โค้ง/เบรก/ดูด และฟิสิกส์สกิล Wave 2 (`ThunderChain`, `ShadowClone`, `SolarNova`, `ChronoFreeze`, `CrescentWave`, `RubberRicochet`, `AeroGyro`)
  - `ArenaGridManager.luau` — สลับ `Tile_Hole` ใน Inner 3×3 (`X, Z ∈ {-12, 0, 12}`), ย้าย Tile ที่พักไว้ `ServerStorage.ActiveMapParkedTiles`
  - `MapManager.luau` — โหลด/สลับแมพเป็น `Workspace.ActiveMap` (fallback `Map_ThaiMarble_MVP`) และปรับ Lighting
  - `PortalService.luau` — ประตูมิติ 4 มุมบนแมพ `ClassicTempleMVP`
  - `LobbyTowerService.luau` — ศาลาไม้ Classic Stud 2 ชั้น (`Workspace/Lobby_ViewingTower`) สร้างจากโค้ด, จุดเกิด Avatar, แท่นโชว์ลูกแก้ว + ป้าย Rarity, ตู้สุ่มลูกแก้ว `GachaMachine`, ป้ายสถานะสด/กติกา
  - `CelestialPalaceBuilder.luau` — ตัวสร้างโครงสร้างศาลา/ฉากสถาปัตยกรรม Classic Stud สำหรับ Lobby
  - `SchoolBallService.luau` — ลูกบอลพลาสติกกลิ้งผ่านสนามบนแมพ `PrimarySchoolyard`
  - `TempleDogService.luau` — หมาวัดนอนขวางสนามบนแมพ `ThaiTempleYard` (`TempleDogCooldown = 60`)
- `StarterPlayer/StarterPlayerScripts` (`src/client/`):
  - `MarbleClient.client.luau` — กล้อง, state machine ดีด 2 จังหวะ Pangya (`Idle → Charging → Accuracy`), เส้นเล็งประ/โค้ง, ปุ่มสกิล (`ViewportFrame`), input มือถือ/คีย์บอร์ด
  - `MatchHUDController.luau` — HUD ระหว่างแมตช์ (Style A): `TopTurnBar`, `LeftPlayerRoster`, `CurvedPowerArc`, `PangyaBarHolder` (`388×78`), `FlickGradePopup`, `HunterBanner`
  - `PracticeTableClient.client.luau` — โต๊ะซ้อมดีดลูกแก้วบนศาลา Lobby (ฝั่ง Client)
  - `UIKit.luau` — Style A Classic Stud Toy design system (`MakeToyButton`, `StyleToyPanel`, `AddStudPattern`, `AddGloss`, `PopIn`, และ Native vector icons ไร้ emoji)
  - `GachaUIController.luau` — ป้ายเหรียญ, ปุ่มสุ่ม/คลัง/ภารกิจ, รูเล็ตสุ่มลูกแก้ว, หน้าต่างคลัง+อัปเกรด+แลกโค้ด, แท็บ Daily Quests 3 ภารกิจ, toast (Style A)
  - `MarbleVFXController.luau` — VFX สกิล Wave 1 & Wave 2 + `PlayPortal`, `PlayParryReady`, `PlayParryResult`, `PlayFeint` + cleanup
  - `FightIntroController.luau` — Cutscene เรียงแถวก่อนเริ่มรอบ
  - `TitleLoadingScreen.client.luau` — หน้าโหลด + Press Anywhere to Start (`ResponsiveScale`)
  - `PetMarbleFollower.client.luau` — ลูกแก้ว Pet ลอยตาม Avatar ใน Lobby สูงสุด 3 ลูก (เคารพ `LowSpecGraphics`)
  - `LightingController.client.luau` — สลับแสง Lobby Golden Hour ↔ Arena Daylight + ปุ่ม `กราฟิก` (Style A)
- `assets/` — ต้นแบบ 3D จาก Sculta (`.sculta`, `.glb`, `.obj`, preview `.png`, `.svg`) รวมถึง `assets/skills/` (Wave 1 + Wave 2)

## 4. RemoteEvents (`ReplicatedStorage/Remotes`)
สร้างใน `ArenaBootstrap.server.luau`:
`RequestFlick`, `UpdateAimPose`, `GameStateUpdate`, `MarbleSFX`, `MarbleVFX`, `VoteMap`, `RequestStudioSolo`, `RequestParry`, `RequestFeint`, `ActivateSkill`, `GachaAction`

## 5. สกิล 14 ลายลูกแก้ว (Wave 1 + Wave 2, DMCA-Safe)
| # | ลายลูกแก้ว (`MarbleStyles`) | สกิล | ชื่อไทย | Rarity |
| :-: | :--- | :--- | :--- | :--- |
| 1 | `CatsEye_Ruby` | `Crimson Drive` | คริมสันไดรฟ์ (พุ่งตรงแรง) | Common |
| 2 | `CatsEye_Ocean` | `Tidal Curve` | คลื่นปั่นโค้ง (`Q` สลับซ้าย/ขวา) | Rare |
| 3 | `Milky_Clambroth` | `Golden Aegis` | เกราะทองคำ (กันดาเมจ 1 ครั้ง) | Epic |
| 4 | `Emerald_Swirl` | `Jade Brake` | หยกเบรกสั่งตาย (หยุดกลางทาง) | Rare |
| 5 | `Indian_Lutz` | `Void Vortex` | หลุมดำดูด (ดูดศัตรู `11.5 Stud`) | Legendary |
| 6 | `Sunset_Tangerine` | `Crimson Drive` | คริมสันไดรฟ์ | Common |
| 7 | `Storm_Cobalt` | `Thunder Flash` | อัสนีวาบเดียว (พุ่งสายฟ้า + ชิ่ง) | Epic |
| 8 | `Amethyst_Split` | `Clap Swap` | สลับร่างฟ้าผ่า (สลับตำแหน่ง) | Epic |
| 9 | `Solar_Nova` | `Solar Nova` | ระเบิดสุริยะ (คลื่นระเบิดรอบตัว) | Legendary |
| 10 | `Amber_Fox` | `Shadow Split` | แยกร่างเงา (ปล่อยร่างเงา) | Rare |
| 11 | `Gum_Coral` | `Rubber Ricochet` | เด้งยางยืด (ชิ่งขอบ/สิ่งกีดขวาง) | Rare |
| 12 | `Clear_Quartz` | `Aero Gyro` | ลูกปั่นมุดหลุม (ดึงเข้าหลุม) | Rare |
| 13 | `Solar_Clockwork` | `Chrono Freeze` | หยุดเวลาชั่วพริบตา (แช่แข็งเป้าหมาย) | Legendary |
| 14 | `Eclipse_Obsidian` | `Crescent Wave` | คลื่นดาบจันทรา (คลื่นผ่าศัตรู) | Legendary |

## 6. Keybinds (PC / Gamepad)
- `A`/`D` (`Left`/`Right`): หมุนทิศเล็ง
- `W`/`S` (`Up`/`Down`): ปรับองศาเงย/ก้มหัวลูกแก้ว (`MinPitchDeg = -10` ถึง `MaxPitchDeg = 24`)
- `Space` (`ButtonA`/`ButtonR2`): ดีด 2 จังหวะแบบ Pangya — กดค้างชาร์จแรง → ปล่อยเพื่อล็อกแรง → กดซ้ำหยุดเข็มบนหลอดความแม่น (`PERFECT!` `+6%` ความเร็ว / `GOOD` / `SLIP!`)
- `E` (`ButtonX`): เทิร์นตัวเอง = ใช้สกิล (`triggerSkill`), เทิร์นนอกรอบ = `Parry` (`100%`, CD `2 เทิร์น`, window `1.6s`)
- `R`: ใช้สกิล (`triggerSkill`)
- `Q` (`ButtonY`): สลับโค้งซ้าย/ขวา (`TidalCurve`)
- `F`: `Feint` (หลอกดีด, CD `2.2s`)
- `V`: สลับมุมกล้อง มุมสูง / มุมเล็ง

## 7. Gotchas & ข้อควรระวังสำคัญ
- **Top HUD Inset:** `ThaiMarbleHUD` ต้องตั้ง `IgnoreGuiInset = true` ก่อน `ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets` ห้ามกลับเป็น `IgnoreGuiInset = false` (จะโดนบังคับกลับ `CoreUISafeInsets` ดัน UI ลง `58px` และทำให้ `WorldToViewportPoint` เยื้อง)
- **โค้ดเทสต์ชั่วคราว (ลบแล้ว):** บล็อก `if RunService:IsStudio() then` ใน `PlayerDataService.luau` ที่เคยปลดล็อก 14 ลูก + เหรียญ `5000` ถูกลบออกแล้วใน Studio v84 (ตรวจซ้ำแล้ว `hasIsStudio = false`, `len = 18110`)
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
