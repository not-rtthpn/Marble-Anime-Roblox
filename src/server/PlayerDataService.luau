--!strict
-- PlayerDataService: Server-authoritative player economy, owned marbles, upgrades, pity, wins/kills
-- Uses DataStoreService with safe in-memory fallback when Studio API access is disabled.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local GachaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GachaConfig"))
local AnalyticsTracker = require(script.Parent:WaitForChild("AnalyticsTracker"))
local LeaderboardService = require(script.Parent:WaitForChild("LeaderboardService"))

export type Profile = {
	Coins: number,
	OwnedMarbles: { [string]: boolean },
	EquippedStyle: number,
	PetMarbles: { number },
	MarbleLevels: { [string]: number },
	PityEpic: number,
	PityLegend: number,
	Wins: number,
	Kills: number,
	RedeemedCodes: { [string]: boolean },
	DailyQuestDate: string,
	DailyProgress: { [string]: number },
	DailyClaimed: { [string]: boolean },
}

local PlayerDataService = {}
PlayerDataService._initialized = false
PlayerDataService._store = nil :: DataStore?
PlayerDataService._useMemoryFallback = false
PlayerDataService._lastApiProbeClock = 0
PlayerDataService._profiles = {} :: { [Player]: Profile }
PlayerDataService._dirty = {} :: { [Player]: boolean }
PlayerDataService._saving = {} :: { [Player]: boolean }
PlayerDataService._loading = {} :: { [Player]: boolean }
PlayerDataService._savePending = {} :: { [Player]: boolean }
PlayerDataService._lastSavedAt = {} :: { [Player]: number }
PlayerDataService._inFlightSaves = 0

local function makeDefaultProfile(): Profile
	local starterKey = tostring(GachaConfig.StarterStyleIdx)
	return {
		Coins = GachaConfig.StartCoins,
		OwnedMarbles = { [starterKey] = true },
		EquippedStyle = GachaConfig.StarterStyleIdx,
		PetMarbles = { GachaConfig.StarterStyleIdx },
		MarbleLevels = { [starterKey] = 1 },
		PityEpic = 0,
		PityLegend = 0,
		Wins = 0,
		Kills = 0,
		RedeemedCodes = {},
		DailyQuestDate = GachaConfig.GetUtcDateString(),
		DailyProgress = {},
		DailyClaimed = {},
	}
end

