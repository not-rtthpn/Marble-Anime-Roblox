--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local ArenaGridManager = require(script.Parent:WaitForChild("ArenaGridManager"))
local MapManager = require(script.Parent:WaitForChild("MapManager"))

local TempleDogService = {}

type DogState = "Inactive" | "Sleeping" | "Swatting" | "WalkingAway" | "Cooldown" | "WalkingIn"

type DogRig = {
	model: Model,
	rootParts: { { part: BasePart, localCF: CFrame } },
	headParts: { { part: BasePart, localCF: CFrame } },
	legFL: BasePart,
	legFR: BasePart,
	legBL: BasePart,
	legBR: BasePart,
	tail: BasePart,
	statusLabel: TextLabel,
	statusGui: BillboardGui,
	hitAnchor: BasePart,
}

local FUR_MAIN = Color3.fromRGB(204, 148, 82)
local FUR_LIGHT = Color3.fromRGB(238, 218, 184)
local FUR_DARK = Color3.fromRGB(152, 98, 48)
local NOSE_COL = Color3.fromRGB(36, 30, 28)
local COLLAR_RED = Color3.fromRGB(218, 48, 42)
local BELL_GOLD = Color3.fromRGB(244, 198, 56)

local SLEEP_SPOTS = {
	Vector3.new(-14, 0, -10),
	Vector3.new(14, 0, -10),
	Vector3.new(-14, 0, 11),
	Vector3.new(14, 0, 11),
	Vector3.new(0, 0, -15),
	Vector3.new(-16, 0, 0),
	Vector3.new(16, 0, 0),
	Vector3.new(0, 0, 15),
}

local EXIT_SPOTS = {
	Vector3.new(-42, 0, -42), -- Under Bodhi tree
	Vector3.new(42, 0, -34),  -- Near Bell Tower / Snack Cart shade
	Vector3.new(-44, 0, 18),  -- Under Mango tree
}

local HIT_RADIUS = 2.75
local WALK_SPEED = 11.0
local SWAT_DURATION = 0.65

TempleDogService._initialized = false
TempleDogService._enabled = false
TempleDogService._state = "Inactive" :: DogState
TempleDogService._rig = nil :: DogRig?
TempleDogService._pos = Vector3.new(-14, 0, -10)
TempleDogService._yaw = math.rad(35)
TempleDogService._targetPos = Vector3.new(-14, 0, -10)
TempleDogService._stateTimer = 0
TempleDogService._animClock = 0
TempleDogService._swatTargetYaw = 0
TempleDogService._swatCooldowns = {} :: { [BasePart]: number }
TempleDogService._rng = Random.new()

