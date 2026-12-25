--!strict
-- GachaService: Server-authoritative Gacha rolls (x1 / x5), Pity, Duplicate refund, Equip, Upgrade, Codes

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local GachaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GachaConfig"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local AnalyticsTracker = require(script.Parent:WaitForChild("AnalyticsTracker"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GachaAction = Remotes:WaitForChild("GachaAction") :: RemoteEvent

local GachaService = {}
GachaService._initialized = false
GachaService._rng = Random.new()
GachaService._lastActionClock = {} :: { [Player]: number }
GachaService._onEquipCallback = nil :: ((Player, number) -> ())?

local function rollRarity(pityEpic: number, pityLegend: number): string
	if pityLegend + 1 >= GachaConfig.PityLegend then
		return "Legendary"
	end
	if pityEpic + 1 >= GachaConfig.PityEpic then
		-- Guarantee Epic or Legendary
		local eW = GachaConfig.Rarities.Epic.weight
		local lW = GachaConfig.Rarities.Legendary.weight
		local r = GachaService._rng:NextNumber() * (eW + lW)
		return (r <= lW) and "Legendary" or "Epic"
	end

	local total = 0
	for _, rId in GachaConfig.RarityOrder do
		total += GachaConfig.Rarities[rId].weight
	end
	local pick = GachaService._rng:NextNumber() * total
	local acc = 0
	for _, rId in GachaConfig.RarityOrder do
		acc += GachaConfig.Rarities[rId].weight
		if pick <= acc then
			return rId
		end
	end
	return "Common"
end

