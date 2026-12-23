--!strict
-- LobbyTowerService: 2-Story Classic Roblox Stud Thai Wooden Sala (Natural Disaster Survival style)
-- Placed at South (+Z = 44..84, Floor 1 Y = 18.0, Floor 2 Y = 28.5) facing North (-Z) overlooking all 3 maps.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local SkillModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkillModels"))

local LobbyTowerService = {}

type StandVisual = {
	styleIdx: number,
	skillId: string,
	center: Vector3,
	marbleParts: { { part: BasePart, localCF: CFrame } },
	skillRig: SkillModels.SkillRig,
}

local TOWER_NAME = "Lobby_ViewingTower"
local AVATAR_GROUP = "LobbyAvatars"

local _initialized = false
local _tower: Model? = nil
local _spawns: { SpawnLocation } = {}
local _stands: { StandVisual } = {}
local _shouldBeInLobby: { [Player]: boolean } = {}
local _spawnToken: { [Player]: number } = {}
local _spawnCursor = 0
local _onSelectStyle: ((Player, number) -> ())? = nil

-- Live SurfaceGui refs on the Sala Match Board
local _boardPhaseLbl: TextLabel? = nil
local _boardSubLbl: TextLabel? = nil
local _boardAliveLbl: TextLabel? = nil
local _boardWinsLbl: TextLabel? = nil

local TEAK_MAIN = Color3.fromRGB(134, 88, 54)
local TEAK_DARK = Color3.fromRGB(92, 58, 36)
local TEAK_LIGHT = Color3.fromRGB(164, 114, 72)
local STONE_BASE = Color3.fromRGB(118, 116, 112)
local ROOF_RED = Color3.fromRGB(178, 56, 38)
local ROOF_DARK = Color3.fromRGB(138, 40, 28)
local THAI_GOLD = Color3.fromRGB(244, 196, 68)
local CARPET_RED = Color3.fromRGB(152, 42, 42)

local STYLE_THAI_NAMES = {
	"เนตรแมวทับทิม",
	"เนตรแมวสมุทร",
	"นมหอยทองคำ",
	"เกลียวมรกต",
	"อินเดียนลุตซ์",
}