local function makeDogPart(parent: Instance, name: string, size: Vector3, color: Color3, studsTop: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Plastic
	p.TopSurface = studsTop and Enum.SurfaceType.Studs or Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Inlet
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.Parent = parent
	return p
end

local function buildDogRig(parent: Instance): DogRig
	local model = Instance.new("Model")
	model.Name = "TempleDog"

	local rootParts: { { part: BasePart, localCF: CFrame } } = {}
	local headParts: { { part: BasePart, localCF: CFrame } } = {}

	local function addRoot(name: string, size: Vector3, color: Color3, studs: boolean, cf: CFrame): Part
		local p = makeDogPart(model, name, size, color, studs)
		table.insert(rootParts, { part = p, localCF = cf })
		return p
	end

	local function addHead(name: string, size: Vector3, color: Color3, studs: boolean, cf: CFrame): Part
		local p = makeDogPart(model, name, size, color, studs)
		table.insert(headParts, { part = p, localCF = cf })
		return p
	end

	-- Torso & Belly (forward is -Z)
	local body = addRoot("Body", Vector3.new(1.85, 1.30, 3.10), FUR_MAIN, true, CFrame.new(0, 0, 0))
	addRoot("Belly", Vector3.new(1.50, 0.35, 2.40), FUR_LIGHT, false, CFrame.new(0, -0.58, 0.05))
	addRoot("Collar", Vector3.new(1.55, 0.42, 0.50), COLLAR_RED, false, CFrame.new(0, 0.15, -1.45))
	addRoot("CollarBell", Vector3.new(0.32, 0.32, 0.32), BELL_GOLD, false, CFrame.new(0, -0.18, -1.72))

	-- Head group (local relative to neck pivot)
	addHead("Head", Vector3.new(1.42, 1.24, 1.38), FUR_MAIN, true, CFrame.new(0, 0.35, -0.42))
	addHead("Snout", Vector3.new(0.84, 0.62, 0.72), FUR_LIGHT, false, CFrame.new(0, 0.08, -1.25))
	addHead("Nose", Vector3.new(0.36, 0.24, 0.24), NOSE_COL, false, CFrame.new(0, 0.22, -1.62))
	addHead("EyeL", Vector3.new(0.20, 0.22, 0.10), NOSE_COL, false, CFrame.new(-0.36, 0.52, -1.12))
	addHead("EyeR", Vector3.new(0.20, 0.22, 0.10), NOSE_COL, false, CFrame.new(0.36, 0.52, -1.12))
	addHead("EarL", Vector3.new(0.32, 0.74, 0.48), FUR_DARK, false, CFrame.new(-0.74, 0.62, -0.25) * CFrame.Angles(math.rad(14), 0, math.rad(16)))
	addHead("EarR", Vector3.new(0.32, 0.74, 0.48), FUR_DARK, false, CFrame.new(0.74, 0.62, -0.25) * CFrame.Angles(math.rad(14), 0, math.rad(-16)))

	-- 4 Articulated Legs + Tail
	local legFL = makeDogPart(model, "LegFL", Vector3.new(0.52, 1.15, 0.52), FUR_LIGHT, false)
	local legFR = makeDogPart(model, "LegFR", Vector3.new(0.52, 1.15, 0.52), FUR_LIGHT, false)
	local legBL = makeDogPart(model, "LegBL", Vector3.new(0.54, 1.15, 0.56), FUR_MAIN, false)
	local legBR = makeDogPart(model, "LegBR", Vector3.new(0.54, 1.15, 0.56), FUR_MAIN, false)
	local tail = makeDogPart(model, "Tail", Vector3.new(0.38, 0.38, 1.25), FUR_DARK, false)

	-- Floating Zzz / Bark BillboardGui (parented directly to Body with WorldSpace offset so it stays upright while sleeping)
	local bb = Instance.new("BillboardGui")
	bb.Name = "DogStatusGui"
	bb.Adornee = body
	bb.Size = UDim2.fromOffset(140, 36)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 120
	bb.Enabled = true
	bb.Parent = body

	local lbl = Instance.new("TextLabel")
	lbl.Name = "StatusText"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextSize = 16
	lbl.TextColor3 = Color3.fromRGB(255, 250, 232)
	lbl.TextStrokeColor3 = Color3.fromRGB(48, 32, 18)
	lbl.TextStrokeTransparency = 0.15
	lbl.Text = "Zzz..."
	lbl.Parent = bb

	model.PrimaryPart = body
	model.Parent = parent

	return {
		model = model,
		rootParts = rootParts,
		headParts = headParts,
		legFL = legFL,
		legFR = legFR,
		legBL = legBL,
		legBR = legBR,
		tail = tail,
		statusLabel = lbl,
		statusGui = bb,
		hitAnchor = body,
	}
end

local function setRigVisible(rig: DogRig, visible: boolean)
	local trans = visible and 0 or 1
	for _, item in rig.rootParts do
		item.part.Transparency = trans
	end
	for _, item in rig.headParts do
		item.part.Transparency = trans
	end
	rig.legFL.Transparency = trans
	rig.legFR.Transparency = trans
	rig.legBL.Transparency = trans
	rig.legBR.Transparency = trans
	rig.tail.Transparency = trans
	rig.statusGui.Enabled = visible
end

local function poseDog(rig: DogRig, pos: Vector3, yaw: number, state: DogState, animT: number, stateT: number)
	if state == "Cooldown" or state == "Inactive" then
		setRigVisible(rig, false)
		return
	end
	setRigVisible(rig, true)

	local bodyY = 1.48
	local bodyPitch = 0
	local bodyRoll = 0
	local headCF = CFrame.new(0, 0.55, -1.55)
	local flCF = CFrame.new(-0.62, -0.95, -1.05)
	local frCF = CFrame.new(0.62, -0.95, -1.05)
	local blCF = CFrame.new(-0.62, -0.95, 1.05)
	local brCF = CFrame.new(0.62, -0.95, 1.05)
	local tailCF = CFrame.new(0, 0.58, 1.85) * CFrame.Angles(math.rad(42), 0, 0)

	if state == "Sleeping" then
		-- Curled low on the dirt floor breathing gently
		local breath = math.sin(animT * 2.1) * 0.045
		bodyY = 0.72 + breath
		bodyRoll = math.rad(10)
		headCF = CFrame.new(0.14, -0.18, -1.52) * CFrame.Angles(math.rad(-14), math.rad(-18), math.rad(-8))
		flCF = CFrame.new(-0.68, -0.34, -1.65) * CFrame.Angles(math.rad(82), math.rad(10), 0)
		frCF = CFrame.new(0.68, -0.34, -1.65) * CFrame.Angles(math.rad(82), math.rad(-10), 0)
		blCF = CFrame.new(-0.88, -0.32, 0.92) * CFrame.Angles(math.rad(76), math.rad(25), 0)
		brCF = CFrame.new(0.88, -0.32, 0.92) * CFrame.Angles(math.rad(76), math.rad(-25), 0)
		tailCF = CFrame.new(0.28, -0.16, 1.72) * CFrame.Angles(math.rad(-12), math.rad(28 + math.sin(animT * 1.4) * 6), 0)

		local dots = math.floor(animT * 1.6) % 3 + 1
		rig.statusLabel.Text = "Zzz" .. string.rep(".", dots)
		rig.statusLabel.TextColor3 = Color3.fromRGB(255, 250, 224)
		rig.statusGui.StudsOffsetWorldSpace = Vector3.new(0, 1.9 + math.sin(animT * 2.1) * 0.15, 0)
	elseif state == "Swatting" then
		-- Startled awake and swiping right front paw to kick marble away!
		local p = math.clamp(stateT / SWAT_DURATION, 0, 1)
		local swipe = math.sin(math.min(p * 1.8, 1) * math.pi)
		bodyY = 0.95 + swipe * 0.35
		bodyPitch = math.rad(12 * swipe)
		headCF = CFrame.new(0, 0.58, -1.55) * CFrame.Angles(math.rad(10 * swipe), math.rad(-18 * swipe), 0)
		flCF = CFrame.new(-0.66, -0.62, -1.20) * CFrame.Angles(math.rad(36), 0, 0)
		-- Big dramatic front-right paw kick!
		frCF = CFrame.new(0.75 + swipe * 0.55, -0.45 + swipe * 0.45, -1.45 - swipe * 0.75)
			* CFrame.Angles(math.rad(65 + swipe * 55), math.rad(-42 * swipe), math.rad(-30 * swipe))
		blCF = CFrame.new(-0.72, -0.48, 1.05) * CFrame.Angles(math.rad(55), 0, 0)
		brCF = CFrame.new(0.72, -0.48, 1.05) * CFrame.Angles(math.rad(55), 0, 0)
		tailCF = CFrame.new(0, 0.72, 1.80) * CFrame.Angles(math.rad(68), math.rad(math.sin(animT * 28) * 20), 0)

		rig.statusLabel.Text = "โฮ่ง! 🐾"
		rig.statusLabel.TextColor3 = Color3.fromRGB(255, 222, 68)
		rig.statusGui.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0)
	else
		-- WalkingAway or WalkingIn trot animation
		local swing = math.sin(animT * 11.5)
		local bob = math.abs(math.cos(animT * 11.5)) * 0.14
		bodyY = 1.48 + bob
		headCF = CFrame.new(0, 0.58, -1.55) * CFrame.Angles(math.rad(math.sin(animT * 5.5) * 4), 0, 0)
		flCF = CFrame.new(-0.62, -0.92, -1.05) * CFrame.Angles(math.rad(swing * 34), 0, 0)
		frCF = CFrame.new(0.62, -0.92, -1.05) * CFrame.Angles(math.rad(-swing * 34), 0, 0)
		blCF = CFrame.new(-0.62, -0.92, 1.05) * CFrame.Angles(math.rad(-swing * 34), 0, 0)
		brCF = CFrame.new(0.62, -0.92, 1.05) * CFrame.Angles(math.rad(swing * 34), 0, 0)
		tailCF = CFrame.new(0, 0.62, 1.85) * CFrame.Angles(math.rad(46), math.rad(math.sin(animT * 14) * 24), 0)

		if state == "WalkingAway" then
			rig.statusLabel.Text = "หนีไปนอนก่อน..."
			rig.statusLabel.TextColor3 = Color3.fromRGB(255, 232, 198)
		else
			rig.statusLabel.Text = "เดินกลับมานอน~"
			rig.statusLabel.TextColor3 = Color3.fromRGB(210, 248, 200)
		end
		rig.statusGui.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
	end

	local rootCF = CFrame.new(pos.X, bodyY, pos.Z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(bodyPitch, 0, bodyRoll)
	for _, item in rig.rootParts do
		item.part.CFrame = rootCF * item.localCF
	end
	local neckWorldCF = rootCF * headCF
	for _, item in rig.headParts do
		item.part.CFrame = neckWorldCF * item.localCF
	end
	rig.legFL.CFrame = rootCF * flCF
	rig.legFR.CFrame = rootCF * frCF
	rig.legBL.CFrame = rootCF * blCF
	rig.legBR.CFrame = rootCF * brCF
	rig.tail.CFrame = rootCF * tailCF
end

local function pickSafeSleepSpot(): Vector3
	local holeCenter = Vector3.zero
	pcall(function()
		holeCenter = ArenaGridManager.GetHoleCenter()
	end)

	local activeMap = MapManager.GetActiveMap()
	local activeMarbles = activeMap
		and activeMap:FindFirstChild("Gameplay_Runtime")
		and activeMap.Gameplay_Runtime:FindFirstChild("ActiveMarbles")

	local candidates = {}
	for _, spot in SLEEP_SPOTS do
		local distHole = (Vector2.new(spot.X, spot.Z) - Vector2.new(holeCenter.X, holeCenter.Z)).Magnitude
		if distHole < 7.5 then
			continue
		end
		local tooCloseMarble = false
		if activeMarbles then
			for _, m in activeMarbles:GetChildren() do
				if m:IsA("BasePart") then
					local d = (Vector2.new(spot.X, spot.Z) - Vector2.new(m.Position.X, m.Position.Z)).Magnitude
					if d < 5.0 then
						tooCloseMarble = true
						break
					end
				end
			end
		end
		if not tooCloseMarble then
			table.insert(candidates, spot)
		end
	end

	if #candidates > 0 then
		return candidates[TempleDogService._rng:NextInteger(1, #candidates)]
	end
	return Vector3.new(-15, 0, -12)
end

local function pickNearestExit(fromPos: Vector3): Vector3
	local best = EXIT_SPOTS[1]
	local bestDist = math.huge
	for _, ex in EXIT_SPOTS do
		local d = (Vector2.new(ex.X, ex.Z) - Vector2.new(fromPos.X, fromPos.Z)).Magnitude
		if d < bestDist then
			bestDist = d
			best = ex
		end
	end
	return best
end

local function swatMarble(marble: BasePart)
	local dogPos = TempleDogService._pos
	local mPos = marble.Position
	local inVel = marble.AssemblyLinearVelocity
	local inFlat = Vector3.new(inVel.X, 0, inVel.Z)
	if inFlat.Magnitude < 0.2 then
		inFlat = Vector3.new(mPos.X - dogPos.X, 0, mPos.Z - dogPos.Z)
	end
	if inFlat.Magnitude < 0.05 then
		inFlat = Vector3.new(1, 0, 0)
	else
		inFlat = inFlat.Unit
	end

	-- Deflect sideways/away by 70..135 deg, preferring the side pointing inward toward center so it stays lively in the arena
	local angleDeg = TempleDogService._rng:NextNumber(72, 132)
	local leftDir = (CFrame.Angles(0, math.rad(angleDeg), 0):VectorToWorldSpace(inFlat)).Unit
	local rightDir = (CFrame.Angles(0, math.rad(-angleDeg), 0):VectorToWorldSpace(inFlat)).Unit
	local toCenter = Vector3.new(-mPos.X, 0, -mPos.Z)
	local chosenDir = leftDir
	if toCenter.Magnitude > 0.5 then
		if rightDir:Dot(toCenter.Unit) > leftDir:Dot(toCenter.Unit) then
			chosenDir = rightDir
		end
	elseif TempleDogService._rng:NextNumber() > 0.5 then
		chosenDir = rightDir
	end

	local swatSpeed = TempleDogService._rng:NextNumber(26, 36)
	local newVel = Vector3.new(chosenDir.X * swatSpeed, 5.5, chosenDir.Z * swatSpeed)
	marble.AssemblyLinearVelocity = newVel
	marble.AssemblyAngularVelocity = Vector3.new(
		TempleDogService._rng:NextNumber(-16, 16),
		TempleDogService._rng:NextNumber(-12, 12),
		TempleDogService._rng:NextNumber(-16, 16)
	)

	-- Face the marble as we swat it
	local toMarble = Vector3.new(mPos.X - dogPos.X, 0, mPos.Z - dogPos.Z)
	if toMarble.Magnitude > 0.05 then
		TempleDogService._yaw = math.atan2(-toMarble.X, -toMarble.Z)
	end

	-- Trigger sound & dust VFX
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local sfx = remotes:FindFirstChild("MarbleSFX")
		if sfx and sfx:IsA("RemoteEvent") then
			sfx:FireAllClients("Clink", mPos, 32)
		end
		local vfx = remotes:FindFirstChild("MarbleVFX")
		if vfx and vfx:IsA("RemoteEvent") then
			vfx:FireAllClients("Damage", mPos, { 0.85, 0.72, 0.52 })
		end
	end
end

function TempleDogService.DestroyRig()
	if TempleDogService._rig and TempleDogService._rig.model and TempleDogService._rig.model.Parent then
		TempleDogService._rig.model:Destroy()
	end
	TempleDogService._rig = nil
	TempleDogService._state = "Inactive"
	TempleDogService._enabled = false
	table.clear(TempleDogService._swatCooldowns)
end

function TempleDogService.OnMapLoaded(mapModel: Instance?, mapInfo: any?)
	TempleDogService.DestroyRig()
	if not mapModel or not mapInfo or mapInfo.hazard ~= "TempleDog" then
		return
	end

	local runtime = mapModel:FindFirstChild("Gameplay_Runtime")
	if not runtime then
		runtime = Instance.new("Folder")
		runtime.Name = "Gameplay_Runtime"
		runtime.Parent = mapModel
	end

	local rig = buildDogRig(runtime)
	TempleDogService._rig = rig
	TempleDogService._enabled = true
	TempleDogService._pos = pickSafeSleepSpot()
	TempleDogService._yaw = TempleDogService._rng:NextNumber(0, math.pi * 2)
	TempleDogService._state = "Sleeping"
	TempleDogService._stateTimer = 0
	poseDog(rig, TempleDogService._pos, TempleDogService._yaw, "Sleeping", 0, 0)
end

function TempleDogService.OnNewRound()
	if not TempleDogService._enabled or not TempleDogService._rig then return end
	if TempleDogService._state == "Sleeping" then
		-- Ensure dog is not sitting on top of the newly swapped hole
		local holeCenter = Vector3.zero
		pcall(function()
			holeCenter = ArenaGridManager.GetHoleCenter()
		end)
		local d = (Vector2.new(TempleDogService._pos.X, TempleDogService._pos.Z) - Vector2.new(holeCenter.X, holeCenter.Z)).Magnitude
		if d < 7.5 then
			TempleDogService._pos = pickSafeSleepSpot()
		end
	end
end

function TempleDogService.Init()
	if TempleDogService._initialized then return end
	TempleDogService._initialized = true

	RunService.Heartbeat:Connect(function(dt: number)
		if not TempleDogService._enabled then return end
		local rig = TempleDogService._rig
		if not rig or not rig.model.Parent then
			TempleDogService._enabled = false
			TempleDogService._state = "Inactive"
			return
		end

		TempleDogService._animClock += dt
		TempleDogService._stateTimer += dt

		local state = TempleDogService._state
		if state == "Sleeping" then
			-- Check if any moving marble hits the sleeping dog!
			local activeMap = MapManager.GetActiveMap()
			local container = activeMap
				and activeMap:FindFirstChild("Gameplay_Runtime")
				and activeMap.Gameplay_Runtime:FindFirstChild("ActiveMarbles")
			if container then
				local now = os.clock()
				for _, m in container:GetChildren() do
					if not m:IsA("BasePart") or m.Anchored then continue end
					local lastSwat = TempleDogService._swatCooldowns[m] or 0
					if now - lastSwat < 0.8 then continue end

					local mPos = m.Position
					local distXZ = (Vector2.new(mPos.X, mPos.Z) - Vector2.new(TempleDogService._pos.X, TempleDogService._pos.Z)).Magnitude
					local speed = m.AssemblyLinearVelocity.Magnitude
					if distXZ <= HIT_RADIUS and mPos.Y <= 2.4 and speed >= 1.2 then
						TempleDogService._swatCooldowns[m] = now
						swatMarble(m)
						TempleDogService._state = "Swatting"
						TempleDogService._stateTimer = 0
						break
					end
				end
			end
		elseif state == "Swatting" then
			if TempleDogService._stateTimer >= SWAT_DURATION then
				TempleDogService._targetPos = pickNearestExit(TempleDogService._pos)
				TempleDogService._state = "WalkingAway"
				TempleDogService._stateTimer = 0
			end
		elseif state == "WalkingAway" then
			local delta = Vector3.new(TempleDogService._targetPos.X - TempleDogService._pos.X, 0, TempleDogService._targetPos.Z - TempleDogService._pos.Z)
			local dist = delta.Magnitude
			if dist <= 1.0 then
				TempleDogService._state = "Cooldown"
				TempleDogService._stateTimer = 0
			else
				local step = math.min(dist, WALK_SPEED * dt)
				local dir = delta.Unit
				TempleDogService._pos += dir * step
				TempleDogService._yaw = math.atan2(-dir.X, -dir.Z)
			end
		elseif state == "Cooldown" then
			local cooldownSec = ArenaConfig.TempleDogCooldown or 60
			if TempleDogService._stateTimer >= cooldownSec then
				TempleDogService._pos = EXIT_SPOTS[TempleDogService._rng:NextInteger(1, #EXIT_SPOTS)]
				TempleDogService._targetPos = pickSafeSleepSpot()
				TempleDogService._state = "WalkingIn"
				TempleDogService._stateTimer = 0
			end
		elseif state == "WalkingIn" then
			local delta = Vector3.new(TempleDogService._targetPos.X - TempleDogService._pos.X, 0, TempleDogService._targetPos.Z - TempleDogService._pos.Z)
			local dist = delta.Magnitude
			if dist <= 0.8 then
				TempleDogService._pos = TempleDogService._targetPos
				TempleDogService._state = "Sleeping"
				TempleDogService._stateTimer = 0
			else
				local step = math.min(dist, WALK_SPEED * dt)
				local dir = delta.Unit
				TempleDogService._pos += dir * step
				TempleDogService._yaw = math.atan2(-dir.X, -dir.Z)
			end
		end

		poseDog(rig, TempleDogService._pos, TempleDogService._yaw, TempleDogService._state, TempleDogService._animClock, TempleDogService._stateTimer)
	end)
end

return TempleDogService