local function normalizeProfile(raw: any): Profile
	local def = makeDefaultProfile()
	if type(raw) ~= "table" then
		return def
	end
	if type(raw.Coins) == "number" and raw.Coins >= 0 and raw.Coins == raw.Coins then
		def.Coins = math.floor(raw.Coins)
	end
	if type(raw.OwnedMarbles) == "table" then
		for k, v in raw.OwnedMarbles do
			if v == true then
				local idx = tonumber(k)
				if idx and idx >= 1 and idx <= #ArenaConfig.MarbleStyles then
					def.OwnedMarbles[tostring(math.floor(idx))] = true
				end
			end
		end
	end
	-- Always ensure starter marble is owned
	def.OwnedMarbles[tostring(GachaConfig.StarterStyleIdx)] = true

	if type(raw.MarbleLevels) == "table" then
		for k, v in raw.MarbleLevels do
			local idx = tonumber(k)
			if idx and def.OwnedMarbles[tostring(math.floor(idx))] and type(v) == "number" then
				def.MarbleLevels[tostring(math.floor(idx))] = math.clamp(math.floor(v), 1, GachaConfig.MaxLevel)
			end
		end
	end
	for k in def.OwnedMarbles do
		if not def.MarbleLevels[k] then
			def.MarbleLevels[k] = 1
		end
	end

	if type(raw.EquippedStyle) == "number" then
		local eq = math.floor(raw.EquippedStyle)
		if def.OwnedMarbles[tostring(eq)] then
			def.EquippedStyle = eq
		end
	end
	if type(raw.PetMarbles) == "table" then
		local pets: { number } = {}
		local seen: { [number]: boolean } = {}
		for _, v in raw.PetMarbles do
			if #pets >= 3 then break end
			if type(v) == "number" then
				local idx = math.floor(v)
				if idx >= 1 and idx <= #ArenaConfig.MarbleStyles and def.OwnedMarbles[tostring(idx)] and not seen[idx] then
					seen[idx] = true
					table.insert(pets, idx)
				end
			end
		end
		def.PetMarbles = pets
	else
		local pets: { number } = { def.EquippedStyle }
		local seen: { [number]: boolean } = { [def.EquippedStyle] = true }
		local rarityRank = { Legendary = 4, Epic = 3, Rare = 2, Common = 1 }
		local ownedCands: { { idx: number, rank: number } } = {}
		for _, meta in GachaConfig.MarblePool do
			if def.OwnedMarbles[tostring(meta.styleIdx)] and not seen[meta.styleIdx] then
				table.insert(ownedCands, { idx = meta.styleIdx, rank = rarityRank[meta.rarity] or 1 })
			end
		end
		table.sort(ownedCands, function(a, b)
			if a.rank ~= b.rank then return a.rank > b.rank end
			return a.idx > b.idx
		end)
		for _, c in ownedCands do
			if #pets >= 3 then break end
			seen[c.idx] = true
			table.insert(pets, c.idx)
		end
		def.PetMarbles = pets
	end
	if type(raw.PityEpic) == "number" and raw.PityEpic >= 0 then
		def.PityEpic = math.clamp(math.floor(raw.PityEpic), 0, GachaConfig.PityEpic)
	end
	if type(raw.PityLegend) == "number" and raw.PityLegend >= 0 then
		def.PityLegend = math.clamp(math.floor(raw.PityLegend), 0, GachaConfig.PityLegend)
	end
	if type(raw.Wins) == "number" and raw.Wins >= 0 then
		def.Wins = math.floor(raw.Wins)
	end
	if type(raw.Kills) == "number" and raw.Kills >= 0 then
		def.Kills = math.floor(raw.Kills)
	end
	if type(raw.RedeemedCodes) == "table" then
		for k, v in raw.RedeemedCodes do
			if type(k) == "string" and v == true then
				def.RedeemedCodes[string.upper(k)] = true
			end
		end
	end
	local today = GachaConfig.GetUtcDateString()
	if type(raw.DailyQuestDate) == "string" and raw.DailyQuestDate == today then
		def.DailyQuestDate = today
		if type(raw.DailyProgress) == "table" then
			for k, v in raw.DailyProgress do
				if type(k) == "string" and type(v) == "number" and v >= 0 and v == v then
					def.DailyProgress[k] = math.floor(v)
				end
			end
		end
		if type(raw.DailyClaimed) == "table" then
			for k, v in raw.DailyClaimed do
				if type(k) == "string" and v == true then
					def.DailyClaimed[k] = true
				end
			end
		end
	end
	return def
end

local function cloneProfileForStore(p: Profile): Profile
	local owned = {}
	for k, v in p.OwnedMarbles do
		if v then owned[k] = true end
	end
	local levels = {}
	for k, v in p.MarbleLevels do
		levels[k] = v
	end
	local codes = {}
	for k, v in p.RedeemedCodes do
		if v then codes[k] = true end
	end
	local dProg = {}
	for k, v in (p.DailyProgress or {}) do
		dProg[k] = v
	end
	local dClaim = {}
	for k, v in (p.DailyClaimed or {}) do
		if v then dClaim[k] = true end
	end
	return {
		Coins = p.Coins,
		OwnedMarbles = owned,
		EquippedStyle = p.EquippedStyle,
		PetMarbles = table.clone(p.PetMarbles or {}),
		MarbleLevels = levels,
		PityEpic = p.PityEpic,
		PityLegend = p.PityLegend,
		Wins = p.Wins,
		Kills = p.Kills,
		RedeemedCodes = codes,
		DailyQuestDate = p.DailyQuestDate or GachaConfig.GetUtcDateString(),
		DailyProgress = dProg,
		DailyClaimed = dClaim,
	}
end

