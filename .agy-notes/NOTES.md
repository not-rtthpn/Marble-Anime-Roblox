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
  - ผู้เล่นไม่ได้ลงสนาม/ลูกแก้วแตก/รอคิว = เดินเล่นบน **วังลอยฟ้า (Celestial Palace Plaza)** มีแท่นคิว 3 โหมด (`1v1`, `2-6 FFA`, `2v2`), ตู้กาชา, โต๊ะซ้อม และป้าย Leaderboard โลก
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
- [x] **Verify ก่อนเปิด Public Test (2026-12-25):**
  - เช็ก Edit mode: `PlayerDataService.luau` (`len=18110`, `hasIsStudio=false`), `RoundManager.luau` (`hasChronoExtra=true`), `GachaConfig.luau` โค้ดครบ 4 โค้ด (`WELCOME=150`, `MARBLE100=100`, `THUNDER=300`, `WAVE2=500`)
  - **Physics Drag สด (`grounded`/`isFlat`):** `Marble_1899332776` `t=0.0s: 54.73 (y=2.11) → 0.2s: 37.87 (y=0.50) → 0.4s: 33.87 (y=0.50)` (ตรงสูตร `math.exp(-0.42*dt)` ≈ `34.82`), ลงหลุม/บ่อหยุดนิ่งสะอาด `t=0.6s: 6.55 → 0.8s: 2.36 → 1.0s: 0.37 → 1.2s: 0.16 → 1.4s: 0.00 (y=2.10)`; `Marble_BOT_2` `28.69 → 6.44 → 2.06 → 1.83 → 1.44 → 1.14 → 0.00`
  - **`ChronoFreeze` สด (`#13 Solar_Clockwork`):** ยิงสกิลได้จริง (`USE_MSG='HAN4 หยุดเวลาชั่วพริบตา! (แช่แข็ง + ดีดซ้ำ 1 ครั้ง)'`, `AFTER_CD=4`, `Marble_BOT_1` velocity `0.00`), ตรวจโค้ด `_chronoExtraTurn` ใน `RoundManager.luau` (`L1280-1297`, `L1957`, `L2063-2080`) ถูกต้อง — *หมายเหตุ:* รอบจบก่อนถึงเทิร์นถัดไปที่ `cd=0` เลยยังไม่ได้ยืนยันกรณี `cd=0` + ยิงพลาดแล้วดีดซ้ำ 2 เทิร์นติดแบบ end-to-end
  - **Mobile HUD Audit (`667×375`, `mobScale=0.6064`):** ทั้งในแมตช์ (`TopTurnBar`, `LeftPlayerRoster`, `CurvedPowerArc`, `PangyaBarHolder`, `HintPill`, `OverviewButton`, `SkillButton`, `ParryButton`) และหน้า Lobby (`StatusPill`, `GachaTopBar`, `StudioSoloButton`) = **0 OOB, 0 Overlaps** (ช่องว่าง `PangyaBarHolder↔SkillButton = 20px`, `PangyaBarHolder↔HintPill = 14px`)
  - **แคปภาพ Desktop ยืนยัน:** `Match_Desktop_1` & `Lobby_Desktop_1` คมชัดสไตล์ Classic Stud Toy, Cloud Save เหรียญเพิ่มสด `2640 → 2660`
  - **จบรอบกลับศาลา & ออกกลางเทิร์น:** จบรอบ `RoundEnd (ผู้ชนะรอบนี้: บอท 1)` → กลับ `phase=Lobby` Avatar อยู่บนศาลา (`-6.0, 323.5, 497.5`) สะอาด, ตรวจโค้ด `PlayerRemoving` / `active.left` (`L1007-1017`, `L1945-1971`) ปลอดภัยไม่ค้าง, Console **0 runtime error**
