# NOTES.md — สมุดโน้ตโปรเจกต์ Thai Marble MVP

> ความจำหลักของโปรเจกต์ (อัปเดตทุกครั้งที่จบขั้นงาน) — อ่านไฟล์นี้ก่อนเริ่มงานใหม่หรือหลัง compact
> คู่มือโครงสร้าง/กติกาเต็ม: [AGENTS.md](../AGENTS.md) | ประวัติเดิม: [CHANGELOG.md](../CHANGELOG.md)

## 1. เรากำลังทำเกมอะไร
- **ชื่อโปรเจกต์:** Thai Marble MVP — เกม **ดีดลูกแก้วไทย + สกิลสไตล์อนิเมะ + ระบบกาชา** บน Roblox
- **Roblox Studio Place:** `N0LAz_Chan's Place: 12222026_1` (`placeId: 105063576689838`, `universeId: 10792850406`)
- **GitHub:** `https://github.com/not-rtthpn/Marble-Anime-Roblox.git` (branch `main`)
- **Workflow:** Rojo + Wally + Git + Team Create / Team Test (พัฒนาร่วมกับเพื่อน `chamontelascoop`)
- **Core Loop:**
  - `2–6` คน/แมตช์ (Studio มีปุ่มเทสต์คนเดียวเสกบอท 2 ตัว)
  - ผู้เล่นไม่ได้ลงสนาม/ลูกแก้วแตก/รอคิว = เดินเล่นบน **ศาลาไม้ 2 ชั้น** ดูคนอื่นแข่งได้ (สไตล์ Natural Disaster Survival)
  - เข้าแมตช์ → โหวตแมพ → Cutscene เปิดตัวเรียงแถว → ช่วง Lag โยนเข้าหลุมจัดลำดับ
  - **เป็นอี (`isHunter`):** ลงหลุมก่อนเพื่อเป็นอีไล่ชนคนอื่น; ถ้ายิงพลาด/หมดเวลา ต้องกลับมาลงหลุมใหม่
  - **หัวใจ (`3` ดวง):** คนที่ไม่ได้เป็นอีมี 3 หัวใจ โดนชนครบ 3 ครั้งลูกแก้วแตก (`Shatter`)
  - **ชนะ:** เหลือรอดคนสุดท้าย (**Last-Man-Standing**)
  - **การดีดแบบ Pangya 2 จังหวะ:** กดค้าง `Space` ชาร์จแรง → ปล่อยเพื่อล็อกแรง → กด `Space` ซ้ำหยุดเข็มบนหลอดความแม่น (`PERFECT!` / `GOOD` / `SLIP!`)
- **กฎเหล็กของโปรเจกต์:**
  - ฉาก/พร็อป/โมเดลสกิล/หัวใจ/มือดีด = **Classic Roblox Stud** (`Plastic`, `TopSurface = Studs`, `BottomSurface = Inlet`) ยกเว้นลูกแก้วเป็น **`Glass`** เงา, แสง/พลังงานเป็น **`Neon`**
  - **DMCA-Safe 100%:** ห้ามใช้ชื่ออนิเมะ/ตัวละคร/ท่าเฉพาะในโค้ด, UI, หรือชื่อ Part
  - `Players.CharacterAutoLoads = false` (เซิร์ฟเวอร์คุม Avatar บนศาลา / ถอด Avatar ตอนลงสนาม)
  - **Studio > local `src/`:** โค้ดและ prefab บน Cloud Studio ล้ำหน้ากว่า `src/` ในเครื่อง — ห้ามเขียนทับ Studio จาก local `src/`

---

## 2. ทำอะไรไปแล้วบ้าง (อัปเดตล่าสุด: 2026-12-25)

