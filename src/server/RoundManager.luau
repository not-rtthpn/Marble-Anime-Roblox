local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local MapRegistry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapRegistry"))
local ArenaGridManager = require(script.Parent:WaitForChild("ArenaGridManager"))
local MapManager = require(script.Parent:WaitForChild("MapManager"))
local MarblePhysicsService = require(script.Parent:WaitForChild("MarblePhysicsService"))
local TempleDogService = require(script.Parent:WaitForChild("TempleDogService"))
local PortalService = require(script.Parent:WaitForChild("PortalService"))
local SchoolBallService = require(script.Parent:WaitForChild("SchoolBallService"))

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
local LobbyAction = Remotes:WaitForChild("LobbyAction")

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
RoundManager._wasHunterAtTurnStart = false
RoundManager._hunterHitThisTurn = false
RoundManager._sankInHoleThisTurn = false
RoundManager._hitVictimsThisTurn = {}
RoundManager._winnerName = nil
RoundManager._lastMessage = ""
RoundManager._rng = Random.new()
RoundManager._mapVotes = {} -- [userIdStr] = mapId
RoundManager._studioSoloEnabled = false
RoundManager._practiceBotsRequested = false
RoundManager._lobbyReadyByKey = {} -- [userIdStr] = boolean
RoundManager._parryActiveUntil = {} -- [key] = os.clock() end
RoundManager._parryCooldownUntil = {} -- [key] = os.clock() end
RoundManager._parrySeq = {} -- [key] = int token
RoundManager._feintCooldownUntil = {} -- [key] = os.clock() end
RoundManager._preferredStyleByKey = {} -- [key] = styleIdx (1..5)
RoundManager._usedSkillThisTurn = false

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