local function mergeCloudAndSnapshot(oldRaw: any, snap: Profile): Profile
	if type(oldRaw) ~= "table" then
		return snap
	end
	-- Preserve any previously unlocked marbles, higher upgrade levels, and redeemed codes
	if type(oldRaw.OwnedMarbles) == "table" then
		for k, v in oldRaw.OwnedMarbles do
			if v == true then
				local idx = tonumber(k)
				if idx and idx >= 1 and idx <= #ArenaConfig.MarbleStyles then
					local sk = tostring(math.floor(idx))
					snap.OwnedMarbles[sk] = true
					if not snap.MarbleLevels[sk] then
						snap.MarbleLevels[sk] = 1
					end
				end
			end
		end
	end
	if type(oldRaw.MarbleLevels) == "table" then
		for k, v in oldRaw.MarbleLevels do
			local idx = tonumber(k)
			if idx and type(v) == "number" then
				local sk = tostring(math.floor(idx))
				if snap.OwnedMarbles[sk] then
					local prevLv = math.clamp(math.floor(v), 1, GachaConfig.MaxLevel)
					snap.MarbleLevels[sk] = math.max(snap.MarbleLevels[sk] or 1, prevLv)
				end
			end
		end
	end
	if type(oldRaw.RedeemedCodes) == "table" then
		for k, v in oldRaw.RedeemedCodes do
			if type(k) == "string" and v == true then
				snap.RedeemedCodes[string.upper(k)] = true
			end
		end
	end
	if type(oldRaw.DailyQuestDate) == "string" and oldRaw.DailyQuestDate == snap.DailyQuestDate then
		if type(oldRaw.DailyProgress) == "table" then
			for k, v in oldRaw.DailyProgress do
				if type(k) == "string" and type(v) == "number" and v >= 0 and v == v then
					snap.DailyProgress[k] = math.max(snap.DailyProgress[k] or 0, math.floor(v))
				end
			end
		end
		if type(oldRaw.DailyClaimed) == "table" then
			for k, v in oldRaw.DailyClaimed do
				if type(k) == "string" and v == true then
					snap.DailyClaimed[k] = true
				end
			end
		end
	end
	return snap
end

local function isStudioApiBlockedError(err: any): boolean
	local s = tostring(err)
	return string.find(s, "StudioAccessToApisNotAllowed", 1, true) ~= nil
		or string.find(s, "Studio access to APIs is not allowed", 1, true) ~= nil
		or string.find(s, "API access is not enabled", 1, true) ~= nil
		or string.find(s, "403", 1, true) ~= nil
end

local function syncPlayerAttributes(player: Player, p: Profile)
	if player and player.Parent then
		player:SetAttribute("Coins", p.Coins)
		player:SetAttribute("EquippedStyle", p.EquippedStyle)
		local petStrs: { string } = {}
		for _, idx in (p.PetMarbles or {}) do
			table.insert(petStrs, tostring(idx))
		end
		player:SetAttribute("PetMarbles", table.concat(petStrs, ","))
		player:SetAttribute("TotalWins", p.Wins)
		player:SetAttribute("TotalKills", p.Kills)
	end
end

function PlayerDataService.Load(player: Player): Profile
	local existing = PlayerDataService._profiles[player]
	if existing then
		return existing
	end
	if PlayerDataService._loading[player] then
		local deadline = os.clock() + 5.0
		while PlayerDataService._loading[player] and os.clock() < deadline do
			task.wait(0.05)
		end
		if PlayerDataService._profiles[player] then
			return PlayerDataService._profiles[player]
		end
	end
	PlayerDataService._loading[player] = true

	local loaded: any = nil
	if PlayerDataService._store and (not PlayerDataService._useMemoryFallback or (os.clock() - PlayerDataService._lastApiProbeClock) > 10) then
		local store = PlayerDataService._store :: DataStore
		local rtbfKey = "User_" .. tostring(player.UserId)
		local legacyKey = "u_" .. tostring(player.UserId)
		for attempt = 1, 3 do
			local ok, dataOrErr = pcall(function()
				local d = store:GetAsync(rtbfKey)
				if d == nil then
					d = store:GetAsync(legacyKey)
				end
				return d
			end)
			if ok then
				loaded = dataOrErr
				PlayerDataService._useMemoryFallback = false
				break
			end
			if isStudioApiBlockedError(dataOrErr) then
				warn("[PlayerDataService] Studio API access disabled (enable Game Settings > Security > Enable Studio Access to API Services):", dataOrErr)
				PlayerDataService._useMemoryFallback = true
				PlayerDataService._lastApiProbeClock = os.clock()
				break
			end
			if attempt < 3 then
				task.wait(0.35 * attempt)
			else
				warn("[PlayerDataService] GetAsync failed after retries, starting session cache:", dataOrErr)
			end
		end
	end

	local profile = normalizeProfile(loaded)
	PlayerDataService._profiles[player] = profile
	PlayerDataService._dirty[player] = false
	PlayerDataService._loading[player] = nil
	syncPlayerAttributes(player, profile)
	AnalyticsTracker.LogStep(player, 1, "JoinGame")
	return profile
