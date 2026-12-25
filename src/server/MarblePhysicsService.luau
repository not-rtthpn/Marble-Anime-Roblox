local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Packages = ReplicatedStorage:WaitForChild("Packages")
local Trove = require(Packages:WaitForChild("Trove"))
local Zone = require(Packages:WaitForChild("ZonePlus"))

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local ArenaGridManager = require(script.Parent:WaitForChild("ArenaGridManager"))
local MapManager = require(script.Parent:WaitForChild("MapManager"))

local MarblePhysicsService = {}
MarblePhysicsService._roundTrove = Trove.new()
MarblePhysicsService._marbleStates = {}
MarblePhysicsService._pairCooldowns = {}
MarblePhysicsService._scoredCallback = nil
MarblePhysicsService._hitCallback = nil
MarblePhysicsService._activeZone = nil
MarblePhysicsService._initialized = false

-- Smooth, lively rolling marble physics so marbles glide further & escape easily after hits
local MARBLE_PHYS = PhysicalProperties.new(1.15, 0.16, 0.34, 1.0, 1.0)
local HIT_COOLDOWN = 0.15

local groundRayParams = RaycastParams.new()
groundRayParams.FilterType = Enum.RaycastFilterType.Include
groundRayParams.IgnoreWater = true
local _cachedRayMap: Instance? = nil

local function getGroundInfo(pos: Vector3): (boolean, number, boolean)
	local map = MapManager.GetActiveMap()
	if not map then
		return (pos.Y <= 0.68), 0, true
	end
	if _cachedRayMap ~= map then
		_cachedRayMap = map
		local targets = {}
		local grid = map:FindFirstChild("Arena_Grid")
		if grid then table.insert(targets, grid) end
		local cover = map:FindFirstChild("Arena_TerrainAndCover")
		if cover then table.insert(targets, cover) end
		groundRayParams.FilterDescendantsInstances = targets
	end

	local origin = Vector3.new(pos.X, pos.Y + 0.35, pos.Z)
	local res = Workspace:Raycast(origin, Vector3.new(0, -1.65, 0), groundRayParams)
	if res then
		local distBelow = pos.Y - res.Position.Y
		local isFlat = res.Normal.Y > 0.992
		return (distBelow <= 0.72), res.Position.Y, isFlat
	end
	return (pos.Y <= 0.68), 0, true
end

local function attachInnerPart(marble: Part, shape: Enum.PartType, size: Vector3, localCF: CFrame, material: Enum.Material, color: Color3, transparency: number?): Part
	local inner = Instance.new("Part")
	inner.Name = "MarbleInner"
	inner.Shape = shape
	inner.Size = size
	inner.Material = material
	inner.Color = color
	inner.Transparency = transparency or 0
	inner.Anchored = false
	inner.CanCollide = false
	inner.CanTouch = false
	inner.CanQuery = false
	inner.Massless = true
	inner.CastShadow = false
	inner.TopSurface = Enum.SurfaceType.Smooth
	inner.BottomSurface = Enum.SurfaceType.Smooth
	inner.CFrame = marble.CFrame * localCF
	inner.Parent = marble

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = marble
	weld.Part1 = inner
	weld.Parent = inner
	return inner
end