### A. เกมเพลย์หลัก & ฟิสิกส์
- [x] ลานกริด 5×5 Modular Stud (`12×12` Stud/แผ่น) สลับหลุมใน Inner 3×3
- [x] กล้องบุคคลที่ 3 แบบลูกแก้ว (`CharacterAutoLoads = false`) + `W/S` ปรับมุมเงย/ก้มหัวลูกแก้ว + `A/D` หมุนเล็ง + `V` สลับมุมกล้อง
- [x] เส้นเล็งประ (ลดความยาวไม่ให้เดาง่าย) + เสียงลูกแก้วกระทบกัน + โมเดลมือดีดไทย Classic Stud (`StudFlickHands`)
- [x] Cutscene เปิดตัวเรียงแถว (`FightIntroController`)
- [x] ระบบเป็นอี + หัวใจ 3 ดวง + `StudHeart` ไร้กรอบ + Animation ลูกแก้วแตก (`Shatter`)
- [x] แก้บั๊กเป็นอียิงพลาดแล้วกลับลงหลุมไม่ได้เป็นอี (`FixHoleReEntryHunterBug`)
- [x] กติกาชนะแบบ Last-Man-Standing (ลบระบบแต้มชนะ `PointsToWinRound`)
- [x] ระบบ `Parry` (`E` นอกเทิร์น) และ `Feint` (`F` หลอกดีด)
- [x] **หลอดความแม่นแบบ Pangya (`PangyaBar`) 2 จังหวะ:**
  - `ArenaConfig.PangyaBar` + `MatchHUDController` (`388×78`, `SLIP` แดง / `Good` ฟ้า / `PERFECT` เขียว + เข็มวิ่ง + popup เหนือลูก)
  - `MarbleClient` state machine `Idle → Charging → Accuracy`
  - `RoundManager.applyAccuracyDeviation` (เบี้ยวซ้าย/ขวาตรงทิศเข็ม + โบนัสความเร็ว `+6%` เมื่อ `PERFECT`) + บอทสุ่มความแม่น
  - Waypoints: `Replace_FocusRing_With_PangyaBar`, `Replace_FocusRing_With_PangyaBar_Polish`

### B. แมพ & ล็อบบี้
- [x] แมพ 3 แบบ (`ThaiTempleYard` + หมาวัด, `PrimarySchoolyard` + ลูกบอลกลิ้ง, `ClassicTempleMVP` + ประตูมิติ 4 มุม) + ระบบโหวตแมพ
- [x] **Lobby ศาลาไม้ Classic Stud 2 ชั้น** (`LobbyTowerService`, NDS-style) พร้อมแท่นโชว์ลูกแก้ว, ตู้สุ่ม `GachaMachine`, ป้ายสถานะสด, โต๊ะซ้อมดีด (`PracticeTableClient`)

### C. สกิลลูกแก้ว & โมเดล 3D Classic Stud (รวม `14` ลูกแก้ว)
- [x] **Wave 1 (5 สกิล / 6 ลายแรก):** `CrimsonDrive`, `TidalCurve`, `GoldenAegis`, `JadeBrake`, `VoidVortex` (ครบโมเดล Sculta + VFX + `ViewportFrame` บนปุ่มสกิล)
- [x] **Wave 2 (7 โมเดล Sculta V2 + ระบบสกิลครบ):**
  - ไฟล์ต้นแบบใน `assets/skills/`: `StudSkill_TwinRune`, `StudSkill_NovaCrown`, `StudSkill_SpiralSeal`, `StudSkill_SpringCoil`, `StudSkill_GyroLens`, `StudSkill_ChronoGear`, `StudSkill_MoonBlade` (ทุกตัว `WT=ok`, `NM=0`, `0` lint)
  - เชื่อมเข้า `ArenaConfig`, `GachaConfig` (โค้ด `WAVE2` = 500 เหรียญ), `SkillModels`, `ServerStorage.MapPrefabs.SkillModels`, `MarblePhysicsService`, `RoundManager`, `MarbleVFXController`, `MarbleClient`

### D. กาชา, คลัง & เซฟข้อมูล
- [x] ระบบกาชา `x1` (`150`) / `x5` (`700`), Rarity 4 ระดับ, Pity (`10/30`), คืนเหรียญซ้ำ `50%`, อัปเกรด `Lv.1–3`, Redeem Code (`WELCOME`, `MARBLE100`, `WAVE2`)
- [x] **Cloud Save (`DataStoreService`) ใช้งานได้จริง:** เปิด Studio API Access แล้ว, key `"User_<userId>"` (รองรับ fallback `"u_<userId>"`), retry 3 รอบ, `BindToClose` รอ `6.0s`
- [x] **ลบบล็อกชั่วคราว `if RunService:IsStudio()` ใน `PlayerDataService` แล้ว (2026-12-25, Studio v84)** — ไม่มีปลดล็อก 14 ลูก/5,000 เหรียญค้างแล้ว

### E. UI, ประสิทธิภาพ & ล่าสุด
- [x] รีดีไซน์ UI ทั้งเกมเป็น **Style A: Classic Stud Toy** (`UIKit.luau`, ไอคอน vector ไร้ emoji/tofu)
- [x] แก้กระตุก: ย้ายอนิเมชันล็อบบี้มาฝั่ง Client (30Hz ตามระยะกล้อง), ลด `CastShadow`, throttle `ViewportFrame` 30Hz, ปรับ Raycast ใน `MarblePhysicsService`
- [x] **ยก UI ด้านบนชิดขอบจริง (2026-12-25):**
  - เปลี่ยน `ThaiMarbleHUD.IgnoreGuiInset = true` + `ScreenInsets = DeviceSafeInsets` (แก้ช่องว่าง `58px` ด้านบน และแก้ `WorldToViewportPoint` ของ `PowerArc` / `FlickGradePopup` ที่เคยคลาดลง `58px`)
  - `StatusPill` → `Y=4`, `TopTurnBar` → `Y=2`, `HunterBanner` → `Y=96`, `GachaTopBar` → `Y=64`, `LeftPlayerRoster` → `Y=64`, `GachaToast` → `Y=70`, `_skillPopover` clamp `64..360`
  - Waypoint: `Lift_Top_HUD_Flush_With_TopEdge`

