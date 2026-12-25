# Public Test Launch Kit — Thai Marble MVP

> ชุดเอกสารพร้อมก๊อปใช้งานจริงสำหรับเปิด **Public Test** (DMCA-Safe 100% — ไม่มีชื่อแฟรนไชส์ ตัวละคร หรือท่าลิขสิทธิ์)
> ข้อมูลอ้างอิง: `placeId: 105063576689838` | `universeId: 10792850406` | `DataStore: ThaiMarble_PlayerData_v1`

---

## 1. Roblox Creator Dashboard — Pre-Publish Checklist

### ก่อนเปิด Public
- [ ] **Roblox Studio:** กด `File → Publish to Roblox` (ไม่ใช่แค่ Save) เพื่อให้เวอร์ชันล่าสุด (v84+) ขึ้นเซิร์ฟเวอร์จริง
- [ ] **Privacy:** เปลี่ยนเป็น `Public` ใน Experience Settings
- [ ] **Maturity & Compliance Questionnaire:** ตอบแบบสอบถามให้ครบ (ไม่งั้นติด Unrated ผู้เล่นบางกลุ่มเข้าไม่ได้)
- [ ] **Server Max Players:** ตั้งเป็น `8–12` คน (แมตช์ละ `2–6` คน + เผื่อคนยืนดูบนศาลา 2 ชั้นไม่ให้เซิร์ฟเวอร์ร้างหรือเต็มไว)
- [ ] **Icon & Thumbnail:** ใช้สไตล์ Classic Stud ให้เห็นทันทีว่าคือ *"ดีดลูกแก้ว + สกิลพลัง"* (ไม่มีข้อความ/ภาพลิขสิทธิ์)
- [ ] **DMCA Check:** ตรวจชื่อเกม, Description, Icon, Thumbnail, และชื่อสกิลทั้งหมดว่าไม่มีคำ/ชื่อจากสื่อมีลิขสิทธิ์
- [ ] **Team Test จริง `2–6` คน** (เช่นกับ `chamontelascoop`): เช็กสลับเทิร์น, เป็นอี/หลุดอี, เข้า-ออกกลางแมตช์, รีเซ็ตกลับศาลา
- [ ] **Mobile Check จริง (เช่น iPhone SE):** ตรวจภาพและการกดจริง (ผลตรวจคณิตศาสตร์ `667×375`, `Scale=0.6064` ผ่าน 0 overlap / 0 OOB แล้ว)
- [ ] **ช่องทางรับแจ้งบั๊ก 1 ช่อง:** เปิด Discord Server หรือ Google Form สั้น 4 ข้อ แล้วแปะลิงก์ไว้ท้าย Description

### ระหว่างเปิด Public Test (เช็กทุกวัน)
- [ ] **Error Report (Client & Server):** เก็บ runtime error จากเคสจริง (คนออกกลางเทิร์น, สกิล Wave 2 ชนกัน, DataStore throttle)
- [ ] **Device Breakdown & Performance:** ดูสัดส่วน Mobile vs PC และ FPS/Memory บนมือถือสเปกต่ำ
- [ ] **Session Length & D1 Retention:** ดูว่าคนหลุดช่วงไหนมากสุด (รอใน Lobby หรือช่วงงงวิธีดีด 2 จังหวะ)
- [ ] **วินัยการอัปเดต:** อย่ารีบกด Migrate Server เตะผู้เล่นบ่อย ยกเว้นบั๊กทำเกมค้างหรือเซฟข้อมูลเสีย
- [ ] จดบั๊กและตัวเลขที่วัดได้ลง `.agy-notes/NOTES.md` ทุกครั้ง

---

## 2. Roblox Experience Description (พร้อมก๊อปวาง)