local function buildMarbleVisuals(marble: Part, colorOrStyle: any)
	local style
	if type(colorOrStyle) == "table" and colorOrStyle.kind then
		style = colorOrStyle
	else
		local col = (typeof(colorOrStyle) == "Color3") and colorOrStyle or Color3.fromRGB(32, 164, 243)
		style = {
			name = "Fallback",
			kind = "CatsEye",
			shellColor = Color3.fromRGB(235, 245, 250),
			shellTransparency = 0.58,
			primary = col,
			secondary = Color3.fromRGB(248, 248, 246),
			accent = col,
		}
	end

	marble.Material = Enum.Material.Glass
	marble.Color = style.shellColor
	marble.Transparency = math.max(style.shellTransparency, 0.65)
	marble.Reflectance = 0.28
	marble:SetAttribute("MarbleStyle", style.name or style.kind)

	if style.kind == "CatsEye" then
		for i = 0, 2 do
			local angle = math.rad(i * 60)
			local col = (i % 2 == 0) and style.primary or style.secondary
			local vane = attachInnerPart(
				marble,
				Enum.PartType.Block,
				Vector3.new(0.84, 0.20, 0.56),
				CFrame.Angles(math.rad(20), angle, math.rad(12)),
				Enum.Material.SmoothPlastic,
				col,
				0
			)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = vane
		end
		attachInnerPart(
			marble,
			Enum.PartType.Ball,
			Vector3.new(0.28, 0.28, 0.28),
			CFrame.new(),
			Enum.Material.Neon,
			style.accent,
			0.2
		)
	elseif style.kind == "Clambroth" then
		attachInnerPart(
			marble,
			Enum.PartType.Ball,
			Vector3.new(0.84, 0.84, 0.84),
			CFrame.new(),
			Enum.Material.SmoothPlastic,
			style.primary,
			0
		)
		local bandRots = {
			{ cf = CFrame.Angles(0, 0, 0), col = style.secondary },
			{ cf = CFrame.Angles(0, 0, math.rad(90)), col = style.accent },
			{ cf = CFrame.Angles(0, math.rad(90), 0), col = style.secondary },
		}
		for _, b in bandRots do
			attachInnerPart(
				marble,
				Enum.PartType.Cylinder,
				Vector3.new(0.11, 0.87, 0.87),
				b.cf,
				Enum.Material.SmoothPlastic,
				b.col,
				0
			)
		end
	elseif style.kind == "Lutz" then
		attachInnerPart(
			marble,
			Enum.PartType.Ball,
			Vector3.new(0.84, 0.84, 0.84),
			CFrame.new(),
			Enum.Material.SmoothPlastic,
			style.primary,
			0
		)
		attachInnerPart(
			marble,
			Enum.PartType.Cylinder,
			Vector3.new(0.12, 0.87, 0.87),
			CFrame.Angles(0, 0, 0),
			Enum.Material.Metal,
			style.secondary,
			0
		)
		attachInnerPart(
			marble,
			Enum.PartType.Cylinder,
			Vector3.new(0.12, 0.87, 0.87),
			CFrame.Angles(0, math.rad(90), 0),
			Enum.Material.Metal,
			style.secondary,
			0
		)
		attachInnerPart(
			marble,
			Enum.PartType.Cylinder,
			Vector3.new(0.08, 0.86, 0.86),
			CFrame.Angles(0, 0, math.rad(90)),
			Enum.Material.Neon,
			style.accent,
			0.1
		)
	end

	marble:SetAttribute("PrimaryColor", style.primary)
	marble:SetAttribute("SecondaryColor", style.secondary)

	local att0 = Instance.new("Attachment")
	att0.Name = "TrailTop"
	att0.Position = Vector3.new(0, 0.34, 0)
	att0.Parent = marble

	local att1 = Instance.new("Attachment")
	att1.Name = "TrailBottom"
	att1.Position = Vector3.new(0, -0.34, 0)
	att1.Parent = marble

	local trail = Instance.new("Trail")
	trail.Name = "MarbleRollTrail"
	trail.Attachment0 = att0
	trail.Attachment1 = att1
	trail.Lifetime = 0.36
	trail.MinLength = 0.08
	trail.FaceCamera = true
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.22, style.primary),
		ColorSequenceKeypoint.new(1, style.secondary),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.45, 0.62),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.65, 0.52),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	trail.LightEmission = 0.85
	trail.Parent = marble
end

function MarblePhysicsService.SetupCollisionGroups()
	for _, g in { "Arena", "MarbleBarrier", "Marbles" } do
		if not PhysicsService:IsCollisionGroupRegistered(g) then
			PhysicsService:RegisterCollisionGroup(g)
		end
	end
	PhysicsService:CollisionGroupSetCollidable("Marbles", "Arena", true)
	PhysicsService:CollisionGroupSetCollidable("Marbles", "MarbleBarrier", true)
	PhysicsService:CollisionGroupSetCollidable("Marbles", "Marbles", true)
end

function MarblePhysicsService.BindHoleZone()
	local map = MapManager.GetActiveMap()
	if not map then return end
	local holeTile = map:WaitForChild("Arena_Grid"):WaitForChild("Active_HoleTile")
	local holeZonePart = holeTile:WaitForChild("Hole_Zone")

	local zoneObj = Zone.new(holeZonePart)
	MarblePhysicsService._activeZone = zoneObj
	MarblePhysicsService._roundTrove:Add(function()
		pcall(function()
			if zoneObj.destroy then zoneObj:destroy() elseif zoneObj.Destroy then zoneObj:Destroy() end
		end)
	end)

	for marble in MarblePhysicsService._marbleStates do
		if marble.Parent and zoneObj.trackItem then
			zoneObj:trackItem(marble)
		end
	end

	if zoneObj.itemEntered then
		MarblePhysicsService._roundTrove:Connect(zoneObj.itemEntered, function(item)
			local st = MarblePhysicsService._marbleStates[item]
			if st then st.inZone = true end
		end)
		MarblePhysicsService._roundTrove:Connect(zoneObj.itemExited, function(item)
			local st = MarblePhysicsService._marbleStates[item]
			if st then
				st.inZone = false
				st.holeTimer = 0
			end
		end)
	end
end

local function makePairKey(a: BasePart, b: BasePart): string
	local ka = tostring(a:GetAttribute("OwnerKey") or a.Name)
	local kb = tostring(b:GetAttribute("OwnerKey") or b.Name)
	if ka < kb then
		return ka .. "|" .. kb
	end
	return kb .. "|" .. ka
end