local function executeSingleRoll(player: Player)
	local p = PlayerDataService.GetProfile(player)
	local rarity = rollRarity(p.PityEpic, p.PityLegend)
	local candidates = GachaConfig.GetPoolByRarity(rarity)
	if #candidates == 0 then
		candidates = GachaConfig.MarblePool
	end
	local chosen = candidates[GachaService._rng:NextInteger(1, #candidates)]

	-- Update Pity counters
	if rarity == "Legendary" then
		p.PityEpic = 0
		p.PityLegend = 0
	elseif rarity == "Epic" then
		p.PityEpic = 0
		p.PityLegend = math.min(GachaConfig.PityLegend, p.PityLegend + 1)
	else
		p.PityEpic = math.min(GachaConfig.PityEpic, p.PityEpic + 1)
		p.PityLegend = math.min(GachaConfig.PityLegend, p.PityLegend + 1)
	end

	local isNew = PlayerDataService.GrantMarble(player, chosen.styleIdx)
	local refund = 0
	if not isNew then
		refund = GachaConfig.DuplicateRefundCoins
		p.Coins += refund
		PlayerDataService.MarkDirty(player)
	end

	local style = ArenaConfig.MarbleStyles[chosen.styleIdx]
	local skillCfg = ArenaConfig.MarbleSkills and ArenaConfig.MarbleSkills[chosen.styleName]
	return {
		styleIdx = chosen.styleIdx,
		styleName = chosen.styleName,
		thName = chosen.thName,
		rarity = rarity,
		isNew = isNew,
		refund = refund,
		skillName = skillCfg and skillCfg.thName or "",
		skillTag = skillCfg and skillCfg.shortTag or "",
		color = style and { style.primary.R, style.primary.G, style.primary.B } or { 1, 1, 1 },
	}
end

function GachaService.PushProfile(player: Player, toast: string?, toastColor: Color3?)
	if not player or not player.Parent then return end
	local payload = {
		profile = PlayerDataService.GetSnapshot(player),
		toast = toast,
		toastColor = toastColor and { toastColor.R, toastColor.G, toastColor.B } or nil,
	}
	GachaAction:FireClient(player, "Profile", payload)
end

function GachaService.OpenGachaOnClient(player: Player)
	if not player or not player.Parent then return end
	GachaAction:FireClient(player, "OpenModal", {
		tab = "Gacha",
		profile = PlayerDataService.GetSnapshot(player),
	})
end

function GachaService.PerformRoll(player: Player, count: number): (boolean, any)
	local n = (count == 5) and 5 or 1
	local cost = (n == 5) and GachaConfig.RollCost5 or GachaConfig.RollCost1
	if not PlayerDataService.SpendCoins(player, cost) then
		return false, string.format("เหรียญไม่พอ! (ต้องใช้ %d เหรียญ)", cost)
	end

	local results = {}
	for _ = 1, n do
		table.insert(results, executeSingleRoll(player))
	end
	return true, results
end

function GachaService.Init(onEquipCallback: ((Player, number) -> ())?)
	if GachaService._initialized then return end
	GachaService._initialized = true
	GachaService._onEquipCallback = onEquipCallback

	Players.PlayerAdded:Connect(function(plr)
		task.delay(0.8, function()
			if plr.Parent then
				GachaService.PushProfile(plr)
			end
		end)
	end)

	Players.PlayerRemoving:Connect(function(plr)
		GachaService._lastActionClock[plr] = nil
	end)

	GachaAction.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		if type(action) ~= "string" then return end

		local now = os.clock()
		local last = GachaService._lastActionClock[player] or 0
		if action ~= "GetProfile" and (now - last) < 0.25 then
			return
		end
		GachaService._lastActionClock[player] = now

		if action == "GetProfile" then
			GachaService.PushProfile(player)
		elseif action == "Roll1" or action == "Roll5" then
			local count = (action == "Roll5") and 5 or 1
			local ok, resOrErr = GachaService.PerformRoll(player, count)
			if not ok then
				GachaAction:FireClient(player, "Error", {
					message = tostring(resOrErr),
					profile = PlayerDataService.GetSnapshot(player),
				})
				return
			end
			AnalyticsTracker.LogStep(player, 5, "FirstGachaRoll")
			PlayerDataService.SaveNow(player)
			GachaAction:FireClient(player, "RollResult", {
				count = count,
				results = resOrErr,
				profile = PlayerDataService.GetSnapshot(player),
			})
		elseif action == "Equip" then
			if type(arg) ~= "number" or arg ~= arg then return end
			local styleIdx = math.floor(arg)
			if styleIdx < 1 or styleIdx > #ArenaConfig.MarbleStyles then return end
			if not PlayerDataService.SetEquippedStyle(player, styleIdx) then
				GachaService.PushProfile(player, "🔒 ยังไม่มีลูกแก้วนี้! ไปสุ่มที่ตู้กาชาก่อน", Color3.fromRGB(255, 130, 110))
				return
			end
			if GachaService._onEquipCallback then
				GachaService._onEquipCallback(player, styleIdx)
			end
			PlayerDataService.SaveNow(player)
			local meta = GachaConfig.GetMarbleMeta(styleIdx)
			GachaService.PushProfile(player, "✓ สวมใส่ " .. meta.thName .. " แล้ว!", Color3.fromRGB(130, 248, 168))
		elseif action == "TogglePet" then
			if type(arg) ~= "number" or arg ~= arg then return end
			local styleIdx = math.floor(arg)
			local ok, msg = PlayerDataService.TogglePetMarble(player, styleIdx)
			if ok then
				PlayerDataService.SaveNow(player)
			end
			GachaService.PushProfile(
				player,
				msg,
				ok and Color3.fromRGB(112, 232, 255) or Color3.fromRGB(255, 130, 110)
			)
		elseif action == "Upgrade" then
			if type(arg) ~= "number" or arg ~= arg then return end
			local styleIdx = math.floor(arg)
			local ok, msg = PlayerDataService.UpgradeMarble(player, styleIdx)
			if ok then
				PlayerDataService.SaveNow(player)
			end
			GachaService.PushProfile(
				player,
				msg,
				ok and Color3.fromRGB(255, 224, 96) or Color3.fromRGB(255, 130, 110)
			)
		elseif action == "ClaimQuest" then
			if type(arg) ~= "string" or #arg > 32 then return end
			local ok, msg = PlayerDataService.ClaimDailyQuest(player, arg)
			if ok then
				PlayerDataService.SaveNow(player)
			end
			GachaService.PushProfile(
				player,
				msg,
				ok and Color3.fromRGB(130, 248, 168) or Color3.fromRGB(255, 130, 110)
			)
		elseif action == "RedeemCode" then
			if type(arg) ~= "string" then return end
			if #arg > 40 then return end
			local ok, msg = PlayerDataService.TryRedeemCode(player, arg)
			if ok then
				PlayerDataService.SaveNow(player)
			end
			GachaService.PushProfile(
				player,
				msg,
				ok and Color3.fromRGB(130, 248, 168) or Color3.fromRGB(255, 130, 110)
			)
		end
	end)
end

return GachaService