### ภาษาไทย (แนะนำสำหรับกลุ่มผู้เล่นไทย)
```text
[PUBLIC TEST] ดีดลูกแก้วไทย x สกิลพลัง สไตล์ Classic Stud!

รอดูหรือลงแข่งดีดลูกแก้ว 2–6 คนต่อแมตช์ (มาคนเดียวก็กด "เล่นกับบอท" ได้เลย!)
ระหว่างรอคิว เดินเล่นบนศาลาไม้ 2 ชั้น ดูคนอื่นแข่งสด หรือลองโต๊ะซ้อมดีดได้

วิธีเล่นสั้น ๆ
• กดค้าง Space ชาร์จแรง → ปล่อยเพื่อล็อกแรง → กด Space ซ้ำหยุดเข็ม (PERFECT! +6% ความเร็ว)
• ลงหลุมก่อนเพื่อ "เป็นอี" ไล่ชนคนอื่น (ยิงพลาด/หมดเวลา ต้องกลับมาลงหลุมใหม่)
• ไม่ใช่อีมี 3 หัวใจ โดนชนครบ 3 ครั้งลูกแก้วแตก — เหลือรอดคนสุดท้ายชนะ!
• กด E / R ใช้สกิลลูกแก้ว (นอกเทิร์นกด E เพื่อปัดป้อง Parry, กด F หลอกดีด, Q สลับโค้ง)
• 14 ลายลูกแก้วพร้อมสกิลเฉพาะตัว (คริมสันไดรฟ์, คลื่นปั่นโค้ง, เกราะทองคำ, หยกเบรก, หลุมดำดูด, อัสนีวาบเดียว, หยุดเวลา, คลื่นดาบจันทรา และอีกเพียบ!)

โค้ดแจกของช่วง Public Test
• BETATESTER → ปลดล็อกลูกแก้วครบ 14 อันฟรี!
• WELCOME    → +150 เหรียญ
• MARBLE100  → +100 เหรียญ
• THUNDER    → +300 เหรียญ
• WAVE2      → +500 เหรียญ
(รวม 1,050 + เหรียญเริ่มต้น 300 = 1,350 เหรียญ! กรอกได้ที่เมนู "คลัง" ด้านซ้ายบน)

หมายเหตุช่วง Public Test
• เกมยังอยู่ในช่วงทดสอบ อาจมีบั๊กหรือการปรับสมดุลสกิล/ความเร็วเข็ม
• ข้อมูลเซฟ (ThaiMarble_PlayerData_v1) จะพยายามเก็บต่อเนื่อง และจะแจ้งล่วงหน้าหากจำเป็นต้องรีเซ็ตก่อนเปิดเต็มรูปแบบ
• เจอบั๊กหรืออยากเสนอปรับอะไร แจ้งได้ที่: [ใส่ลิงก์ Discord / Google Form]
```

### English Version (for International Listing)
```text
[PUBLIC TEST] Classic Stud Thai Street Marble Battler with Original Super-Skills!

Play 2–6 player matches — or hit "Play vs Bots" if you're solo!
While waiting in the lobby, hang out on the 2-story wooden Thai sala, watch live matches, or practice your aim.

How to Play
• 2-Tap Timing Flick: Hold Space to charge → release to lock power → tap Space again to stop the needle (PERFECT! = +6% speed)
• Sink the hole first to become the Hunter and knock out rivals (miss or time out and you must re-sink!)
• Survivors have 3 hearts — shatter 3 times and you're out. Last marble standing wins!
• Press E / R for your marble's skill (off-turn E = Parry, F = Feint, Q = flip curve)
• Collect & upgrade 14 unique glass marbles (Lv.1–3) with original abilities!

Public Test Redeem Codes
• BETATESTER → Unlock ALL 14 Marbles FREE!
• WELCOME    → +150 Coins
• MARBLE100  → +100 Coins
• THUNDER    → +300 Coins
• WAVE2      → +500 Coins
(1,050 bonus + 300 starter = 1,350 coins! Redeem inside Inventory, top-left!)

Public Test Notice
• Expect balance tweaks and bug fixes while we test with the community.
• Save data (ThaiMarble_PlayerData_v1) is kept where possible; any wipe before full launch will be announced in advance.
• Bug reports & feedback: [Insert Discord / Google Form link]
```

---

## 3. แบบฟอร์มเก็บ Feedback (4 ข้อสั้น ๆ — Google Form / Discord)

คัดลอก 4 ข้อนี้ไปสร้างฟอร์มสั้น ๆ เพื่อไม่ให้ผู้เล่นขี้เกียจกรอก:

1. **อุปกรณ์ที่ใช้เล่น** *(ตัวเลือกเดียว)*
   - PC / Laptop
   - มือถือ (iOS)
   - มือถือ (Android)
   - แท็บเล็ต / iPad
   - *(ถามต่อสั้น ๆ)* ปุ่มบังจอหรือกดยากตรงไหนไหม?
2. **ความรู้สึกหลอดความแม่น 2 จังหวะ (กดค้าง → ปล่อย → กดหยุดเข็ม)** *(เลือกได้ 1 ข้อ)*
   - กำลังดี เข้าใจง่าย
   - เข็มวิ่งเร็วไป / กดไม่ทัน
   - โซน PERFECT / GOOD แคบไป
   - งงวิธีใช้ในตาแรก (อยากให้มีบอกชัดขึ้น/มีในโต๊ะซ้อม)
3. **แรงเสียดทานลูกแก้ว & สมดุลสกิล 14 ตัว** *(คำตอบสั้น)*
   - ลูกแก้วไหลเร็วไปหรือช้าไป?
   - สกิลตัวไหนโกงเกินหรืออ่อนเกินไป? (เช่น หลุมดำดูด / หยุดเวลา / สลับร่าง / อัสนี)
