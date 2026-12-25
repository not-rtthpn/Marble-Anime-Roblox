--!strict
-- GachaConfig: Rarity tiers, pull odds, pity rules, coins economy, upgrades, and redeem codes (DMCA-safe)

local GachaConfig = {}

GachaConfig.DataStoreName = "ThaiMarble_PlayerData_v1"
GachaConfig.StartCoins = 300
GachaConfig.RollCost1 = 150
GachaConfig.RollCost5 = 700
GachaConfig.DuplicateRefundRatio = 0.50 -- 75 coins on 150-coin single roll
GachaConfig.DuplicateRefundCoins = math.floor(GachaConfig.RollCost1 * GachaConfig.DuplicateRefundRatio)
GachaConfig.PityEpic = 10
GachaConfig.PityLegend = 30
GachaConfig.MaxLevel = 3
GachaConfig.UpgradeCosts = {
	[2] = 200,
	[3] = 450,
}

GachaConfig.Rewards = {
	Join = 25,
	HunterHole = 20,
	HeartHit = 15,
	Kill = 40,
	RoundWin = 100,
}

GachaConfig.Codes = {
	WELCOME = { coins = 150, label = "โค้ดต้อนรับผู้เล่นใหม่" },
	MARBLE100 = { coins = 100, label = "โค้ดโบนัสดีดลูกแก้ว" },
	THUNDER = { coins = 300, label = "โค้ดทดลองอัสนีคราม" },
	WAVE2 = { coins = 500, label = "โค้ดฉลองสกิล Wave 2 ครบ 8 ตัว" },
	BETATESTER = { coins = 0, unlockAll = true, label = "โค้ดเบต้าเทส ปลดล็อกลูกแก้วครบทุกอัน" },
}

export type RarityInfo = {
	id: string,
	thName: string,
	weight: number,
	color: Color3,
	bgColor: Color3,
}

GachaConfig.RarityOrder = { "Common", "Rare", "Epic", "Legendary" }

GachaConfig.Rarities = {
	Common = {
		id = "Common",
		thName = "ทั่วไป",
		weight = 55,
		color = Color3.fromRGB(218, 224, 232),
		bgColor = Color3.fromRGB(58, 62, 70),
	},
	Rare = {
		id = "Rare",
		thName = "หายาก",
		weight = 30,
		color = Color3.fromRGB(58, 186, 255),
		bgColor = Color3.fromRGB(24, 58, 86),
	},
	Epic = {
		id = "Epic",
		thName = "มหากาพย์",
		weight = 12,
		color = Color3.fromRGB(196, 102, 255),
		bgColor = Color3.fromRGB(64, 30, 88),
	},
	Legendary = {
		id = "Legendary",
		thName = "ตำนาน",
		weight = 3,
		color = Color3.fromRGB(255, 206, 56),
		bgColor = Color3.fromRGB(88, 62, 18),
	},
} :: { [string]: RarityInfo }

-- Maps ArenaConfig.MarbleStyles index (1..14) to Gacha rarity & display info
GachaConfig.MarblePool = {
	{ styleIdx = 1, styleName = "CatsEye_Ruby", thName = "เนตรแมวทับทิม", rarity = "Common", starter = true },
	{ styleIdx = 6, styleName = "Sunset_Tangerine", thName = "ส้มอัสดง", rarity = "Common", starter = false },
	{ styleIdx = 2, styleName = "CatsEye_Ocean", thName = "เนตรแมวสมุทร", rarity = "Rare", starter = false },
	{ styleIdx = 4, styleName = "Emerald_Swirl", thName = "เกลียวมรกต", rarity = "Rare", starter = false },
	{ styleIdx = 10, styleName = "Amber_Fox", thName = "จิ้งจอกอำพัน", rarity = "Rare", starter = false },
	{ styleIdx = 11, styleName = "Gum_Coral", thName = "ยางยืดคอรัล", rarity = "Rare", starter = false },
	{ styleIdx = 12, styleName = "Clear_Quartz", thName = "ควอตซ์วิสัยทัศน์", rarity = "Rare", starter = false },
	{ styleIdx = 3, styleName = "Milky_Clambroth", thName = "นมหอยทองคำ", rarity = "Epic", starter = false },
	{ styleIdx = 7, styleName = "Storm_Cobalt", thName = "อัสนีคราม", rarity = "Epic", starter = false },
	{ styleIdx = 8, styleName = "Amethyst_Split", thName = "อเมทิสต์สลับร่าง", rarity = "Epic", starter = false },
	{ styleIdx = 5, styleName = "Indian_Lutz", thName = "อินเดียนลุตซ์", rarity = "Legendary", starter = false },
	{ styleIdx = 9, styleName = "Solar_Nova", thName = "สุริยะโนวา", rarity = "Legendary", starter = false },
	{ styleIdx = 13, styleName = "Solar_Clockwork", thName = "นาฬิกาหยุดเวลา", rarity = "Legendary", starter = false },
	{ styleIdx = 14, styleName = "Eclipse_Obsidian", thName = "จันทราทมิฬ", rarity = "Legendary", starter = false },
}