- [x] **อัปเดต `AGENTS.md` (ข้อ 4 & 7) + สร้าง `docs/PUBLIC_TEST_LAUNCH_KIT.md` (2026-12-25):** ครบ Checklist, คำอธิบาย TH/EN, Redeem Codes, แบบฟอร์ม Feedback, สคริปต์โปรโมท TH/EN, แผน Soft Launch 3 วัน (DMCA-Safe 100%)
- [ ] รับ feedback ความเร็วเข็ม/ความกว้างโซน `PangyaBar` และฟีลแรงเสียดทานจริงจากผู้เล่น Public Test
- [ ] (เลือกทำ) เพิ่ม `PangyaBar` ให้โต๊ะซ้อม `PracticeTableClient`
- [x] **Publish & เปิด Public บน Roblox + อัปโหลด Icon/Thumbnail (2026-12-25):**
  - ลิงก์เกมสด: `https://www.roblox.com/games/105063576689838`
  - Publish ล่าสุดผ่าน `ไฟล์ → เผยแพร่` สำเร็จ (`Marble พร้อมให้ทดสอบแล้ว!`)
  - อัปโหลด Icon ([icon_anime_marbles.jpg](assets/store/icon_anime_marbles.jpg), `1024×1024`) และ Thumbnail ([thumbnail_anime_marbles.jpg](assets/store/thumbnail_anime_marbles.jpg), `1344×756`) ผ่านหน้า `รายละเอียดเกม` + กด `บันทึก` สำเร็จ
  - ตอบคำถามเรตติ้ง `16+` = `ไม่`, `18+` = `ไม่` → สถานะขึ้น `Marble พร้อมให้บริการสำหรับผู้เล่นที่มีอายุ 16 ปีขึ้นไป!` (หมายเหตุ: Roblox ตั้งค่าเรตเริ่มต้น `16+` จนกว่าจะไปกรอกแบบสอบถาม Maturity ฉบับเต็มบน Creator Hub เพื่อเปิดให้เด็ก `<16` เข้าเล่นได้)
  - *ยังไม่ได้แก้ (ตามขอบเขตงาน):* ชื่อเกมยังเป็น `Marble`, ประเภท/คำอธิบายยังว่าง, และ Server Max Players ยังไม่ได้ปรับเป็น `8–12`
- [x] **เพิ่มโค้ด `BETATESTER` ปลดล็อกลูกแก้วครบ 14 อัน (2026-12-25, Studio v86):**
  - `GachaConfig.luau`: เพิ่ม `BETATESTER = { coins = 0, unlockAll = true, label = "โค้ดเบต้าเทส ปลดล็อกลูกแก้วครบทุกอัน" }`
  - `PlayerDataService.luau`: รองรับ `cfg.unlockAll` ใน `TryRedeemCode` (วนปลดล็อก `GachaConfig.MarblePool` ครบ 14 อัน + ตั้ง `MarbleLevels` ขั้นต่ำ `1` + กันใช้ซ้ำ + เซฟลง `ThaiMarble_PlayerData_v1`)
  - Verify Playtest (`0` console error): `"betatester"` → `'แลกโค้ด BETATESTER สำเร็จ! ปลดล็อกลูกแก้วครบ 14 อันแล้ว'` (`owned=14`), กดซ้ำ `"BETATESTER"` → `'ใช้โค้ดนี้ไปแล้ว'`
  - Save v86 + Publish ผ่าน `Alt+P` เรียบร้อย (แท็บ Studio ล้าง timestamp แล้ว; เกมชื่อ `Anime Marbles [PUBLIC TEST]`)
- [x] **Sync & Verify อัปเดตชุดใหม่จากเพื่อน (2026-12-26, Studio TeamCreate v104):**
  - ฟีเจอร์ใหม่: `RemoveDefaultSplash` (ReplicatedFirst), `TitleLoadingScreen` (หน้าโหลด + Press Anywhere to Start), `PetMarbleFollower` (ลูกแก้ว Pet ลอยตาม Avatar ใน Lobby สูงสุด 3 ลูก, ซ่อนลงใต้ดิน `y=-499.7` ช่วงแมตช์, รองรับ `LowSpecGraphics`), `LightingController` (สลับแสง Lobby Golden Hour ↔ Arena Daylight + ปุ่ม `สวย`/`ลื่นพิเศษ`), ขยาย `CelestialPalaceBuilder` (`26.7 KB → 53.3 KB`), และ Pet save/UI ใน `PlayerDataService` / `GachaService` / `GachaUIController`
  - **Verify Playtest (0 Lua runtime error):** `TitleActive=false`, Pet 3 ลูก (`14,13,9`) ลอยปกติใน Lobby และซ่อนตอนเข้าแมตช์, Lighting สลับ `14.80/1.35 → 13.80/1.95` + `LowSpecGraphics=true` / `GlobalShadows=false`, แคปภาพ Lobby & Match ไร้ซ้อนทับ, คำนวณ mobile `667×375` ช่องว่าง `TopTurnBar↔GraphicsModeBtn ≈ 62px`, `PlayerDataService` ไม่มี `IsStudio()` unlock block, `GachaConfig` ยังมี `BETATESTER` (หมายเหตุ: `ContentId: rbxassetid://114688351995604` asset-type warning เป็น external asset เดิม)
  - **Sync Studio → local `src/`:** ครบ **30/30 สคริปต์** (`0` byte mismatches) + เพิ่ม `ReplicatedFirst -> src/first` ใน `default.project.json`
  - **Save:** TeamCreate **v104** สำเร็จ (`save_place`) — *รอ Publish:* กด `Alt+P` ใน Roblox Studio ปล่อยขึ้น Public (ติด `computer-use` `update_in_progress`)