4. **บั๊กที่เจอ หรือสิ่งที่อยากให้เพิ่มมากที่สุด** *(คำตอบยาว)*

---

## 4. ชุดแคปชัน & สคริปต์โปรโมทพร้อมใช้ (DMCA-Safe 100%)

### A. TikTok / YouTube Shorts / Facebook Reels (ไทย)
**โครงคลิป 15–30 วินาที:**
- `0–3 วิ (Hook):` ภาพช็อตง้างมือดีด + ข้อความใหญ่ `"จำเกมดีดลูกแก้วหน้าวัดตอนเด็กได้ไหม? ถ้าใส่สกิลเข้าไปจะเดือดแค่ไหน!"`
- `3–12 วิ (Climax 1):` กดหลอดจังหวะขึ้น `PERFECT!` → ปล่อยสกิล `หลุมดำดูด` / `อัสนีวาบเดียว` / `หยุดเวลา` ชนลูกแก้วแตก (`Shatter`)
- `12–20 วิ (Variety):` ตัดไวให้เห็นแมพวัดไทย + ศาลา 2 ชั้นดูคนแข่งสด + กาชาตู้หมุนลูกแก้ว Classic Stud
- `20–25 วิ (CTA):` ขึ้นข้อความ `"เปิด Public Test แล้ว! มาคนเดียวกดเล่นกับบอทได้ แจกโค้ด WAVE2 รับ 500 เหรียญฟรี"`

**แคปชัน:**
> เกมดีดลูกแก้วไทยบน Roblox ที่ใส่สกิล 14 แบบ + ภาพสไตล์ Classic Stud เปิด Public Test แล้ว!
> กดจังหวะ PERFECT! ไล่ชนให้แตก 3 หัวใจ — มาคนเดียวก็เล่นกับบอทได้เลย
> โค้ดสุ่มฟรี: `WELCOME` / `MARBLE100` / `THUNDER` / `WAVE2` (รวม 1,050 เหรียญ)
> เล่นฟรีบน Roblox: [ใส่ลิงก์เกม] #RobloxTH #เกมRoblox #ดีดลูกแก้ว #ThaiMarble

---

### B. กลุ่ม Facebook Roblox ไทย (กลุ่มหาเพื่อนเล่น / กลุ่ม Dev ไทย)
```text
[ชวนช่วยเทสต์ Public Test] เกมดีดลูกแก้วไทย + สกิลพลัง บน Roblox ครับ!

แนบคลิปเกมเพลย์ 10 วิ — ภาพแนว Classic Stud ยุคเก่า กติกาคือลงหลุมเป็นอี แล้วดีดแบบ 2 จังหวะไล่ชนให้ลูกแก้วอีกฝ่ายแตก (3 หัวใจ) มีสกิลให้สุ่ม 14 ลาย + ศาลาไม้ 2 ชั้นให้เดินดูคนอื่นแข่งระหว่างรอคิวครับ

ตอนนี้เปิด Public Test อยากขอแรงช่วยลองทั้งบน PC และมือถือว่า:
1. หลอดจังหวะดีดเร็วไปหรือกำลังดี
2. ปุ่มบนจอมือถือโอเคไหม
3. สกิลตัวไหนโกงไปบ้าง

มาคนเดียวก็กดปุ่ม "เล่นกับบอท" ได้เลยครับ
แจกโค้ดไปลองสุ่มสกิลกัน: WELCOME, MARBLE100, THUNDER, WAVE2 (รวม 1,050 เหรียญ!)
ลิงก์เกม: [ใส่ลิงก์]
แจ้งบั๊ก/ฟีดแบ็กได้ที่: [ใส่ลิงก์]
```

---

### C. ข้อความ DM สตรีมเมอร์ / ยูทูบเบอร์ Roblox ไทย (ไซส์เล็ก–กลาง)
```text
สวัสดีครับพี่ [ชื่อช่อง] พอดีผมกำลังเปิด Public Test เกม Roblox ที่พัฒนาเองชื่อ Thai Marble MVP เป็นเกมดีดลูกแก้วไทยสไตล์ Classic Stud ใส่สกิลเฉพาะตัว 14 แบบครับ

เกมเล่นได้ 2–6 คนต่อห้อง และมีศาลาไม้ 2 ชั้นให้คนดูที่รอคิวขึ้นไปยืนดูการแข่งสดได้ เหมาะเอาไว้เล่นกับคนดูในไลฟ์มากเลยครับ (ถ้ามาคนเดียวก็เล่นกับบอทได้)

ถ้าพี่สนใจลองเล่น ผมฝากลิงก์กับโค้ดแจกเหรียญให้ไปสุ่มสกิลเล่นได้เลยครับ:
• ลิงก์เกม: [ใส่ลิงก์]
• โค้ด: WELCOME, MARBLE100, THUNDER, WAVE2 (รวม 1,050 เหรียญ)

ขอบคุณมากครับ ถ้ามีฟีดแบ็กตรงไหนแจ้งผมได้ตลอดเลยครับ!
```