end

function PlayerDataService.GetProfile(player: Player): Profile
	return PlayerDataService._profiles[player] or PlayerDataService.Load(player)
end

function PlayerDataService.Save(player: Player): boolean
	local p = PlayerDataService._profiles[player]
	if not p then return false end
	if not PlayerDataService._store then
		PlayerDataService._dirty[player] = false
		PlayerDataService._lastSavedAt[player] = os.time()
		return false
	end
	if PlayerDataService._useMemoryFallback and (os.clock() - PlayerDataService._lastApiProbeClock) < 10 then
		PlayerDataService._dirty[player] = false
		PlayerDataService._lastSavedAt[player] = os.time()
		return false
	end
	if PlayerDataService._saving[player] then
		-- Wait for the in-flight save loop to pick up our latest state before returning (critical on PlayerRemoving/Stop!)
		PlayerDataService._savePending[player] = true
		local waitDeadline = os.clock() + 5.0
		while PlayerDataService._saving[player] and os.clock() < waitDeadline do
			task.wait(0.05)
		end
		return not PlayerDataService._dirty[player] and not PlayerDataService._useMemoryFallback
	end

	PlayerDataService._saving[player] = true
	PlayerDataService._inFlightSaves += 1
	local userId = player.UserId
	local dsKey = "User_" .. tostring(userId)
	local store = PlayerDataService._store :: DataStore
	local finalOk = false

	repeat
		PlayerDataService._savePending[player] = nil
		local curProf = PlayerDataService._profiles[player] or p
		local snapshot = cloneProfileForStore(curProf)
		local lastErr: any = nil
		local attemptOk = false
		for attempt = 1, 3 do
			local ok, err = pcall(function()
				store:UpdateAsync(dsKey, function(oldData)
					local merged = mergeCloudAndSnapshot(oldData, cloneProfileForStore(snapshot))
					return merged, { userId }
				end)
			end)
			if ok then
				attemptOk = true
				PlayerDataService._useMemoryFallback = false
				break
			end
			lastErr = err
			if isStudioApiBlockedError(err) then
				PlayerDataService._useMemoryFallback = true
				PlayerDataService._lastApiProbeClock = os.clock()
				break
			end
			if attempt < 3 then
				task.wait(0.35 * attempt)
			end
		end

		if attemptOk then
			PlayerDataService._dirty[player] = false
			PlayerDataService._lastSavedAt[player] = os.time()
			finalOk = true
		elseif PlayerDataService._useMemoryFallback then
			warn("[PlayerDataService] Studio API access disabled — cannot write DataStore until enabled in Game Settings > Security:", lastErr)
			PlayerDataService._dirty[player] = false
			break
		else
			warn("[PlayerDataService] Save failed after retries for", userId, lastErr)
			break
		end
	until not PlayerDataService._savePending[player]

	PlayerDataService._saving[player] = nil
	PlayerDataService._inFlightSaves = math.max(0, PlayerDataService._inFlightSaves - 1)
	return finalOk
end

function PlayerDataService.SaveNow(player: Player)
	if not player or not PlayerDataService._profiles[player] then return end
	PlayerDataService._dirty[player] = true
	if not PlayerDataService._store then
		PlayerDataService._dirty[player] = false
		return
	end
	if PlayerDataService._useMemoryFallback and (os.clock() - PlayerDataService._lastApiProbeClock) < 10 then
		PlayerDataService._dirty[player] = false
		return
	end
	if PlayerDataService._saving[player] then
		PlayerDataService._savePending[player] = true
		return
	end
	task.spawn(PlayerDataService.Save, player)
end

function PlayerDataService.MarkDirty(player: Player)
	PlayerDataService._dirty[player] = true
	local p = PlayerDataService._profiles[player]
	if p then
		syncPlayerAttributes(player, p)
	end
end

function PlayerDataService.AddCoins(player: Player, amount: number): number
	local amt = math.floor(amount)
	if amt <= 0 then
		return PlayerDataService.GetProfile(player).Coins
	end
	local p = PlayerDataService.GetProfile(player)
	p.Coins += amt
	PlayerDataService.MarkDirty(player)
	return p.Coins
end

