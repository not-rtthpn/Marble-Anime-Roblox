local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local GachaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GachaConfig"))
local MapRegistry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapRegistry"))
local ArenaGridManager = require(script.Parent:WaitForChild("ArenaGridManager"))
local MapManager = require(script.Parent:WaitForChild("MapManager"))
local MarblePhysicsService = require(script.Parent:WaitForChild("MarblePhysicsService"))
local TempleDogService = require(script.Parent:WaitForChild("TempleDogService"))
local PortalService = require(script.Parent:WaitForChild("PortalService"))
local SchoolBallService = require(script.Parent:WaitForChild("SchoolBallService"))
local LobbyTowerService = require(script.Parent:WaitForChild("LobbyTowerService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local AnalyticsTracker = require(script.Parent:WaitForChild("AnalyticsTracker"))
local GachaService = require(script.Parent:WaitForChild("GachaService"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFlick = Remotes:WaitForChild("RequestFlick")
local UpdateAimPose = Remotes:WaitForChild("UpdateAimPose")
local GameStateUpdate = Remotes:WaitForChild("GameStateUpdate")
local MarbleSFX = Remotes:WaitForChild("MarbleSFX")
local MarbleVFX = Remotes:WaitForChild("MarbleVFX")
local VoteMap = Remotes:WaitForChild("VoteMap")
local RequestStudioSolo = Remotes:WaitForChild("RequestStudioSolo")
local RequestParry = Remotes:WaitForChild("RequestParry")
local RequestFeint = Remotes:WaitForChild("RequestFeint")
local ActivateSkill = Remotes:WaitForChild("ActivateSkill")

local RoundManager = {}
RoundManager._running = false
RoundManager._readyPlayers = {}
RoundManager._winsByKey = {}
RoundManager._introDuration = ArenaConfig.IntroDurationFirst or 3.8
RoundManager._rotationOffset = 0
RoundManager._roundNumber = 0
RoundManager._phase = "Lobby"
RoundManager._participants = {}
RoundManager._participantsByKey = {}
RoundManager._turnIndex = 1
RoundManager._activeParticipant = nil
RoundManager._timeLeft = 0
RoundManager._pendingFlick = nil
RoundManager._lagSubmitted = {}
RoundManager._lagSinkOrder = {}
RoundManager._lagSinkSeen = {}
RoundManager._extraTurn = false
RoundManager._chronoExtraTurn = false
RoundManager._wasHunterAtTurnStart = false
RoundManager._hunterHitThisTurn = false
RoundManager._sankInHoleThisTurn = false
RoundManager._hitVictimsThisTurn = {}
RoundManager._winnerName = nil
RoundManager._lastMessage = ""
RoundManager._rng = Random.new()
RoundManager._mapVotes = {} -- [userIdStr] = mapId
RoundManager._studioSoloEnabled = false
RoundManager._parryActiveUntil = {} -- [key] = os.clock() end
RoundManager._parryCooldownTurns = {} -- [key] = integer turns remaining (2 ตาครั้ง)
RoundManager._parrySeq = {} -- [key] = int token
RoundManager._feintCooldownUntil = {} -- [key] = os.clock() end
RoundManager._preferredStyleByKey = {} -- [key] = styleIdx (1..5)
RoundManager._usedSkillThisTurn = false
RoundManager._pendingQueueMatch = nil -- { station = any, players = { Player }, teamMap = { [string]: number }? }
RoundManager._activeTeamMode = false

local function getSkillConfigForStyle(style: any)
	local sName = (type(style) == "table" and style.name) or "CatsEye_Ruby"
	local skills = ArenaConfig.MarbleSkills or {}
	return skills[sName] or skills.CatsEye_Ruby
end

local function syncMarbleSkillAttrs(p: any)
	local m = p and p.marble
	if m and m.Parent then
		m:SetAttribute("ArmedSkill", p.armedSkill or "")
		m:SetAttribute("CurveSign", p.curveSign or 1)
		m:SetAttribute("ShieldActive", p.shieldActive == true)
		m:SetAttribute("IsHunter", p.isHunter == true)
	end
end

local function isFiniteNumber(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function getSpawnPart(slotIdx: number): BasePart
	local map = MapManager.GetActiveMap()
	assert(map, "ActiveMap must be loaded")
	local spawns = map:WaitForChild("Player_Spawns")
	local maxSlots = ArenaConfig.MaxPlayersPerMatch or 6
	local idx = ((slotIdx - 1) % maxSlots) + 1
	local found = spawns:FindFirstChild("Spawn_P" .. idx)
	if found and found:IsA("BasePart") then
		return found
	end
	return spawns:WaitForChild("Spawn_P1")
end

local function getInwardMarblePos(slotIdx: number): Vector3
	local sp = getSpawnPart(slotIdx)
	local pos = sp.Position
	local toCenter = Vector3.new(-pos.X, 0, -pos.Z)
	if toCenter.Magnitude > 0.01 then
		toCenter = toCenter.Unit
	else
		toCenter = Vector3.new(0, 0, -1)
	end
	local p = pos + toCenter * 2.0
	return Vector3.new(p.X, 0.5, p.Z)
end

local function getAliveParticipants()
	local alive = {}
	for _, p in RoundManager._participants do
		if not p.eliminated and not p.left then
			table.insert(alive, p)
		end
	end
	return alive
end

local function peekNextParticipant()
	local count = #RoundManager._participants
	if count <= 1 then return nil end
	local startIdx = math.max(1, RoundManager._turnIndex)
	for step = 1, count - 1 do
		local idx = ((startIdx + step - 1) % count) + 1
		local cand = RoundManager._participants[idx]
		if cand and not cand.eliminated and not cand.left then
			return cand
		end
	end
	return nil
end

local function buildStateSnapshot()
	local nowClock = os.clock()
	local board = {}
	for idx, p in RoundManager._participants do
		local pCdTurns = RoundManager._parryCooldownTurns[p.key] or 0
		local pActLeft = math.max(0, (RoundManager._parryActiveUntil[p.key] or 0) - nowClock)
		table.insert(board, {
			key = p.key,
			userId = p.userId,
			name = p.name,
			teamId = p.teamId or 0,
			score = p.score,
			wins = RoundManager._winsByKey[p.key] or 0,
			hearts = p.hearts or (ArenaConfig.MaxHearts or 3),
			maxHearts = p.maxHearts or (ArenaConfig.MaxHearts or 3),
			isHunter = p.isHunter,
			eliminated = p.eliminated or p.left,
			isBot = p.isBot,
			turnOrder = idx,
			color = { p.color.R, p.color.G, p.color.B },
			secondaryColor = p.style and p.style.secondary and { p.style.secondary.R, p.style.secondary.G, p.style.secondary.B } or { 1, 1, 1 },
			styleName = (p.style and p.style.name) or "CatsEye_Ruby",
			styleIdx = p.styleIdx or 1,
			marbleLevel = p.marbleLevel or 1,
			skillId = p.skillId or "CrimsonDrive",
			skillCooldown = p.skillCooldown or 0,
			armedSkill = p.armedSkill or "",
			curveSign = p.curveSign or 1,
			shieldActive = (p.shieldActive == true),
			parryCooldownTurns = pCdTurns,
			parryActive = pActLeft > 0,
		})
	end

	local prefCopy = {}
	for k, v in RoundManager._preferredStyleByKey do
		prefCopy[k] = v
	end

	local lagSubmittedCopy = {}
	for k, v in RoundManager._lagSubmitted do
		lagSubmittedCopy[k] = v
	end

	local voteCounts = {}
	for _, info in MapRegistry.GetAll() do
		voteCounts[info.id] = 0
	end
	local votesByKey = {}
	for k, mapId in RoundManager._mapVotes do
		votesByKey[k] = mapId
		if voteCounts[mapId] ~= nil then
			voteCounts[mapId] += 1
		end
	end

	local parryCdTurnsMap = {}
	local parryActLeft = {}
	local feintCdLeft = {}
	for _, p in RoundManager._participants do
		local k = p.key
		local cdTurns = RoundManager._parryCooldownTurns[k] or 0
		if cdTurns > 0 then parryCdTurnsMap[k] = cdTurns end
		local act = (RoundManager._parryActiveUntil[k] or 0) - nowClock
		if act > 0 then parryActLeft[k] = act end
		local fcd = (RoundManager._feintCooldownUntil[k] or 0) - nowClock
		if fcd > 0 then feintCdLeft[k] = fcd end
	end

	local winsByPlayer = {}
	for _, plr in Players:GetPlayers() do
		local k = tostring(plr.UserId)
		local prof = PlayerDataService._profiles[plr]
		local savedW = (prof and prof.Wins) or 0
		local w = math.max(RoundManager._winsByKey[k] or 0, savedW)
		if w > 0 then
			table.insert(winsByPlayer, { key = k, name = plr.DisplayName, wins = w })
		end
	end

	local mapInfo = MapManager.GetActiveMapInfo()
	local active = RoundManager._activeParticipant
	local nextP = peekNextParticipant()
	return {
		round = RoundManager._roundNumber,
		phase = RoundManager._phase,
		timeLeft = math.max(0, RoundManager._timeLeft),
		turnUserId = active and active.userId or 0,
		turnKey = active and active.key or "",
		turnName = active and active.name or "",
		turnIsHunter = active and active.isHunter or false,
		nextTurnKey = nextP and nextP.key or "",
		nextTurnName = nextP and nextP.name or "",
		nextTurnUserId = nextP and nextP.userId or 0,
		winnerName = RoundManager._winnerName or "",
		message = RoundManager._lastMessage,
		mapId = mapInfo and mapInfo.id or MapRegistry.GetDefaultId(),
		mapName = mapInfo and mapInfo.name or (ArenaConfig.MapName or "ลานดินวัดไทย"),
		mapOptions = MapRegistry.GetClientList(),
		mapVoteCounts = voteCounts,
		mapVotesByKey = votesByKey,
		parryCooldownTurns = parryCdTurnsMap,
		parryCooldownLeft = parryCdTurnsMap,
		parryActiveLeft = parryActLeft,
		feintCooldownLeft = feintCdLeft,
		preferredStyles = prefCopy,
		winsByPlayer = winsByPlayer,
		minPlayers = ArenaConfig.MinPlayersToStart or 2,
		maxPlayers = ArenaConfig.MaxPlayersPerMatch or 6,
		readyCount = 0,
		introDuration = RoundManager._introDuration,
		holeCenter = ArenaGridManager.GetHoleCenter(),
		lagSubmitted = lagSubmittedCopy,
		scoreboard = board,
	}
end

local function broadcastState()
	local snap = buildStateSnapshot()
	LobbyTowerService.UpdateBoard(snap)
	GameStateUpdate:FireAllClients(snap)
end

local function setReplicationFocus(player: Player?, target: BasePart?)
	if not player or not player.Parent then return end
	pcall(function()
		if target and target.Parent then
			player.ReplicationFocus = target
		else
			local activeMap = MapManager.GetActiveMap()
			local hole = activeMap
				and activeMap:FindFirstChild("Arena_Grid")
				and activeMap.Arena_Grid:FindFirstChild("Active_HoleTile")
				and activeMap.Arena_Grid.Active_HoleTile:FindFirstChild("Hole_Zone")
			if hole then
				player.ReplicationFocus = hole
			end
		end
	end)
end

local function isActiveRoundParticipant(player: Player): boolean
	local ph = RoundManager._phase
	if ph == "Lobby" or ph == "MapVote" or ph == "RoundEnd" then
		return false
	end
	local p = RoundManager._participantsByKey[tostring(player.UserId)]
	return (p ~= nil and not p.isBot and not p.eliminated and not p.left)
end

local function markPlayerReady(player: Player)
	if not player or not player.Parent then return end
	RoundManager._readyPlayers[player] = true
	if not isActiveRoundParticipant(player) then
		LobbyTowerService.SpawnInLobby(player)
	else
		setReplicationFocus(player, nil)
	end
	if RoundManager._phase == "Lobby" then
		broadcastState()
	else
		local snap = buildStateSnapshot()
		LobbyTowerService.UpdateBoard(snap)
		GameStateUpdate:FireClient(player, snap)
	end
end

local function watchPlayerPresence(player: Player)
	local ok, presence = pcall(function()
		return player.Presence
	end)
	if not ok then
		markPlayerReady(player)
		return
	end
	if presence == Enum.PlayerPresence.Connected then
		markPlayerReady(player)
		return
	end

	local conn
	local function onChanged()
		local pOk, cur = pcall(function()
			return player.Presence
		end)
		if (not pOk) or cur == Enum.PlayerPresence.Connected then
			if conn then conn:Disconnect() end
			markPlayerReady(player)
		end
	end
	local sigOk, sig = pcall(function()
		return player:GetPropertyChangedSignal("Presence")
	end)
	if sigOk and sig then
		conn = sig:Connect(onChanged)
	else
		markPlayerReady(player)
	end

	task.delay(2.0, function()
		if player.Parent and not RoundManager._readyPlayers[player] then
			if conn then conn:Disconnect() end
			markPlayerReady(player)
		end
	end)
end

local function getReadyPlayerList(): { Player }
	local list = {}
	for _, plr in Players:GetPlayers() do
		if RoundManager._readyPlayers[plr] then
			table.insert(list, plr)
		end
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

local function setupParticipants(queueMatch: any?)
	RoundManager._participants = {}
	RoundManager._participantsByKey = {}

	local station = queueMatch and queueMatch.station or nil
	local teamMap = queueMatch and queueMatch.teamMap or nil
	RoundManager._activeTeamMode = (station ~= nil and station.teamMode == true)

	local humans: { Player }
	if queueMatch and type(queueMatch.players) == "table" and #queueMatch.players > 0 then
		humans = {}
		for _, plr in queueMatch.players do
			if plr and plr.Parent then
				table.insert(humans, plr)
			end
		end
	else
		humans = getReadyPlayerList()
	end
	local maxPerMatch = (station and station.maxPlayers) or (ArenaConfig.MaxPlayersPerMatch or 6)
	local numHumans = #humans
	local takeCount = math.min(numHumans, maxPerMatch)

	local chosenHumans: { [Player]: boolean } = {}
	local usedBotStyles = {}
	for i = 1, takeCount do
		local idx = ((RoundManager._rotationOffset + i - 1) % numHumans) + 1
		local plr = humans[idx]
		chosenHumans[plr] = true
		LobbyTowerService.DespawnFromLobby(plr)
		local key = tostring(plr.UserId)
		local styleIdx = PlayerDataService.GetEquippedStyle(plr)
		RoundManager._preferredStyleByKey[key] = styleIdx
		usedBotStyles[styleIdx] = true
		local style = ArenaConfig.MarbleStyles[styleIdx] or ArenaConfig.MarbleStyles[1]
		local skillCfg = getSkillConfigForStyle(style)
		local marbleLevel = PlayerDataService.GetMarbleLevel(plr, styleIdx)
		local teamId = (RoundManager._activeTeamMode and teamMap and teamMap[key]) or (RoundManager._activeTeamMode and ((i % 2 == 1) and 1 or 2) or 0)
		local dispName = (teamId > 0) and string.format("[ทีม %d] %s", teamId, plr.DisplayName) or plr.DisplayName
		local p = {
			key = key,
			userId = plr.UserId,
			player = plr,
			name = dispName,
			teamId = teamId,
			isBot = false,
			slotIdx = i,
			styleIdx = styleIdx,
			style = style,
			color = style.primary,
			marbleLevel = marbleLevel,
			skillId = skillCfg and skillCfg.id or "CrimsonDrive",
			skillCooldown = 0,
			armedSkill = "",
			curveSign = 1,
			shieldActive = false,
			score = 0,
			hearts = ArenaConfig.MaxHearts or 3,
			maxHearts = ArenaConfig.MaxHearts or 3,
			isHunter = false,
			eliminated = false,
			left = false,
		}
		table.insert(RoundManager._participants, p)
		RoundManager._participantsByKey[key] = p
		-- Grant participation coin bonus
		PlayerDataService.AddCoins(plr, GachaConfig.Rewards.Join)
		AnalyticsTracker.LogStep(plr, 2, "EnterFirstMatch")
		GachaService.PushProfile(plr, string.format("+%d เหรียญ • เข้าร่วมรอบ!", GachaConfig.Rewards.Join), Color3.fromRGB(255, 224, 96))
	end

	for _, plr in getReadyPlayerList() do
		if not chosenHumans[plr] then
			LobbyTowerService.SpawnInLobby(plr)
		end
	end

	if numHumans > maxPerMatch then
		RoundManager._rotationOffset = (RoundManager._rotationOffset + 1) % numHumans
	else
		RoundManager._rotationOffset = 0
	end

	if #RoundManager._participants == 1 and RoundManager._studioSoloEnabled then
		RoundManager._studioSoloEnabled = false
		local botCount = 2
		if station and station.maxPlayers == 2 then
			botCount = 1
		elseif RoundManager._activeTeamMode then
			botCount = 3
		end
		local humanTeam = RoundManager._participants[1].teamId or 1
		local otherTeam = (humanTeam == 1) and 2 or 1
		local botStyleCursor = 1
		for b = 1, botCount do
			local slot = b + 1
			local key = "BOT_" .. b
			while usedBotStyles[botStyleCursor] and botStyleCursor < 5 do
				botStyleCursor += 1
			end
			usedBotStyles[botStyleCursor] = true
			local style = ArenaConfig.MarbleStyles[botStyleCursor]
			botStyleCursor = (botStyleCursor % 5) + 1
			local skillCfg = getSkillConfigForStyle(style)
			local bTeam = 0
			if RoundManager._activeTeamMode then
				bTeam = (b == 1) and humanTeam or otherTeam
			end
			local bName = (bTeam > 0) and string.format("[ทีม %d] บอท %d", bTeam, b) or ("บอท " .. b)
			local bot = {
				key = key,
				userId = -b,
				player = nil,
				name = bName,
				teamId = bTeam,
				isBot = true,
				slotIdx = slot,
				style = style,
				color = style.primary,
				skillId = skillCfg and skillCfg.id or "TidalCurve",
				skillCooldown = 0,
				armedSkill = "",
				curveSign = (b % 2 == 0) and -1 or 1,
				shieldActive = false,
				score = 0,
				hearts = ArenaConfig.MaxHearts or 3,
				maxHearts = ArenaConfig.MaxHearts or 3,
				isHunter = false,
				eliminated = false,
				left = false,
			}
			table.insert(RoundManager._participants, bot)
			RoundManager._participantsByKey[key] = bot
		end
	end

	for _, p in RoundManager._participants do
		local marblePos = getInwardMarblePos(p.slotIdx)
		local marble = MarblePhysicsService.SpawnMarble("Marble_" .. p.key, marblePos, p.style, p.key)
		p.marble = marble
		syncMarbleSkillAttrs(p)
		if p.player then
			setReplicationFocus(p.player, marble)
		end
	end
end

local function clampToArena(pos: Vector3): Vector3
	return Vector3.new(
		math.clamp(pos.X, -28, 28),
		pos.Y,
		math.clamp(pos.Z, -28, 28)
	)
end

local function popMarbleOutOfHole(marble: BasePart, angle: number, radius: number)
	if not marble or not marble.Parent or marble.Anchored then return end
	local holeCenter = ArenaGridManager.GetHoleCenter()
	local target = clampToArena(holeCenter + Vector3.new(math.cos(angle) * radius, 0.5, math.sin(angle) * radius))
	marble.AssemblyLinearVelocity = Vector3.zero
	marble.AssemblyAngularVelocity = Vector3.zero
	marble.CFrame = CFrame.new(target)
	MarblePhysicsService.ResetMarbleScoreState(marble)
end

local function enforceAntiCamp()
	local holeCenter = ArenaGridManager.GetHoleCenter()
	local guardR = ArenaConfig.HoleGuardRadius or 3.5
	local pushIdx = 0
	for _, p in RoundManager._participants do
		if p.isHunter and not p.eliminated and not p.left and p.marble and p.marble.Parent then
			local m = p.marble
			local delta = Vector3.new(m.Position.X - holeCenter.X, 0, m.Position.Z - holeCenter.Z)
			local dist = delta.Magnitude
			if dist < guardR then
				local dir
				if dist > 0.05 then
					dir = delta.Unit
				else
					local ang = pushIdx * (math.pi / 2.5)
					dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
					pushIdx += 1
				end
				local target = clampToArena(holeCenter + dir * 3.8 + Vector3.new(0, 0.5, 0))
				m.AssemblyLinearVelocity = Vector3.zero
				m.AssemblyAngularVelocity = Vector3.zero
				m.CFrame = CFrame.new(target.X, 0.5, target.Z)
				MarblePhysicsService.ResetMarbleScoreState(m)
			end
		end
	end
end

local function handleMarbleScored(marble: BasePart): boolean
	local ownerKey = tostring(marble:GetAttribute("OwnerKey") or "")
	local owner = RoundManager._participantsByKey[ownerKey]
	if not owner or owner.eliminated or owner.left then return false end

	if RoundManager._phase == "LagPhase" or RoundManager._phase == "WaitLagStop" then
		if RoundManager._lagSinkSeen[ownerKey] then return false end
		RoundManager._lagSinkSeen[ownerKey] = true
		table.insert(RoundManager._lagSinkOrder, ownerKey)
		local orderIdx = #RoundManager._lagSinkOrder
		MarbleSFX:FireAllClients("Hole", marble.Position)
		if orderIdx == 1 then
			RoundManager._lastMessage = owner.name .. " โยนลงหลุมก่อน! (ได้เริ่มดีด #1)"
		else
			RoundManager._lastMessage = owner.name .. " ลงหลุมตามลำดับ #" .. orderIdx
		end
		broadcastState()

		local popAngle = (orderIdx - 1) * (math.pi / 2.5)
		task.delay(0.35, function()
			if marble and marble.Parent and RoundManager._phase ~= "RoundEnd" then
				popMarbleOutOfHole(marble, popAngle, 3.2)
			end
		end)
		return true
	end

	if RoundManager._phase ~= "WaitMarblesStop" then return false end
	local active = RoundManager._activeParticipant
	if not active or active.eliminated or active.left then return false end
	if ownerKey ~= active.key then
		task.delay(0.35, function()
			if marble and marble.Parent and RoundManager._phase ~= "RoundEnd" then
				popMarbleOutOfHole(marble, RoundManager._rng:NextNumber() * math.pi * 2, 3.6)
			end
		end)
		return true
	end

	MarbleSFX:FireAllClients("Hole", marble.Position)
	RoundManager._sankInHoleThisTurn = true

	if not active.isHunter then
		active.isHunter = true
		active.score += 1
		syncMarbleSkillAttrs(active)
		RoundManager._extraTurn = true
		RoundManager._lastMessage = active.name .. " ลงหลุม! เป็นอี (+1 แต้ม, ดีดต่อ)"
		if active.player and not active.isBot then
			PlayerDataService.AddCoins(active.player, GachaConfig.Rewards.HunterHole)
			GachaService.PushProfile(active.player, string.format("+%d เหรียญ • ลงหลุมเป็นอี!", GachaConfig.Rewards.HunterHole), Color3.fromRGB(255, 210, 88))
		end
		broadcastState()
	else
		RoundManager._extraTurn = true
		RoundManager._lastMessage = active.name .. " ลงหลุมซ้ำ! ต่อสถานะอี (ดีดต่อ)"
		broadcastState()
	end

	task.delay(0.4, function()
		if marble and marble.Parent and RoundManager._phase ~= "RoundEnd" then
			popMarbleOutOfHole(marble, RoundManager._rng:NextNumber() * math.pi * 2, 3.6)
		end
	end)
	return true
end

local function triggerSolarNovaBlast(active: any, origin: Vector3)
	if not active then return end
	local pMult = GachaConfig.GetPowerMultiplier(active.marbleLevel)
	local radius = 12.0 * pMult
	local blasted = 0
	for _, cand in RoundManager._participants do
		if cand ~= active and not cand.eliminated and not cand.left and cand.marble and cand.marble.Parent and not cand.marble.Anchored then
			local isTeammate = RoundManager._activeTeamMode and (active.teamId or 0) > 0 and active.teamId == cand.teamId
			if not isTeammate then
				local delta = Vector3.new(cand.marble.Position.X - origin.X, 0, cand.marble.Position.Z - origin.Z)
				local dist = delta.Magnitude
				if dist > 0.1 and dist <= radius then
					local dir = delta.Unit
					local push = math.clamp((1 - dist / (radius * 1.15)) * 48 * pMult, 20, 52)
					cand.marble.AssemblyLinearVelocity = Vector3.new(dir.X * push, 4.5, dir.Z * push)
					blasted += 1
				end
			end
		end
	end
	RoundManager._lastMessage = string.format("%s ระเบิดสุริยะ! (Solar Nova • ผลัก %d ลูก)", active.name, blasted)
	MarbleSFX:FireAllClients("Shatter", origin)
	MarbleVFX:FireAllClients("Skill", origin, { skillId = "SolarNova", action = "Blast" })
end

local function triggerCrescentWaveSlash(active: any, origin: Vector3, dirVec: Vector3)
	if not active then return end
	local pMult = GachaConfig.GetPowerMultiplier(active.marbleLevel)
	local flat = Vector3.new(dirVec.X, 0, dirVec.Z)
	local fwd = (flat.Magnitude > 0.05) and flat.Unit or Vector3.new(0, 0, -1)
	local right = fwd:Cross(Vector3.new(0, 1, 0)).Unit
	local hitCount = 0
	for _, cand in RoundManager._participants do
		if cand ~= active and not cand.eliminated and not cand.left and cand.marble and cand.marble.Parent and not cand.marble.Anchored then
			local isTeammate = RoundManager._activeTeamMode and (active.teamId or 0) > 0 and active.teamId == cand.teamId
			if not isTeammate then
				local rel = Vector3.new(cand.marble.Position.X - origin.X, 0, cand.marble.Position.Z - origin.Z)
				local along = rel:Dot(fwd)
				local lateral = math.abs(rel:Dot(right))
				if along >= -1.0 and along <= 12.5 and lateral <= 3.6 then
					local push = 38 * pMult
					cand.marble.AssemblyLinearVelocity = Vector3.new(fwd.X * push, 4.0, fwd.Z * push)
					hitCount += 1
				end
			end
		end
	end
	RoundManager._lastMessage = string.format("%s คลื่นดาบจันทรา! (โดน %d ลูก)", active.name, hitCount)
	MarbleSFX:FireAllClients("Clink", origin, 60)
	MarbleVFX:FireAllClients("Skill", origin, {
		skillId = "CrescentWave",
		action = "Slash",
		dir = { fwd.X, 0, fwd.Z },
	})
end

local function handleMarbleHit(m1: BasePart, m2: BasePart)
	if RoundManager._phase ~= "WaitMarblesStop" then return end
	if m1:GetAttribute("IsShadowClone") == true or m2:GetAttribute("IsShadowClone") == true then return end
	local active = RoundManager._activeParticipant
	if not active or active.eliminated or active.left then return end

	local k1 = tostring(m1:GetAttribute("OwnerKey") or "")
	local k2 = tostring(m2:GetAttribute("OwnerKey") or "")
	local victimKey
	local victimMarble
	if k1 == active.key and k2 ~= active.key then
		victimKey = k2
		victimMarble = m2
	elseif k2 == active.key and k1 ~= active.key then
		victimKey = k1
		victimMarble = m1
	else
		return
	end

	local victim = RoundManager._participantsByKey[victimKey]
	if not victim or victim.eliminated or victim.left then return end
	if RoundManager._hitVictimsThisTurn[victimKey] then return end
	RoundManager._hitVictimsThisTurn[victimKey] = true

	-- 2v2 Team Friendly-Fire Protection: teammates bounce harmlessly without losing hearts!
	if RoundManager._activeTeamMode and (active.teamId or 0) > 0 and active.teamId == victim.teamId then
		MarbleSFX:FireAllClients("Clink", victimMarble.Position, 35)
		return
	end

	local victimPos = victimMarble.Position
	local attackerMarble = (victimMarble == m1) and m2 or m1
	local isCrimsonHit = MarblePhysicsService.HasCrimsonBoost(attackerMarble)
	local isThunderHit = MarblePhysicsService.HasThunderBoost(attackerMarble)
	if isCrimsonHit then
		MarbleVFX:FireAllClients("Skill", victimPos, { skillId = "CrimsonDrive", action = "Impact" })
	end
	if isThunderHit then
		MarbleVFX:FireAllClients("Skill", victimPos, { skillId = "ThunderFlash", action = "Impact" })
	end
	if attackerMarble and MarblePhysicsService.ConsumeSolarNova(attackerMarble) then
		triggerSolarNovaBlast(active, attackerMarble.Position)
	end
	if attackerMarble then
		local fireWave, waveDir = MarblePhysicsService.ConsumeCrescentWave(attackerMarble)
		if fireWave then
			triggerCrescentWaveSlash(active, attackerMarble.Position, waveDir)
		end
	end

	local function tryTriggerThunderChain()
		if not isThunderHit or not attackerMarble or not attackerMarble.Parent then return end
		if not MarblePhysicsService.CanThunderChain(attackerMarble) then return end
		local bestPos: Vector3? = nil
		local bestDist = math.huge
		for _, cand in RoundManager._participants do
			if cand ~= active and cand ~= victim and not cand.eliminated and not cand.left and cand.marble and cand.marble.Parent then
				local isTeammate = RoundManager._activeTeamMode and (active.teamId or 0) > 0 and active.teamId == cand.teamId
				if not isTeammate then
					local d = (Vector2.new(cand.marble.Position.X, cand.marble.Position.Z) - Vector2.new(victimPos.X, victimPos.Z)).Magnitude
					if d < bestDist then
						bestDist = d
						bestPos = cand.marble.Position
					end
				end
			end
		end
		local chainTarget = bestPos or ArenaGridManager.GetHoleCenter()
		local fromPos = attackerMarble.Position
		if MarblePhysicsService.TriggerThunderChain(attackerMarble, chainTarget, GachaConfig.GetPowerMultiplier(active.marbleLevel)) then
			MarbleVFX:FireAllClients("Skill", victimPos, {
				skillId = "ThunderFlash",
				action = "Chain",
				fromPos = { fromPos.X, fromPos.Y, fromPos.Z },
				toPos = { chainTarget.X, chainTarget.Y, chainTarget.Z },
			})
		end
	end

	-- Golden Aegis Shield blocks enemy hunter attack or hunter-strip 1 time!
	if victim.shieldActive and (active.isHunter or victim.isHunter) then
		if active.isHunter then
			RoundManager._hunterHitThisTurn = true
		end
		victim.shieldActive = false
		syncMarbleSkillAttrs(victim)
		if attackerMarble and attackerMarble.Parent and victimMarble.Parent and not victimMarble.Anchored then
			local away = Vector3.new(victimPos.X - attackerMarble.Position.X, 0, victimPos.Z - attackerMarble.Position.Z)
			local dir = (away.Magnitude > 0.05) and away.Unit or Vector3.new(1, 0, 0)
			local aegisMult = GachaConfig.GetPowerMultiplier(victim.marbleLevel)
			victimMarble.AssemblyLinearVelocity = Vector3.new(dir.X * 14, 2.0, dir.Z * 14)
			attackerMarble.AssemblyLinearVelocity = Vector3.new(-dir.X * 24 * aegisMult, 3.0, -dir.Z * 24 * aegisMult)
		end
		RoundManager._lastMessage = victim.name .. " เกราะทองคำกันไว้ได้!"
		MarbleSFX:FireAllClients("Clink", victimPos, 55)
		MarbleVFX:FireAllClients("Skill", victimPos, { skillId = "GoldenAegis", action = "Break" })
		broadcastState()
		return
	end

	if active.isHunter then
		RoundManager._hunterHitThisTurn = true
		if victim.isHunter then
			victim.isHunter = false
			syncMarbleSkillAttrs(victim)
			RoundManager._extraTurn = true
			RoundManager._lastMessage = active.name .. " ปลดอีของ " .. victim.name .. "! (ดีดต่อ)"
			MarbleSFX:FireAllClients("Clink", victimPos)
			MarbleVFX:FireAllClients("Damage", victimPos, { victim.color.R, victim.color.G, victim.color.B })
			tryTriggerThunderChain()
			broadcastState()
			return
		end

		-- Check if victim has active Parry stance (40% chance to block losing a heart!)
		local parryFailedTag = ""
		local parryUntil = RoundManager._parryActiveUntil[victimKey]
		if parryUntil and os.clock() <= parryUntil then
			RoundManager._parryActiveUntil[victimKey] = nil
			RoundManager._parrySeq[victimKey] = (RoundManager._parrySeq[victimKey] or 0) + 1
			local parryChance = ArenaConfig.ParryChance or 0.40
			if RoundManager._rng:NextNumber() < parryChance then
				-- PARRIED! Negate heart loss & deflect cleanly!
				local attackerMarble = (victimMarble == m1) and m2 or m1
				if attackerMarble and attackerMarble.Parent and victimMarble.Parent and not victimMarble.Anchored then
					local away = Vector3.new(victimPos.X - attackerMarble.Position.X, 0, victimPos.Z - attackerMarble.Position.Z)
					local dir = (away.Magnitude > 0.05) and away.Unit or Vector3.new(1, 0, 0)
					victimMarble.AssemblyLinearVelocity = Vector3.new(dir.X * 18, 2.5, dir.Z * 18)
					attackerMarble.AssemblyLinearVelocity = Vector3.new(-dir.X * 16, 2.0, -dir.Z * 16)
				end
				RoundManager._lastMessage = victim.name .. " ปัดป้องสำเร็จ! (PARRIED!)"
				MarbleSFX:FireAllClients("Clink", victimPos, 48)
				MarbleVFX:FireAllClients("ParryResult", victimPos, { success = true, targetKey = victimKey, name = victim.name })
				broadcastState()
				return
			else
				-- Parry failed -> proceed with heart loss + show FAIL!
				parryFailedTag = " (ปัดป้องพลาด FAIL!)"
				MarbleVFX:FireAllClients("ParryResult", victimPos, { success = false, targetKey = victimKey, name = victim.name })
			end
		end

		local remaining = math.max(0, (victim.hearts or (ArenaConfig.MaxHearts or 3)) - 1)
		victim.hearts = remaining
		if remaining <= 0 then
			victim.eliminated = true
			MarblePhysicsService.RemoveMarble(victimMarble)
			if victim.player then
				local eliminatedPlr = victim.player
				setReplicationFocus(eliminatedPlr, nil)
				task.delay(1.5, function()
					if eliminatedPlr.Parent and not isActiveRoundParticipant(eliminatedPlr) then
						LobbyTowerService.SpawnInLobby(eliminatedPlr)
					end
				end)
			end

			active.score += 2
			RoundManager._extraTurn = true
			RoundManager._lastMessage = active.name .. " ดีด " .. victim.name .. " แตก!" .. parryFailedTag .. " (+2 แต้ม, ดีดต่อ)"
			if active.player and not active.isBot then
				PlayerDataService.RecordKill(active.player)
				PlayerDataService.IncrementQuest(active.player, "hit_3", 1)
				PlayerDataService.AddCoins(active.player, GachaConfig.Rewards.Kill)
				GachaService.PushProfile(active.player, string.format("+%d เหรียญ • ยิงแตก! (Kill)", GachaConfig.Rewards.Kill), Color3.fromRGB(255, 214, 72))
			end
			MarbleSFX:FireAllClients("Shatter", victimPos)
			local st = victim.style or {}
			local pri = st.primary or victim.color
			local sec = st.secondary or Color3.new(1, 1, 1)
			local shl = st.shellColor or Color3.fromRGB(220, 240, 250)
			MarbleVFX:FireAllClients("Shatter", victimPos, {
				{ pri.R, pri.G, pri.B },
				{ sec.R, sec.G, sec.B },
				{ shl.R, shl.G, shl.B },
			})
			tryTriggerThunderChain()
			broadcastState()
		else
			-- Give surviving victim marble a smooth escape roll away from shooter so it can roll into cover!
			local attackerMarble = (victimMarble == m1) and m2 or m1
			if attackerMarble and attackerMarble.Parent and victimMarble.Parent and not victimMarble.Anchored then
				local away = Vector3.new(victimPos.X - attackerMarble.Position.X, 0, victimPos.Z - attackerMarble.Position.Z)
				local curVel = victimMarble.AssemblyLinearVelocity
				local curPlanar = Vector2.new(curVel.X, curVel.Z).Magnitude
				local isBoostHit = isCrimsonHit or isThunderHit
				local knockSpd = isBoostHit and 34 or 22
				if away.Magnitude > 0.05 and curPlanar < knockSpd then
					local dir = away.Unit
					victimMarble.AssemblyLinearVelocity = Vector3.new(dir.X * knockSpd, math.max(curVel.Y, isBoostHit and 4.0 or 2.5), dir.Z * knockSpd)
				end
			end
			active.score += 1
			RoundManager._extraTurn = true
			RoundManager._lastMessage = string.format("%s ยิงโดน %s!%s (เหลือ ♥%d, +1 แต้ม, ดีดต่อ)", active.name, victim.name, parryFailedTag, remaining)
			if active.player and not active.isBot then
				PlayerDataService.IncrementQuest(active.player, "hit_3", 1)
				PlayerDataService.AddCoins(active.player, GachaConfig.Rewards.HeartHit)
				GachaService.PushProfile(active.player, string.format("+%d เหรียญ • ยิงโดนหัวใจ!", GachaConfig.Rewards.HeartHit), Color3.fromRGB(255, 198, 92))
			end
			MarbleSFX:FireAllClients("Capture", victimPos)
			MarbleVFX:FireAllClients("Damage", victimPos, { victim.color.R, victim.color.G, victim.color.B })
			tryTriggerThunderChain()
			broadcastState()
		end
	elseif victim.isHunter then
		victim.isHunter = false
		syncMarbleSkillAttrs(victim)
		RoundManager._extraTurn = true
		RoundManager._lastMessage = active.name .. " ชนปลดอีของ " .. victim.name .. "!"
		MarbleSFX:FireAllClients("Clink", victimPos)
		MarbleVFX:FireAllClients("Damage", victimPos, { victim.color.R, victim.color.G, victim.color.B })
		tryTriggerThunderChain()
		broadcastState()
	end
end

local function checkRoundWinner()
	local alive = getAliveParticipants()
	if #alive == 0 then
		return nil
	end
	if RoundManager._activeTeamMode then
		local firstTeam = alive[1].teamId or 0
		if firstTeam > 0 then
			local allSameTeam = true
			for i = 2, #alive do
				if (alive[i].teamId or 0) ~= firstTeam then
					allSameTeam = false
					break
				end
			end
			if allSameTeam then
				return {
					isTeamWin = true,
					teamId = firstTeam,
					name = "ทีม " .. tostring(firstTeam),
					key = "TEAM_" .. tostring(firstTeam),
				}
			end
			return false
		end
	end
	if #alive == 1 and #RoundManager._participants > 1 then
		return alive[1]
	end
	return false
end

local function advanceTurnIndex()
	local count = #RoundManager._participants
	if count == 0 then return nil end
	for _ = 1, count do
		RoundManager._turnIndex = (RoundManager._turnIndex % count) + 1
		local candidate = RoundManager._participants[RoundManager._turnIndex]
		if candidate and not candidate.eliminated and not candidate.left then
			return candidate
		end
	end
	return nil
end

local function allLagSubmitted(): boolean
	for _, p in RoundManager._participants do
		if not p.left and not p.eliminated and not RoundManager._lagSubmitted[p.key] then
			return false
		end
	end
	return true
end

local function computeLagTurnOrder()
	local holeCenter = ArenaGridManager.GetHoleCenter()
	local holeXZ = Vector2.new(holeCenter.X, holeCenter.Z)
	local newOrder = {}
	local added = {}

	for idx, key in RoundManager._lagSinkOrder do
		local p = RoundManager._participantsByKey[key]
		if p and not p.left and not p.eliminated and not added[key] then
			added[key] = true
			if idx == 1 then
				p.isHunter = true
				p.score += 1
				syncMarbleSkillAttrs(p)
			end
			table.insert(newOrder, p)
		end
	end

	local remaining = {}
	for _, p in RoundManager._participants do
		if not added[p.key] and not p.left and not p.eliminated then
			local dist = math.huge
			if p.marble and p.marble.Parent then
				local mp = p.marble.Position
				dist = (Vector2.new(mp.X, mp.Z) - holeXZ).Magnitude
			end
			table.insert(remaining, { participant = p, dist = dist })
		end
	end
	table.sort(remaining, function(a, b)
		return a.dist < b.dist
	end)
	for _, entry in remaining do
		table.insert(newOrder, entry.participant)
	end

	RoundManager._participants = newOrder
end

function RoundManager.GetDebugState()
	return buildStateSnapshot()
end

function RoundManager.ApplyOwnedStyle(player: Player, styleIdx: number)
	if RoundManager._applyStyleFn then
		RoundManager._applyStyleFn(player, styleIdx, false)
	end
end

function RoundManager.Start()
	if RoundManager._running then return end
	RoundManager._running = true

	MarblePhysicsService.OnMarbleScored(handleMarbleScored)
	MarblePhysicsService.OnMarbleHit(handleMarbleHit)

	for _, plr in Players:GetPlayers() do
		watchPlayerPresence(plr)
	end
	Players.PlayerAdded:Connect(function(plr)
		watchPlayerPresence(plr)
	end)

	Players.PlayerRemoving:Connect(function(plr)
		RoundManager._readyPlayers[plr] = nil
		local key = tostring(plr.UserId)
		RoundManager._mapVotes[key] = nil
		local p = RoundManager._participantsByKey[key]
		if p then
			p.left = true
			if p.marble then
				MarblePhysicsService.RemoveMarble(p.marble)
			end
		end
	end)

	VoteMap.OnServerEvent:Connect(function(player: Player, mapId: any)
		if RoundManager._phase ~= "MapVote" then return end
		if type(mapId) ~= "string" then return end
		if not MapRegistry.GetById(mapId) then return end
		RoundManager._mapVotes[tostring(player.UserId)] = mapId
		broadcastState()
	end)

	RequestStudioSolo.OnServerEvent:Connect(function(player: Player)
		if RoundManager._phase ~= "Lobby" then return end
		if not RunService:IsStudio() and #Players:GetPlayers() >= (ArenaConfig.MinPlayersToStart or 2) then
			return
		end
		local st, teamMap = LobbyTowerService.GetPlayerQueueSelection(player)
		if st then
			RoundManager._pendingQueueMatch = {
				station = st,
				players = { player },
				teamMap = teamMap,
			}
		end
		RoundManager._studioSoloEnabled = true
	end)

	LobbyTowerService.SetQueueMatchReadyCallback(function(station: any, queuedPlayers: { Player }, teamMap: { [string]: number }?)
		if RoundManager._phase ~= "Lobby" then return end
		RoundManager._pendingQueueMatch = {
			station = station,
			players = queuedPlayers,
			teamMap = teamMap,
		}
	end)

	RequestParry.OnServerEvent:Connect(function(player: Player)
		if RoundManager._phase ~= "PlayerTurn" and RoundManager._phase ~= "WaitMarblesStop" then return end
		local key = tostring(player.UserId)
		local p = RoundManager._participantsByKey[key]
		if not p or p.isBot or p.eliminated or p.left then return end
		local active = RoundManager._activeParticipant
		if active and active.key == key then return end -- Only non-active players can parry!

		local now = os.clock()
		if (RoundManager._parryCooldownTurns[key] or 0) > 0 then return end

		local cdTurns = ArenaConfig.ParryCooldownTurns or 2
		local winSec = ArenaConfig.ParryWindow or 3.5
		RoundManager._parryCooldownTurns[key] = cdTurns
		RoundManager._parryActiveUntil[key] = now + winSec
		local seq = (RoundManager._parrySeq[key] or 0) + 1
		RoundManager._parrySeq[key] = seq

		local marble = MarblePhysicsService.GetMarbleByOwner(key)
		local pos = (marble and marble.Parent) and marble.Position or Vector3.new(0, 1, 0)
		MarbleSFX:FireAllClients("Clink", pos, 16)
		MarbleVFX:FireAllClients("ParryReady", pos, {
			ownerKey = key,
			color = { p.color.R, p.color.G, p.color.B },
			duration = winSec,
		})
		broadcastState()

		-- If parry window expires without blocking any hit (e.g. baited by a Feint!), show FAIL!
		task.delay(winSec, function()
			if RoundManager._parrySeq[key] ~= seq then return end
			if RoundManager._parryActiveUntil[key] == nil then return end
			RoundManager._parryActiveUntil[key] = nil
			local curM = MarblePhysicsService.GetMarbleByOwner(key)
			local curPos = (curM and curM.Parent) and curM.Position or pos
			MarbleVFX:FireAllClients("ParryResult", curPos, { success = false, targetKey = key, name = p.name })
			if RoundManager._phase == "PlayerTurn" or RoundManager._phase == "WaitMarblesStop" then
				RoundManager._lastMessage = p.name .. " ปัดป้องวืด!"
				broadcastState()
			end
		end)
	end)

	local function triggerVoidVortex(p: any, marble: BasePart)
		if not p or not marble or not marble.Parent then return end
		local skillCfg = getSkillConfigForStyle(p.style)
		local baseCd = (skillCfg and skillCfg.cooldownTurns) or (ArenaConfig.SkillCooldownTurns or 2)
		local cdTurns = GachaConfig.GetEffectiveCooldown(baseCd, p.marbleLevel)
		local pMult = GachaConfig.GetPowerMultiplier(p.marbleLevel)
		local radius = (ArenaConfig.VoidVortexRadius or 11.5) * pMult
		local center = marble.Position
		local holeCenter = ArenaGridManager.GetHoleCenter()
		local holeXZ = Vector2.new(holeCenter.X, holeCenter.Z)

		local targets = {}
		for _, other in RoundManager._participants do
			if other ~= p and not other.eliminated and not other.left and other.marble and other.marble.Parent and not other.marble.Anchored then
				local om = other.marble
				if not MarblePhysicsService.IsMarbleInHole(om) then
					local op = om.Position
					local delta = Vector3.new(center.X - op.X, 0, center.Z - op.Z)
					local dist = delta.Magnitude
					if dist >= 1.1 and dist <= radius then
						-- Avoid sucking marbles straight into the hole cup inadvertently unless already on rim
						local dir = delta.Unit
						local pullSpd = math.clamp(dist * 2.3 * pMult, 14, 30)
						local estLand = Vector2.new(op.X + dir.X * 2.0, op.Z + dir.Z * 2.0)
						if (estLand - holeXZ).Magnitude < 1.5 then
							pullSpd *= 0.65
						end
						om.AssemblyLinearVelocity = Vector3.new(dir.X * pullSpd, 2.4, dir.Z * pullSpd)
						table.insert(targets, { op.X, op.Y, op.Z })
					end
				end
			end
		end

		p.armedSkill = ""
		p.skillCooldown = cdTurns
		RoundManager._usedSkillThisTurn = true
		syncMarbleSkillAttrs(p)
		RoundManager._lastMessage = (#targets > 0)
			and string.format("%s เปิดหลุมดำดูด! (ดึง %d ลูก)", p.name, #targets)
			or (p.name .. " เปิดหลุมดำดูด!")
		MarbleSFX:FireAllClients("Hole", center)
		MarbleVFX:FireAllClients("Skill", center, { skillId = "VoidVortex", action = "Pull", targets = targets })
		broadcastState()
	end

	local function applyPlayerStyleSelection(player: Player, arg: any, fromPedestal: boolean?)
		if not isFiniteNumber(arg) then return end
		local key = tostring(player.UserId)
		local styleIdx = math.clamp(math.floor(arg), 1, #ArenaConfig.MarbleStyles)
		if not PlayerDataService.OwnsMarble(player, styleIdx) then
			GachaService.PushProfile(player, "🔒 ยังไม่มีลูกแก้วนี้! ไปสุ่มที่ตู้กาชาบนศาลา", Color3.fromRGB(255, 130, 110))
			if fromPedestal then
				GachaService.OpenGachaOnClient(player)
			end
			return
		end
		PlayerDataService.SetEquippedStyle(player, styleIdx)
		PlayerDataService.SaveNow(player)
		RoundManager._preferredStyleByKey[key] = styleIdx
		local newStyle = ArenaConfig.MarbleStyles[styleIdx]
		local skillCfg = getSkillConfigForStyle(newStyle)
		local marbleLevel = PlayerDataService.GetMarbleLevel(player, styleIdx)
		local p = RoundManager._participantsByKey[key]
		if p and not p.isBot and not p.eliminated and not p.left then
			local canSwapLive = (RoundManager._phase == "LagPhase" and not RoundManager._lagSubmitted[key])
				or (RoundManager._phase == "PlayerTurn" and RoundManager._activeParticipant == p and RoundManager._pendingFlick == nil)
			if canSwapLive then
				p.styleIdx = styleIdx
				p.style = newStyle
				p.color = newStyle.primary
				p.marbleLevel = marbleLevel
				p.skillId = skillCfg and skillCfg.id or "CrimsonDrive"
				p.armedSkill = ""
				if p.marble and p.marble.Parent then
					MarblePhysicsService.RestyleMarble(p.marble, newStyle)
				end
				syncMarbleSkillAttrs(p)
			end
		end
		if fromPedestal then
			MarbleSFX:FireClient(player, "Clink", Vector3.zero, 28)
			local meta = GachaConfig.GetMarbleMeta(styleIdx)
			GachaService.PushProfile(player, "✓ สวมใส่ " .. meta.thName .. " แล้ว!", Color3.fromRGB(130, 248, 168))
		else
			GachaService.PushProfile(player)
		end
		broadcastState()
	end

	RoundManager._applyStyleFn = applyPlayerStyleSelection

	LobbyTowerService.SetSelectStyleCallback(function(plr: Player, styleIdx: number)
		applyPlayerStyleSelection(plr, styleIdx, true)
	end)

	ActivateSkill.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		local key = tostring(player.UserId)
		local actName = (type(action) == "string") and action or "Use"

		if actName == "SelectStyle" then
			applyPlayerStyleSelection(player, arg, false)
			return
		end

		local p = RoundManager._participantsByKey[key]
		if not p or p.isBot or p.eliminated or p.left then return end

		if actName == "FlipCurve" then
			p.curveSign = -((p.curveSign == -1) and -1 or 1)
			syncMarbleSkillAttrs(p)
			broadcastState()
			return
		end

		-- "Use" skill
		if RoundManager._activeParticipant ~= p then return end
		if (p.skillCooldown or 0) > 0 then return end
		local marble = MarblePhysicsService.GetMarbleByOwner(key)
		if not marble or not marble.Parent then return end

		local skillCfg = getSkillConfigForStyle(p.style)
		local skillId = p.skillId or (skillCfg and skillCfg.id) or "CrimsonDrive"
		local baseCd = (skillCfg and skillCfg.cooldownTurns) or (ArenaConfig.SkillCooldownTurns or 2)
		local cdTurns = GachaConfig.GetEffectiveCooldown(baseCd, p.marbleLevel)

		if skillId == "GoldenAegis" then
			if RoundManager._phase ~= "PlayerTurn" and RoundManager._phase ~= "WaitMarblesStop" then return end
			if p.shieldActive then return end
			p.shieldActive = true
			p.armedSkill = ""
			p.skillCooldown = cdTurns
			RoundManager._usedSkillThisTurn = true
			syncMarbleSkillAttrs(p)
			RoundManager._lastMessage = p.name .. " กางเกราะทองคำ! (กันดาเมจ 1 ครั้ง)"
			MarbleSFX:FireAllClients("Clink", marble.Position, 30)
			MarbleVFX:FireAllClients("Skill", marble.Position, { skillId = "GoldenAegis", action = "Activate" })
			broadcastState()
			return
		end

		if skillId == "ClapSwap" then
			if RoundManager._phase ~= "PlayerTurn" and RoundManager._phase ~= "WaitMarblesStop" then return end
			local bestTarget: any = nil
			local bestDist = math.huge
			for _, cand in RoundManager._participants do
				if cand ~= p and not cand.eliminated and not cand.left and cand.marble and cand.marble.Parent then
					local isTeammate = RoundManager._activeTeamMode and (p.teamId or 0) > 0 and p.teamId == cand.teamId
					if not isTeammate then
						local d = (Vector2.new(cand.marble.Position.X, cand.marble.Position.Z) - Vector2.new(marble.Position.X, marble.Position.Z)).Magnitude
						if d < bestDist then
							bestDist = d
							bestTarget = cand
						end
					end
				end
			end
			if not bestTarget or not bestTarget.marble then
				RoundManager._lastMessage = "ไม่พบลูกศัตรูสำหรับสลับตำแหน่ง!"
				broadcastState()
				return
			end
			local pPos = marble.Position
			local tPos = bestTarget.marble.Position
			marble.CFrame = CFrame.new(tPos.X, pPos.Y, tPos.Z)
			bestTarget.marble.CFrame = CFrame.new(pPos.X, tPos.Y, pPos.Z)
			bestTarget.marble.AssemblyLinearVelocity = Vector3.zero
			bestTarget.marble.AssemblyAngularVelocity = Vector3.zero
			p.armedSkill = ""
			p.skillCooldown = cdTurns
			RoundManager._usedSkillThisTurn = true
			syncMarbleSkillAttrs(p)
			RoundManager._lastMessage = string.format("%s ตบมือสลับร่างกับ %s!", p.name, bestTarget.name)
			MarbleSFX:FireAllClients("Capture", tPos)
			MarbleVFX:FireAllClients("Skill", tPos, {
				skillId = "ClapSwap",
				action = "Swap",
				fromPos = { pPos.X, pPos.Y, pPos.Z },
				toPos = { tPos.X, tPos.Y, tPos.Z },
			})
			broadcastState()
			return
		end

		if skillId == "ChronoFreeze" then
			if RoundManager._phase ~= "PlayerTurn" then return end
			for _, cand in RoundManager._participants do
				if cand ~= p and not cand.eliminated and not cand.left and cand.marble and cand.marble.Parent then
					MarblePhysicsService.FreezeMarble(cand.marble, 2.5)
				end
			end
			RoundManager._chronoPauseUntil = os.clock() + 2.5
			RoundManager._extraTurn = true
			RoundManager._chronoExtraTurn = true
			p.armedSkill = ""
			p.skillCooldown = cdTurns
			RoundManager._usedSkillThisTurn = true
			syncMarbleSkillAttrs(p)
			RoundManager._lastMessage = p.name .. " หยุดเวลาชั่วพริบตา! (แช่แข็ง + ดีดซ้ำ 1 ครั้ง)"
			MarbleSFX:FireAllClients("FightGong", marble.Position)
			MarbleVFX:FireAllClients("Skill", marble.Position, { skillId = "ChronoFreeze", action = "Freeze" })
			broadcastState()
			return
		end

		if RoundManager._phase == "PlayerTurn" then
			if RoundManager._pendingFlick ~= nil then return end
			if p.armedSkill == skillId then
				p.armedSkill = ""
			else
				p.armedSkill = skillId
				MarbleSFX:FireAllClients("Clink", marble.Position, 14)
			end
			syncMarbleSkillAttrs(p)
			broadcastState()
		elseif RoundManager._phase == "WaitMarblesStop" then
			if marble.Anchored then return end
			if skillId == "JadeBrake" then
				MarblePhysicsService.BrakeMarble(marble)
				p.armedSkill = ""
				p.skillCooldown = cdTurns
				RoundManager._usedSkillThisTurn = true
				syncMarbleSkillAttrs(p)
				RoundManager._lastMessage = p.name .. " ใช้หยกเบรกสั่งตาย!"
				MarbleSFX:FireAllClients("Clink", marble.Position, 38)
				MarbleVFX:FireAllClients("Skill", marble.Position, { skillId = "JadeBrake", action = "Brake" })
				broadcastState()
			elseif skillId == "VoidVortex" then
				triggerVoidVortex(p, marble)
			elseif skillId == "SolarNova" then
				if MarblePhysicsService.ConsumeSolarNova(marble) then
					triggerSolarNovaBlast(p, marble.Position)
					broadcastState()
				end
			elseif skillId == "CrescentWave" then
				local okW, wDir = MarblePhysicsService.ConsumeCrescentWave(marble)
				if okW then
					triggerCrescentWaveSlash(p, marble.Position, wDir)
					broadcastState()
				end
			end
		end
	end)

	RequestFeint.OnServerEvent:Connect(function(player: Player)
		if RoundManager._phase ~= "PlayerTurn" then return end
		local active = RoundManager._activeParticipant
		if not active or active.isBot or active.player ~= player then return end
		if RoundManager._pendingFlick ~= nil then return end

		local key = active.key
		local now = os.clock()
		if now < (RoundManager._feintCooldownUntil[key] or 0) then return end
		RoundManager._feintCooldownUntil[key] = now + (ArenaConfig.FeintCooldown or 2.2)

		local marble = MarblePhysicsService.GetMarbleByOwner(key)
		if not marble or not marble.Parent then return end

		-- Play real Flick SFX + fake launch snap animation so defenders flinch and waste Parry!
		MarbleSFX:FireAllClients("Flick", marble.Position)
		MarbleVFX:FireAllClients("Feint", marble.Position, { ownerKey = key, name = active.name })
		broadcastState()
	end)

	-- Load initial default map on server boot
	local bootMap, bootInfo = MapManager.LoadMap(MapRegistry.GetDefaultId())
	TempleDogService.OnMapLoaded(bootMap, bootInfo)
	PortalService.OnMapLoaded(bootMap, bootInfo)
	SchoolBallService.OnMapLoaded(bootMap, bootInfo)

	UpdateAimPose.OnServerEvent:Connect(function(player: Player, dirX: any, dirY: any, dirZ: any)
		if not isFiniteNumber(dirX) or not isFiniteNumber(dirY) or not isFiniteNumber(dirZ) then return end
		local rawDir = Vector3.new(dirX, dirY, dirZ)
		local horizMag = Vector2.new(rawDir.X, rawDir.Z).Magnitude
		if horizMag < 0.01 then return end
		local key = tostring(player.UserId)
		local participant = RoundManager._participantsByKey[key]
		if not participant or participant.isBot or participant.eliminated or participant.left then return end
		local allowed = (RoundManager._phase == "LagPhase" and not RoundManager._lagSubmitted[key])
			or (RoundManager._phase == "PlayerTurn" and RoundManager._activeParticipant == participant and RoundManager._pendingFlick == nil)
		if not allowed then return end
		local minPitch = math.rad(ArenaConfig.MinPitchDeg or -10)
		local maxPitch = math.rad(ArenaConfig.MaxPitchDeg or 24)
		local pitch = math.clamp(math.atan2(rawDir.Y, horizMag), minPitch, maxPitch)
		local yaw = math.atan2(rawDir.X, rawDir.Z)
		local cp = math.cos(pitch)
		local clampedDir = Vector3.new(math.sin(yaw) * cp, math.sin(pitch), math.cos(yaw) * cp).Unit
		local marble = MarblePhysicsService.GetMarbleByOwner(key)
		if marble and marble.Parent then
			MarblePhysicsService.UpdateMarbleAimPose(marble, clampedDir)
		end
	end)

	local function applyAccuracyDeviation(dir: Vector3, signedOffset: number): (Vector3, string, number)
		local cfg = ArenaConfig.PangyaBar
		local pThresh = (cfg and cfg.PerfectThreshold) or 0.085
		local gThresh = (cfg and cfg.GoodThreshold) or 0.22
		local goodMaxYaw = (cfg and cfg.GoodMaxYawDeg) or 2.6
		local slipMaxYaw = (cfg and cfg.SlipMaxYawDeg) or 8.5
		local slipMaxPitch = (cfg and cfg.SlipMaxPitchDeg) or 1.6
		local perfectBonus = (cfg and cfg.PerfectSpeedBonus) or 1.06

		-- signedOffset in [-0.5, +0.5]: negative = needle left of center (deviate left), positive = right of center (deviate right)
		local clamped = math.clamp(signedOffset, -0.5, 0.5)
		local absOff = math.abs(clamped)
		if absOff <= pThresh then
			return dir, "Perfect", perfectBonus
		end

		local horizMag = Vector2.new(dir.X, dir.Z).Magnitude
		local baseYaw = math.atan2(dir.X, dir.Z)
		local basePitch = math.atan2(dir.Y, math.max(horizMag, 0.001))
		-- In Roblox yaw where dir=(sin(yaw),0,cos(yaw)), decreasing yaw turns RIGHT on screen, increasing turns LEFT.
		local sideSign = (clamped >= 0) and -1 or 1

		local grade: string
		local yawErrDeg: number
		local pitchErrDeg = 0
		if absOff <= gThresh then
			grade = "Good"
			local frac = math.clamp((absOff - pThresh) / math.max(gThresh - pThresh, 0.01), 0, 1)
			yawErrDeg = 0.6 + frac * math.max(0, goodMaxYaw - 0.6)
		else
			grade = "Slip"
			local frac = math.clamp((absOff - gThresh) / math.max(0.5 - gThresh, 0.01), 0, 1)
			local minSlipYaw = goodMaxYaw + 1.4
			yawErrDeg = math.min(slipMaxYaw, minSlipYaw + frac * math.max(0, slipMaxYaw - minSlipYaw))
			local pitchSign = (RoundManager._rng:NextNumber() < 0.5) and -1 or 1
			pitchErrDeg = pitchSign * slipMaxPitch * (0.25 + 0.75 * frac)
		end

		local minPitch = math.rad(ArenaConfig.MinPitchDeg or -10)
		local maxPitch = math.rad(ArenaConfig.MaxPitchDeg or 24)
		local newYaw = baseYaw + math.rad(sideSign * yawErrDeg)
		local newPitch = math.clamp(basePitch + math.rad(pitchErrDeg), minPitch, maxPitch)
		local cp = math.cos(newPitch)
		local outDir = Vector3.new(math.sin(newYaw) * cp, math.sin(newPitch), math.cos(newYaw) * cp).Unit
		return outDir, grade, 1.0
	end

	local function rollBotAccuracyError(): number
		local cfg = ArenaConfig.PangyaBar
		local pThresh = (cfg and cfg.PerfectThreshold) or 0.085
		local gThresh = (cfg and cfg.GoodThreshold) or 0.22
		local sign = (RoundManager._rng:NextNumber() < 0.5) and -1 or 1
		local roll = RoundManager._rng:NextNumber()
		if roll < 0.20 then
			return sign * RoundManager._rng:NextNumber() * (pThresh * 0.85)
		elseif roll < 0.75 then
			return sign * (pThresh + 0.015 + RoundManager._rng:NextNumber() * math.max(0.01, gThresh - pThresh - 0.015))
		else
			return sign * (gThresh + 0.03 + RoundManager._rng:NextNumber() * math.max(0.02, 0.44 - gThresh - 0.03))
		end
	end

	RequestFlick.OnServerEvent:Connect(function(player: Player, dirX: any, dirY: any, dirZ: any, power: any, accuracyOffset: any)
		if not isFiniteNumber(dirX) or not isFiniteNumber(dirY) or not isFiniteNumber(dirZ) or not isFiniteNumber(power) then return end
		local rawDir = Vector3.new(dirX, dirY, dirZ)
		local horizMag = Vector2.new(rawDir.X, rawDir.Z).Magnitude
		if horizMag < 0.01 then return end
		local clampedPower = math.clamp(power, 0.08, 1.0)
		local clampedErr = isFiniteNumber(accuracyOffset) and math.clamp(accuracyOffset, -0.5, 0.5) or 0
		local rawPitch = math.atan2(rawDir.Y, horizMag)
		local effPitch = ArenaConfig.ComputeEffectivePitchRad(rawPitch, clampedPower)
		local yaw = math.atan2(rawDir.X, rawDir.Z)
		local cp = math.cos(effPitch)
		local dir = Vector3.new(math.sin(yaw) * cp, math.sin(effPitch), math.cos(yaw) * cp).Unit

		local key = tostring(player.UserId)
		local participant = RoundManager._participantsByKey[key]
		if not participant or participant.isBot or participant.eliminated or participant.left then return end

		if RoundManager._phase == "LagPhase" then
			if RoundManager._lagSubmitted[key] then return end
			RoundManager._lagSubmitted[key] = true
			local marble = MarblePhysicsService.GetMarbleByOwner(key)
			if marble and marble.Parent then
				MarblePhysicsService.UpdateMarbleAimPose(marble, dir)
				local finalDir, grade, speedMult = applyAccuracyDeviation(dir, clampedErr)
				local speed = (ArenaConfig.MinLaunchSpeed + clampedPower * (ArenaConfig.MaxLaunchSpeed - ArenaConfig.MinLaunchSpeed)) * speedMult
				MarblePhysicsService.LaunchMarble(marble, finalDir * speed)
				MarbleSFX:FireAllClients("Flick", marble.Position, grade)
				AnalyticsTracker.LogStep(player, 3, "FirstFlick")
			end
			broadcastState()
			return
		end

		if RoundManager._phase ~= "PlayerTurn" then return end
		local active = RoundManager._activeParticipant
		if not active or active.isBot or active.player ~= player then return end
		if RoundManager._pendingFlick ~= nil then return end
		AnalyticsTracker.LogStep(player, 3, "FirstFlick")
		RoundManager._pendingFlick = { dir = dir, power = clampedPower, accuracyError = clampedErr }
	end)

	local function hasEnoughPlayers(): boolean
		local ready = #getReadyPlayerList()
		local minP = ArenaConfig.MinPlayersToStart or 2
		if ready >= minP then
			return true
		end
		if RoundManager._studioSoloEnabled and ready >= 1 then
			return true
		end
		return false
	end

	local function pickWinningMapId(): string
		local counts = {}
		local bestCount = -1
		for _, info in MapRegistry.GetAll() do
			counts[info.id] = 0
		end
		for _, mapId in RoundManager._mapVotes do
			if counts[mapId] ~= nil then
				counts[mapId] += 1
			end
		end
		local winners = {}
		for _, info in MapRegistry.GetAll() do
			local c = counts[info.id] or 0
			if c > bestCount then
				bestCount = c
				winners = { info.id }
			elseif c == bestCount then
				table.insert(winners, info.id)
			end
		end
		if bestCount <= 0 then
			return MapManager.GetActiveMapId() or MapRegistry.GetDefaultId()
		end
		return winners[RoundManager._rng:NextInteger(1, #winners)]
	end

	while true do
		RoundManager._studioSoloEnabled = false
		RoundManager._pendingQueueMatch = nil
		RoundManager._activeTeamMode = false
		RoundManager._participants = {}
		RoundManager._participantsByKey = {}
		RoundManager._activeParticipant = nil
		MarblePhysicsService.ResetRound()
		LobbyTowerService.SetMatchInProgress(false)
		LobbyTowerService.EnsureAllInLobby(getReadyPlayerList())

		RoundManager._phase = "Lobby"
		RoundManager._timeLeft = 0
		RoundManager._lastMessage = "เดินเหยียบแท่นนีออน (1v1 / 2-6 / 2v2) เพื่อเริ่มแข่ง!"
		broadcastState()

		local lobbyHeartbeat = 0
		while (not RoundManager._pendingQueueMatch) and (not RoundManager._studioSoloEnabled) do
			local dt = task.wait(0.20)
			lobbyHeartbeat += dt
			if lobbyHeartbeat >= 1.2 then
				lobbyHeartbeat = 0
				broadcastState()
			end
		end

		LobbyTowerService.SetMatchInProgress(true)
		local queueMatch = RoundManager._pendingQueueMatch
		local stationMapId = (queueMatch and queueMatch.station and queueMatch.station.mapId) or "VOTE"
		local chosenMapId: string

		if stationMapId ~= "VOTE" and MapRegistry.GetById(stationMapId) then
			chosenMapId = stationMapId
		else
			-- Map Selection / Voting Phase for FFA / Vote station
			table.clear(RoundManager._mapVotes)
			RoundManager._phase = "MapVote"
			local voteDur = ArenaConfig.MapVoteDuration or 8
			RoundManager._timeLeft = voteDur
			RoundManager._lastMessage = "โหวตเลือกแมพที่จะเล่น!"
			broadcastState()

			local voteElapsed = 0
			local voteBroadcast = 0
			while voteElapsed < voteDur do
				local readyPlayers = (queueMatch and queueMatch.players) or getReadyPlayerList()
				if #readyPlayers == 0 and not RoundManager._studioSoloEnabled then
					break
				end
				local allVoted = #readyPlayers > 0
				for _, plr in readyPlayers do
					if not RoundManager._mapVotes[tostring(plr.UserId)] then
						allVoted = false
						break
					end
				end
				if allVoted and voteElapsed >= 1.2 then
					break
				end
				local dt = task.wait(0.1)
				voteElapsed += dt
				voteBroadcast += dt
				RoundManager._timeLeft = math.max(0, voteDur - voteElapsed)
				if voteBroadcast >= 0.25 then
					voteBroadcast = 0
					broadcastState()
				end
			end
			chosenMapId = pickWinningMapId()
		end

		local loadedMap, loadedInfo = MapManager.LoadMap(chosenMapId)
		TempleDogService.OnMapLoaded(loadedMap, loadedInfo)
		PortalService.OnMapLoaded(loadedMap, loadedInfo)
		SchoolBallService.OnMapLoaded(loadedMap, loadedInfo)
		for _, plr in Players:GetPlayers() do
			setReplicationFocus(plr, nil)
		end

		RoundManager._roundNumber += 1
		RoundManager._phase = "RoundStart"
		RoundManager._winnerName = nil
		RoundManager._activeParticipant = nil
		RoundManager._extraTurn = false
		RoundManager._chronoExtraTurn = false
		RoundManager._wasHunterAtTurnStart = false
		RoundManager._hunterHitThisTurn = false
		RoundManager._sankInHoleThisTurn = false
		table.clear(RoundManager._hitVictimsThisTurn)
		table.clear(RoundManager._parryActiveUntil)
		table.clear(RoundManager._parryCooldownTurns)
		table.clear(RoundManager._parrySeq)
		table.clear(RoundManager._feintCooldownUntil)
		RoundManager._pendingFlick = nil
		table.clear(RoundManager._lagSubmitted)
		table.clear(RoundManager._lagSinkOrder)
		table.clear(RoundManager._lagSinkSeen)

		local slot
		if RoundManager._roundNumber == 1 then
			slot = { row = 3, col = 3 }
		else
			slot = ArenaConfig.InnerHoleSlots[RoundManager._rng:NextInteger(1, #ArenaConfig.InnerHoleSlots)]
		end

		MarblePhysicsService.ResetRound(slot.row, slot.col)
		TempleDogService.OnNewRound()
		setupParticipants(queueMatch)

		local introDur = (RoundManager._roundNumber == 1)
			and (ArenaConfig.IntroDurationFirst or 3.8)
			or (ArenaConfig.IntroDurationRepeat or 1.6)
		RoundManager._introDuration = introDur
		RoundManager._timeLeft = introDur
		RoundManager._lastMessage = string.format("รอบที่ %d • เตรียมโยนเข้าหลุมจัดลำดับ", RoundManager._roundNumber)
		broadcastState()

		local introElapsed = 0
		local introBroadcast = 0
		while introElapsed < introDur do
			local dt = task.wait(0.05)
			introElapsed += dt
			introBroadcast += dt
			RoundManager._timeLeft = math.max(0, introDur - introElapsed)
			if introBroadcast >= 0.25 then
				introBroadcast = 0
				broadcastState()
			end
		end

		RoundManager._phase = "LagPhase"
		RoundManager._timeLeft = ArenaConfig.LagDuration
		RoundManager._lastMessage = "โยนเข้าหลุม! ใครลงก่อนเริ่มดีดก่อน (#1)"
		for _, p in RoundManager._participants do
			if not p.eliminated and not p.left and p.marble and p.marble.Parent then
				MarblePhysicsService.SetMarbleHover(p.marble, true)
			end
		end
		broadcastState()

		local holeCenter = ArenaGridManager.GetHoleCenter()
		for _, p in RoundManager._participants do
			if p.isBot then
				local delaySec = 0.8 + RoundManager._rng:NextNumber() * 1.0
				task.delay(delaySec, function()
					if RoundManager._phase ~= "LagPhase" then return end
					if p.eliminated or p.left or RoundManager._lagSubmitted[p.key] then return end
					local marble = MarblePhysicsService.GetMarbleByOwner(p.key)
					if not marble or not marble.Parent then return end
					RoundManager._lagSubmitted[p.key] = true
					local toHole = Vector3.new(holeCenter.X - marble.Position.X, 0, holeCenter.Z - marble.Position.Z)
					local baseYaw = math.atan2(toHole.X, toHole.Z)
					local spread = (RoundManager._rng:NextNumber() - 0.5) * 0.34
					local botPitch = math.rad(2 + RoundManager._rng:NextNumber() * 4)
					local cp = math.cos(botPitch)
					local dir = Vector3.new(math.sin(baseYaw + spread) * cp, math.sin(botPitch), math.cos(baseYaw + spread) * cp).Unit
					local finalDir, grade, speedMult = applyAccuracyDeviation(dir, rollBotAccuracyError())
					local speed = (22 + RoundManager._rng:NextNumber() * 10) * speedMult
					MarblePhysicsService.LaunchMarble(marble, finalDir * speed)
					MarbleSFX:FireAllClients("Flick", marble.Position, grade)
					broadcastState()
				end)
			end
		end

		local lagElapsed = 0
		local lagBroadcast = 0
		while lagElapsed < ArenaConfig.LagDuration do
			if allLagSubmitted() then
				break
			end
			local dt = task.wait(0.05)
			lagElapsed += dt
			lagBroadcast += dt
			RoundManager._timeLeft = math.max(0, ArenaConfig.LagDuration - lagElapsed)
			if lagBroadcast >= 0.25 then
				lagBroadcast = 0
				broadcastState()
			end
		end

		for _, p in RoundManager._participants do
			if p.marble and p.marble.Parent then
				MarblePhysicsService.SetMarbleHover(p.marble, false)
			end
		end

		RoundManager._phase = "WaitLagStop"
		RoundManager._timeLeft = ArenaConfig.LagStopTimeout
		RoundManager._lastMessage = "รอลูกแก้วหยุดเพื่อจัดลำดับ..."
		broadcastState()

		local lagWait = 0
		local lagWaitBroadcast = 0
		while lagWait < ArenaConfig.LagStopTimeout do
			local dt = task.wait(0.1)
			lagWait += dt
			lagWaitBroadcast += dt
			RoundManager._timeLeft = math.max(0, ArenaConfig.LagStopTimeout - lagWait)
			if lagWait >= 0.4 and MarblePhysicsService.AreAllMarblesStopped() then
				break
			end
			if lagWaitBroadcast >= 0.25 then
				lagWaitBroadcast = 0
				broadcastState()
			end
		end

		MarblePhysicsService.StopAllMarbles()
		computeLagTurnOrder()
		enforceAntiCamp()

		if #RoundManager._participants > 0 then
			local first = RoundManager._participants[1]
			RoundManager._lastMessage = first.isHunter
				and ("จัดลำดับแล้ว! " .. first.name .. " ลงหลุมก่อน เริ่มดีด #1 (เป็นอี!)")
				or ("จัดลำดับแล้ว! " .. first.name .. " ใกล้หลุมสุด เริ่มดีด #1")
			broadcastState()
			task.wait(0.7)
		end

		RoundManager._turnIndex = 0
		local winner = false
		local keepCurrent = false
		local extraTurnStreak = 0
		local turnCounter = 0
		while winner == false do
			local active
			if keepCurrent and RoundManager._activeParticipant and not RoundManager._activeParticipant.eliminated and not RoundManager._activeParticipant.left then
				active = RoundManager._activeParticipant
			else
				extraTurnStreak = 0
				active = advanceTurnIndex()
			end
			keepCurrent = false
			turnCounter += 1
			if turnCounter > 1 then
				-- Turn-based Parry Cooldown: decrement 1 turn at the start of each subsequent turn (2 ตาครั้ง)
				for _, part in RoundManager._participants do
					local curCd = RoundManager._parryCooldownTurns[part.key] or 0
					if curCd > 0 then
						RoundManager._parryCooldownTurns[part.key] = curCd - 1
					end
				end
			end

			if not active then
				winner = nil
				break
			end

			RoundManager._activeParticipant = active
			RoundManager._pendingFlick = nil
			RoundManager._extraTurn = false
			RoundManager._chronoExtraTurn = false
			RoundManager._usedSkillThisTurn = false
			RoundManager._wasHunterAtTurnStart = active.isHunter
			RoundManager._hunterHitThisTurn = false
			RoundManager._sankInHoleThisTurn = false
			table.clear(RoundManager._hitVictimsThisTurn)
			active.armedSkill = ""
			syncMarbleSkillAttrs(active)
			RoundManager._phase = "PlayerTurn"
			RoundManager._timeLeft = ArenaConfig.TurnDuration
			RoundManager._lastMessage = active.isHunter and (active.name .. " เป็นอี! ไล่ชนลูกอื่น") or ("ตาของ " .. active.name)
			broadcastState()

			local marble = MarblePhysicsService.GetMarbleByOwner(active.key)
			if not marble then
				active.eliminated = true
				continue
			end

			MarblePhysicsService.SetMarbleHover(marble, true)

			local function launchWithArmedSkill(p: any, m: BasePart, dirVec: Vector3, baseSpeed: number)
				local skillCfg = getSkillConfigForStyle(p.style)
				local baseCd = (skillCfg and skillCfg.cooldownTurns) or (ArenaConfig.SkillCooldownTurns or 2)
				local cdTurns = GachaConfig.GetEffectiveCooldown(baseCd, p.marbleLevel)
				local pMult = GachaConfig.GetPowerMultiplier(p.marbleLevel)
				if (p.skillCooldown or 0) <= 0 and p.armedSkill == "CrimsonDrive" then
					p.armedSkill = ""
					p.skillCooldown = cdTurns
					RoundManager._usedSkillThisTurn = true
					syncMarbleSkillAttrs(p)
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed, { skillId = "CrimsonDrive", powerMult = pMult })
					MarbleVFX:FireAllClients("Skill", m.Position, {
						skillId = "CrimsonDrive",
						action = "Launch",
						dir = { dirVec.X, dirVec.Y, dirVec.Z },
					})
				elseif (p.skillCooldown or 0) <= 0 and p.armedSkill == "ThunderFlash" then
					p.armedSkill = ""
					p.skillCooldown = cdTurns
					RoundManager._usedSkillThisTurn = true
					syncMarbleSkillAttrs(p)
					RoundManager._lastMessage = p.name .. " อัสนีวาบเดียว!"
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed, { skillId = "ThunderFlash", powerMult = pMult })
					MarbleVFX:FireAllClients("Skill", m.Position, {
						skillId = "ThunderFlash",
						action = "Launch",
						dir = { dirVec.X, dirVec.Y, dirVec.Z },
					})
				elseif (p.skillCooldown or 0) <= 0 and p.armedSkill == "TidalCurve" then
					local cSign = p.curveSign or 1
					p.armedSkill = ""
					p.skillCooldown = cdTurns
					RoundManager._usedSkillThisTurn = true
					syncMarbleSkillAttrs(p)
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed, { skillId = "TidalCurve", curveSign = cSign, powerMult = pMult })
					MarbleVFX:FireAllClients("Skill", m.Position, {
						skillId = "TidalCurve",
						action = "Launch",
						curveSign = cSign,
						ownerKey = p.key,
					})
				elseif (p.skillCooldown or 0) <= 0 and p.armedSkill == "SolarNova" then
					p.armedSkill = ""
					p.skillCooldown = cdTurns
					RoundManager._usedSkillThisTurn = true
					syncMarbleSkillAttrs(p)
					RoundManager._lastMessage = p.name .. " ชาร์จระเบิดสุริยะ!"
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed * 1.12, { skillId = "SolarNova", powerMult = pMult })
					MarbleVFX:FireAllClients("Skill", m.Position, { skillId = "SolarNova", action = "Launch" })
				elseif (p.skillCooldown or 0) <= 0 and p.armedSkill == "ShadowSplit" then
					p.armedSkill = ""
					p.skillCooldown = cdTurns
					RoundManager._usedSkillThisTurn = true
					syncMarbleSkillAttrs(p)
					RoundManager._lastMessage = p.name .. " แยกร่างเงา!"
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed, { skillId = "ShadowSplit", powerMult = pMult })
					local leftDir = (CFrame.Angles(0, math.rad(18), 0):VectorToWorldSpace(dirVec)).Unit
					local rightDir = (CFrame.Angles(0, math.rad(-18), 0):VectorToWorldSpace(dirVec)).Unit
					MarblePhysicsService.SpawnShadowClone(m, p.style, leftDir, baseSpeed * pMult, p.key)
					MarblePhysicsService.SpawnShadowClone(m, p.style, rightDir, baseSpeed * pMult, p.key)
					MarbleVFX:FireAllClients("Skill", m.Position, { skillId = "ShadowSplit", action = "Launch" })
				elseif (p.skillCooldown or 0) <= 0 and p.armedSkill == "RubberRicochet" then
					p.armedSkill = ""
					p.skillCooldown = cdTurns
					RoundManager._usedSkillThisTurn = true
					syncMarbleSkillAttrs(p)
					RoundManager._lastMessage = p.name .. " เด้งยางยืด!"
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed * 1.08, { skillId = "RubberRicochet", powerMult = pMult })
					MarbleVFX:FireAllClients("Skill", m.Position, { skillId = "RubberRicochet", action = "Launch" })
				elseif (p.skillCooldown or 0) <= 0 and p.armedSkill == "AeroGyro" then
					p.armedSkill = ""
					p.skillCooldown = cdTurns
					RoundManager._usedSkillThisTurn = true
					syncMarbleSkillAttrs(p)
					RoundManager._lastMessage = p.name .. " ลูกปั่นมุดหลุม!"
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed, { skillId = "AeroGyro", powerMult = pMult })
					MarbleVFX:FireAllClients("Skill", m.Position, { skillId = "AeroGyro", action = "Launch" })
				elseif (p.skillCooldown or 0) <= 0 and p.armedSkill == "CrescentWave" then
					p.armedSkill = ""
					p.skillCooldown = cdTurns
					RoundManager._usedSkillThisTurn = true
					syncMarbleSkillAttrs(p)
					RoundManager._lastMessage = p.name .. " เตรียมคลื่นดาบจันทรา!"
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed * 1.08, { skillId = "CrescentWave", powerMult = pMult })
					MarbleVFX:FireAllClients("Skill", m.Position, {
						skillId = "CrescentWave",
						action = "Launch",
						dir = { dirVec.X, 0, dirVec.Z },
					})
				else
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed)
				end
			end

			if active.isBot then
				if (active.skillCooldown or 0) <= 0 and RoundManager._rng:NextNumber() < 0.55 then
					local sid = active.skillId
					local skillCfg = getSkillConfigForStyle(active.style)
					local cdTurns = (skillCfg and skillCfg.cooldownTurns) or 2
					if sid == "GoldenAegis" and not active.shieldActive and not active.isHunter then
						active.shieldActive = true
						active.skillCooldown = cdTurns
						RoundManager._usedSkillThisTurn = true
						syncMarbleSkillAttrs(active)
						MarbleVFX:FireAllClients("Skill", marble.Position, { skillId = "GoldenAegis", action = "Activate" })
						broadcastState()
					elseif sid == "CrimsonDrive" or sid == "ThunderFlash" or sid == "TidalCurve"
						or sid == "SolarNova" or sid == "ShadowSplit" or sid == "RubberRicochet"
						or sid == "AeroGyro" or sid == "CrescentWave"
						or (sid == "VoidVortex" and active.isHunter) or (sid == "JadeBrake" and not active.isHunter) then
						active.armedSkill = sid
						syncMarbleSkillAttrs(active)
						broadcastState()
					end
				end
				task.wait(1.3)
				if not active.eliminated and not active.left and marble.Parent then
					local targetPos = ArenaGridManager.GetHoleCenter()
					if active.isHunter then
						for _, other in RoundManager._participants do
							if other ~= active and not other.eliminated and not other.left and other.marble and other.marble.Parent then
								if RoundManager._activeTeamMode and other.teamId and other.teamId > 0 and other.teamId == active.teamId then
									continue
								end
								targetPos = other.marble.Position
								break
							end
						end
					end
					local flat = Vector3.new(targetPos.X - marble.Position.X, 0, targetPos.Z - marble.Position.Z)
					local yaw = (flat.Magnitude > 0.05) and math.atan2(flat.X, flat.Z) or math.pi
					if active.armedSkill == "TidalCurve" then
						-- Pre-aim slightly opposite the curve direction so the curve bends onto target!
						yaw -= (active.curveSign or 1) * 0.36
					end
					local botPitch = math.rad(3)
					local cp = math.cos(botPitch)
					local dir = Vector3.new(math.sin(yaw) * cp, math.sin(botPitch), math.cos(yaw) * cp).Unit
					local finalDir, grade, speedMult = applyAccuracyDeviation(dir, rollBotAccuracyError())
					local nudgeSpeed = (20 + RoundManager._rng:NextNumber() * 14) * speedMult
					launchWithArmedSkill(active, marble, finalDir, nudgeSpeed)
					MarbleSFX:FireAllClients("Flick", marble.Position, grade)
				else
					MarblePhysicsService.SetMarbleHover(marble, false)
				end
			else
				local elapsed = 0
				local lastBroadcast = 0
				while elapsed < ArenaConfig.TurnDuration do
					if active.left or active.eliminated or not active.player or not active.player.Parent then
						active.left = true
						break
					end
					if RoundManager._pendingFlick then
						break
					end
					local dt = task.wait(0.05)
					if os.clock() >= (RoundManager._chronoPauseUntil or 0) then
						elapsed += dt
					end
					lastBroadcast += dt
					RoundManager._timeLeft = math.max(0, ArenaConfig.TurnDuration - elapsed)
					if lastBroadcast >= 0.25 then
						lastBroadcast = 0
						broadcastState()
					end
				end

				if active.left or active.eliminated then
					MarblePhysicsService.SetMarbleHover(marble, false)
					winner = checkRoundWinner()
					continue
				end

				if RoundManager._pendingFlick and marble.Parent then
					local f = RoundManager._pendingFlick
					RoundManager._pendingFlick = nil
					MarblePhysicsService.UpdateMarbleAimPose(marble, f.dir)
					local finalDir, grade, speedMult = applyAccuracyDeviation(f.dir, f.accuracyError or 0)
					local speed = (ArenaConfig.MinLaunchSpeed + f.power * (ArenaConfig.MaxLaunchSpeed - ArenaConfig.MinLaunchSpeed)) * speedMult
					launchWithArmedSkill(active, marble, finalDir, speed)
					MarbleSFX:FireAllClients("Flick", marble.Position, grade)
				else
					active.armedSkill = ""
					syncMarbleSkillAttrs(active)
					if (active.skillCooldown or 0) > 0 then
						active.skillCooldown = math.max(0, active.skillCooldown - 1)
					end
					MarblePhysicsService.SetMarbleHover(marble, false)
					if active.isHunter then
						active.isHunter = false
						syncMarbleSkillAttrs(active)
						RoundManager._lastMessage = active.name .. " หมดเวลา! หลุดสถานะอี (ต้องกลับมาลงหลุมใหม่)"
					else
						RoundManager._lastMessage = active.name .. " หมดเวลาเทิร์น"
					end
					broadcastState()
					task.wait(0.75)
					winner = checkRoundWinner()
					continue
				end
			end

			RoundManager._phase = "WaitMarblesStop"
			RoundManager._timeLeft = ArenaConfig.WaitStopTimeout
			broadcastState()

			local waitElapsed = 0
			local lastBroadcast = 0
			local holeXZForSkill = Vector2.new(ArenaGridManager.GetHoleCenter().X, ArenaGridManager.GetHoleCenter().Z)
			while waitElapsed < ArenaConfig.WaitStopTimeout do
				local dt = task.wait(0.1)
				waitElapsed += dt
				lastBroadcast += dt
				RoundManager._timeLeft = math.max(0, ArenaConfig.WaitStopTimeout - waitElapsed)

				-- Auto-trigger pre-armed VoidVortex mid-flight (or bot JadeBrake near hole)
				if active and not active.eliminated and not active.left and marble and marble.Parent and (active.skillCooldown or 0) <= 0 then
					if active.armedSkill == "VoidVortex" and waitElapsed >= 0.55 then
						triggerVoidVortex(active, marble)
					elseif active.isBot and active.armedSkill == "JadeBrake" and waitElapsed >= 0.35 then
						local dHole = (Vector2.new(marble.Position.X, marble.Position.Z) - holeXZForSkill).Magnitude
						if dHole <= 1.25 then
							MarblePhysicsService.BrakeMarble(marble)
							active.armedSkill = ""
							active.skillCooldown = ArenaConfig.SkillCooldownTurns or 2
							RoundManager._usedSkillThisTurn = true
							syncMarbleSkillAttrs(active)
							MarbleSFX:FireAllClients("Clink", marble.Position, 38)
							MarbleVFX:FireAllClients("Skill", marble.Position, { skillId = "JadeBrake", action = "Brake" })
							broadcastState()
						end
					end
				end

				if waitElapsed >= 0.4 and MarblePhysicsService.AreAllMarblesStopped() then
					break
				end
				if lastBroadcast >= 0.25 then
					lastBroadcast = 0
					broadcastState()
				end
			end

			if active and active.armedSkill ~= "" then
				active.armedSkill = ""
				syncMarbleSkillAttrs(active)
			end
			if active and (active.skillCooldown or 0) > 0 and not RoundManager._usedSkillThisTurn then
				active.skillCooldown = math.max(0, active.skillCooldown - 1)
			end

			MarblePhysicsService.StopAllMarbles()
			if active and not active.eliminated and not active.left and marble and marble.Parent then
				local okW, wDir = MarblePhysicsService.ConsumeCrescentWave(marble)
				if okW then
					triggerCrescentWaveSlash(active, marble.Position, wDir)
				end
			end
			if not RoundManager._sankInHoleThisTurn and active and not active.eliminated and not active.left and marble and marble.Parent and MarblePhysicsService.IsMarbleInHole(marble) then
				handleMarbleScored(marble)
			end
			enforceAntiCamp()

			if RoundManager._wasHunterAtTurnStart and active.isHunter and not active.eliminated and not active.left then
				if not RoundManager._hunterHitThisTurn and not RoundManager._sankInHoleThisTurn then
					active.isHunter = false
					syncMarbleSkillAttrs(active)
					if not RoundManager._chronoExtraTurn then
						RoundManager._extraTurn = false
					end
					RoundManager._lastMessage = active.name .. " ยิงพลาด! หลุดสถานะอี (ต้องกลับมาลงหลุมใหม่)"
					broadcastState()
					task.wait(0.75)
				end
			end

			winner = checkRoundWinner()
			if winner == false and RoundManager._extraTurn and not active.eliminated and not active.left then
				local maxExtra = ArenaConfig.MaxExtraTurnsPerTurn or 2
				if RoundManager._chronoExtraTurn then
					keepCurrent = true
					RoundManager._chronoExtraTurn = false
				elseif extraTurnStreak < maxExtra then
					keepCurrent = true
					extraTurnStreak += 1
				else
					keepCurrent = false
					extraTurnStreak = 0
					RoundManager._lastMessage = string.format("%s ครบโควต้าดีดต่อ %d ครั้ง — สลับตา!", active.name, maxExtra)
					broadcastState()
					task.wait(0.6)
				end
			end
		end

		RoundManager._phase = "RoundEnd"
		RoundManager._activeParticipant = nil
		for _, p in RoundManager._participants do
			if p.player and not p.isBot and not p.left then
				AnalyticsTracker.LogStep(p.player, 4, "CompleteFirstMatch")
				PlayerDataService.IncrementQuest(p.player, "play_2", 1)
			end
		end
		if winner and winner.isTeamWin then
			for _, p in RoundManager._participants do
				if p.teamId == winner.teamId then
					RoundManager._winsByKey[p.key] = (RoundManager._winsByKey[p.key] or 0) + 1
					if p.player and not p.isBot then
						PlayerDataService.RecordWin(p.player)
						PlayerDataService.IncrementQuest(p.player, "win_1", 1)
						PlayerDataService.AddCoins(p.player, GachaConfig.Rewards.RoundWin)
						PlayerDataService.SaveNow(p.player)
						GachaService.PushProfile(p.player, string.format("+%d เหรียญ • ชนะยกทีม (%s)! 🏆", GachaConfig.Rewards.RoundWin, winner.name), Color3.fromRGB(255, 224, 68))
					end
				end
			end
		elseif winner and winner.key then
			RoundManager._winsByKey[winner.key] = (RoundManager._winsByKey[winner.key] or 0) + 1
			if winner.player and not winner.isBot then
				PlayerDataService.RecordWin(winner.player)
				PlayerDataService.IncrementQuest(winner.player, "win_1", 1)
				PlayerDataService.AddCoins(winner.player, GachaConfig.Rewards.RoundWin)
				PlayerDataService.SaveNow(winner.player)
				GachaService.PushProfile(winner.player, string.format("+%d เหรียญ • ชนะรอบที่ %d! 🏆", GachaConfig.Rewards.RoundWin, RoundManager._roundNumber), Color3.fromRGB(255, 224, 68))
			end
		end
		for _, p in RoundManager._participants do
			if p.player and not p.isBot and not p.left then
				PlayerDataService.SaveNow(p.player)
				GachaService.PushProfile(p.player)
			end
		end
		RoundManager._winnerName = (winner and winner.name) or "ไม่มีผู้ชนะ"
		RoundManager._lastMessage = "ผู้ชนะรอบนี้: " .. RoundManager._winnerName
		RoundManager._timeLeft = ArenaConfig.IntermissionDuration
		LobbyTowerService.EnsureAllInLobby(getReadyPlayerList())
		broadcastState()

		local inter = 0
		while inter < ArenaConfig.IntermissionDuration do
			local dt = task.wait(0.25)
			inter += dt
			RoundManager._timeLeft = math.max(0, ArenaConfig.IntermissionDuration - inter)
			broadcastState()
		end
	end
end

return RoundManager