function MarblePhysicsService.SpawnMarble(name: string, position: Vector3, colorOrStyle: any, ownerKey: string?): Part
	local map = MapManager.GetActiveMap()
	assert(map, "ActiveMap must be loaded before spawning marbles")
	local container = map:WaitForChild("Gameplay_Runtime"):WaitForChild("ActiveMarbles")

	local marble = Instance.new("Part")
	marble.Name = name
	marble.Shape = Enum.PartType.Ball
	marble.Size = Vector3.new(ArenaConfig.MarbleDiameter, ArenaConfig.MarbleDiameter, ArenaConfig.MarbleDiameter)
	marble.Position = position
	marble.CustomPhysicalProperties = MARBLE_PHYS
	marble.CollisionGroup = "Marbles"
	marble.CanCollide = true
	marble.CanTouch = true
	marble.CanQuery = true
	marble:SetAttribute("OwnerKey", ownerKey or name)
	buildMarbleVisuals(marble, colorOrStyle)
	marble.Parent = container

	marble:SetNetworkOwner(nil)

	MarblePhysicsService._marbleStates[marble] = {
		slowTimer = 0,
		holeTimer = 0,
		scored = false,
		inZone = false,
		hovering = false,
		zeroGravTimer = 0,
		curveTimer = 0,
		curveSign = 1,
		crimsonBoost = false,
		thunderBoost = false,
		thunderChainUsed = false,
		solarNova = false,
		solarNovaUsed = false,
		ricochetBounces = 0,
		ricochetLastBounceAt = 0,
		gyroHoming = false,
		gyroIsHunter = false,
		crescentWave = false,
		crescentWaveUsed = false,
		crescentDir = Vector3.new(0, 0, -1),
		frozenTimer = 0,
	}
	if MarblePhysicsService._activeZone and MarblePhysicsService._activeZone.trackItem then
		MarblePhysicsService._activeZone:trackItem(marble)
	end

	MarblePhysicsService._roundTrove:Connect(marble.Touched, function(otherPart)
		if not otherPart or not otherPart.Parent then return end
		if otherPart.Parent ~= container then return end
		if not MarblePhysicsService._marbleStates[marble] or not MarblePhysicsService._marbleStates[otherPart] then
			return
		end

		local pairKey = makePairKey(marble, otherPart)
		local now = os.clock()
		local lastHit = MarblePhysicsService._pairCooldowns[pairKey] or 0
		if now - lastHit < HIT_COOLDOWN then
			return
		end
		MarblePhysicsService._pairCooldowns[pairKey] = now

		local impactSpeed = (marble.AssemblyLinearVelocity - otherPart.AssemblyLinearVelocity).Magnitude
		if impactSpeed >= 1.2 then
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local sfxRemote = remotes and remotes:FindFirstChild("MarbleSFX")
			if sfxRemote and sfxRemote:IsA("RemoteEvent") then
				sfxRemote:FireAllClients("Clink", marble.Position, impactSpeed)
			end
		end

		if MarblePhysicsService._hitCallback then
			task.spawn(MarblePhysicsService._hitCallback, marble, otherPart)
		end
	end)

	MarblePhysicsService._roundTrove:Add(marble)
	MarblePhysicsService._roundTrove:Add(function()
		MarblePhysicsService._marbleStates[marble] = nil
	end)
	return marble
end

function MarblePhysicsService.GetMarbleByOwner(ownerKey: string): BasePart?
	for marble in MarblePhysicsService._marbleStates do
		if marble.Parent and marble:GetAttribute("OwnerKey") == ownerKey then
			return marble
		end
	end
	return nil
end

function MarblePhysicsService.RestyleMarble(marble: BasePart, colorOrStyle: any)
	if not marble or not marble.Parent or not marble:IsA("Part") then return end
	for _, child in marble:GetChildren() do
		if child.Name == "MarbleInner" or child:IsA("Trail") or child:IsA("Attachment") then
			child:Destroy()
		end
	end
	buildMarbleVisuals(marble, colorOrStyle)
end

function MarblePhysicsService.HasCrimsonBoost(marble: BasePart?): boolean
	if not marble then return false end
	local st = MarblePhysicsService._marbleStates[marble]
	return (st ~= nil and st.crimsonBoost == true)
end

function MarblePhysicsService.HasThunderBoost(marble: BasePart?): boolean
	if not marble then return false end
	local st = MarblePhysicsService._marbleStates[marble]
	return (st ~= nil and st.thunderBoost == true)
end

function MarblePhysicsService.CanThunderChain(marble: BasePart?): boolean
	if not marble then return false end
	local st = MarblePhysicsService._marbleStates[marble]
	return (st ~= nil and st.thunderBoost == true and not st.thunderChainUsed)
end

function MarblePhysicsService.ConsumeSolarNova(marble: BasePart?): boolean
	if not marble then return false end
	local st = MarblePhysicsService._marbleStates[marble]
	if st and st.solarNova and not st.solarNovaUsed then
		st.solarNovaUsed = true
		return true
	end
	return false
end