function PlayerDataService.SpendCoins(player: Player, amount: number): boolean
	local amt = math.floor(amount)
	if amt <= 0 then return false end
	local p = PlayerDataService.GetProfile(player)
	if p.Coins < amt then
		return false
	end
	p.Coins -= amt
	PlayerDataService.MarkDirty(player)
	return true
end

function PlayerDataService.OwnsMarble(player: Player, styleIdx: number): boolean
	local p = PlayerDataService.GetProfile(player)
	return p.OwnedMarbles[tostring(math.floor(styleIdx))] == true
end

function PlayerDataService.GrantMarble(player: Player, styleIdx: number): boolean
	local p = PlayerDataService.GetProfile(player)
	local k = tostring(math.floor(styleIdx))
	local isNew = not p.OwnedMarbles[k]
	p.OwnedMarbles[k] = true
	if not p.MarbleLevels[k] then
		p.MarbleLevels[k] = 1
	end
	local idx = math.floor(styleIdx)
	p.PetMarbles = p.PetMarbles or {}
	if #p.PetMarbles < 3 then
		local exists = false
		for _, cur in p.PetMarbles do
			if cur == idx then exists = true break end
		end
		if not exists then
			table.insert(p.PetMarbles, idx)
			syncPlayerAttributes(player, p)
		end
	end
	PlayerDataService.MarkDirty(player)
	return isNew
end

function PlayerDataService.GetEquippedStyle(player: Player): number
	local p = PlayerDataService.GetProfile(player)
	if not p.OwnedMarbles[tostring(p.EquippedStyle)] then
		p.EquippedStyle = GachaConfig.StarterStyleIdx
	end
	return p.EquippedStyle
end

function PlayerDataService.SetEquippedStyle(player: Player, styleIdx: number): boolean
	local idx = math.floor(styleIdx)
	if not PlayerDataService.OwnsMarble(player, idx) then
		return false
	end
	local p = PlayerDataService.GetProfile(player)
	p.EquippedStyle = idx
	PlayerDataService.MarkDirty(player)
	return true
end

function PlayerDataService.GetPetMarbles(player: Player): { number }
	local p = PlayerDataService.GetProfile(player)
	return table.clone(p.PetMarbles or {})
end