---

### D. Roblox DevForum — `#creations-feedback` (English)
```text
Title: [Public Test / Feedback] Classic Stud Thai Street Marble Battler w/ 14 Original Skills

Hey everyone! We just opened a Public Test for **Thai Marble MVP**, a 2–6 player Classic Stud physics battler inspired by traditional Thai street marble games with original super-skills.

**Key Features:**
- 2-tap timing flick mechanic (hold to charge power → tap again to hit the PERFECT sweet spot for +6% speed)
- Hunter & 3-Heart Last-Man-Standing rules (sink the hole first to hunt; miss or timeout and you must re-sink)
- 14 collectible glass marbles (Lv.1–3) with original abilities (curve shots, shield, instant brake, gravity pull, chain dash, swap, time freeze, ricochet, crescent wave, etc.)
- 2-story wooden sala spectator lobby (Natural Disaster Survival style) + Solo vs Bots button when fewer than 2 players are in the server
- 3 maps with voting (Thai Temple Yard, Primary Schoolyard, Classic Portal Arena)

**What we'd love feedback on:**
1. Does the 2-tap timing bar feel intuitive on your first turn? (Speed / sweet-spot width)
2. Mobile layout & thumb ergonomics (tested math at 667×375, looking for real-device reports!)
3. Rolling friction feel & skill balance across the 14 marbles

**Test Codes (1,050 coins):** `WELCOME`, `MARBLE100`, `THUNDER`, `WAVE2`
**Play Link:** [Insert Roblox link]

*(Short gameplay clip attached — let us know any bugs or suggestions!)*
```

---

### E. Reddit (`r/robloxgamedev`, `r/roblox`) & X/Twitter (English)
> **ทิป:** ลงเป็น **วิดีโอเกมเพลย์สั้น 15–20 วิ** เสมอ อย่าลงแค่ลิงก์เปล่า

**Reddit Title:**
> We turned traditional Thai street marbles into a Classic Stud Roblox battler with 14 original skills — Public Test is open!

**Reddit Body (comment below video):**
> Built with classic stud aesthetics, glossy glass marbles, a 2-tap timing flick bar (PERFECT gives +6% speed), and a 2-story spectator sala so eliminated/waiting players can watch live matches. Solo vs Bots works if you load into an empty server.
>
> Looking for feedback on mobile ergonomics, needle speed, and skill balance!
> Free test codes (1,050 coins): `WELCOME`, `MARBLE100`, `THUNDER`, `WAVE2`
> Link: [Insert Roblox link]

**X / Twitter:**
> Thai street marbles meet original super-skills in Classic Stud style
>
> • 2-tap PERFECT! flick timing
> • 14 collectible glass marbles
> • 2-story spectator sala + Solo vs Bots
>
> Public Test is LIVE on Roblox! Codes: `WELCOME` `MARBLE100` `THUNDER` `WAVE2`
> [Insert link] #RobloxDev #Roblox

---

## 5. แผน Soft Launch 3 วัน (ลดความเสี่ยงเสียผู้เล่นรอบแรก)

| ช่วง | เป้าหมาย | ทำอะไร | เกณฑ์ไปต่อ |
| :--- | :--- | :--- | :--- |
| **Day 1–2 (Soft Launch)** | จับบั๊กคนจริง + จอมือถือจริง | ชวนเพื่อน, ทีมเทสต์ (`chamontelascoop`), กลุ่มเล็ก / Discord Dev + โพสต์ `#creations-feedback` | Error Report สะอาด, ไม่มีบั๊กค้างตอนคนออกกลางแมตช์, มือถือเล่นได้จริง |
| **Day 3 (Organic Push)** | ดึงผู้เล่นกลุ่มแรก + เก็บข้อมูลสมดุล | ลงคลิปสั้น TikTok / Reels / Shorts (TH + EN), โพสต์กลุ่ม FB Roblox ไทย, ทักสตรีมเมอร์ไซส์เล็ก–กลาง | Session Length ดีขึ้น, เช็กสถิติ `PangyaBar` และสมดุล 14 สกิล |
| **Day 4+ (Sponsor Ads)** | วัด Retention จริง | ค่อยยิงงบ Roblox Sponsor / Ads เล็ก ๆ **หลังแก้บั๊กแครชและจอมือถือหมดแล้วเท่านั้น** | D1 Retention & Device Breakdown ชัดเจนพอจะวางแผนอัปเดตใหญ่ |