function MarblePhysicsService.ConsumeCrescentWave(marble: BasePart?): (boolean, Vector3)
	if not marble then return false, Vector3.new(0, 0, -1) end
	local st = MarblePhysicsService._marbleStates[marble]
	if st and st.crescentWave and not st.crescentWaveUsed then
		st.crescentWaveUsed = true
		return true, (st.crescentDir or Vector3.new(0, 0, -1))
	end
	return false, Vector3.new(0, 0, -1)
end

function MarblePhysicsService.FreezeMarble(marble: BasePart?, duration: number)
	if not marble or not marble.Parent then return end
	local st = MarblePhysicsService._marbleStates[marble]
	if st then
		st.frozenTimer = math.max(st.frozenTimer or 0, duration)
	end
	marble.AssemblyLinearVelocity = Vector3.zero
	marble.AssemblyAngularVelocity = Vector3.zero
end

function MarblePhysicsService.SpawnShadowClone(sourceMarble: BasePart, style: any, dirVec: Vector3, speed: number, ownerKey: string)
	local map = MapManager.GetActiveMap()
	if not map then return end
	local container = map:FindFirstChild("Gameplay_Runtime") and map.Gameplay_Runtime:FindFirstChild("ActiveMarbles")
	if not container then return end

	local clone = Instance.new("Part")
	clone.Name = "ShadowClone_" .. ownerKey
	clone.Shape = Enum.PartType.Ball
	clone.Size = Vector3.new(ArenaConfig.MarbleDiameter, ArenaConfig.MarbleDiameter, ArenaConfig.MarbleDiameter)
	clone.Position = sourceMarble.Position + dirVec * 1.15
	clone.Material = Enum.Material.Neon
	clone.Color = (type(style) == "table" and style.secondary) or Color3.fromRGB(62, 224, 255)
	clone.Transparency = 0.28
	clone.CustomPhysicalProperties = PhysicalProperties.new(0.55, 0.16, 0.45, 1.0, 1.0)
	clone.CollisionGroup = "Marbles"
	clone.CanCollide = true
	clone.CanTouch = true
	clone.CanQuery = false
	clone:SetAttribute("IsShadowClone", true)
	clone:SetAttribute("OwnerKey", ownerKey)
	clone.Parent = container
	if clone:CanSetNetworkOwnership() then
		clone:SetNetworkOwner(nil)
	end
	local cloneSpd = math.clamp(speed * 0.92, 22, 92)
	clone.AssemblyLinearVelocity = Vector3.new(dirVec.X * cloneSpd, math.clamp(dirVec.Y * 0.4, 0, 6), dirVec.Z * cloneSpd)

	MarblePhysicsService._roundTrove:Add(clone)
	task.delay(2.2, function()
		if clone.Parent then
			clone:Destroy()
		end
	end)
end

function MarblePhysicsService.TriggerThunderChain(marble: BasePart, targetPos: Vector3, powerMult: number?): boolean
	if not marble or not marble.Parent or marble.Anchored then return false end
	local st = MarblePhysicsService._marbleStates[marble]
	if not st or not st.thunderBoost or st.thunderChainUsed then return false end
	st.thunderChainUsed = true
	st.zeroGravTimer = 0.25
	st.slowTimer = 0
	local delta = Vector3.new(targetPos.X - marble.Position.X, 0, targetPos.Z - marble.Position.Z)
	if delta.Magnitude < 0.05 then return false end
	local pMult = (type(powerMult) == "number") and math.clamp(powerMult, 1.0, 1.2) or 1.0
	local chainSpeed = math.clamp(78 * pMult, 70, 96)
	local dir = delta.Unit
	marble.AssemblyLinearVelocity = Vector3.new(dir.X * chainSpeed, 2.2, dir.Z * chainSpeed)
	return true
end

function MarblePhysicsService.BrakeMarble(marble: BasePart)
	if not marble or not marble.Parent then return end
	local st = MarblePhysicsService._marbleStates[marble]
	if st then
		st.zeroGravTimer = 0
		st.curveTimer = 0
		st.crimsonBoost = false
		st.thunderBoost = false
		st.thunderChainUsed = false
		st.solarNova = false
		st.solarNovaUsed = false
		st.ricochetBounces = 0
		st.gyroHoming = false
		st.crescentWave = false
		st.crescentWaveUsed = false
		st.slowTimer = 0.5
	end
	local pos = marble.Position
	local _, surfaceY = getGroundInfo(pos)
	local restY = math.clamp(surfaceY, -0.55, 2.2) + (ArenaConfig.MarbleDiameter or 1.0) * 0.5
	marble.AssemblyLinearVelocity = Vector3.zero
	marble.AssemblyAngularVelocity = Vector3.zero
	if not MarblePhysicsService.IsMarbleInHole(marble) and pos.Y > restY + 0.08 then
		marble.CFrame = CFrame.new(pos.X, restY, pos.Z)
	end
end

function MarblePhysicsService.RemoveMarble(marble: BasePart)
	if not marble then return end
	MarblePhysicsService._marbleStates[marble] = nil
	if marble.Parent then
		marble:Destroy()
	end