---

## 3. DECISIONS (ตัดสินใจ + เหตุผล)
| เรื่อง | ที่เลือก | เหตุผล |
| :--- | :--- | :--- |
| กติกาชนะ | Last-Man-Standing | สนุกและเข้าใจง่ายกว่านับแต้ม `PointsToWinRound` |
| หน้า Lobby | ศาลาไม้ 2 ชั้น (NDS-style) | ผู้เล่นรอดูคนอื่นแข่งสดได้ ไม่เบื่อเหมือน overlay นิ่ง |
| ระบบความแม่น | หลอด Pangya 2 จังหวะ | ควบคุมทิศซ้าย/ขวาได้จริง และอ่านง่ายกว่าวงกลมบีบเข้า |
| แนวภาพ UI | Style A Classic Stud Toy | เข้ากับโลก Stud ทั้งแมพ ไม่ดู AI slop |
| Top HUD | `IgnoreGuiInset = true` + แถบซ้าย `Y=64` | ยกแถบกลางชิดขอบบนสุด `2–4px` และหลบ `TopbarInset` (`208×58`) ด้านซ้าย |
| DataStore Key | `"User_" .. userId` | รองรับ RTBF และอ่านคีย์เก่า `"u_"` เป็น fallback |
| Naming | DMCA-safe 100% | ป้องกันโดนลบเกมจากลิขสิทธิ์อนิเมะ |

## 4. EXPERIMENTS (ลองแล้วไม่เวิร์ค — อย่าทำซ้ำ)
- **FocusRing (วงกลมบีบเข้า):** ผู้ใช้ลองแล้วไม่ชอบ UX → เปลี่ยนเป็น Pangya 2 จังหวะแล้ว
- **Overlay Lobby เต็มจอ:** ผู้ใช้อยากดูคนเล่นกันแบบ NDS → Rollback และสร้างศาลา 2 ชั้นแทน
- **Wave 2 Sculta V1:** ดูไม่ออกว่ามาจากธีมไหน → ปั้นใหม่เป็น V2 จนชัดทั้ง 7 ชิ้น
- **`IgnoreGuiInset = false` + `DeviceSafeInsets`:** ใน Roblox ทำให้ `ScreenInsets` ถูกบังคับกลับเป็น `CoreUISafeInsets` ดัน UI ลง `58px` และทำให้ `WorldToViewportPoint` เยื้อง → ต้องตั้ง `IgnoreGuiInset = true` ก่อน `ScreenInsets`
- **แก้ `.Source` ใน Team Create แล้วกด Playtest ทันที:** Playtest ยังรันเวอร์ชันเก่า (ความยาวสคริปต์เดิม) ต้องกด `save_place` ก่อนเพื่อให้ Team Create flush สคริปต์ชุดใหม่เข้า Playtest