GachaConfig.StarterStyleIdx = 1

function GachaConfig.GetRarityInfo(rarityId: string): RarityInfo
	return GachaConfig.Rarities[rarityId] or GachaConfig.Rarities.Common
end

function GachaConfig.GetMarbleMeta(styleIdx: number)
	for _, entry in GachaConfig.MarblePool do
		if entry.styleIdx == styleIdx then
			return entry
		end
	end
	return GachaConfig.MarblePool[1]
end

function GachaConfig.GetMarbleMetaByName(styleName: string)
	for _, entry in GachaConfig.MarblePool do
		if entry.styleName == styleName then
			return entry
		end
	end
	return GachaConfig.MarblePool[1]
end

function GachaConfig.GetUpgradeCost(targetLevel: number): number?
	return GachaConfig.UpgradeCosts[targetLevel]
end

function GachaConfig.GetPowerMultiplier(level: number?): number
	local lv = math.clamp(math.floor(tonumber(level) or 1), 1, GachaConfig.MaxLevel)
	if lv == 2 then
		return 1.08
	elseif lv >= 3 then
		return 1.16
	end
	return 1.0
end

function GachaConfig.GetEffectiveCooldown(baseCooldown: number, level: number?): number
	local lv = math.clamp(math.floor(tonumber(level) or 1), 1, GachaConfig.MaxLevel)
	if lv >= 3 then
		return math.max(1, baseCooldown - 1)
	end
	return baseCooldown
end

function GachaConfig.GetLevelTag(level: number?): string
	local lv = math.clamp(math.floor(tonumber(level) or 1), 1, GachaConfig.MaxLevel)
	if lv == 1 then
		return "มาตรฐาน"
	elseif lv == 2 then
		return "พลัง +8%"
	else
		return "พลัง +16% • คูลดาวน์ -1 ตา"
	end
end

function GachaConfig.GetPoolByRarity(rarityId: string)
	local list = {}
	for _, entry in GachaConfig.MarblePool do
		if entry.rarity == rarityId then
			table.insert(list, entry)
		end
	end
	return list
end

GachaConfig.DailyQuests = {
	{ id = "play_2", title = "เล่นครบ 2 รอบ", desc = "แข่งจบแมตช์ครบ 2 รอบ (นับโหมดบอทด้วย)", target = 2, rewardCoins = 100 },
	{ id = "hit_3", title = "ยิงโดน/แตก 3 ครั้ง", desc = "เป็นอียิงโดนหัวใจหรือยิงคู่แข่งแตก 3 ครั้ง", target = 3, rewardCoins = 120 },
	{ id = "win_1", title = "ชนะ 1 รอบ", desc = "เป็นผู้รอดชีวิตคนสุดท้ายหรือชนะยกทีม 1 รอบ", target = 1, rewardCoins = 150 },
}

function GachaConfig.GetDailyQuest(questId: string)
	for _, q in GachaConfig.DailyQuests do
		if q.id == questId then
			return q
		end
	end
	return nil
end

function GachaConfig.GetUtcDateString(): string
	return os.date("!%Y-%m-%d") :: string
end

return GachaConfig