end

function MarblePhysicsService.ResetMarbleScoreState(marble: BasePart)
	local st = MarblePhysicsService._marbleStates[marble]
	if st then
		st.scored = false
		st.holeTimer = 0
		st.inZone = false
		st.slowTimer = 0
	end
	if marble and marble.Parent then
		marble:SetAttribute("ScoredInHole", false)
	end
end

function MarblePhysicsService.IsMarbleInHole(marble: BasePart): boolean
	if not marble or not marble.Parent then return false end
	local map = MapManager.GetActiveMap()
	local holeTile = map and map:FindFirstChild("Arena_Grid") and map.Arena_Grid:FindFirstChild("Active_HoleTile")
	if not holeTile then return false end
	local hp = holeTile:GetPivot().Position
	local pos = marble.Position
	local dist = (Vector2.new(pos.X, pos.Z) - Vector2.new(hp.X, hp.Z)).Magnitude
	return pos.Y < -0.6 and dist <= 1.35
end

function MarblePhysicsService.AreAllMarblesStopped(): boolean
	for marble, st in MarblePhysicsService._marbleStates do
		if not marble.Parent then continue end
		if st and st.holeTimer > 0 and not st.scored then
			return false
		end
		local vel = marble.AssemblyLinearVelocity
		local planarSpeed = Vector2.new(vel.X, vel.Z).Magnitude
		if planarSpeed >= 0.12 or math.abs(vel.Y) >= 0.2 then
			return false
		end
	end
	return true
end

function MarblePhysicsService.SetMarbleHover(marble: BasePart, enabled: boolean, hoverHeight: number?)
	if not marble or not marble.Parent then return end
	local st = MarblePhysicsService._marbleStates[marble]
	if enabled then
		local h = hoverHeight or ArenaConfig.HoverHeight or 1.6
		local pos = marble.Position
		local _, surfaceY = getGroundInfo(pos)
		local safeSurfaceY = math.clamp(surfaceY, -0.55, 2.2)
		local baseY = safeSurfaceY + (ArenaConfig.MarbleDiameter or 1.0) * 0.5
		marble.Anchored = true
		marble.AssemblyLinearVelocity = Vector3.zero
		marble.AssemblyAngularVelocity = Vector3.zero
		local hoverPos = Vector3.new(pos.X, baseY + h, pos.Z)
		local holeCenter = ArenaGridManager.GetHoleCenter()
		local toHole = Vector3.new(holeCenter.X - pos.X, 0, holeCenter.Z - pos.Z)
		if toHole.Magnitude > 0.05 then
			marble.CFrame = CFrame.lookAt(hoverPos, hoverPos + toHole.Unit)
		else
			marble.CFrame = CFrame.new(hoverPos)
		end
		local trail = marble:FindFirstChildOfClass("Trail")
		if trail then
			trail:Clear()
		end
		if st then
			st.hovering = true
			st.slowTimer = 0
			st.scored = false
			st.holeTimer = 0
			st.inZone = false
			st.zeroGravTimer = 0
			st.curveTimer = 0
			st.crimsonBoost = false
			st.thunderBoost = false
			st.thunderChainUsed = false
			st.solarNova = false
			st.solarNovaUsed = false
			st.ricochetBounces = 0
			st.gyroHoming = false
			st.crescentWave = false
			st.crescentWaveUsed = false
			st.frozenTimer = 0
		end
		marble:SetAttribute("ScoredInHole", false)
	else
		if st and not st.hovering and not marble.Anchored then
			return
		end
		marble.Anchored = false
		if st then
			st.hovering = false
			st.slowTimer = 0
		end
		if marble:CanSetNetworkOwnership() then
			marble:SetNetworkOwner(nil)
		end
	end
end

function MarblePhysicsService.UpdateMarbleAimPose(marble: BasePart, dir: Vector3)
	if not marble or not marble.Parent then return end
	local st = MarblePhysicsService._marbleStates[marble]
	if not st or not st.hovering then return end
	if dir.Magnitude < 0.01 then return end
	local pos = marble.Position
	marble.CFrame = CFrame.lookAt(pos, pos + dir.Unit)
end

function MarblePhysicsService.StopAllMarbles()
	for marble, st in MarblePhysicsService._marbleStates do
		if marble and marble.Parent and not marble.Anchored then
			local vel = marble.AssemblyLinearVelocity
			marble.AssemblyLinearVelocity = Vector3.new(0, math.min(0, vel.Y), 0)
			marble.AssemblyAngularVelocity = Vector3.zero
		end
		if st then
			st.slowTimer = 0
			st.zeroGravTimer = 0
			st.curveTimer = 0
			st.crimsonBoost = false
			st.thunderBoost = false
			st.thunderChainUsed = false
		end
	end
end