local function makeStudPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	canCollide: boolean?,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Plastic
	if p.Material == Enum.Material.Plastic then
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Inlet
	else
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
	end
	p.Anchored = true
	p.CanCollide = (canCollide ~= false)
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function makeBarrier(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	local b = Instance.new("Part")
	b.Name = name
	b.Size = size
	b.CFrame = cf
	b.Transparency = 1
	b.Anchored = true
	b.CanCollide = true
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = false
	b.Parent = parent
	return b
end

local function buildRailingRun(parent: Instance, prefix: string, p1: Vector3, p2: Vector3, baseY: number)
	local delta = Vector3.new(p2.X - p1.X, 0, p2.Z - p1.Z)
	local len = delta.Magnitude
	if len < 0.2 then return end
	local mid = Vector3.new((p1.X + p2.X) * 0.5, baseY, (p1.Z + p2.Z) * 0.5)
	local dirCF = CFrame.lookAt(mid, mid + delta.Unit)

	-- Top & middle horizontal wooden rails (waist-high 2.35 Studs so view down to arena is wide open)
	makeStudPart(parent, prefix .. "_TopRail", Vector3.new(0.55, 0.35, len + 0.55), dirCF * CFrame.new(0, 2.20, 0), TEAK_LIGHT, true)
	makeStudPart(parent, prefix .. "_MidRail", Vector3.new(0.38, 0.26, len), dirCF * CFrame.new(0, 1.15, 0), TEAK_DARK, true)

	local postCount = math.max(2, math.floor(len / 5.5) + 1)
	for i = 0, postCount - 1 do
		local a = (postCount <= 1) and 0 or (i / (postCount - 1))
		local zOff = (a - 0.5) * len
		makeStudPart(parent, string.format("%s_Post_%d", prefix, i + 1), Vector3.new(0.75, 2.45, 0.75), dirCF * CFrame.new(0, 1.225, zOff), TEAK_DARK, true)
		if i == 0 or i == postCount - 1 then
			makeStudPart(parent, string.format("%s_Cap_%d", prefix, i + 1), Vector3.new(0.95, 0.28, 0.95), dirCF * CFrame.new(0, 2.58, zOff), THAI_GOLD, false)
		end
	end
end

local function buildShowcaseMarbleParts(parent: Instance, style: any): { { part: BasePart, localCF: CFrame } }
	local parts: { { part: BasePart, localCF: CFrame } } = {}
	local scale = 1.32

	local function addP(name: string, shape: Enum.PartType, sz: Vector3, lcf: CFrame, mat: Enum.Material, col: Color3, trans: number, refl: number?)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = sz * scale
		p.Material = mat
		p.Color = col
		p.Transparency = trans
		p.Reflectance = refl or 0
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		table.insert(parts, { part = p, localCF = CFrame.new(lcf.Position * scale) * (lcf - lcf.Position) })
		return p
	end

	-- Only marbles use smooth glossy Glass!
	addP("GlassShell", Enum.PartType.Ball, Vector3.new(1, 1, 1), CFrame.new(), Enum.Material.Glass, style.shellColor, 0.56, 0.30)

	if style.kind == "CatsEye" then
		for i = 0, 2 do
			local ang = math.rad(i * 60)
			local col = (i % 2 == 0) and style.primary or style.secondary
			local vane = addP("Vane_" .. i, Enum.PartType.Block, Vector3.new(0.84, 0.20, 0.56), CFrame.Angles(math.rad(20), ang, math.rad(12)), Enum.Material.SmoothPlastic, col, 0)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = vane
		end
		addP("Core", Enum.PartType.Ball, Vector3.new(0.28, 0.28, 0.28), CFrame.new(), Enum.Material.Neon, style.accent, 0.18)
	elseif style.kind == "Clambroth" then
		addP("Base", Enum.PartType.Ball, Vector3.new(0.84, 0.84, 0.84), CFrame.new(), Enum.Material.SmoothPlastic, style.primary, 0)
		addP("BandA", Enum.PartType.Cylinder, Vector3.new(0.11, 0.87, 0.87), CFrame.new(), Enum.Material.SmoothPlastic, style.secondary, 0)
		addP("BandB", Enum.PartType.Cylinder, Vector3.new(0.11, 0.87, 0.87), CFrame.Angles(0, 0, math.rad(90)), Enum.Material.SmoothPlastic, style.accent, 0)
		addP("BandC", Enum.PartType.Cylinder, Vector3.new(0.11, 0.87, 0.87), CFrame.Angles(0, math.rad(90), 0), Enum.Material.SmoothPlastic, style.secondary, 0)
	elseif style.kind == "Lutz" then
		addP("Base", Enum.PartType.Ball, Vector3.new(0.84, 0.84, 0.84), CFrame.new(), Enum.Material.SmoothPlastic, style.primary, 0)
		addP("GoldA", Enum.PartType.Cylinder, Vector3.new(0.12, 0.87, 0.87), CFrame.new(), Enum.Material.Metal, style.secondary, 0, 0.25)
		addP("GoldB", Enum.PartType.Cylinder, Vector3.new(0.12, 0.87, 0.87), CFrame.Angles(0, math.rad(90), 0), Enum.Material.Metal, style.secondary, 0, 0.25)
		addP("Core", Enum.PartType.Ball, Vector3.new(0.88, 0.88, 0.88), CFrame.new(), Enum.Material.Neon, style.accent, 0.72)
	end

	return parts
end

function LobbyTowerService.BuildTower(): Model
	local existing = Workspace:FindFirstChild(TOWER_NAME)
	if existing then
		existing:Destroy()
	end
	table.clear(_spawns)
	table.clear(_stands)

	local tower = Instance.new("Model")
	tower.Name = TOWER_NAME

	local structFolder = Instance.new("Folder")
	structFolder.Name = "Structure"
	structFolder.Parent = tower

	local spawnsFolder = Instance.new("Folder")
	spawnsFolder.Name = "LobbySpawns"
	spawnsFolder.Parent = tower

	local standsFolder = Instance.new("Folder")
	standsFolder.Name = "StyleStands"
	standsFolder.Parent = tower

	local boardsFolder = Instance.new("Folder")
	boardsFolder.Name = "InfoBoards"
	boardsFolder.Parent = tower

	local barriersFolder = Instance.new("Folder")
	barriersFolder.Name = "SafetyBarriers"
	barriersFolder.Parent = tower

	-- 1. Support Stilts (X in {-26, -7.5, 7.5, 26}, Z in {50, 66, 82}) — clears all shrubs/fences across all 3 maps
	for _, px in { -26, -7.5, 7.5, 26 } do
		for _, pz in { 50, 66, 82 } do
			makeStudPart(structFolder, "PillarFoot", Vector3.new(3.4, 1.6, 3.4), CFrame.new(px, 0.8, pz), STONE_BASE, true)
			makeStudPart(structFolder, "StiltPillar", Vector3.new(2.2, 16.0, 2.2), CFrame.new(px, 8.8, pz), TEAK_DARK, true)
			makeStudPart(structFolder, "PillarBracket", Vector3.new(3.0, 0.9, 3.0), CFrame.new(px, 16.2, pz), TEAK_LIGHT, true)
		end
	end
	for _, bz in { 50, 66, 82 } do
		makeStudPart(structFolder, "CrossBeam", Vector3.new(54.5, 1.2, 1.6), CFrame.new(0, 16.1, bz), TEAK_DARK, true)
	end

	-- 2. Floor 1 — Main Sala Viewing Deck (top surface Y = 18.0, X[-28..28], Z[48..84] + Balcony X[-18..18], Z[44..48])
	makeStudPart(structFolder, "Deck1_Main", Vector3.new(56, 1.5, 36), CFrame.new(0, 17.25, 66), TEAK_MAIN, true)
	makeStudPart(structFolder, "Deck1_Balcony", Vector3.new(36, 1.5, 4), CFrame.new(0, 17.25, 46), TEAK_MAIN, true)
	makeStudPart(structFolder, "Deck1_TrimFront", Vector3.new(36.8, 0.5, 0.8), CFrame.new(0, 17.8, 43.9), THAI_GOLD, false)
	makeStudPart(structFolder, "Deck1_CarpetGold", Vector3.new(18.6, 0.08, 12.6), CFrame.new(0, 18.02, 60), THAI_GOLD, false)
	makeStudPart(structFolder, "Deck1_CarpetRed", Vector3.new(17.4, 0.10, 11.4), CFrame.new(0, 18.04, 60), CARPET_RED, false)

	-- Viewing benches on balcony wings (plain Parts so players don't accidentally sit-lock)
	for _, bx in { -11.5, 11.5 } do
		makeStudPart(structFolder, "BalconyBenchTop", Vector3.new(6.4, 0.5, 2.0), CFrame.new(bx, 19.15, 47.4), TEAK_LIGHT, true)
		makeStudPart(structFolder, "BalconyBenchLegL", Vector3.new(0.8, 0.9, 1.8), CFrame.new(bx - 2.4, 18.45, 47.4), TEAK_DARK, true)
		makeStudPart(structFolder, "BalconyBenchLegR", Vector3.new(0.8, 0.9, 1.8), CFrame.new(bx + 2.4, 18.45, 47.4), TEAK_DARK, true)
	end

	-- Floor 1 Perimeter Balustrades
	buildRailingRun(structFolder, "F1_BalcFront", Vector3.new(-17.7, 18, 44.35), Vector3.new(17.7, 18, 44.35), 18.0)
	buildRailingRun(structFolder, "F1_BalcSideL", Vector3.new(-17.7, 18, 44.35), Vector3.new(-17.7, 18, 48.35), 18.0)
	buildRailingRun(structFolder, "F1_BalcSideR", Vector3.new(17.7, 18, 44.35), Vector3.new(17.7, 18, 48.35), 18.0)
	buildRailingRun(structFolder, "F1_WingFrontL", Vector3.new(-27.6, 18, 48.35), Vector3.new(-17.7, 18, 48.35), 18.0)
	buildRailingRun(structFolder, "F1_WingFrontR", Vector3.new(17.7, 18, 48.35), Vector3.new(27.6, 18, 48.35), 18.0)
	buildRailingRun(structFolder, "F1_SideL", Vector3.new(-27.6, 18, 48.35), Vector3.new(-27.6, 18, 83.65), 18.0)
	buildRailingRun(structFolder, "F1_SideR", Vector3.new(27.6, 18, 48.35), Vector3.new(27.6, 18, 83.65), 18.0)
	buildRailingRun(structFolder, "F1_Back", Vector3.new(-27.6, 18, 83.65), Vector3.new(27.6, 18, 83.65), 18.0)

	-- 3. Twin Side Staircases (X = ±23.6, clear of Floor 2 slab X[-19.5..19.5] so headroom is 100% open!)
	local numSteps = 14
	local stepRise = 0.75 -- 14 * 0.75 = 10.5 -> 18.0 to 28.5
	local stepRun = 1.35
	local stairStartZ = 75.0
	for _, sideSign in { -1, 1 } do
		local tag = (sideSign < 0) and "W" or "E"
		local sx = sideSign * 23.6
		for s = 1, numSteps do
			local topY = 18.0 + s * stepRise
			local szZ = stairStartZ - (s - 0.5) * stepRun
			makeStudPart(
				structFolder,
				string.format("Stair_%s_%d", tag, s),
				Vector3.new(6.2, stepRise, stepRun + 0.15),
				CFrame.new(sx, topY - stepRise * 0.5, szZ),
				(s % 2 == 0) and TEAK_LIGHT or TEAK_MAIN,
				true
			)
		end
		-- Support stringer beam under stairs
		local midY = 18.0 + 5.25 - 0.7
		local midZ = stairStartZ - (numSteps * stepRun) * 0.5
		local slopeLen = math.sqrt((numSteps * stepRun) ^ 2 + 10.5 ^ 2)
		local pitch = math.atan2(10.5, numSteps * stepRun)
		makeStudPart(
			structFolder,
			"StairBeam_" .. tag,
			Vector3.new(5.4, 0.9, slopeLen),
			CFrame.new(sx, midY, midZ) * CFrame.Angles(pitch, 0, 0),
			TEAK_DARK,
			false
		)
		-- Top stair landing (Z in [48..56.1], connects smoothly into Floor 2 X[-19.5..19.5])
		makeStudPart(
			structFolder,
			"Deck2_Landing_" .. tag,
			Vector3.new(8.2, 1.2, 8.2),
			CFrame.new(sideSign * 23.6, 27.9, 52.1),
			TEAK_MAIN,
			true
		)
	end

	-- 4. Floor 2 — Upper Sala Rooftop Viewing Deck (top surface Y = 28.5)
	-- Columns supporting Floor 2 from Floor 1 (spaced at ±18.8 and ±10.8 so all 5 pedestals sit 100% in the open!)
	for _, cx in { -18.8, -10.8, 10.8, 18.8 } do
		for _, cz in { 49.2, 75.4 } do
			makeStudPart(structFolder, "F1ToF2Column", Vector3.new(1.6, 9.3, 1.6), CFrame.new(cx, 22.65, cz), TEAK_DARK, true)
		end
	end
	makeStudPart(structFolder, "Deck2_Main", Vector3.new(39.0, 1.2, 28.0), CFrame.new(0, 27.9, 62.0), TEAK_MAIN, true)
	makeStudPart(structFolder, "Deck2_FrontTrim", Vector3.new(55.4, 0.45, 0.8), CFrame.new(0, 28.35, 47.9), THAI_GOLD, false)

	-- Floor 2 Railings (open passage between Landing X=±19.5..±27.6 at Z=48..56.2, guarded everywhere else!)
	buildRailingRun(structFolder, "F2_Front", Vector3.new(-27.3, 28.5, 48.35), Vector3.new(27.3, 28.5, 48.35), 28.5)
	buildRailingRun(structFolder, "F2_LandingSideL", Vector3.new(-27.3, 28.5, 48.35), Vector3.new(-27.3, 28.5, 56.0), 28.5)
	buildRailingRun(structFolder, "F2_LandingSideR", Vector3.new(27.3, 28.5, 48.35), Vector3.new(27.3, 28.5, 56.0), 28.5)
	buildRailingRun(structFolder, "F2_InnerWellL", Vector3.new(-19.2, 28.5, 56.4), Vector3.new(-19.2, 28.5, 75.65), 28.5)
	buildRailingRun(structFolder, "F2_InnerWellR", Vector3.new(19.2, 28.5, 56.4), Vector3.new(19.2, 28.5, 75.65), 28.5)
	buildRailingRun(structFolder, "F2_Back", Vector3.new(-19.2, 28.5, 75.65), Vector3.new(19.2, 28.5, 75.65), 28.5)

	-- 5. Traditional Stepped Classic Stud Thai Sala Roof (Y = 38.5..47.2, open front center view!)
	for _, cx in { -18.2, 18.2 } do
		for _, cz in { 49.2, 62.0, 74.8 } do
			makeStudPart(structFolder, "RoofColumn", Vector3.new(1.5, 10.2, 1.5), CFrame.new(cx, 33.6, cz), TEAK_DARK, true)
			makeStudPart(structFolder, "RoofColGold", Vector3.new(1.8, 0.5, 1.8), CFrame.new(cx, 38.4, cz), THAI_GOLD, false)
		end
	end
	makeStudPart(structFolder, "RoofTier1_Eaves", Vector3.new(44.0, 1.1, 31.6), CFrame.new(0, 39.25, 62.0), ROOF_RED, false)
	makeStudPart(structFolder, "RoofTier1_GoldTrim", Vector3.new(44.8, 0.4, 32.4), CFrame.new(0, 38.75, 62.0), THAI_GOLD, false)
	makeStudPart(structFolder, "RoofTier2", Vector3.new(34.0, 1.5, 26.8), CFrame.new(0, 40.55, 62.0), ROOF_DARK, false)
	makeStudPart(structFolder, "RoofTier3", Vector3.new(22.0, 1.6, 22.4), CFrame.new(0, 42.10, 62.0), ROOF_RED, false)
	makeStudPart(structFolder, "RoofTier4", Vector3.new(11.0, 1.5, 18.4), CFrame.new(0, 43.65, 62.0), ROOF_DARK, false)
	makeStudPart(structFolder, "RoofRidgeGold", Vector3.new(3.2, 1.2, 19.6), CFrame.new(0, 45.0, 62.0), THAI_GOLD, false)

	-- Classic Stud Golden Chofah (Thai gable finial spires) on North & South peaks
	for _, gz in { 52.0, 72.0 } do
		local tilt = (gz < 62) and -1 or 1
		makeStudPart(structFolder, "ChofahBase", Vector3.new(1.4, 1.8, 1.4), CFrame.new(0, 46.1, gz), THAI_GOLD, false)
		makeStudPart(structFolder, "ChofahTip", Vector3.new(0.9, 1.8, 0.9), CFrame.new(0, 47.6, gz + tilt * 0.55) * CFrame.Angles(tilt * math.rad(20), 0, 0), THAI_GOLD, false)
	end

	-- 6. Invisible Spectator Fall-Prevention Barriers (CanQuery = false so cameras never clip!)
	makeBarrier(barriersFolder, "Barrier_BalcFront", Vector3.new(37, 28, 1.2), CFrame.new(0, 32, 43.5))
	makeBarrier(barriersFolder, "Barrier_BalcL", Vector3.new(1.2, 28, 5.2), CFrame.new(-18.3, 32, 45.8))
	makeBarrier(barriersFolder, "Barrier_BalcR", Vector3.new(1.2, 28, 5.2), CFrame.new(18.3, 32, 45.8))
	makeBarrier(barriersFolder, "Barrier_FrontWingL", Vector3.new(11, 28, 1.2), CFrame.new(-23.2, 32, 47.6))
	makeBarrier(barriersFolder, "Barrier_FrontWingR", Vector3.new(11, 28, 1.2), CFrame.new(23.2, 32, 47.6))
	makeBarrier(barriersFolder, "Barrier_SideL", Vector3.new(1.2, 28, 37.5), CFrame.new(-28.3, 32, 66))
	makeBarrier(barriersFolder, "Barrier_SideR", Vector3.new(1.2, 28, 37.5), CFrame.new(28.3, 32, 66))
	makeBarrier(barriersFolder, "Barrier_Back", Vector3.new(57.5, 28, 1.2), CFrame.new(0, 32, 84.3))

	-- 7. 6 Lobby SpawnLocations facing North (-Z, overlooking the 60x60 arena!)
	for i, sx in { -12.5, -7.5, -2.5, 2.5, 7.5, 12.5 } do
		local sp = Instance.new("SpawnLocation")
		sp.Name = "Spawn_L" .. i
		sp.Size = Vector3.new(4, 0.2, 4)
		sp.CFrame = CFrame.new(sx, 18.1, 59.0) -- Default CFrame faces -Z (North)!
		sp.Transparency = 1
		sp.Anchored = true
		sp.CanCollide = false
		sp.CanQuery = false
		sp.CanTouch = false
		sp.Neutral = true
		sp.Enabled = true
		sp.Duration = 0
		sp.Parent = spawnsFolder
		table.insert(_spawns, sp)
	end

	-- 8. 5 Classic Stud Marble & Anime Skill Pedestals (Z = 72.0, X in {-14.4, -7.2, 0, 7.2, 14.4}, clear of all columns!)
	local skillsByStyle = ArenaConfig.MarbleSkills or {}
	for idx = 1, 5 do
		local st = ArenaConfig.MarbleStyles[idx]
		local sk = skillsByStyle[st.name] or skillsByStyle.CatsEye_Ruby
		local sx = (idx - 3) * 7.2
		local sz = 72.0

		local standModel = Instance.new("Model")
		standModel.Name = "StyleStand_" .. idx
		standModel.Parent = standsFolder

		makeStudPart(standModel, "PlinthBase", Vector3.new(3.6, 0.9, 3.6), CFrame.new(sx, 18.45, sz), TEAK_DARK, true)
		makeStudPart(standModel, "PlinthMid", Vector3.new(2.6, 1.3, 2.6), CFrame.new(sx, 19.55, sz), TEAK_LIGHT, true)
		makeStudPart(standModel, "PlinthAccent", Vector3.new(3.0, 0.35, 3.0), CFrame.new(sx, 20.38, sz), sk.color, true)

		local orbCenter = Vector3.new(sx, 21.85, sz)
		local marbleParts = buildShowcaseMarbleParts(standModel, st)
		local skillRig = SkillModels.Create(sk.id, standModel, 1.12, true)

		-- Initial placement so Edit mode shows the marble + skill rig nicely positioned!
		local initRoot = CFrame.new(orbCenter)
		for _, mp in marbleParts do
			mp.part.CFrame = initRoot * mp.localCF
		end
		SkillModels.SetPivot(skillRig, initRoot, 0, 1)

		local promptAnchor = Instance.new("Part")
		promptAnchor.Name = "PromptAnchor"
		promptAnchor.Size = Vector3.new(1, 1, 1)
		promptAnchor.CFrame = CFrame.new(sx, 20.8, sz)
		promptAnchor.Transparency = 1
		promptAnchor.Anchored = true
		promptAnchor.CanCollide = false
		promptAnchor.CanQuery = false
		promptAnchor.CanTouch = false
		promptAnchor.Parent = standModel

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "EquipStylePrompt"
		prompt.ActionText = "เลือกลูกแก้วนี้"
		prompt.ObjectText = string.format("%s • %s", sk.thName, sk.shortTag)
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 7.5
		prompt.RequiresLineOfSight = false
		prompt.Parent = promptAnchor

		prompt.Triggered:Connect(function(plr: Player)
			if _onSelectStyle then
				_onSelectStyle(plr, idx)
			end
		end)

		local bb = Instance.new("BillboardGui")
		bb.Name = "StandLabel"
		bb.Adornee = promptAnchor
		bb.StudsOffset = Vector3.new(0, 2.85, 0)
		bb.Size = UDim2.fromOffset(148, 44)
		bb.AlwaysOnTop = false
		bb.MaxDistance = 52
		bb.Parent = standModel

		local titleL = Instance.new("TextLabel")
		titleL.Size = UDim2.new(1, 0, 0, 22)
		titleL.BackgroundTransparency = 1
		titleL.Font = Enum.Font.GothamBlack
		titleL.TextSize = 14
		titleL.TextColor3 = sk.color:Lerp(Color3.new(1, 1, 1), 0.35)
		titleL.TextStrokeColor3 = Color3.new(0, 0, 0)
		titleL.TextStrokeTransparency = 0.15
		titleL.Text = sk.thName
		titleL.Parent = bb

		local subL = Instance.new("TextLabel")
		subL.Position = UDim2.fromOffset(0, 20)
		subL.Size = UDim2.new(1, 0, 0, 18)
		subL.BackgroundTransparency = 1
		subL.Font = Enum.Font.GothamBold
		subL.TextSize = 11
		subL.TextColor3 = Color3.fromRGB(245, 238, 220)
		subL.TextStrokeColor3 = Color3.new(0, 0, 0)
		subL.TextStrokeTransparency = 0.25
		subL.Text = string.format("%s (%s)", STYLE_THAI_NAMES[idx], sk.shortTag)
		subL.Parent = bb

		table.insert(_stands, {
			styleIdx = idx,
			skillId = sk.id,
			center = orbCenter,
			marbleParts = marbleParts,
			skillRig = skillRig,
		})
	end

	-- 9. Two Angled Classic Stud Wooden Boards (Left = Live Match & Top Wins, Right = Rules)
	local function buildWoodenBoard(name: string, cf: CFrame): Part
		local bModel = Instance.new("Model")
		bModel.Name = name
		bModel.Parent = boardsFolder
		makeStudPart(bModel, "PostL", Vector3.new(0.8, 6.8, 0.8), cf * CFrame.new(-3.9, -0.6, 0.2), TEAK_DARK, true)
		makeStudPart(bModel, "PostR", Vector3.new(0.8, 6.8, 0.8), cf * CFrame.new(3.9, -0.6, 0.2), TEAK_DARK, true)
		makeStudPart(bModel, "Frame", Vector3.new(8.6, 5.4, 0.45), cf * CFrame.new(0, 0.7, 0.15), TEAK_LIGHT, true)
		makeStudPart(bModel, "TopCap", Vector3.new(9.1, 0.45, 0.75), cf * CFrame.new(0, 3.55, 0.15), THAI_GOLD, false)

		local screen = Instance.new("Part")
		screen.Name = "BoardScreen"
		screen.Size = Vector3.new(7.9, 4.7, 0.12)
		screen.CFrame = cf * CFrame.new(0, 0.7, -0.10)
		screen.Color = Color3.fromRGB(26, 22, 18)
		screen.Material = Enum.Material.SmoothPlastic
		screen.Anchored = true
		screen.CanCollide = false
		screen.CanQuery = false
		screen.CastShadow = false
		screen.Parent = bModel
		return screen
	end

	-- Left board faces inward toward the red carpet (clear of default spawn camera!)
	local leftScreen = buildWoodenBoard(
		"LiveMatchBoard",
		CFrame.new(-19.2, 21.0, 62.5) * CFrame.Angles(0, math.rad(-118), 0)
	)
	local matchGui = Instance.new("SurfaceGui")
	matchGui.Name = "LiveMatchSurface"
	matchGui.Face = Enum.NormalId.Front
	matchGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	matchGui.PixelsPerStud = 48
	matchGui.LightInfluence = 0.2
	matchGui.Parent = leftScreen

	local mHeader = Instance.new("TextLabel")
	mHeader.Position = UDim2.fromOffset(14, 10)
	mHeader.Size = UDim2.new(1, -28, 0, 30)
	mHeader.BackgroundTransparency = 1
	mHeader.Font = Enum.Font.GothamBlack
	mHeader.TextSize = 22
	mHeader.TextXAlignment = Enum.TextXAlignment.Left
	mHeader.TextColor3 = THAI_GOLD
	mHeader.Text = "🏛️ สถานะสนามสด • LIVE ARENA"
	mHeader.Parent = matchGui

	_boardPhaseLbl = Instance.new("TextLabel")
	_boardPhaseLbl.Position = UDim2.fromOffset(14, 42)
	_boardPhaseLbl.Size = UDim2.new(1, -28, 0, 26)
	_boardPhaseLbl.BackgroundTransparency = 1
	_boardPhaseLbl.Font = Enum.Font.GothamBold
	_boardPhaseLbl.TextSize = 18
	_boardPhaseLbl.TextXAlignment = Enum.TextXAlignment.Left
	_boardPhaseLbl.TextColor3 = Color3.fromRGB(255, 246, 224)
	_boardPhaseLbl.Text = "รอผู้เล่นเข้าลาน..."
	_boardPhaseLbl.Parent = matchGui

	_boardSubLbl = Instance.new("TextLabel")
	_boardSubLbl.Position = UDim2.fromOffset(14, 68)
	_boardSubLbl.Size = UDim2.new(1, -28, 0, 22)
	_boardSubLbl.BackgroundTransparency = 1
	_boardSubLbl.Font = Enum.Font.GothamMedium
	_boardSubLbl.TextSize = 14
	_boardSubLbl.TextXAlignment = Enum.TextXAlignment.Left
	_boardSubLbl.TextTruncate = Enum.TextTruncate.AtEnd
	_boardSubLbl.TextColor3 = Color3.fromRGB(196, 228, 255)
	_boardSubLbl.Text = "เดินชมสนามจากขอบระเบียงศาลาได้เลย!"
	_boardSubLbl.Parent = matchGui

	_boardAliveLbl = Instance.new("TextLabel")
	_boardAliveLbl.Position = UDim2.fromOffset(14, 96)
	_boardAliveLbl.Size = UDim2.new(0.56, -18, 1, -106)
	_boardAliveLbl.BackgroundTransparency = 1
	_boardAliveLbl.Font = Enum.Font.GothamMedium
	_boardAliveLbl.TextSize = 14
	_boardAliveLbl.TextXAlignment = Enum.TextXAlignment.Left
	_boardAliveLbl.TextYAlignment = Enum.TextYAlignment.Top
	_boardAliveLbl.TextWrapped = true
	_boardAliveLbl.TextColor3 = Color3.fromRGB(240, 236, 226)
	_boardAliveLbl.Text = "ผู้เล่นในสนาม:\n• รอเริ่มรอบใหม่"
	_boardAliveLbl.Parent = matchGui

	_boardWinsLbl = Instance.new("TextLabel")
	_boardWinsLbl.Position = UDim2.new(0.56, 4, 0, 96)
	_boardWinsLbl.Size = UDim2.new(0.44, -18, 1, -106)
	_boardWinsLbl.BackgroundTransparency = 1
	_boardWinsLbl.Font = Enum.Font.GothamBold
	_boardWinsLbl.TextSize = 14
	_boardWinsLbl.TextXAlignment = Enum.TextXAlignment.Left
	_boardWinsLbl.TextYAlignment = Enum.TextYAlignment.Top
	_boardWinsLbl.TextWrapped = true
	_boardWinsLbl.TextColor3 = Color3.fromRGB(255, 222, 128)
	_boardWinsLbl.Text = "🏆 ชนะสะสม:\n• ยังไม่มีสถิติ"
	_boardWinsLbl.Parent = matchGui

	-- Right board: Rules & Controls
	local rightScreen = buildWoodenBoard(
		"RulesBoard",
		CFrame.new(19.2, 21.0, 62.5) * CFrame.Angles(0, math.rad(118), 0)
	)
	local rulesGui = Instance.new("SurfaceGui")
	rulesGui.Name = "RulesSurface"
	rulesGui.Face = Enum.NormalId.Front
	rulesGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	rulesGui.PixelsPerStud = 48
	rulesGui.LightInfluence = 0.2
	rulesGui.Parent = rightScreen

	local rHeader = Instance.new("TextLabel")
	rHeader.Position = UDim2.fromOffset(14, 10)
	rHeader.Size = UDim2.new(1, -28, 0, 30)
	rHeader.BackgroundTransparency = 1
	rHeader.Font = Enum.Font.GothamBlack
	rHeader.TextSize = 22
	rHeader.TextXAlignment = Enum.TextXAlignment.Left
	rHeader.TextColor3 = THAI_GOLD
	rHeader.Text = "📜 กติกาดีดลูกแก้ว & สกิล"
	rHeader.Parent = rulesGui

	local rBody = Instance.new("TextLabel")
	rBody.Position = UDim2.fromOffset(14, 46)
	rBody.Size = UDim2.new(1, -28, 1, -56)
	rBody.BackgroundTransparency = 1
	rBody.Font = Enum.Font.GothamMedium
	rBody.TextSize = 15
	rBody.LineHeight = 1.22
	rBody.TextXAlignment = Enum.TextXAlignment.Left
	rBody.TextYAlignment = Enum.TextYAlignment.Top
	rBody.TextWrapped = true
	rBody.TextColor3 = Color3.fromRGB(244, 238, 226)
	rBody.Text = table.concat({
		"• ลงหลุมก่อน = เริ่มดีดคนแรก + เป็น 'อี' ไล่ชนคนอื่น",
		"• อียิงพลาด/หมดเวลา = หลุดสถานะอี (ต้องกลับไปลงหลุมใหม่)",
		"• ไม่ใช่อีมี 3 หัวใจ (♥♥♥) โดนชนครบ 3 ครั้งลูกแก้วแตก!",
		"• เหลือรอดเป็นคนสุดท้ายในสนาม = ชนะรอบนั้น",
		"• เดินไปกด [E] ที่แท่นลูกแก้วด้านหลังศาลาเพื่อเปลี่ยนลาย+สกิล!",
	}, "\n")
	rBody.Parent = rulesGui

	tower.Parent = Workspace
	_tower = tower
	return tower
end

local function setupAvatarCollisionGroup()
	pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(AVATAR_GROUP) then
			PhysicsService:RegisterCollisionGroup(AVATAR_GROUP)
		end
		PhysicsService:CollisionGroupSetCollidable(AVATAR_GROUP, AVATAR_GROUP, false)
		if PhysicsService:IsCollisionGroupRegistered("Marbles") then
			PhysicsService:CollisionGroupSetCollidable(AVATAR_GROUP, "Marbles", false)
		end
	end)
end

local function applyAvatarCollision(char: Model)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			pcall(function()
				d.CollisionGroup = AVATAR_GROUP
			end)
		end
	end
	char.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			pcall(function()
				d.CollisionGroup = AVATAR_GROUP
			end)
		end
	end)