## 5. Next Steps / สิ่งที่ยังค้างอยู่
- [x] **Save/Verify Playtest รอบ Priority 1 (2026-12-25):** Place บน Team Create เซฟล่าสุดแล้ว (`NotNeeded`), Playtest 0 runtime error — ยืนยัน Top HUD ชิดขอบบนไม่ชน Topbar ซ้าย (`StatusPill`, `TopTurnBar`, `LeftPlayerRoster`, `GachaTopBar`), `CurvedPowerArc` ตรงลูกแก้ว, `PangyaBarHolder` (`388×78`) ไม่ซ้อน `HintPill`, และสกิล Wave 2 ครบทั้ง 8 ตัว (`7..14`) โหลด `SkillModels` + `ViewportFrame` + Equip สดกลางแมตช์ผ่านหมด
- [x] **Sync Studio → local `src/` + อัปเดต `AGENTS.md` + Commit/Push `origin/main` (2026-12-25):** ซิงก์ครบ 26 สคริปต์ (12 Server, 7 Shared, 7 Client) ตรงกับ Studio `Edit` 100%, อัปเดต `AGENTS.md` และ push ขึ้น `origin/main` แล้ว (`3f9c069`)
- [x] **แก้บั๊กฐานรากชุด A (2026-12-25, Studio v83):**
  - `MarblePhysicsService.luau`: ย้าย `local grounded, _, isFlat = getGroundInfo(pos)` ออกมาอยู่ระดับ loop เพื่อให้ custom drag + `slowTimer` ทำงานจริง
  - `RoundManager.luau`: sync `IsHunter` attribute ลงบนลูกแก้วทุกจุดที่เปลี่ยน `.isHunter` (แก้ `AeroGyro` + VFX) และเพิ่ม `_chronoExtraTurn` กัน `ChronoFreeze` โดนล้างสิทธิ์ดีดซ้ำตอนเป็นอียิงพลาด
  - `MatchHUDController.luau`: `showSkillPopover` อ่านชื่อ/คำอธิบาย/คูลดาวน์จริงจาก `ArenaConfig.MarbleSkills` + `GachaConfig.GetMarbleMeta` + `GetEffectiveCooldown` (แก้ Wave 2 fallback เป็น `CrimsonDrive`)
  - `MarbleClient.client.luau`: ขยาย `HintPill` เป็น `410×28` และแก้ `refreshControlsText()` ให้บอกการดีด 2 จังหวะ Pangya ครบทุก input
  - **Verify Playtest (0 console error):** `HintLabel` = `'WASD เล็ง • กดค้าง Space ชาร์จ → ปล่อย → กด Space หยุดเข็ม'` (`textFits=true`, `bounds=278×12`), `MarbleSkillPopover` ของ `#12 Clear_Quartz` แสดง `ลูกปั่นมุดหลุม / ควอตซ์วิสัยทัศน์ • ★ หายาก • Lv.1 • คูลดาวน์ 2 ตา / เมื่อใกล้หลุมหรือศัตรูในระยะ 6.5 Stud จะมีแรงดึงโค้งเข้าเป้า`, `Marble_BOT_1` มี `IsHunter=true` จริง และรอบจบกลับ Lobby สะอาด (หมายเหตุ: ยังไม่ได้จับกราฟความหน่วงหลายเฟรมเพราะรอบจบก่อนช่วง sample และยังไม่ได้ลองกด `ChronoFreeze` สด)
- [x] **ชุด B พร้อมเปิด Public (2026-12-25, Studio v84):**
  - `RoundManager.luau`: เปิด `RequestStudioSolo` ให้ผู้เล่น Public ใช้ได้เมื่อในเซิร์ฟเวอร์มีคน `< MinPlayersToStart (2)` และเฉพาะตอน `Lobby`, ลบ guard `IsStudio()` ใน spawn bots / `hasEnoughPlayers`, และ reset `_studioSoloEnabled = false` ทันทีหลังเสกบอท
  - `MarbleClient.client.luau`: เพิ่ม `UIScale` (`ResponsiveScale`) บน `ThaiMarbleHUD` (`clamp(min(vpX/1100, vpY/580), 0.58, 1.0)`), เปลี่ยนปุ่มเป็น `เล่นกับบอท (1 คน + 2 บอท)` และเปิดแสดงผลตอน `Lobby` เมื่ออยู่ Studio หรือคน `< 2`
  - `MatchHUDController.luau`: ชดเชย `ResponsiveScale` ใน `WorldToViewportPoint` (`UpdatePowerArc`, `projectMarbleScreenPos`)
  - `PlayerDataService.luau`: **ลบบล็อก `if RunService:IsStudio()`** ปลดล็อก 14 ลูก + 5,000 เหรียญ + unused `RunService` import แล้ว
  - **Verify Playtest (0 console error):** Desktop `1350×588` → `Scale=1.000`, mobile math `667×375` → `Scale=0.606` (ทุกกรอบ `<= 354px`), ปุ่ม `เล่นกับบอท (1 คน + 2 บอท)` เข้าแมตช์เสก `Marble_1899332776`, `Marble_BOT_1`, `Marble_BOT_2` และ `_studioSoloEnabled` reset เป็น `false`
- [ ] รับ feedback ความเร็วเข็ม/ความกว้างโซน `PangyaBar` และฟีลแรงเสียดทานใหม่หลังแก้ `grounded`/`isFlat`
- [ ] (เลือกทำ) เพิ่ม `PangyaBar` ให้โต๊ะซ้อม `PracticeTableClient`
- [ ] เทสต์หลายคนจริง `2–6` คน (Team Test กับ `chamontelascoop`) + เทสต์ภาพจริงบน Mobile Emulator (iPhone SE)
- [ ] **File → Publish to Roblox** เมื่อพร้อมให้ผู้เล่นจริงเข้า