function MarblePhysicsService.LaunchMarble(marble: BasePart, velocity: Vector3, skillOpts: any?)
	local vel = velocity
	local isCrimson = (type(skillOpts) == "table" and skillOpts.skillId == "CrimsonDrive")
	local isThunder = (type(skillOpts) == "table" and skillOpts.skillId == "ThunderFlash")
	local isTidal = (type(skillOpts) == "table" and skillOpts.skillId == "TidalCurve")
	local isSolarNova = (type(skillOpts) == "table" and skillOpts.skillId == "SolarNova")
	local isRicochet = (type(skillOpts) == "table" and skillOpts.skillId == "RubberRicochet")
	local isGyro = (type(skillOpts) == "table" and skillOpts.skillId == "AeroGyro")
	local isCrescent = (type(skillOpts) == "table" and skillOpts.skillId == "CrescentWave")
	local isStraightBoost = isCrimson or isThunder
	local pMult = (type(skillOpts) == "table" and type(skillOpts.powerMult) == "number")
		and math.clamp(skillOpts.powerMult, 1.0, 1.2)
		or 1.0
	local maxSpd = isStraightBoost and (138 * pMult) or ArenaConfig.MaxLaunchSpeed
	if isStraightBoost then
		local spdScale = (isThunder and 1.32 or 1.28) * pMult
		vel = Vector3.new(vel.X * spdScale, math.clamp(vel.Y * 0.25, -1.0, 4.0), vel.Z * spdScale)
	end
	if isRicochet then
		marble.CustomPhysicalProperties = PhysicalProperties.new(1.15, 0.10, 0.98, 1.0, 1.2)
	else
		marble.CustomPhysicalProperties = MARBLE_PHYS
	end
	local maxVy = ArenaConfig.MaxVerticalSpeed or 48
	if vel.Y > maxVy then
		vel = Vector3.new(vel.X, maxVy, vel.Z)
	elseif vel.Y < -maxVy then
		vel = Vector3.new(vel.X, -maxVy, vel.Z)
	end
	if vel.Magnitude > maxSpd then
		vel = vel.Unit * maxSpd
	end
	marble.Anchored = false
	marble:SetNetworkOwner(nil)
	local flatDir = Vector3.new(vel.X, 0, vel.Z)
	local st = MarblePhysicsService._marbleStates[marble]
	if st then
		st.hovering = false
		st.slowTimer = 0
		st.zeroGravTimer = isThunder and 0.42 or (isCrimson and 0.44 or 0)
		st.crimsonBoost = isCrimson
		st.thunderBoost = isThunder
		st.thunderChainUsed = false
		st.solarNova = isSolarNova
		st.solarNovaUsed = false
		st.ricochetBounces = isRicochet and 3 or 0
		st.ricochetLastBounceAt = 0
		st.gyroHoming = isGyro
		st.gyroIsHunter = (marble:GetAttribute("IsHunter") == true)
		st.crescentWave = isCrescent
		st.crescentWaveUsed = false
		st.crescentDir = (flatDir.Magnitude > 0.05) and flatDir.Unit or Vector3.new(0, 0, -1)
		st.curveTimer = isTidal and 0.95 or 0
		st.curveSign = (type(skillOpts) == "table" and tonumber(skillOpts.curveSign)) or 1
		st.curveMult = pMult
	end
	marble.AssemblyLinearVelocity = vel

	local remFolder = ReplicatedStorage:FindFirstChild("Remotes")
	local vfxRem = remFolder and remFolder:FindFirstChild("MarbleVFX")
	if vfxRem and vfxRem:IsA("RemoteEvent") then
		local pc = marble:GetAttribute("PrimaryColor")
		local sc = marble:GetAttribute("SecondaryColor")
		local cA = (typeof(pc) == "Color3") and pc or marble.Color
		local cB = (typeof(sc) == "Color3") and sc or Color3.fromRGB(255, 240, 190)
		local dirU = (vel.Magnitude > 0.01) and vel.Unit or Vector3.new(0, 0, -1)
		vfxRem:FireAllClients("FlickLaunch", marble.Position, {
			dir = { dirU.X, dirU.Y, dirU.Z },
			speed = vel.Magnitude,
			primary = { cA.R, cA.G, cA.B },
			secondary = { cB.R, cB.G, cB.B },
			isHunter = marble:GetAttribute("IsHunter") == true,
		})
	end
end

function MarblePhysicsService.OnMarbleScored(callback: (BasePart) -> ())
	MarblePhysicsService._scoredCallback = callback
end

function MarblePhysicsService.OnMarbleHit(callback: (BasePart, BasePart) -> ())
	MarblePhysicsService._hitCallback = callback
end

function MarblePhysicsService.ResetRound(nextRow: number?, nextCol: number?)
	MarblePhysicsService._roundTrove:Clean()
	table.clear(MarblePhysicsService._marbleStates)
	table.clear(MarblePhysicsService._pairCooldowns)
	MarblePhysicsService._activeZone = nil

	if nextRow and nextCol then
		ArenaGridManager.SwapHoleTo(nextRow, nextCol)
	end
	MarblePhysicsService.BindHoleZone()