- [x] **UI Quick Wins + Unified `ResponsiveScale` (2026-12-26, Studio TeamCreate v105):**
  - `UIKit.luau`: เพิ่ม `UIKit.AttachResponsiveScale(target)` ใช้สูตร `clamp(min(vpX/1100, vpY/580), 0.58, 1.0)` พร้อมผูก `CurrentCamera`/`ViewportSize` และ cleanup ตอน `Destroying`
  - `LightingController.client.luau`: ย้าย `GraphicsToggleHUD` เข้าธีม Style A Classic Stud Toy (`UIKit.StyleToyButton`), ลบ emoji `✨`/`⚡`, ใส่ `DeviceSafeInsets` + `AttachResponsiveScale`, และซ่อนปุ่มเมื่อ `PracticeTableActive=true`
  - `MarbleClient.client.luau`: ซ่อน `CurvedPowerArc` ช่วง `WaitMarblesStop`/`WaitLagStop` (`aliveInHud and shootable`)
  - `MatchHUDController.luau`: แก้ `MarbleSkillPopover` เยื้อง (`anchorY 112 → 64`)
  - `GachaUIController.luau`: ขยาย `lvBadge` (`52 → 76px`), ลบ emoji `🐾` (`P#1 Lv.X`), และเพิ่ม `ClickOutsideClose` กดนอกกรอบเพื่อปิด modal (ยกเว้นตอนกำลังสุ่ม)
  - `TitleLoadingScreen.client.luau`: ผูก `UIKit.AttachResponsiveScale(contentRoot)` (backdrop ยังเต็มจอ)
  - `PracticeTableClient.client.luau`: ใส่ `DeviceSafeInsets` + `AttachResponsiveScale`, แทน emoji `⚡` ด้วย `PWR`, และเปลี่ยนคีย์มุมสูง `[C] → [V]` ให้ตรงแมตช์จริง
  - **Verify Playtest (0 Lua runtime error):** `TitleScreen` `ContentScale=1.000`, `GraphicsToggleHUD` `Scale=1.000` (ซ่อนจริงตอน `PracticeTableActive=true`), `ClickOutsideClose=true`, `ArcVis=false`, `PopPos={0,256},{0,64}`, Mobile `667×375` ช่องว่าง `TopTurnBar↔GraphicsModeBtn = 118.8px`, แคปภาพ Title/Lobby/Match สะอาดเข้าชุด Classic Stud Toy ครบ
  - **Save:** TeamCreate **v105** (`save_place`) — *รอ Publish:* กด `Alt+P` ใน Roblox Studio เพื่อปล่อยขึ้น Public