local function buildStateSnapshot()
	local board = {}
	for idx, p in RoundManager._participants do
		table.insert(board, {
			key = p.key,
			userId = p.userId,
			name = p.name,
			score = p.score,
			wins = RoundManager._winsByKey[p.key] or 0,
			hearts = p.hearts or (ArenaConfig.MaxHearts or 3),
			maxHearts = p.maxHearts or (ArenaConfig.MaxHearts or 3),
			isHunter = p.isHunter,
			eliminated = p.eliminated or p.left,
			isBot = p.isBot,
			turnOrder = idx,
			color = { p.color.R, p.color.G, p.color.B },
			styleName = (p.style and p.style.name) or "CatsEye_Ruby",
			skillId = p.skillId or "CrimsonDrive",
			skillCooldown = p.skillCooldown or 0,
			armedSkill = p.armedSkill or "",
			curveSign = p.curveSign or 1,
			shieldActive = (p.shieldActive == true),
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

	local nowClock = os.clock()
	local parryCdLeft = {}
	local parryActLeft = {}
	local feintCdLeft = {}
	for _, p in RoundManager._participants do
		local k = p.key
		local cd = (RoundManager._parryCooldownUntil[k] or 0) - nowClock
		if cd > 0 then parryCdLeft[k] = cd end
		local act = (RoundManager._parryActiveUntil[k] or 0) - nowClock
		if act > 0 then parryActLeft[k] = act end
		local fcd = (RoundManager._feintCooldownUntil[k] or 0) - nowClock
		if fcd > 0 then feintCdLeft[k] = fcd end
	end

	local mapInfo = MapManager.GetActiveMapInfo()
	local active = RoundManager._activeParticipant

	local lobbyPlayers = {}
	local allPlrs = Players:GetPlayers()
	table.sort(allPlrs, function(a, b)
		return a.UserId < b.UserId
	end)
	local readyLoadedCount = 0
	local loadedCount = 0
	for idx, plr in allPlrs do
		local k = tostring(plr.UserId)
		local prefIdx = RoundManager._preferredStyleByKey[k]
		local styleIdx = (type(prefIdx) == "number" and prefIdx >= 1 and prefIdx <= 5) and prefIdx or (((idx - 1) % 5) + 1)
		local st = ArenaConfig.MarbleStyles[styleIdx] or ArenaConfig.MarbleStyles[1]
		local sk = getSkillConfigForStyle(st)
		local isReady = (RoundManager._lobbyReadyByKey[k] == true)
		local isLoaded = (RoundManager._readyPlayers[plr] == true)
		if isLoaded then
			loadedCount += 1
			if isReady then
				readyLoadedCount += 1
			end
		end
		table.insert(lobbyPlayers, {
			key = k,
			userId = plr.UserId,
			name = plr.DisplayName,
			styleIdx = styleIdx,
			styleName = st.name,
			skillId = sk and sk.id or "CrimsonDrive",
			skillThName = sk and sk.thName or "คริมสันไดรฟ์",
			color = { st.primary.R, st.primary.G, st.primary.B },
			wins = RoundManager._winsByKey[k] or 0,
			ready = isReady,
			loaded = isLoaded,
		})
	end
	local lobbyReadyCopy = {}
	for k, v in RoundManager._lobbyReadyByKey do
		if v then
			lobbyReadyCopy[k] = true
		end
	end

	return {
		round = RoundManager._roundNumber,
		phase = RoundManager._phase,
		timeLeft = math.max(0, RoundManager._timeLeft),
		turnUserId = active and active.userId or 0,
		turnKey = active and active.key or "",
		turnName = active and active.name or "",
		turnIsHunter = active and active.isHunter or false,
		winnerName = RoundManager._winnerName or "",
		message = RoundManager._lastMessage,
		mapId = mapInfo and mapInfo.id or MapRegistry.GetDefaultId(),
		mapName = mapInfo and mapInfo.name or (ArenaConfig.MapName or "ลานดินวัดไทย"),
		mapOptions = MapRegistry.GetClientList(),
		mapVoteCounts = voteCounts,
		mapVotesByKey = votesByKey,
		parryCooldownLeft = parryCdLeft,
		parryActiveLeft = parryActLeft,
		feintCooldownLeft = feintCdLeft,
		preferredStyles = prefCopy,
		lobbyPlayers = lobbyPlayers,
		lobbyReadyByKey = lobbyReadyCopy,
		canPracticeBots = (loadedCount <= 1) or RunService:IsStudio(),
		minPlayers = ArenaConfig.MinPlayersToStart or 2,
		maxPlayers = ArenaConfig.MaxPlayersPerMatch or 6,
		readyCount = readyLoadedCount,
		introDuration = RoundManager._introDuration,
		holeCenter = ArenaGridManager.GetHoleCenter(),
		lagSubmitted = lagSubmittedCopy,
		scoreboard = board,
	}
end

local function broadcastState()
	GameStateUpdate:FireAllClients(buildStateSnapshot())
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

local function markPlayerReady(player: Player)
	if not player or not player.Parent then return end
	setReplicationFocus(player, nil)
	RoundManager._readyPlayers[player] = true
	if RoundManager._phase == "Lobby" then
		broadcastState()
	else
		GameStateUpdate:FireClient(player, buildStateSnapshot())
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

local function setupParticipants()
	RoundManager._participants = {}
	RoundManager._participantsByKey = {}

	local humans = getReadyPlayerList()
	local maxPerMatch = ArenaConfig.MaxPlayersPerMatch or 6
	local numHumans = #humans
	local takeCount = math.min(numHumans, maxPerMatch)

	local usedBotStyles = {}
	for i = 1, takeCount do
		local idx = ((RoundManager._rotationOffset + i - 1) % numHumans) + 1
		local plr = humans[idx]
		local key = tostring(plr.UserId)
		local prefIdx = RoundManager._preferredStyleByKey[key]
		local styleIdx = (type(prefIdx) == "number" and prefIdx >= 1 and prefIdx <= #ArenaConfig.MarbleStyles)
			and prefIdx
			or (((i - 1) % 5) + 1)
		usedBotStyles[styleIdx] = true
		local style = ArenaConfig.MarbleStyles[styleIdx]
		local skillCfg = getSkillConfigForStyle(style)
		local p = {
			key = key,
			userId = plr.UserId,
			player = plr,
			name = plr.DisplayName,
			isBot = false,
			slotIdx = i,
			style = style,
			color = style.primary,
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
	end

	if numHumans > maxPerMatch then
		RoundManager._rotationOffset = (RoundManager._rotationOffset + 1) % numHumans
	else
		RoundManager._rotationOffset = 0
	end

	if #RoundManager._participants == 1 and (RoundManager._practiceBotsRequested or (RunService:IsStudio() and RoundManager._studioSoloEnabled)) then
		local botStyleCursor = 1
		for b = 1, 2 do
			local slot = b + 1
			local key = "BOT_" .. b
			while usedBotStyles[botStyleCursor] and botStyleCursor < 5 do
				botStyleCursor += 1
			end
			usedBotStyles[botStyleCursor] = true
			local style = ArenaConfig.MarbleStyles[botStyleCursor]
			botStyleCursor = (botStyleCursor % 5) + 1
			local skillCfg = getSkillConfigForStyle(style)
			local bot = {
				key = key,
				userId = -b,
				player = nil,
				name = "บอท " .. b,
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
		RoundManager._extraTurn = true
		RoundManager._lastMessage = active.name .. " ลงหลุม! เป็นอี (+1 แต้ม, ดีดต่อ)"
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

local function handleMarbleHit(m1: BasePart, m2: BasePart)
	if RoundManager._phase ~= "WaitMarblesStop" then return end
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

	local victimPos = victimMarble.Position
	local attackerMarble = (victimMarble == m1) and m2 or m1
	local isCrimsonHit = MarblePhysicsService.HasCrimsonBoost(attackerMarble)
	if isCrimsonHit then
		MarbleVFX:FireAllClients("Skill", victimPos, { skillId = "CrimsonDrive", action = "Impact" })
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
			victimMarble.AssemblyLinearVelocity = Vector3.new(dir.X * 14, 2.0, dir.Z * 14)
			attackerMarble.AssemblyLinearVelocity = Vector3.new(-dir.X * 24, 3.0, -dir.Z * 24)
		end
		RoundManager._lastMessage = victim.name .. " เกราะทองคำกันไว้ได้! (Golden Aegis!)"
		MarbleSFX:FireAllClients("Clink", victimPos, 55)
		MarbleVFX:FireAllClients("Skill", victimPos, { skillId = "GoldenAegis", action = "Break" })
		broadcastState()
		return
	end

	if active.isHunter then
		RoundManager._hunterHitThisTurn = true
		if victim.isHunter then
			victim.isHunter = false
			RoundManager._extraTurn = true
			RoundManager._lastMessage = active.name .. " ปลดอีของ " .. victim.name .. "! (ดีดต่อ)"
			MarbleSFX:FireAllClients("Clink", victimPos)
			MarbleVFX:FireAllClients("Damage", victimPos, { victim.color.R, victim.color.G, victim.color.B })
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
				setReplicationFocus(victim.player, nil)
			end

			active.score += 2
			RoundManager._extraTurn = true
			RoundManager._lastMessage = active.name .. " ดีด " .. victim.name .. " แตก!" .. parryFailedTag .. " (+2 แต้ม, ดีดต่อ)"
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
			broadcastState()
		else
			-- Give surviving victim marble a smooth escape roll away from shooter so it can roll into cover!
			local attackerMarble = (victimMarble == m1) and m2 or m1
			if attackerMarble and attackerMarble.Parent and victimMarble.Parent and not victimMarble.Anchored then
				local away = Vector3.new(victimPos.X - attackerMarble.Position.X, 0, victimPos.Z - attackerMarble.Position.Z)
				local curVel = victimMarble.AssemblyLinearVelocity
				local curPlanar = Vector2.new(curVel.X, curVel.Z).Magnitude
				local knockSpd = isCrimsonHit and 34 or 22
				if away.Magnitude > 0.05 and curPlanar < knockSpd then
					local dir = away.Unit
					victimMarble.AssemblyLinearVelocity = Vector3.new(dir.X * knockSpd, math.max(curVel.Y, isCrimsonHit and 4.0 or 2.5), dir.Z * knockSpd)
				end
			end
			active.score += 1
			RoundManager._extraTurn = true
			RoundManager._lastMessage = string.format("%s ยิงโดน %s!%s (เหลือ ♥%d, +1 แต้ม, ดีดต่อ)", active.name, victim.name, parryFailedTag, remaining)
			MarbleSFX:FireAllClients("Capture", victimPos)
			MarbleVFX:FireAllClients("Damage", victimPos, { victim.color.R, victim.color.G, victim.color.B })
			broadcastState()
		end
	elseif victim.isHunter then
		victim.isHunter = false
		RoundManager._extraTurn = true
		RoundManager._lastMessage = active.name .. " ชนปลดอีของ " .. victim.name .. "!"
		MarbleSFX:FireAllClients("Clink", victimPos)
		MarbleVFX:FireAllClients("Damage", victimPos, { victim.color.R, victim.color.G, victim.color.B })
		broadcastState()
	end
end

local function checkRoundWinner()
	local alive = getAliveParticipants()
	if #alive == 1 and #RoundManager._participants > 1 then
		return alive[1]
	end
	if #alive == 0 then
		return nil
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

function RoundManager.Start()
	if RoundManager._running then return end
	RoundManager._running = true

	MarblePhysicsService.OnMarbleScored(handleMarbleScored)
	MarblePhysicsService.OnMarbleHit(handleMarbleHit)

	for _, plr in Players:GetPlayers() do
		setReplicationFocus(plr, nil)
		watchPlayerPresence(plr)
	end
	Players.PlayerAdded:Connect(function(plr)
		setReplicationFocus(plr, nil)
		watchPlayerPresence(plr)
	end)

	Players.PlayerRemoving:Connect(function(plr)
		RoundManager._readyPlayers[plr] = nil
		local key = tostring(plr.UserId)
		RoundManager._mapVotes[key] = nil
		RoundManager._lobbyReadyByKey[key] = nil
		local p = RoundManager._participantsByKey[key]
		if p then
			p.left = true
			if p.marble then
				MarblePhysicsService.RemoveMarble(p.marble)
			end
		end
		if RoundManager._phase == "Lobby" then
			broadcastState()
		end
	end)

	VoteMap.OnServerEvent:Connect(function(player: Player, mapId: any)
		if RoundManager._phase ~= "MapVote" then return end
		if type(mapId) ~= "string" then return end
		if not MapRegistry.GetById(mapId) then return end
		RoundManager._mapVotes[tostring(player.UserId)] = mapId
		broadcastState()
	end)

	RequestStudioSolo.OnServerEvent:Connect(function(_player: Player)
		if not RunService:IsStudio() then return end
		RoundManager._studioSoloEnabled = true
		RoundManager._practiceBotsRequested = true
	end)

	LobbyAction.OnServerEvent:Connect(function(player: Player, action: any)
		if RoundManager._phase ~= "Lobby" then return end
		if type(action) ~= "string" then return end
		local key = tostring(player.UserId)
		if action == "ToggleReady" then
			RoundManager._lobbyReadyByKey[key] = not (RoundManager._lobbyReadyByKey[key] == true)
			broadcastState()
		elseif action == "StartPracticeBots" then
			if #getReadyPlayerList() <= 1 or RunService:IsStudio() then
				RoundManager._practiceBotsRequested = true
				if RunService:IsStudio() then
					RoundManager._studioSoloEnabled = true
				end
				broadcastState()
			end
		end
	end)

	RequestParry.OnServerEvent:Connect(function(player: Player)
		if RoundManager._phase ~= "PlayerTurn" and RoundManager._phase ~= "WaitMarblesStop" then return end
		local key = tostring(player.UserId)
		local p = RoundManager._participantsByKey[key]
		if not p or p.isBot or p.eliminated or p.left then return end
		local active = RoundManager._activeParticipant
		if active and active.key == key then return end -- Only non-active players can parry!

		local now = os.clock()
		if now < (RoundManager._parryCooldownUntil[key] or 0) then return end

		local cdSec = ArenaConfig.ParryCooldown or 30
		local winSec = ArenaConfig.ParryWindow or 3.5
		RoundManager._parryCooldownUntil[key] = now + cdSec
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
				RoundManager._lastMessage = p.name .. " ปัดป้องวืด! (FAIL!)"
				broadcastState()
			end
		end)
	end)

	local function triggerVoidVortex(p: any, marble: BasePart)
		if not p or not marble or not marble.Parent then return end
		local skillCfg = getSkillConfigForStyle(p.style)
		local cdTurns = (skillCfg and skillCfg.cooldownTurns) or (ArenaConfig.SkillCooldownTurns or 2)
		local radius = ArenaConfig.VoidVortexRadius or 11.5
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
						local pullSpd = math.clamp(dist * 2.3, 14, 26)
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
			or (p.name .. " เปิดหลุมดำดูด! (Void Vortex!)")
		MarbleSFX:FireAllClients("Hole", center)
		MarbleVFX:FireAllClients("Skill", center, { skillId = "VoidVortex", action = "Pull", targets = targets })
		broadcastState()
	end

	ActivateSkill.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
		local key = tostring(player.UserId)
		local actName = (type(action) == "string") and action or "Use"

		if actName == "SelectStyle" then
			if not isFiniteNumber(arg) then return end
			local styleIdx = math.clamp(math.floor(arg), 1, 5)
			RoundManager._preferredStyleByKey[key] = styleIdx
			local p = RoundManager._participantsByKey[key]
			if p and not p.isBot and not p.eliminated and not p.left then
				local canSwapLive = (RoundManager._phase == "LagPhase" and not RoundManager._lagSubmitted[key])
					or (RoundManager._phase == "PlayerTurn" and RoundManager._activeParticipant == p and RoundManager._pendingFlick == nil)
				if canSwapLive then
					local newStyle = ArenaConfig.MarbleStyles[styleIdx]
					local skillCfg = getSkillConfigForStyle(newStyle)
					p.style = newStyle
					p.color = newStyle.primary
					p.skillId = skillCfg and skillCfg.id or "CrimsonDrive"
					p.armedSkill = ""
					if p.marble and p.marble.Parent then
						MarblePhysicsService.RestyleMarble(p.marble, newStyle)
					end
					syncMarbleSkillAttrs(p)
				end
			end
			broadcastState()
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
		local cdTurns = (skillCfg and skillCfg.cooldownTurns) or (ArenaConfig.SkillCooldownTurns or 2)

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
				RoundManager._lastMessage = p.name .. " ใช้หยกเบรกสั่งตาย! (Jade Brake!)"
				MarbleSFX:FireAllClients("Clink", marble.Position, 38)
				MarbleVFX:FireAllClients("Skill", marble.Position, { skillId = "JadeBrake", action = "Brake" })
				broadcastState()
			elseif skillId == "VoidVortex" then
				triggerVoidVortex(p, marble)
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

	RequestFlick.OnServerEvent:Connect(function(player: Player, dirX: any, dirY: any, dirZ: any, power: any)
		if not isFiniteNumber(dirX) or not isFiniteNumber(dirY) or not isFiniteNumber(dirZ) or not isFiniteNumber(power) then return end
		local rawDir = Vector3.new(dirX, dirY, dirZ)
		local horizMag = Vector2.new(rawDir.X, rawDir.Z).Magnitude
		if horizMag < 0.01 then return end
		local clampedPower = math.clamp(power, 0.08, 1.0)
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
				local speed = ArenaConfig.MinLaunchSpeed + clampedPower * (ArenaConfig.MaxLaunchSpeed - ArenaConfig.MinLaunchSpeed)
				MarblePhysicsService.LaunchMarble(marble, dir * speed)
				MarbleSFX:FireAllClients("Flick", marble.Position)
			end
			broadcastState()
			return
		end

		if RoundManager._phase ~= "PlayerTurn" then return end
		local active = RoundManager._activeParticipant
		if not active or active.isBot or active.player ~= player then return end
		if RoundManager._pendingFlick ~= nil then return end
		RoundManager._pendingFlick = { dir = dir, power = clampedPower }
	end)

	local function hasEnoughPlayers(): boolean
		local ready = #getReadyPlayerList()
		local minP = ArenaConfig.MinPlayersToStart or 2
		if ready >= minP then
			return true
		end
		if (RoundManager._practiceBotsRequested or (RunService:IsStudio() and RoundManager._studioSoloEnabled)) and ready >= 1 then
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
		table.clear(RoundManager._lobbyReadyByKey)
		RoundManager._practiceBotsRequested = false
		RoundManager._studioSoloEnabled = false
		RoundManager._participants = {}
		RoundManager._participantsByKey = {}
		RoundManager._activeParticipant = nil
		MarblePhysicsService.ResetRound()

		RoundManager._phase = "Lobby"
		local minP = ArenaConfig.MinPlayersToStart or 2
		local maxP = ArenaConfig.MaxPlayersPerMatch or 6
		local fastDur = ArenaConfig.LobbyAllReadyDuration or 2.5
		local readyDur = ArenaConfig.LobbyCountdownDuration or 5.0
		local autoDur = ArenaConfig.LobbyAutoStartDuration or 15.0
		local countdownLeft: number? = nil
		local lobbyBroadcastAcc = 0.25

		while true do
			local connected = getReadyPlayerList()
			local count = #connected
			if (RoundManager._practiceBotsRequested or (RunService:IsStudio() and RoundManager._studioSoloEnabled)) and count >= 1 then
				RoundManager._timeLeft = 0
				break
			end

			local readyPressed = 0
			for _, plr in connected do
				if RoundManager._lobbyReadyByKey[tostring(plr.UserId)] then
					readyPressed += 1
				end
			end

			if count < minP then
				countdownLeft = nil
				RoundManager._timeLeft = 0
				RoundManager._lastMessage = string.format("รอผู้เล่นเข้าห้อง... (%d/%d คน • สูงสุด %d คน)", count, minP, maxP)
			else
				local capDur = autoDur
				local statusPrefix = string.format("เลือกลูกแก้วแล้วกดพร้อม! (%d/%d พร้อม)", readyPressed, count)
				if readyPressed >= count then
					capDur = fastDur
					statusPrefix = "ทุกคนพร้อมแล้ว! เตรียมโหวตแมพ"
				elseif readyPressed >= minP then
					capDur = readyDur
					statusPrefix = string.format("พร้อมครบเกณฑ์ (%d/%d)! กำลังจะเริ่ม", readyPressed, count)
				end

				if countdownLeft == nil or countdownLeft > capDur then
					countdownLeft = capDur
				end
				RoundManager._timeLeft = math.max(0, countdownLeft)
				RoundManager._lastMessage = statusPrefix
				if countdownLeft <= 0 then
					break
				end
			end

			if lobbyBroadcastAcc >= 0.25 then
				lobbyBroadcastAcc = 0
				broadcastState()
			end
			local dt = task.wait(0.1)
			lobbyBroadcastAcc += dt
			if countdownLeft ~= nil then
				countdownLeft = math.max(0, countdownLeft - dt)
			end
		end

		-- Map Selection / Voting Phase before every round
		table.clear(RoundManager._mapVotes)
		RoundManager._phase = "MapVote"
		local voteDur = ArenaConfig.MapVoteDuration or 8
		RoundManager._timeLeft = voteDur
		RoundManager._lastMessage = "โหวตเลือกแมพที่จะเล่น!"
		broadcastState()

		local voteElapsed = 0
		local voteBroadcast = 0
		while voteElapsed < voteDur do
			if not hasEnoughPlayers() then
				break
			end
			local readyPlayers = getReadyPlayerList()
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

		if not hasEnoughPlayers() then
			continue
		end

		local chosenMapId = pickWinningMapId()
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
		RoundManager._wasHunterAtTurnStart = false
		RoundManager._hunterHitThisTurn = false
		RoundManager._sankInHoleThisTurn = false
		table.clear(RoundManager._hitVictimsThisTurn)
		table.clear(RoundManager._parryActiveUntil)
		table.clear(RoundManager._parryCooldownUntil)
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
		setupParticipants()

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
					local speed = 22 + RoundManager._rng:NextNumber() * 10
					MarblePhysicsService.LaunchMarble(marble, dir * speed)
					MarbleSFX:FireAllClients("Flick", marble.Position)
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
			task.wait(1.2)
		end

		RoundManager._turnIndex = 0
		local winner = false
		local keepCurrent = false
		while winner == false do
			local active
			if keepCurrent and RoundManager._activeParticipant and not RoundManager._activeParticipant.eliminated and not RoundManager._activeParticipant.left then
				active = RoundManager._activeParticipant
			else
				active = advanceTurnIndex()
			end
			keepCurrent = false

			if not active then
				winner = nil
				break
			end

			RoundManager._activeParticipant = active
			RoundManager._pendingFlick = nil
			RoundManager._extraTurn = false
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
				local cdTurns = (skillCfg and skillCfg.cooldownTurns) or (ArenaConfig.SkillCooldownTurns or 2)
				if (p.skillCooldown or 0) <= 0 and p.armedSkill == "CrimsonDrive" then
					p.armedSkill = ""
					p.skillCooldown = cdTurns
					RoundManager._usedSkillThisTurn = true
					syncMarbleSkillAttrs(p)
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed, { skillId = "CrimsonDrive" })
					MarbleVFX:FireAllClients("Skill", m.Position, {
						skillId = "CrimsonDrive",
						action = "Launch",
						dir = { dirVec.X, dirVec.Y, dirVec.Z },
					})
				elseif (p.skillCooldown or 0) <= 0 and p.armedSkill == "TidalCurve" then
					local cSign = p.curveSign or 1
					p.armedSkill = ""
					p.skillCooldown = cdTurns
					RoundManager._usedSkillThisTurn = true
					syncMarbleSkillAttrs(p)
					MarblePhysicsService.LaunchMarble(m, dirVec * baseSpeed, { skillId = "TidalCurve", curveSign = cSign })
					MarbleVFX:FireAllClients("Skill", m.Position, {
						skillId = "TidalCurve",
						action = "Launch",
						curveSign = cSign,
						ownerKey = p.key,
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
					elseif sid == "CrimsonDrive" or sid == "TidalCurve" or (sid == "VoidVortex" and active.isHunter) or (sid == "JadeBrake" and not active.isHunter) then
						active.armedSkill = sid
						syncMarbleSkillAttrs(active)
						broadcastState()
					end
				end
				task.wait(0.8)
				if not active.eliminated and not active.left and marble.Parent then
					local targetPos = ArenaGridManager.GetHoleCenter()
					if active.isHunter then
						for _, other in RoundManager._participants do
							if other ~= active and not other.eliminated and not other.left and other.marble and other.marble.Parent then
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
					local nudgeSpeed = 20 + RoundManager._rng:NextNumber() * 14
					launchWithArmedSkill(active, marble, dir, nudgeSpeed)
					MarbleSFX:FireAllClients("Flick", marble.Position)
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
					elapsed += dt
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
					local speed = ArenaConfig.MinLaunchSpeed + f.power * (ArenaConfig.MaxLaunchSpeed - ArenaConfig.MinLaunchSpeed)
					launchWithArmedSkill(active, marble, f.dir, speed)
					MarbleSFX:FireAllClients("Flick", marble.Position)
				else
					active.armedSkill = ""
					syncMarbleSkillAttrs(active)
					if (active.skillCooldown or 0) > 0 then
						active.skillCooldown = math.max(0, active.skillCooldown - 1)
					end
					MarblePhysicsService.SetMarbleHover(marble, false)
					if active.isHunter then
						active.isHunter = false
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
			if not RoundManager._sankInHoleThisTurn and active and not active.eliminated and not active.left and marble and marble.Parent and MarblePhysicsService.IsMarbleInHole(marble) then
				handleMarbleScored(marble)
			end
			enforceAntiCamp()

			if RoundManager._wasHunterAtTurnStart and active.isHunter and not active.eliminated and not active.left then
				if not RoundManager._hunterHitThisTurn and not RoundManager._sankInHoleThisTurn then
					active.isHunter = false
					RoundManager._extraTurn = false
					RoundManager._lastMessage = active.name .. " ยิงพลาด! หลุดสถานะอี (ต้องกลับมาลงหลุมใหม่)"
					broadcastState()
					task.wait(0.75)
				end
			end

			winner = checkRoundWinner()
			if winner == false and RoundManager._extraTurn and not active.eliminated and not active.left then
				keepCurrent = true
			end
		end

		RoundManager._phase = "RoundEnd"
		RoundManager._activeParticipant = nil
		if winner and winner.key then
			RoundManager._winsByKey[winner.key] = (RoundManager._winsByKey[winner.key] or 0) + 1
		end
		RoundManager._winnerName = (winner and winner.name) or "ไม่มีผู้ชนะ"
		RoundManager._lastMessage = "ผู้ชนะรอบนี้: " .. RoundManager._winnerName
		RoundManager._timeLeft = ArenaConfig.IntermissionDuration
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