end

function MarblePhysicsService.Init()
	if MarblePhysicsService._initialized then return end
	MarblePhysicsService._initialized = true

	MarblePhysicsService.SetupCollisionGroups()
	MarblePhysicsService.BindHoleZone()

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Include

	RunService.Stepped:Connect(function()
		local map = MapManager.GetActiveMap()
		if not map then return end
		local grid = map:FindFirstChild("Arena_Grid")
		local holeTile = grid and grid:FindFirstChild("Active_HoleTile")
		if not holeTile then return end
		local hp = holeTile:GetPivot().Position
		local holeXZ = Vector2.new(hp.X, hp.Z)

		for marble in MarblePhysicsService._marbleStates do
			if not marble.Parent or marble.Anchored then continue end
			local vel = marble.AssemblyLinearVelocity
			if vel.Y <= 0.005 or vel.Y >= 2.2 then continue end
			local pos = marble.Position
			local dist = (Vector2.new(pos.X, pos.Z) - holeXZ).Magnitude
			if dist > 2.2 then
				local grounded, _, isFlat = getGroundInfo(pos)
				if grounded and isFlat then
					marble.AssemblyLinearVelocity = Vector3.new(vel.X, 0, vel.Z)
				end
			end
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local map = MapManager.GetActiveMap()
		if not map then return end
		local runtime = map:FindFirstChild("Gameplay_Runtime")
		local activeContainer = runtime and runtime:FindFirstChild("ActiveMarbles")
		local grid = map:FindFirstChild("Arena_Grid")
		local holeTile = grid and grid:FindFirstChild("Active_HoleTile")
		if not activeContainer or not holeTile then return end

		local holePivot = holeTile:GetPivot().Position
		local holeXZ = Vector2.new(holePivot.X, holePivot.Z)
		local holeZonePart = holeTile:FindFirstChild("Hole_Zone")

		local inHoleParts = {}
		if holeZonePart then
			overlapParams.FilterDescendantsInstances = { activeContainer }
			for _, p in Workspace:GetPartsInPart(holeZonePart, overlapParams) do
				inHoleParts[p] = true
			end
		end

		for marble, st in MarblePhysicsService._marbleStates do
			if not marble.Parent or marble.Anchored then continue end

			if marble:CanSetNetworkOwnership() and marble:GetNetworkOwner() ~= nil then
				marble:SetNetworkOwner(nil)
			end

			local pos = marble.Position
			local vel = marble.AssemblyLinearVelocity
			local distToHole = (Vector2.new(pos.X, pos.Z) - holeXZ).Magnitude

			if st.frozenTimer and st.frozenTimer > 0 then
				st.frozenTimer = math.max(0, st.frozenTimer - dt)
				marble.AssemblyLinearVelocity = Vector3.zero
				marble.AssemblyAngularVelocity = Vector3.zero
				continue
			end

			-- RubberRicochet: wall bounce speed boost (+20% up to 3 bounces)
			if (st.ricochetBounces or 0) > 0 then
				local nowT = os.clock()
				if (math.abs(pos.X) > 28.6 or math.abs(pos.Z) > 28.6) and (nowT - (st.ricochetLastBounceAt or 0)) > 0.22 then
					st.ricochetLastBounceAt = nowT
					st.ricochetBounces -= 1
					local nx = (math.abs(pos.X) > 28.6) and (-math.sign(pos.X)) or 0
					local nz = (math.abs(pos.Z) > 28.6) and (-math.sign(pos.Z)) or 0
					local vx = (nx ~= 0 and math.sign(vel.X) ~= nx) and -vel.X or vel.X
					local vz = (nz ~= 0 and math.sign(vel.Z) ~= nz) and -vel.Z or vel.Z
					local boosted = Vector3.new(vx * 1.20, vel.Y, vz * 1.20)
					if boosted.Magnitude > 118 then
						boosted = boosted.Unit * 118
					end
					vel = boosted
					marble.AssemblyLinearVelocity = vel
					local remF = ReplicatedStorage:FindFirstChild("Remotes")
					local vfxR = remF and remF:FindFirstChild("MarbleVFX")
					if vfxR and vfxR:IsA("RemoteEvent") then
						vfxR:FireAllClients("Skill", pos, { skillId = "RubberRicochet", action = "Bounce" })
					end
				end
			end

			-- AeroGyro: soft homing pull within 6.5 studs toward hole or nearest enemy
			if st.gyroHoming then
				local targetXZ: Vector2? = nil
				local bestD = 6.5
				if st.gyroIsHunter then
					for otherM in MarblePhysicsService._marbleStates do
						if otherM ~= marble and otherM.Parent then
							local d = (Vector2.new(otherM.Position.X, otherM.Position.Z) - Vector2.new(pos.X, pos.Z)).Magnitude
							if d > 0.9 and d < bestD then
								bestD = d
								targetXZ = Vector2.new(otherM.Position.X, otherM.Position.Z)
							end
						end
					end
				elseif distToHole > 0.7 and distToHole < 6.5 then
					targetXZ = holeXZ
				end
				if targetXZ then
					local toT = targetXZ - Vector2.new(pos.X, pos.Z)
					if toT.Magnitude > 0.2 then
						local pull = toT.Unit * (24 * dt)
						vel = Vector3.new(vel.X + pull.X, vel.Y, vel.Z + pull.Y)
						marble.AssemblyLinearVelocity = vel
					end
				end
			end

			if st.zeroGravTimer and st.zeroGravTimer > 0 then
				st.zeroGravTimer = math.max(0, st.zeroGravTimer - dt)
				vel = Vector3.new(vel.X, vel.Y + Workspace.Gravity * dt * 0.94, vel.Z)
				marble.AssemblyLinearVelocity = vel
			end

			if st.curveTimer and st.curveTimer > 0 then
				st.curveTimer = math.max(0, st.curveTimer - dt)
				local planar = Vector2.new(vel.X, vel.Z).Magnitude
				if planar > 2.0 then
					local curYaw = math.atan2(vel.X, vel.Z)
					local nextYaw = curYaw + (st.curveSign or 1) * 1.55 * (st.curveMult or 1.0) * dt
					vel = Vector3.new(math.sin(nextYaw) * planar, vel.Y, math.cos(nextYaw) * planar)
					marble.AssemblyLinearVelocity = vel
				end
			end

			if distToHole > 2.2 and vel.Y > 0.005 and vel.Y < 2.2 then
				local grounded, _, isFlat = getGroundInfo(pos)
				if grounded and isFlat then
					vel = Vector3.new(vel.X, 0, vel.Z)
					marble.AssemblyLinearVelocity = vel
				end
			end

			local speedCap = (st.crimsonBoost or st.thunderBoost) and 140 or 120
			if vel.Magnitude > speedCap then
				vel = vel.Unit * speedCap
				marble.AssemblyLinearVelocity = vel
			end

			local insideZone = st.inZone or inHoleParts[marble] == true
			if not st.scored and insideZone and pos.Y < -0.6 and vel.Magnitude < 2.0 then
				st.holeTimer += dt
				if st.holeTimer >= 0.3 then
					st.scored = true
					marble:SetAttribute("ScoredInHole", true)
					if MarblePhysicsService._scoredCallback then
						local ok, accepted = pcall(MarblePhysicsService._scoredCallback, marble)
						if ok and accepted == false then
							st.scored = false
							st.holeTimer = 0
							marble:SetAttribute("ScoredInHole", false)
						end
					end
				end
			elseif pos.Y >= -0.55 then
				st.holeTimer = 0
				if st.scored then
					st.scored = false
					marble:SetAttribute("ScoredInHole", false)
				end
			end

			local onFunnelSlope = (distToHole >= 1.25 and distToHole <= 2.15 and pos.Y > -0.45)
			if grounded and not onFunnelSlope then
				local planarSpeed = Vector2.new(vel.X, vel.Z).Magnitude
				if isFlat then
					-- Smooth, easy rolling on flat dirt (lower drag so marbles glide & scatter out of danger!)
					if planarSpeed >= 1.35 then
						local drag = math.exp(-0.42 * dt)
						marble.AssemblyLinearVelocity = Vector3.new(vel.X * drag, vel.Y, vel.Z * drag)
						marble.AssemblyAngularVelocity = marble.AssemblyAngularVelocity * drag
					elseif planarSpeed > 0 then
						local damp = math.exp(-3.8 * dt)
						marble.AssemblyLinearVelocity = Vector3.new(vel.X * damp, vel.Y, vel.Z * damp)
						marble.AssemblyAngularVelocity = marble.AssemblyAngularVelocity * damp
					end
					if planarSpeed < 0.22 then
						st.slowTimer += dt
						if st.slowTimer >= 0.38 then
							marble.AssemblyLinearVelocity = Vector3.new(0, math.min(0, vel.Y), 0)
							marble.AssemblyAngularVelocity = Vector3.zero
						end
					else
						st.slowTimer = 0
					end
				else
					-- Gentle natural rolling on mounds & dips (gravity carries marbles smoothly down slopes!)
					local slopeDrag = math.exp(-0.22 * dt)
					marble.AssemblyLinearVelocity = Vector3.new(vel.X * slopeDrag, vel.Y, vel.Z * slopeDrag)
					marble.AssemblyAngularVelocity = marble.AssemblyAngularVelocity * slopeDrag
					if planarSpeed < 0.16 and math.abs(vel.Y) < 0.16 then
						st.slowTimer += dt
						if st.slowTimer >= 0.45 then
							marble.AssemblyLinearVelocity = Vector3.zero
							marble.AssemblyAngularVelocity = Vector3.zero
						end
					else
						st.slowTimer = 0
					end
				end
			elseif not grounded then
				st.slowTimer = 0
			end
		end
	end)
end

return MarblePhysicsService