- [x] **Analytics 5-Step Funnel + Global Leaderboard + Daily Quests (2026-12-26, Studio TeamCreate v109):**
  - `AnalyticsTracker.luau`: Wrapper `AnalyticsService:LogOnboardingFunnelStepEvent` 5 จุด (1 JoinGame, 2 EnterFirstMatch, 3 FirstFlick, 4 CompleteFirstMatch, 5 FirstGachaRoll) กันซ้ำ per-session + `pcall`
  - `GachaConfig.luau` / `PlayerDataService.luau` / `GachaService.luau` / `RoundManager.luau`: **Daily Quests 3 ภารกิจ/วัน (UTC)** (`play_2` +100, `hit_3` +120, `win_1` +150), merge/reset ข้ามวันใน DataStore, handler `ClaimQuest`, นับทั้งโหมดคนและบอท
  - `LeaderboardService.luau` + `ArenaBootstrap.server.luau`: `OrderedDataStore` (`ThaiMarble_LB_Wins_v1`, `ThaiMarble_LB_Kills_v1`) รีเฟรชทุก 60s + fallback รายชื่อในเซิร์ฟเวอร์ + รายงานค่าเฉพาะเมื่อ `RecordWin`/`RecordKill` เปลี่ยน
  - `LobbyTowerService.luau`: ป้าย `GlobalLeaderboardBoard` บนลานฝั่งตะวันออก `(PLAZA_X+66, PLAZA_Y+4.1, PLAZA_Z+32)` หันหน้าเข้า Spawn — ขยายเสา/กรอบ (`±6.15`, `Frame=12.6`, `TopCap=13.4`) กันขอบบังตัวหนังสือและเปิดมุมมอง `2v2 โรงเรียน` + `GachaMachine` โล่ง 100%
  - `GachaUIController.luau`: ปุ่ม `ภารกิจ` บน `GachaTopBar` (`406px`, mobile `667×375` ขวาสุด `254.7px`) + แท็บที่ 3 `Quests` (`QuestsView`, 3 การ์ด Style A + จุดเขียวเมื่อมีรางวัลรับได้, ไร้ emoji)
  - **Verify Playtest (v108→v109, 0 game Lua error):** พบ+แก้บั๊ก `GachaConfig` ตอนวาง `DailyQuests` โดน `return GachaConfig` บรรทัด 117 ใน `GetRarityInfo` และแก้ขอบเสา/มุมมองป้าย Leaderboard; ข้อมูลสด `OrderedDataStore` ขึ้น `#1 HAN4 — 4 ชนะ` / `#1 HAN4 — 6 แตก`, `TextFits=true` ครบ 6 ป้าย, `gapL=gapR=0.025`, `STEP1=true`, `CLAIM_LOW`/`CLAIM_BAD` กันถูกต้อง, `QuestsModal` 3 การ์ด + `GachaTopBar` (`คลัง 14/14`, `2630`) คมชัดไร้ซ้อนทับ
  - **Save:** TeamCreate **v109** (`save_place`) — *รอ Publish:* กด `Alt+P` ใน Roblox Studio เพื่อปล่อยขึ้น Public
- [x] **Pack A + B: ล้าง Dev Leak และลด UI รกสายตา (2026-12-26, Studio TeamCreate v111):**
  - `GachaUIController.luau`: ซ่อน `SaveStatusBadge` + toast `Studio API` นอก `RunService:IsStudio()`, ล้าง `"00:00 UTC"` → `"รีเซ็ตทุกวัน 07:00 น."`, ลบเฉลยโค้ดใน placeholder → `"กรอกโค้ดรางวัลที่นี่..."`, ตัด `"P#1"` บน `lvBadge`, ย่อปุ่ม Pet (`Pet #N (ถอด)` / `ใส่ Pet`), ลบข้อความซ้ำบนการ์ดล็อก และย่อแถวอัตราการสุ่ม
  - `TitleLoadingScreen.client.luau`: ซ่อน `verLbl` (`v0.8`) นอก Studio, ตัดข้อความซ้ำ + emoji `✨`/`💡` และคำเทคนิค (`! 3D`, `(Parry)`, `40%`) ใน `TIPS`
  - `LightingController.client.luau`: ซ่อน `GraphicsToggleHUD` ระหว่างแมตช์ (แสดงเฉพาะ `Lobby`)
  - `MarbleClient.client.luau` + `MatchHUDController.luau`: ย่อ `เล่นกับบอท`, `ปัดป้อง [E]` / `ปัดป้อง (%d ตา)`, `คุณเป็นอี! ไล่ชนคนอื่น`, `HintLabel` (`WASD เล็ง • Space ชาร์จและหยุดเข็ม`), และเปลี่ยนป้ายวงกลม roster `SHD`/`OK` → `ปัด`/`พร้อม` (v111)
  - `LobbyTowerService.luau` + `RoundManager.luau`: ตัด `"60s"` → `"อันดับสด"`, ตัด `"! 3D"` / `"40%"`, ตัด Rarity อังกฤษซ้ำบนแท่นโชว์, และลบวงเล็บชื่อสกิลอังกฤษซ้ำ 11 จุดใน `_lastMessage`
  - **Verify Playtest (v110→v111, 0 game Lua error):** ตรวจครบทั้ง Title/Lobby/Match, `GFX_IN_LOBBY=true → GFX_IN_MATCH=false`, `LB_STATUS=อันดับสด`, `RULES_HAS_3D=false`, `RULES_HAS_40=false`, `SOLO_TXT=เล่นกับบอท`, `HINT_TXT=WASD เล็ง • Space ชาร์จและหยุดเข็ม`, `CODE_PH=กรอกโค้ดรางวัลที่นี่...`, `QSUB=รีเซ็ตทุกวัน 07:00 น.`, `AnalyticsService` ยิง Step 1+2 ปกติ
  - **Save:** TeamCreate **v111** (`save_place`) — *รอ Publish:* กด `Alt+P` ใน Roblox Studio เพื่อปล่อยขึ้น Public