end

local function nextSpawnCFrame(): (SpawnLocation?, CFrame)
	if #_spawns == 0 then
		return nil, CFrame.new(0, 21.5, 59.0)
	end
	_spawnCursor = (_spawnCursor % #_spawns) + 1
	local sp = _spawns[_spawnCursor]
	return sp, sp.CFrame + Vector3.new(0, 3.2, 0)
end

function LobbyTowerService.SpawnInLobby(player: Player)
	if not player or not player.Parent then return end
	_shouldBeInLobby[player] = true

	-- If player already has a live character standing on the Sala, keep them smoothly without flickering!
	local existingChar = player.Character
	local existingHum = existingChar and existingChar:FindFirstChildOfClass("Humanoid")
	local existingRoot = existingChar and existingChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if existingChar and existingHum and existingHum.Health > 0 and existingRoot then
		if existingRoot.Position.Y >= 14 and existingRoot.Position.Z >= 42 then
			return
		end
		local _, targetCF = nextSpawnCFrame()
		existingChar:PivotTo(targetCF)
		return
	end

	local token = (_spawnToken[player] or 0) + 1
	_spawnToken[player] = token
	local sp, targetCF = nextSpawnCFrame()
	if sp then
		player.RespawnLocation = sp
	end

	task.spawn(function()
		local ok = pcall(function()
			player:LoadCharacterAsync()
		end)
		if not ok then
			pcall(function()
				player:LoadCharacter()
			end)
		end

		if not player.Parent then return end
		if not _shouldBeInLobby[player] or _spawnToken[player] ~= token then
			-- Round started while character was loading -> strip immediately so no avatar leaks onto arena!
			if player.Character then
				player.Character:Destroy()
				player.Character = nil
			end
			return
		end

		local char = player.Character
		if not char then return end
		applyAvatarCollision(char)
		char:PivotTo(targetCF)

		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Died:Connect(function()
				task.delay(1.2, function()
					if player.Parent and _shouldBeInLobby[player] then
						LobbyTowerService.SpawnInLobby(player)
					end
				end)
			end)
		end
	end)
end

function LobbyTowerService.EnsureAllInLobby(playersList: { Player })
	for _, plr in playersList do
		LobbyTowerService.SpawnInLobby(plr)
	end
end

function LobbyTowerService.DespawnFromLobby(player: Player)
	if not player then return end
	_shouldBeInLobby[player] = false
	_spawnToken[player] = (_spawnToken[player] or 0) + 1
	if player.Character then
		player.Character:Destroy()
		player.Character = nil
	end
end

function LobbyTowerService.IsPlayerInLobby(player: Player): boolean
	return _shouldBeInLobby[player] == true
end

function LobbyTowerService.SetSelectStyleCallback(cb: (Player, number) -> ())
	_onSelectStyle = cb
end

function LobbyTowerService.UpdateBoard(snapshot: any)
	if not _boardPhaseLbl or not _boardSubLbl or not _boardAliveLbl or not _boardWinsLbl then
		return
	end
	local phase = tostring(snapshot.phase or "Lobby")
	local tLeft = math.ceil(tonumber(snapshot.timeLeft) or 0)
	local mapName = tostring(snapshot.mapName or "ลานดินวัดไทย")
	if phase == "Lobby" then
		_boardPhaseLbl.Text = string.format("%s • รอเริ่มรอบใหม่", mapName)
	elseif phase == "MapVote" then
		_boardPhaseLbl.Text = string.format("🗳️ โหวตเลือกแมพ (%ds)", tLeft)
	elseif phase == "RoundEnd" then
		_boardPhaseLbl.Text = string.format("🏁 จบรอบที่ %d • ผู้ชนะ: %s", snapshot.round or 1, tostring(snapshot.winnerName or "-"))
	else
		_boardPhaseLbl.Text = string.format("⚔️ รอบที่ %d (%s) • %ds", snapshot.round or 1, mapName, tLeft)
	end
	_boardSubLbl.Text = tostring(snapshot.message or "")

	local aliveLines = { "ผู้เล่นในสนาม:" }
	local board = snapshot.scoreboard or {}
	if #board == 0 then
		table.insert(aliveLines, "• รอผู้เล่นลงสนาม")
	else
		for _, e in board do
			if e.eliminated then
				table.insert(aliveLines, string.format("• %s (แตกแล้ว)", tostring(e.name)))
			elseif e.isHunter then
				table.insert(aliveLines, string.format("• %s [🔥 เป็นอี!]", tostring(e.name)))
			else
				table.insert(aliveLines, string.format("• %s [♥%d]", tostring(e.name), tonumber(e.hearts) or 3))
			end
		end
	end
	_boardAliveLbl.Text = table.concat(aliveLines, "\n")

	-- Build session Top Wins from connected players + participants
	local winEntries: { { name: string, wins: number } } = {}
	local seenKeys: { [string]: boolean } = {}
	for _, e in board do
		seenKeys[e.key] = true
		if (e.wins or 0) > 0 then
			table.insert(winEntries, { name = tostring(e.name), wins = tonumber(e.wins) or 0 })
		end
	end
	if type(snapshot.winsByPlayer) == "table" then
		for _, w in snapshot.winsByPlayer do
			if not seenKeys[w.key] and (w.wins or 0) > 0 then
				table.insert(winEntries, { name = tostring(w.name), wins = tonumber(w.wins) or 0 })
			end
		end
	end
	table.sort(winEntries, function(a, b)
		return a.wins > b.wins
	end)
	local winLines = { "🏆 ชนะสะสม:" }
	if #winEntries == 0 then
		table.insert(winLines, "• ยังไม่มีผู้ชนะ")
	else
		for i = 1, math.min(5, #winEntries) do
			table.insert(winLines, string.format("%d. %s (%d)", i, winEntries[i].name, winEntries[i].wins))
		end
	end
	_boardWinsLbl.Text = table.concat(winLines, "\n")
end

function LobbyTowerService.Init()
	if _initialized then return end
	_initialized = true

	setupAvatarCollisionGroup()
	LobbyTowerService.BuildTower()

	Players.PlayerRemoving:Connect(function(plr)
		_shouldBeInLobby[plr] = nil
		_spawnToken[plr] = nil
	end)

	-- Animate floating 3D Glass Marbles + Classic Stud Skill Rigs on the 5 Sala pedestals & guard Sala bounds
	local boundsAcc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		if not _tower or not _tower.Parent then
			LobbyTowerService.BuildTower()
		end
		local now = os.clock()
		for i, st in _stands do
			local bob = math.sin(now * 2.1 + i * 0.9) * 0.14
			local cPos = st.center + Vector3.new(0, bob, 0)
			local mRoot = CFrame.new(cPos) * CFrame.Angles(math.rad(14), now * 0.9 + i, math.rad(8))
			for _, mp in st.marbleParts do
				if mp.part.Parent then
					mp.part.CFrame = mRoot * mp.localCF
				end
			end
			local sRoot = CFrame.new(cPos) * CFrame.Angles(0, now * 0.55 + i * 0.7, 0)
			SkillModels.SetPivot(st.skillRig, sRoot, now, 1)
		end

		boundsAcc += dt
		if boundsAcc >= 0.6 then
			boundsAcc = 0
			for plr, inLobby in _shouldBeInLobby do
				if inLobby and plr.Parent and plr.Character then
					local root = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root and (root.Position.Y < 12 or root.Position.Z < 41 or math.abs(root.Position.X) > 34) then
						local _, targetCF = nextSpawnCFrame()
						root.AssemblyLinearVelocity = Vector3.zero
						plr.Character:PivotTo(targetCF)
					end
				end
			end
		end
	end)
end

return LobbyTowerService