function PlayerDataService.TogglePetMarble(player: Player, styleIdx: number): (boolean, string, { number })
	local idx = math.floor(styleIdx)
	if idx < 1 or idx > #ArenaConfig.MarbleStyles then
		return false, "ไม่พบลูกแก้วนี้", PlayerDataService.GetPetMarbles(player)
	end
	local p = PlayerDataService.GetProfile(player)
	if not p.OwnedMarbles[tostring(idx)] then
		return false, "🔒 ยังไม่มีลูกแก้วนี้! ไปสุ่มที่ตู้กาชาก่อน", table.clone(p.PetMarbles or {})
	end
	p.PetMarbles = p.PetMarbles or {}
	for i, cur in ipairs(p.PetMarbles) do
		if cur == idx then
			table.remove(p.PetMarbles, i)
			syncPlayerAttributes(player, p)
			PlayerDataService.MarkDirty(player)
			local meta = GachaConfig.GetMarbleMeta(idx)
			return true, string.format("🐾 ถอด Pet %s ออกแล้ว (%d/3)", meta.thName, #p.PetMarbles), table.clone(p.PetMarbles)
		end
	end
	if #p.PetMarbles >= 3 then
		return false, "🐾 ใส่ลูกแก้ว Pet ได้สูงสุด 3 ลูก (กดถอดลูกเก่าก่อน)", table.clone(p.PetMarbles)
	end
	table.insert(p.PetMarbles, idx)
	syncPlayerAttributes(player, p)
	PlayerDataService.MarkDirty(player)
	local meta = GachaConfig.GetMarbleMeta(idx)
	return true, string.format("🐾 โชว์ Pet %s แล้ว! (%d/3)", meta.thName, #p.PetMarbles), table.clone(p.PetMarbles)
end

function PlayerDataService.GetMarbleLevel(player: Player, styleIdx: number): number
	local p = PlayerDataService.GetProfile(player)
	return p.MarbleLevels[tostring(math.floor(styleIdx))] or 1
end

function PlayerDataService.UpgradeMarble(player: Player, styleIdx: number): (boolean, string, number)
	local idx = math.floor(styleIdx)
	local p = PlayerDataService.GetProfile(player)
	local k = tostring(idx)
	if not p.OwnedMarbles[k] then
		return false, "ยังไม่มีลูกแก้วนี้", 1
	end
	local curLv = p.MarbleLevels[k] or 1
	if curLv >= GachaConfig.MaxLevel then
		return false, "อัปเกรดสูงสุดแล้ว (Lv.3)", curLv
	end
	local nextLv = curLv + 1
	local cost = GachaConfig.GetUpgradeCost(nextLv)
	if not cost then
		return false, "ไม่พบราคาอัปเกรด", curLv
	end
	if p.Coins < cost then
		return false, string.format("เหรียญไม่พอ (ต้องใช้ %d เหรียญ)", cost), curLv
	end
	p.Coins -= cost
	p.MarbleLevels[k] = nextLv
	PlayerDataService.MarkDirty(player)
	return true, string.format("อัปเกรดเป็น Lv.%d สำเร็จ!", nextLv), nextLv
end

function PlayerDataService.RecordWin(player: Player)
	local p = PlayerDataService.GetProfile(player)
	p.Wins += 1
	PlayerDataService.MarkDirty(player)
	LeaderboardService.ReportStats(player, p.Wins, p.Kills)
end

function PlayerDataService.RecordKill(player: Player)
	local p = PlayerDataService.GetProfile(player)
	p.Kills += 1
	PlayerDataService.MarkDirty(player)
	LeaderboardService.ReportStats(player, p.Wins, p.Kills)
end

local function ensureDailyQuestDate(p: Profile): boolean
	local today = GachaConfig.GetUtcDateString()
	if p.DailyQuestDate ~= today then
		p.DailyQuestDate = today
		p.DailyProgress = {}
		p.DailyClaimed = {}
		return true
	end
	p.DailyProgress = p.DailyProgress or {}
	p.DailyClaimed = p.DailyClaimed or {}
	return false
end

function PlayerDataService.IncrementQuest(player: Player, questId: string, amount: number?)
	if not player or not player.Parent then return end
	local q = GachaConfig.GetDailyQuest(questId)
	if not q then return end
	local p = PlayerDataService.GetProfile(player)
	ensureDailyQuestDate(p)
	local cur = p.DailyProgress[questId] or 0
	if cur >= q.target then return end
	local delta = math.max(1, math.floor(tonumber(amount) or 1))
	p.DailyProgress[questId] = math.min(q.target, cur + delta)
	PlayerDataService.MarkDirty(player)
end

function PlayerDataService.ClaimDailyQuest(player: Player, questId: string): (boolean, string, number)
	local q = GachaConfig.GetDailyQuest(questId)
	if not q then
		return false, "ไม่พบภารกิจนี้", 0
	end
	local p = PlayerDataService.GetProfile(player)
	if ensureDailyQuestDate(p) then
		PlayerDataService.MarkDirty(player)
		return false, "ภารกิจรีเซ็ตวันใหม่แล้ว", 0
	end
	if p.DailyClaimed[questId] then
		return false, "รับรางวัลภารกิจนี้ไปแล้ว", 0
	end
	local cur = p.DailyProgress[questId] or 0
	if cur < q.target then
		return false, string.format("ยังไม่ครบเงื่อนไข (%d/%d)", cur, q.target), 0
	end
	p.DailyClaimed[questId] = true
	p.Coins += q.rewardCoins
	PlayerDataService.MarkDirty(player)
	return true, string.format("รับรางวัล %s สำเร็จ! +%d เหรียญ", q.title, q.rewardCoins), q.rewardCoins
end

function PlayerDataService.TryRedeemCode(player: Player, rawCode: string): (boolean, string, number)
	local code = string.upper((string.gsub(rawCode, "^%s*(.-)%s*$", "%1")))
	if code == "" then
		return false, "กรุณาใส่โค้ด", 0
	end
	local cfg = GachaConfig.Codes[code]
	if not cfg then
		return false, "ไม่พบโค้ดนี้", 0
	end
	local p = PlayerDataService.GetProfile(player)
	if p.RedeemedCodes[code] then
		return false, "ใช้โค้ดนี้ไปแล้ว", 0
	end
	p.RedeemedCodes[code] = true
	local bonusCoins = cfg.coins or 0
	if bonusCoins > 0 then
		p.Coins += bonusCoins
	end
	if cfg.unlockAll then
		for _, entry in GachaConfig.MarblePool do
			local sk = tostring(entry.styleIdx)
			p.OwnedMarbles[sk] = true
			if not p.MarbleLevels[sk] then
				p.MarbleLevels[sk] = 1
			end
		end
	end
	PlayerDataService.MarkDirty(player)
	if cfg.unlockAll then
		if bonusCoins > 0 then
			return true, string.format("แลกโค้ด %s สำเร็จ! ปลดล็อกลูกแก้วครบ %d อัน +%d เหรียญ", code, #GachaConfig.MarblePool, bonusCoins), bonusCoins
		end
		return true, string.format("แลกโค้ด %s สำเร็จ! ปลดล็อกลูกแก้วครบ %d อันแล้ว", code, #GachaConfig.MarblePool), 0
	end
	return true, string.format("แลกโค้ด %s สำเร็จ! +%d เหรียญ", code, bonusCoins), bonusCoins
end

function PlayerDataService.GetSnapshot(player: Player)
	local p = PlayerDataService.GetProfile(player)
	-- Use string keys so Roblox RemoteEvent serialization never truncates sparse numeric indices (e.g. [1]=true, [7]=true)
	local ownedList: { [string]: boolean } = {}
	local levelsCopy: { [string]: number } = {}
	for k, v in p.OwnedMarbles do
		if v then
			local idx = tonumber(k)
			if idx then
				ownedList[tostring(math.floor(idx))] = true
			end
		end
	end
	for k, lv in p.MarbleLevels do
		local idx = tonumber(k)
		if idx then
			levelsCopy[tostring(math.floor(idx))] = lv
		end
	end
	local resetHappened = ensureDailyQuestDate(p)
	if resetHappened then
		PlayerDataService.MarkDirty(player)
	end
	local dProg = {}
	for k, v in p.DailyProgress do
		dProg[k] = v
	end
	local dClaim = {}
	for k, v in p.DailyClaimed do
		if v then dClaim[k] = true end
	end
	local isFallback = (PlayerDataService._useMemoryFallback or not PlayerDataService._store)
	return {
		coins = p.Coins,
		ownedMarbles = ownedList,
		equippedStyle = p.EquippedStyle,
		petMarbles = table.clone(p.PetMarbles or {}),
		marbleLevels = levelsCopy,
		pityEpic = p.PityEpic,
		pityLegend = p.PityLegend,
		wins = p.Wins,
		kills = p.Kills,
		memoryFallback = isFallback,
		saveMode = isFallback and "StudioFallback" or "Cloud",
		lastSavedAt = PlayerDataService._lastSavedAt[player] or 0,
		dailyQuestDate = p.DailyQuestDate,
		dailyProgress = dProg,
		dailyClaimed = dClaim,
	}
end

function PlayerDataService.Init()
	if PlayerDataService._initialized then return end
	PlayerDataService._initialized = true

	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(GachaConfig.DataStoreName)
	end)
	if ok and storeOrErr then
		PlayerDataService._store = storeOrErr
	else
		warn("[PlayerDataService] Using in-memory fallback:", storeOrErr)
		PlayerDataService._useMemoryFallback = true
	end

	for _, plr in Players:GetPlayers() do
		task.spawn(PlayerDataService.Load, plr)
	end
	Players.PlayerAdded:Connect(function(plr)
		PlayerDataService.Load(plr)
	end)
	Players.PlayerRemoving:Connect(function(plr)
		PlayerDataService.Save(plr)
		PlayerDataService._profiles[plr] = nil
		PlayerDataService._dirty[plr] = nil
		PlayerDataService._saving[plr] = nil
		PlayerDataService._loading[plr] = nil
		PlayerDataService._savePending[plr] = nil
		PlayerDataService._lastSavedAt[plr] = nil
	end)

	-- Periodic auto-save for dirty profiles
	task.spawn(function()
		while true do
			task.wait(45)
			for plr, isDirty in PlayerDataService._dirty do
				if isDirty and plr.Parent then
					task.spawn(PlayerDataService.Save, plr)
				end
			end
		end
	end)

	game:BindToClose(function()
		for plr, _ in PlayerDataService._profiles do
			if PlayerDataService._dirty[plr] or PlayerDataService._savePending[plr] or PlayerDataService._saving[plr] then
				task.spawn(PlayerDataService.Save, plr)
			end
		end
		local deadline = os.clock() + 6.0
		while PlayerDataService._inFlightSaves > 0 and os.clock() < deadline do
			task.wait(0.05)
		end
	end)
end

return PlayerDataService