- [x] **จูน Pacing, Pangya, Extra Turn Cap, Skill-Based Parry & แก้บอท 2v2 (2026-12-26, Studio TeamCreate v112):**
  - `ArenaConfig.luau`: `TurnDuration 15→12s`, `LagDuration 10→7s`, `LagStopTimeout 5.0→3.5s`, `WaitStopTimeout 7.5→5.0s`, `ParryWindow 3.5→1.6s`, `ParryChance 0.40→1.00`, `MaxExtraTurnsPerTurn = 2`, `PangyaBar` (`BaseNeedleSpeed 0.85→0.72`, `PowerSpeedScale 0.65→0.48`, `PerfectThreshold 0.085→0.095`), ลบ dead config (`ParryCooldown`, `LobbyIntermissionDuration`)
  - `LobbyTowerService.luau`: เร่ง countdown แท่นคิวเป็น `2.0s` เมื่อคนครบเต็มแท่น (`total >= st.maxPlayers`), คง `5.0s` เมื่อยังไม่เต็ม
  - `MarbleClient.client.luau`: ปรับความเร็วชาร์จแรง `1.15 → 0.95/s`
  - `RoundManager.luau`: ลดพักประกาศลำดับ Lag `1.2 → 0.7s`, เพิ่มเวลาบอทก่อนดีด `0.8 → 1.3s` (ให้คนกด Parry ทัน), แก้บอท 2v2 ข้ามเพื่อนร่วมทีม (`other.teamId == active.teamId`), จำกัด Extra Turn สูงสุด `2` ครั้งติด/เทิร์น (`_chronoExtraTurn` ยังได้สิทธิ์แยก)
  - **Verify Playtest (v112, 0 game Lua error):** `ArenaConfig` สดตรงทุกค่า, `ParryCooldown=nil`, `LobbyIntermissionDuration=nil`, `LagPhase_max=7.00`, `PlayerTurn_max=12.00`, `WaitMarblesStop_max=2.35` (early exit ปกติ), `AnalyticsService` ยิง Step 1+2 ปกติ
  - **Save:** TeamCreate **v112** (`save_place`) — *รอ Publish:* กด `Alt+P` ใน Roblox Studio เพื่อปล่อยขึ้น Public
- [ ] (ต้องกดเองถ้าต้องการเปิดให้เด็ก `<16` เล่น + ปรับหน้าร้าน) Creator Hub: กรอกประเภท, คำอธิบาย+Redeem Codes (รวม `BETATESTER`) จาก `docs/PUBLIC_TEST_LAUNCH_KIT.md`, ตั้ง Server Max Players = `8–12`, และกรอก Maturity Questionnaire ฉบับเต็ม
- [ ] (ต้องใช้คนจริง) เทสต์หลายคนจริง `2–6` คน (Team Test กับ `chamontelascoop`) + ดูภาพจริงบน Mobile Emulator / มือถือจริง (iPhone SE)
- [ ] (หมายเหตุ) `ThaiMarble_PlayerData_v1` ของบัญชี Studio ยังมีข้อมูล 14/14 ลูกแก้วที่เซฟไว้ก่อน v84 (ผู้เล่นใหม่จริงจะได้เริ่มต้น `300` เหรียญ + 1 ลูก)
