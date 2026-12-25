--!strict
-- LobbyTowerService: Standalone Ground-Level Matchmaking Plaza (at Z = 480, Y = 0 — completely separated from ActiveMap at Z = 0!)
-- Features 3 glowing Neon Queue Pads + Mini Arena Tables (1v1, 2-6 FFA, 2v2), Hero Gacha Booth,
-- 5 Marble & Skill Showcase Pedestals, Info Boards, and the Interactive 24x16 Mini Practice Arena!

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local GachaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GachaConfig"))
local SkillModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkillModels"))
local CelestialPalaceBuilder = require(script.Parent:WaitForChild("CelestialPalaceBuilder"))

local LobbyTowerService = {}

local TOWER_NAME = "Lobby_ViewingTower"
local AVATAR_GROUP = "LobbyAvatars"

-- Standalone Sky Plaza centered at (0, 320, 480) with ModelStreamingMode.Persistent so ZERO arena is visible underneath or on the horizon!
local PLAZA_X = 0.0
local PLAZA_Y = 320.0
local PLAZA_Z = 480.0
local PLAZA_W = 224.0
local PLAZA_D = 184.0

LobbyTowerService.PlazaOrigin = Vector3.new(PLAZA_X, PLAZA_Y, PLAZA_Z)

type QueueSlot = {
	teamId: number, -- 0 = FFA, 1 = Team 1, 2 = Team 2
	center: Vector3,
	halfW: number,
	halfD: number,
	maxInSlot: number,
	borderParts: { BasePart },
	baseColor: Color3?,
	countLbl: TextLabel,
	players: { Player },
}

type QueueStation = {
	id: string,
	title: string,
	mapId: string, -- "ThaiTempleYard" | "PrimarySchoolyard" | "ClassicTempleMVP" | "VOTE"
	mapLabel: string,
	minPlayers: number,
	maxPlayers: number,
	teamMode: boolean,
	slots: { QueueSlot },
	cardCountLbl: TextLabel,
	cardStatusLbl: TextLabel,
	cardStroke: UIStroke,
	countdown: number,
	queuedPlayers: { Player },
}

local _initialized = false
local _tower: Model? = nil
local _spawns: { SpawnLocation } = {}
local _stations: { QueueStation } = {}
local _shouldBeInLobby: { [Player]: boolean } = {}
local _spawnToken: { [Player]: number } = {}
local _spawnCursor = 0
local _matchInProgress = false

local _onSelectStyle: ((Player, number) -> ())? = nil
local _onOpenGacha: ((Player) -> ())? = nil
local _onQueueMatchReady: ((any, { Player }, { [string]: number }?) -> ())? = nil

-- Live SurfaceGui refs on the Match Board
local _boardPhaseLbl: TextLabel? = nil
local _boardSubLbl: TextLabel? = nil
local _boardAliveLbl: TextLabel? = nil
local _boardWinsLbl: TextLabel? = nil
local _lbWinsLbl: TextLabel? = nil
local _lbKillsLbl: TextLabel? = nil
local _lbStatusLbl: TextLabel? = nil
local _cachedLbWins: { any } = {}
local _cachedLbKills: { any } = {}

-- Bright Clean Plaza & Classic Stud Palette
local PLAZA_TILE_A = Color3.fromRGB(238, 244, 252)
local PLAZA_TILE_B = Color3.fromRGB(224, 234, 246)
local PLAZA_TRIM = Color3.fromRGB(168, 206, 242)
local NEON_CYAN = Color3.fromRGB(56, 206, 255)
local NEON_GREEN = Color3.fromRGB(72, 242, 148)
local NEON_GOLD = Color3.fromRGB(255, 224, 92)
local NEON_BUSY = Color3.fromRGB(255, 108, 86)

local TEAK_MAIN = Color3.fromRGB(134, 88, 54)
local TEAK_DARK = Color3.fromRGB(92, 58, 36)
local TEAK_LIGHT = Color3.fromRGB(164, 114, 72)
local THAI_GOLD = Color3.fromRGB(244, 196, 68)
local GACHA_RED = Color3.fromRGB(224, 42, 46)
local GACHA_RED_DARK = Color3.fromRGB(168, 26, 32)

local STYLE_THAI_NAMES = {
	"เนตรแมวทับทิม",
	"เนตรแมวสมุทร",
	"นมหอยทองคำ",
	"เกลียวมรกต",
	"อินเดียนลุตซ์",
}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	canCollide: boolean?,
	material: Enum.Material?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Plastic
	p.Transparency = transparency or 0
	if p.Material == Enum.Material.Plastic then
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Inlet
		if name:find("Post") or name:find("Pillar") or name:find("Wall") or name:find("Curb") or name:find("Fence") or name:find("Rail") then
			p.FrontSurface = Enum.SurfaceType.Studs
			p.BackSurface = Enum.SurfaceType.Studs
			p.LeftSurface = Enum.SurfaceType.Studs
			p.RightSurface = Enum.SurfaceType.Studs
		end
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

-- Helper: Build a single glowing Neon Floor Queue Slot (layered double-border neon frame + bold floor SurfaceGui)
local function buildNeonQueueSlot(
	parent: Instance,
	name: string,
	center: Vector3,
	width: number,
	depth: number,
	labelText: string,
	maxCount: number,
	ringColor: Color3?
): ({ BasePart }, TextLabel)
	local borderParts: { BasePart } = {}
	local rCol = ringColor or NEON_CYAN

	-- Translucent glowing floor glass pad (rotated -90 Y so Top SurfaceGui text reads upright facing North from Spawn!)
	local glass = makePart(
		parent,
		name .. "_Glass",
		Vector3.new(depth, 0.08, width),
		CFrame.new(center + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, math.rad(-90), 0),
		rCol:Lerp(Color3.fromRGB(22, 34, 56), 0.45),
		false,
		Enum.Material.SmoothPlastic,
		0.46
	)

	-- Double layered glowing neon frame strips (outer + inner crisp ring!)
	local function addRing(w: number, d: number, thick: number, yOff: number, trans: number)
		local pN = makePart(parent, name .. "_RN", Vector3.new(w, 0.12, thick), CFrame.new(center + Vector3.new(0, yOff, -d * 0.5)), rCol, false, Enum.Material.Neon, trans)
		local pS = makePart(parent, name .. "_RS", Vector3.new(w, 0.12, thick), CFrame.new(center + Vector3.new(0, yOff, d * 0.5)), rCol, false, Enum.Material.Neon, trans)
		local pW = makePart(parent, name .. "_RW", Vector3.new(thick, 0.12, d), CFrame.new(center + Vector3.new(-w * 0.5, yOff, 0)), rCol, false, Enum.Material.Neon, trans)
		local pE = makePart(parent, name .. "_RE", Vector3.new(thick, 0.12, d), CFrame.new(center + Vector3.new(w * 0.5, yOff, 0)), rCol, false, Enum.Material.Neon, trans)
		for _, p in { pN, pS, pW, pE } do
			table.insert(borderParts, p)
		end
	end
	addRing(width, depth, 0.28, 0.10, 0.06)
	addRing(width - 0.9, depth - 0.9, 0.14, 0.09, 0.25)

	-- Bold floor SurfaceGui ("ทีม 1 / 0/2")
	local sg = Instance.new("SurfaceGui")
	sg.Name = name .. "_FloorGui"
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0
	sg.Parent = glass

	local topL = Instance.new("TextLabel")
	topL.Position = UDim2.fromScale(0, 0.16)
	topL.Size = UDim2.fromScale(1, 0.34)
	topL.BackgroundTransparency = 1
	topL.Font = Enum.Font.GothamBlack
	topL.TextScaled = true
	topL.TextColor3 = Color3.new(1, 1, 1)
	topL.TextStrokeColor3 = Color3.fromRGB(16, 22, 34)
	topL.TextStrokeTransparency = 0
	topL.Text = labelText
	topL.Parent = sg

	local cntL = Instance.new("TextLabel")
	cntL.Position = UDim2.fromScale(0, 0.52)
	cntL.Size = UDim2.fromScale(1, 0.34)
	cntL.BackgroundTransparency = 1
	cntL.Font = Enum.Font.GothamBlack
	cntL.TextScaled = true
	cntL.TextColor3 = Color3.new(1, 1, 1)
	cntL.TextStrokeColor3 = Color3.fromRGB(16, 22, 34)
	cntL.TextStrokeTransparency = 0
	cntL.Text = string.format("0/%d", maxCount)
	cntL.Parent = sg

	return borderParts, cntL
end

-- Helper: Build a Celestial Matchmaking Queue Pad Station (NO snooker/pool tables! Only glowing step-on pads + celestial arch + floating card!)
local function buildQueueStation(
	parent: Instance,
	cfg: {
		id: string,
		title: string,
		pillText: string,
		mapId: string,
		mapLabel: string,
		mapBadgeIcon: string,
		mapBadgeCol: Color3,
		padAccentColor: Color3,
		padAccentColor2: Color3?,
		minPlayers: number,
		maxPlayers: number,
		teamMode: boolean,
		slotCount: number, -- 1 for wide FFA pad, 2 for twin 1v1/2v2 pads
		slotLabels: { string },
		center: Vector3,
	}
): QueueStation
	local stModel = Instance.new("Model")
	stModel.Name = "QueueStation_" .. cfg.id
	stModel.Parent = parent

	local cx, cy, cz = cfg.center.X, cfg.center.Y, cfg.center.Z
	local padZ = cz
	local archZ = cz - 4.1
	local archSpan = (cfg.slotCount == 1) and 14.8 or 14.8
	local archCol1 = cfg.padAccentColor
	local archCol2 = cfg.padAccentColor2 or cfg.padAccentColor

	-- 1. Sleek Celestial Neon Sign Arch directly behind the step-on pad (NO snooker/pool table!)
	makePart(stModel, "ArchPostLBase", Vector3.new(1.3, 0.6, 1.3), CFrame.new(cx - archSpan * 0.5, cy + 0.3, archZ), THAI_GOLD, true, Enum.Material.Plastic)
	makePart(stModel, "ArchPostRBase", Vector3.new(1.3, 0.6, 1.3), CFrame.new(cx + archSpan * 0.5, cy + 0.3, archZ), THAI_GOLD, true, Enum.Material.Plastic)
	makePart(stModel, "ArchPostL", Vector3.new(0.75, 5.2, 0.75), CFrame.new(cx - archSpan * 0.5, cy + 3.2, archZ), archCol1, false, Enum.Material.Neon)
	makePart(stModel, "ArchPostR", Vector3.new(0.75, 5.2, 0.75), CFrame.new(cx + archSpan * 0.5, cy + 3.2, archZ), archCol2, false, Enum.Material.Neon)
	makePart(stModel, "ArchCapL", Vector3.new(1.15, 0.55, 1.15), CFrame.new(cx - archSpan * 0.5, cy + 6.0, archZ), THAI_GOLD, false, Enum.Material.Plastic)
	makePart(stModel, "ArchCapR", Vector3.new(1.15, 0.55, 1.15), CFrame.new(cx + archSpan * 0.5, cy + 6.0, archZ), THAI_GOLD, false, Enum.Material.Plastic)
	if cfg.padAccentColor2 then
		makePart(stModel, "ArchBarL", Vector3.new(archSpan * 0.5, 0.55, 0.55), CFrame.new(cx - archSpan * 0.25, cy + 5.9, archZ), archCol1, false, Enum.Material.Neon)
		makePart(stModel, "ArchBarR", Vector3.new(archSpan * 0.5, 0.55, 0.55), CFrame.new(cx + archSpan * 0.25, cy + 5.9, archZ), archCol2, false, Enum.Material.Neon)
	else
		makePart(stModel, "ArchBar", Vector3.new(archSpan, 0.55, 0.55), CFrame.new(cx, cy + 5.9, archZ), archCol1, false, Enum.Material.Neon)
	end

	-- 2. Glowing Neon Step-On Queue Pads (แท่นเหยียบ!)
	local slots: { QueueSlot } = {}
	if cfg.slotCount == 2 then
		local slotW = 7.2
		local slotD = 6.8
		local perSlot = math.max(1, math.floor(cfg.maxPlayers / 2))
		for sIdx = 1, 2 do
			local sx = cx + ((sIdx == 1) and -4.0 or 4.0)
			local sc = Vector3.new(sx, cy, padZ)
			local slotCol = (sIdx == 1) and archCol1 or archCol2
			local borders, cntL = buildNeonQueueSlot(stModel, "Slot_" .. sIdx, sc, slotW, slotD, cfg.slotLabels[sIdx], perSlot, slotCol)
			table.insert(slots, {
				teamId = cfg.teamMode and sIdx or 0,
				center = sc,
				halfW = slotW * 0.5,
				halfD = slotD * 0.5,
				maxInSlot = perSlot,
				borderParts = borders,
				baseColor = slotCol,
				countLbl = cntL,
				players = {},
			})
		end
	else
		local slotW = 15.2
		local slotD = 7.0
		local sc = Vector3.new(cx, cy, padZ)
		local borders, cntL = buildNeonQueueSlot(stModel, "Slot_1", sc, slotW, slotD, cfg.slotLabels[1], cfg.maxPlayers, archCol1)
		table.insert(slots, {
			teamId = 0,
			center = sc,
			halfW = slotW * 0.5,
			halfD = slotD * 0.5,
			maxInSlot = cfg.maxPlayers,
			borderParts = borders,
			baseColor = archCol1,
			countLbl = cntL,
			players = {},
		})
	end

	-- Dark center pill badge right between/on the floor pad ("1v1" / "2v2" / "2-6")
	local pillPart = makePart(stModel, "CenterPillPart", Vector3.new(1.5, 0.14, 3.6), CFrame.new(cx, cy + 0.12, padZ) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(16, 20, 34), false, Enum.Material.SmoothPlastic)
	local pillSG = Instance.new("SurfaceGui")
	pillSG.Face = Enum.NormalId.Top
	pillSG.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	pillSG.PixelsPerStud = 48
	pillSG.LightInfluence = 0
	pillSG.Parent = pillPart

	local pillLbl = Instance.new("TextLabel")
	pillLbl.Size = UDim2.fromScale(1, 1)
	pillLbl.BackgroundTransparency = 1
	pillLbl.Font = Enum.Font.GothamBlack
	pillLbl.TextScaled = true
	pillLbl.TextColor3 = Color3.new(1, 1, 1)
	pillLbl.Text = cfg.pillText
	pillLbl.Parent = pillSG

	-- 3. Bold Floating White Rounded Card Billboard above the Neon Arch
	local cardAnchor = Instance.new("Part")
	cardAnchor.Name = "CardAnchor"
	cardAnchor.Size = Vector3.new(1, 1, 1)
	cardAnchor.CFrame = CFrame.new(cx, cy + 8.6, archZ)
	cardAnchor.Transparency = 1
	cardAnchor.Anchored = true
	cardAnchor.CanCollide = false
	cardAnchor.CanQuery = false
	cardAnchor.Parent = stModel

	local bb = Instance.new("BillboardGui")
	bb.Name = "QueueCardBillboard"
	bb.Adornee = cardAnchor
	bb.Size = UDim2.fromScale(12.2, 5.4)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 135
	bb.Parent = stModel

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(246, 248, 255)
	card.BackgroundTransparency = 0.04
	card.Parent = bb

	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UDim.new(0.24, 0)
	cCorner.Parent = card

	local cStroke = Instance.new("UIStroke")
	cStroke.Color = Color3.fromRGB(24, 28, 42)
	cStroke.Thickness = 4.0
	cStroke.Parent = card

	local modeTitle = Instance.new("TextLabel")
	modeTitle.Position = UDim2.fromScale(0.05, 0.08)
	modeTitle.Size = UDim2.fromScale(0.90, 0.42)
	modeTitle.BackgroundTransparency = 1
	modeTitle.Font = Enum.Font.GothamBlack
	modeTitle.TextScaled = true
	modeTitle.TextColor3 = Color3.new(1, 1, 1)
	modeTitle.TextStrokeColor3 = Color3.fromRGB(14, 18, 26)
	modeTitle.TextStrokeTransparency = 0
	modeTitle.Text = cfg.title
	modeTitle.Parent = card

	local infoRow = Instance.new("Frame")
	infoRow.Position = UDim2.fromScale(0.05, 0.54)
	infoRow.Size = UDim2.fromScale(0.90, 0.34)
	infoRow.BackgroundTransparency = 1
	infoRow.Parent = card

	local cardCountLbl = Instance.new("TextLabel")
	cardCountLbl.Position = UDim2.fromScale(0.0, 0.0)
	cardCountLbl.Size = UDim2.fromScale(0.38, 1.0)
	cardCountLbl.BackgroundTransparency = 1
	cardCountLbl.Font = Enum.Font.GothamBlack
	cardCountLbl.TextScaled = true
	cardCountLbl.TextXAlignment = Enum.TextXAlignment.Left
	cardCountLbl.TextColor3 = Color3.new(1, 1, 1)
	cardCountLbl.TextStrokeColor3 = Color3.fromRGB(14, 18, 26)
	cardCountLbl.TextStrokeTransparency = 0
	cardCountLbl.Text = string.format("👥 0/%d", cfg.maxPlayers)
	cardCountLbl.Parent = infoRow

	local mapBadge = Instance.new("TextLabel")
	mapBadge.Position = UDim2.fromScale(0.41, 0.05)
	mapBadge.Size = UDim2.fromScale(0.14, 0.90)
	mapBadge.BackgroundColor3 = cfg.mapBadgeCol
	mapBadge.Font = Enum.Font.GothamBlack
	mapBadge.TextScaled = true
	mapBadge.TextColor3 = Color3.new(1, 1, 1)
	mapBadge.Text = cfg.mapBadgeIcon
	mapBadge.Parent = infoRow
	local mbCorner = Instance.new("UICorner")
	mbCorner.CornerRadius = UDim.new(0.25, 0)
	mbCorner.Parent = mapBadge
	local mbStroke = Instance.new("UIStroke")
	mbStroke.Color = Color3.fromRGB(18, 22, 30)
	mbStroke.Thickness = 2
	mbStroke.Parent = mapBadge

	local cardStatusLbl = Instance.new("TextLabel")
	cardStatusLbl.Position = UDim2.fromScale(0.58, 0.0)
	cardStatusLbl.Size = UDim2.fromScale(0.42, 1.0)
	cardStatusLbl.BackgroundTransparency = 1
	cardStatusLbl.Font = Enum.Font.GothamBlack
	cardStatusLbl.TextScaled = true
	cardStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
	cardStatusLbl.TextColor3 = Color3.new(1, 1, 1)
	cardStatusLbl.TextStrokeColor3 = Color3.fromRGB(14, 18, 26)
	cardStatusLbl.TextStrokeTransparency = 0
	cardStatusLbl.Text = cfg.mapLabel
	cardStatusLbl.Parent = infoRow

	local station: QueueStation = {
		id = cfg.id,
		title = cfg.title,
		mapId = cfg.mapId,
		mapLabel = cfg.mapLabel,
		minPlayers = cfg.minPlayers,
		maxPlayers = cfg.maxPlayers,
		teamMode = cfg.teamMode,
		slots = slots,
		cardCountLbl = cardCountLbl,
		cardStatusLbl = cardStatusLbl,
		cardStroke = cStroke,
		countdown = -1,
		queuedPlayers = {},
	}
	table.insert(_stations, station)
	return station
end

function LobbyTowerService.BuildTower(): Model
	local existing = Workspace:FindFirstChild(TOWER_NAME)
	if existing then
		existing:Destroy()
	end
	table.clear(_spawns)
	table.clear(_stations)

	local tower = Instance.new("Model")
	tower.Name = TOWER_NAME
	tower.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	tower:SetAttribute("PlazaOrigin", LobbyTowerService.PlazaOrigin)

	local structFolder = Instance.new("Folder")
	structFolder.Name = "Structure"
	structFolder.Parent = tower

	local queuesFolder = Instance.new("Folder")
	queuesFolder.Name = "QueueStations"
	queuesFolder.Parent = tower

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

	-- 1. Build the Blocky + Classic Studs Floating Thai Celestial Palace on Clouds!
	CelestialPalaceBuilder.Build(structFolder, LobbyTowerService.PlazaOrigin)

	-- Invisible Fall-Prevention Safety Barriers (Main Celestial Plaza + Cloud Bridge + Practice Islet!)
	-- Main Deck: X[-56..56], Z[-58..34] with opening X[-7..7] on South edge for the Cloud Bridge!
	makeBarrier(barriersFolder, "Barrier_N", Vector3.new(232, 60, 1.5), CFrame.new(PLAZA_X, PLAZA_Y + 30, PLAZA_Z - 117.0))
	makeBarrier(barriersFolder, "Barrier_W", Vector3.new(1.5, 60, 190), CFrame.new(PLAZA_X - 113.0, PLAZA_Y + 30, PLAZA_Z - 24.0))
	makeBarrier(barriersFolder, "Barrier_E", Vector3.new(1.5, 60, 190), CFrame.new(PLAZA_X + 113.0, PLAZA_Y + 30, PLAZA_Z - 24.0))
	makeBarrier(barriersFolder, "Barrier_SL", Vector3.new(102, 60, 1.5), CFrame.new(PLAZA_X - 62.0, PLAZA_Y + 30, PLAZA_Z + 69.0))
	makeBarrier(barriersFolder, "Barrier_SR", Vector3.new(102, 60, 1.5), CFrame.new(PLAZA_X + 62.0, PLAZA_Y + 30, PLAZA_Z + 69.0))
	makeBarrier(barriersFolder, "Barrier_BridgeW", Vector3.new(1.5, 30, 28), CFrame.new(PLAZA_X - 11.5, PLAZA_Y + 15, PLAZA_Z + 81.0))
	makeBarrier(barriersFolder, "Barrier_BridgeE", Vector3.new(1.5, 30, 28), CFrame.new(PLAZA_X + 11.5, PLAZA_Y + 15, PLAZA_Z + 81.0))
	makeBarrier(barriersFolder, "Barrier_PracNL", Vector3.new(22, 36, 1.5), CFrame.new(PLAZA_X - 22.0, PLAZA_Y + 18, PLAZA_Z + 94.0))
	makeBarrier(barriersFolder, "Barrier_PracNR", Vector3.new(22, 36, 1.5), CFrame.new(PLAZA_X + 22.0, PLAZA_Y + 18, PLAZA_Z + 94.0))
	makeBarrier(barriersFolder, "Barrier_PracS", Vector3.new(66, 36, 1.5), CFrame.new(PLAZA_X, PLAZA_Y + 18, PLAZA_Z + 138.5))
	makeBarrier(barriersFolder, "Barrier_PracW", Vector3.new(1.5, 36, 46), CFrame.new(PLAZA_X - 32.5, PLAZA_Y + 18, PLAZA_Z + 116.0))
	makeBarrier(barriersFolder, "Barrier_PracE", Vector3.new(1.5, 36, 46), CFrame.new(PLAZA_X + 32.5, PLAZA_Y + 18, PLAZA_Z + 116.0))

	-- 2. 3 Glowing Step-On Matchmaking Queue Pads on the Lotus Courtyard (NO snooker tables!)
	buildQueueStation(queuesFolder, {
		id = "1v1_Temple",
		title = "1v1",
		pillText = "1v1",
		mapId = "ThaiTempleYard",
		mapLabel = "ลานดินวัด",
		mapBadgeIcon = "🏛️",
		mapBadgeCol = Color3.fromRGB(218, 124, 48),
		padAccentColor = NEON_CYAN,
		minPlayers = 2,
		maxPlayers = 2,
		teamMode = false,
		slotCount = 2,
		slotLabels = { "ผู้เล่น 1", "ผู้เล่น 2" },
		center = Vector3.new(PLAZA_X - 48.0, PLAZA_Y, PLAZA_Z + 4.0),
	})

	buildQueueStation(queuesFolder, {
		id = "FFA_Classic",
		title = "2-6 คน",
		pillText = "2-6",
		mapId = "VOTE",
		mapLabel = "คลาสสิก",
		mapBadgeIcon = "🎯",
		mapBadgeCol = Color3.fromRGB(58, 174, 82),
		padAccentColor = NEON_GOLD,
		minPlayers = 2,
		maxPlayers = 6,
		teamMode = false,
		slotCount = 1,
		slotLabels = { "เข้าคิวรวม (โหวตแมพ)" },
		center = Vector3.new(PLAZA_X, PLAZA_Y, PLAZA_Z - 10.0),
	})

	buildQueueStation(queuesFolder, {
		id = "2v2_School",
		title = "2v2",
		pillText = "2v2",
		mapId = "PrimarySchoolyard",
		mapLabel = "โรงเรียน",
		mapBadgeIcon = "🏫",
		mapBadgeCol = Color3.fromRGB(52, 146, 224),
		padAccentColor = NEON_CYAN,
		padAccentColor2 = Color3.fromRGB(255, 96, 146),
		minPlayers = 2, -- Starts once >= 1 player on EACH team (or full 4/4)!
		maxPlayers = 4,
		teamMode = true,
		slotCount = 2,
		slotLabels = { "ทีม 1", "ทีม 2" },
		center = Vector3.new(PLAZA_X + 48.0, PLAZA_Y, PLAZA_Z + 4.0),
	})

	-- 3. 6 Central SpawnLocations on the Royal Lotus Medallion facing North (-Z toward Queue Pads & Celestial Palace!)
	for i, sx in { -15.0, -9.0, -3.0, 3.0, 9.0, 15.0 } do
		local sp = Instance.new("SpawnLocation")
		sp.Name = "Spawn_L" .. i
		sp.Size = Vector3.new(4, 0.2, 4)
		sp.CFrame = CFrame.new(PLAZA_X + sx, PLAZA_Y + 0.35, PLAZA_Z + 30.0)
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

	-- 4. West Wing Pavilion Gallery: 5 Celestial Pearl-Gold Stud Marble & Skill Pedestals (X = -44, Z = 469..503)
	local PEARL_WHITE = Color3.fromRGB(246, 244, 250)
	local SKY_ACCENT = Color3.fromRGB(96, 198, 252)
	makePart(structFolder, "GalleryRunnerGold", Vector3.new(7.0, 0.05, 39.0), CFrame.new(PLAZA_X - 86.0, PLAZA_Y + 0.025, PLAZA_Z + 8.0), THAI_GOLD, false)
	makePart(structFolder, "GalleryRunnerPearl", Vector3.new(5.4, 0.05, 37.6), CFrame.new(PLAZA_X - 86.0, PLAZA_Y + 0.075, PLAZA_Z + 8.0), SKY_ACCENT, false)

	local skillsByStyle = ArenaConfig.MarbleSkills or {}
	for idx = 1, 5 do
		local st = ArenaConfig.MarbleStyles[idx]
		local sk = skillsByStyle[st.name] or skillsByStyle.CatsEye_Ruby
		local sx = PLAZA_X - 86.0
		local sz = PLAZA_Z + 8.0 + (idx - 3) * 8.2

		local standModel = Instance.new("Model")
		standModel.Name = "StyleStand_" .. idx
		standModel.Parent = standsFolder

		makePart(standModel, "PlinthBase", Vector3.new(3.6, 0.85, 3.6), CFrame.new(sx, PLAZA_Y + 0.525, sz), THAI_GOLD, true)
		makePart(standModel, "PlinthMid", Vector3.new(2.6, 1.35, 2.6), CFrame.new(sx, PLAZA_Y + 1.625, sz), PEARL_WHITE, true)
		makePart(standModel, "PlinthAccent", Vector3.new(3.0, 0.35, 3.0), CFrame.new(sx, PLAZA_Y + 2.475, sz), sk.color, true)

		local orbCenter = Vector3.new(sx, PLAZA_Y + 3.85, sz)
		standModel:SetAttribute("OrbCenter", orbCenter)
		local orbModel = Instance.new("Model")
		orbModel.Name = "ShowcaseMarble"
		orbModel.Parent = standModel
		local marbleParts = buildShowcaseMarbleParts(orbModel, st)
		local skillRig = SkillModels.Create(sk.id, standModel, 1.12, false)

		local initRoot = CFrame.new(orbCenter)
		for _, mp in marbleParts do
			mp.part.CFrame = initRoot * mp.localCF
		end
		orbModel.WorldPivot = initRoot
		SkillModels.SetPivot(skillRig, initRoot, 0, 1)
		skillRig.model.WorldPivot = initRoot

		local promptAnchor = Instance.new("Part")
		promptAnchor.Name = "PromptAnchor"
		promptAnchor.Size = Vector3.new(1, 1, 1)
		promptAnchor.CFrame = CFrame.new(sx, PLAZA_Y + 2.8, sz)
		promptAnchor.Transparency = 1
		promptAnchor.Anchored = true
		promptAnchor.CanCollide = false
		promptAnchor.CanQuery = false
		promptAnchor.CanTouch = false
		promptAnchor.Parent = standModel

		local meta = GachaConfig.GetMarbleMeta(idx)
		local rarityInfo = GachaConfig.GetRarityInfo(meta.rarity)

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "EquipStylePrompt"
		prompt.ActionText = "เลือกลูกแก้วนี้"
		prompt.ObjectText = string.format("[%s] %s • %s", rarityInfo.thName, sk.thName, sk.shortTag)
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
		bb.StudsOffset = Vector3.new(0, 3.05, 0)
		bb.Size = UDim2.fromOffset(162, 58)
		bb.AlwaysOnTop = false
		bb.MaxDistance = 52
		bb.Parent = standModel

		local rarityL = Instance.new("TextLabel")
		rarityL.Size = UDim2.new(1, 0, 0, 15)
		rarityL.BackgroundTransparency = 1
		rarityL.Font = Enum.Font.GothamBlack
		rarityL.TextSize = 10
		rarityL.TextColor3 = rarityInfo.color
		rarityL.TextStrokeColor3 = Color3.new(0, 0, 0)
		rarityL.TextStrokeTransparency = 0.1
		rarityL.Text = string.format("★ %s", rarityInfo.thName)
		rarityL.Parent = bb

		local titleL = Instance.new("TextLabel")
		titleL.Position = UDim2.fromOffset(0, 15)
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
		subL.Position = UDim2.fromOffset(0, 36)
		subL.Size = UDim2.new(1, 0, 0, 18)
		subL.BackgroundTransparency = 1
		subL.Font = Enum.Font.GothamBold
		subL.TextSize = 11
		subL.TextColor3 = Color3.fromRGB(245, 238, 220)
		subL.TextStrokeColor3 = Color3.new(0, 0, 0)
		subL.TextStrokeTransparency = 0.25
		subL.Text = string.format("%s (%s)", STYLE_THAI_NAMES[idx], sk.shortTag)
		subL.Parent = bb
	end

	-- 5. Two Celestial Pearl-Gold Info Boards flanking the South Plaza Entrance
	local function buildCelestialBoard(name: string, cf: CFrame): Part
		local bModel = Instance.new("Model")
		bModel.Name = name
		bModel.Parent = boardsFolder
		makePart(bModel, "PostL", Vector3.new(0.85, 6.2, 0.85), cf * CFrame.new(-3.9, -0.3, 0.2), PEARL_WHITE, true)
		makePart(bModel, "PostR", Vector3.new(0.85, 6.2, 0.85), cf * CFrame.new(3.9, -0.3, 0.2), PEARL_WHITE, true)
		makePart(bModel, "Frame", Vector3.new(8.6, 5.4, 0.45), cf * CFrame.new(0, 0.7, 0.15), PEARL_WHITE, true)
		makePart(bModel, "TopCap", Vector3.new(9.2, 0.50, 0.80), cf * CFrame.new(0, 3.55, 0.15), THAI_GOLD, false)

		local screen = Instance.new("Part")
		screen.Name = "BoardScreen"
		screen.Size = Vector3.new(7.9, 4.7, 0.12)
		screen.CFrame = cf * CFrame.new(0, 0.7, -0.10)
		screen.Color = Color3.fromRGB(20, 22, 34)
		screen.Material = Enum.Material.SmoothPlastic
		screen.Anchored = true
		screen.CanCollide = false
		screen.CanQuery = false
		screen.CastShadow = false
		screen.Parent = bModel
		return screen
	end

	local leftScreen = buildCelestialBoard(
		"LiveMatchBoard",
		CFrame.lookAt(Vector3.new(PLAZA_X - 36.0, PLAZA_Y + 3.4, PLAZA_Z + 54.0), Vector3.new(PLAZA_X, PLAZA_Y + 3.4, PLAZA_Z + 22.0))
	)
	local matchGui = Instance.new("SurfaceGui")
	matchGui.Name = "LiveMatchSurface"
	matchGui.Face = Enum.NormalId.Front
	matchGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	matchGui.PixelsPerStud = 48
	matchGui.LightInfluence = 0.15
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
	_boardPhaseLbl.Text = "เดินเหยียบแท่นจับคู่เพื่อเริ่ม!"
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
	_boardSubLbl.Text = "เลือกห้อง 1v1, 2-6 คน หรือ 2v2 บนลานดอกบัวได้เลย!"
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

	local rightScreen = buildCelestialBoard(
		"RulesBoard",
		CFrame.lookAt(Vector3.new(PLAZA_X + 36.0, PLAZA_Y + 3.4, PLAZA_Z + 54.0), Vector3.new(PLAZA_X, PLAZA_Y + 3.4, PLAZA_Z + 22.0))
	)
	local rulesGui = Instance.new("SurfaceGui")
	rulesGui.Name = "RulesSurface"
	rulesGui.Face = Enum.NormalId.Front
	rulesGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	rulesGui.PixelsPerStud = 48
	rulesGui.LightInfluence = 0.15
	rulesGui.Parent = rightScreen

	local rHeader = Instance.new("TextLabel")
	rHeader.Position = UDim2.fromOffset(14, 10)
	rHeader.Size = UDim2.new(1, -28, 0, 30)
	rHeader.BackgroundTransparency = 1
	rHeader.Font = Enum.Font.GothamBlack
	rHeader.TextSize = 22
	rHeader.TextXAlignment = Enum.TextXAlignment.Left
	rHeader.TextColor3 = THAI_GOLD
	rHeader.Text = "📜 กติกาดีดลูกแก้ว & แท่นจับคู่"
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
		"• เดินเหยียบแท่นนีออน (1v1 / 2-6 / 2v2) บนลานวังเพื่อเข้าคิว!",
		"• ลงหลุมก่อน = เป็น 'อี' ไล่ชนคนอื่น",
		"• กดปัดป้อง [E] ช่วยกันไม่ให้เสียหัวใจได้",
		"• โหมด 2v2: เพื่อนร่วมทีมไม่ลดหัวใจกัน ชนะยกทีม!",
		"• เดินข้ามสะพานเมฆด้านหลังไปซ้อมดีด หรือสุ่มกาชาที่ศาลาฝั่งขวา!",
	}, "\n")
	rBody.Parent = rulesGui

	-- 5B. Global Leaderboard Board (Top 8 Wins / Top 8 Kills) — Clear space between Spawn (+30) & 2v2 (+48,+4)
	local lbModel = Instance.new("Model")
	lbModel.Name = "GlobalLeaderboardBoard"
	lbModel.Parent = boardsFolder
	local lbCF = CFrame.lookAt(
		Vector3.new(PLAZA_X + 66.0, PLAZA_Y + 4.1, PLAZA_Z + 32.0),
		Vector3.new(PLAZA_X, PLAZA_Y + 4.1, PLAZA_Z + 30.0)
	)
	makePart(lbModel, "PostL", Vector3.new(0.95, 7.6, 0.95), lbCF * CFrame.new(-6.15, -0.35, 0.2), PEARL_WHITE, true)
	makePart(lbModel, "PostR", Vector3.new(0.95, 7.6, 0.95), lbCF * CFrame.new(6.15, -0.35, 0.2), PEARL_WHITE, true)
	makePart(lbModel, "Frame", Vector3.new(12.6, 6.6, 0.50), lbCF * CFrame.new(0, 0.85, 0.15), PEARL_WHITE, true)
	makePart(lbModel, "TopCap", Vector3.new(13.4, 0.55, 0.85), lbCF * CFrame.new(0, 4.30, 0.15), THAI_GOLD, false)
	makePart(lbModel, "BaseTrim", Vector3.new(13.0, 0.45, 0.78), lbCF * CFrame.new(0, -2.55, 0.15), THAI_GOLD, false)

	local lbScreen = Instance.new("Part")
	lbScreen.Name = "BoardScreen"
	lbScreen.Size = Vector3.new(11.3, 5.8, 0.12)
	lbScreen.CFrame = lbCF * CFrame.new(0, 0.85, -0.11)
	lbScreen.Color = Color3.fromRGB(22, 26, 36)
	lbScreen.Material = Enum.Material.SmoothPlastic
	lbScreen.Anchored = true
	lbScreen.CanCollide = false
	lbScreen.CanQuery = false
	lbScreen.CastShadow = false
	lbScreen.Parent = lbModel

	local lbGui = Instance.new("SurfaceGui")
	lbGui.Name = "GlobalLeaderboardSurface"
	lbGui.Face = Enum.NormalId.Front
	lbGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	lbGui.PixelsPerStud = 48
	lbGui.LightInfluence = 0.08
	lbGui.Parent = lbScreen

	local lbHeaderBar = Instance.new("Frame")
	lbHeaderBar.Size = UDim2.new(1, 0, 0, 48)
	lbHeaderBar.BackgroundColor3 = Color3.fromRGB(196, 48, 42)
	lbHeaderBar.BorderSizePixel = 0
	lbHeaderBar.Parent = lbGui

	local lbHeaderTitle = Instance.new("TextLabel")
	lbHeaderTitle.Position = UDim2.fromOffset(16, 0)
	lbHeaderTitle.Size = UDim2.new(0.68, -16, 1, 0)
	lbHeaderTitle.BackgroundTransparency = 1
	lbHeaderTitle.Font = Enum.Font.GothamBlack
	lbHeaderTitle.TextSize = 24
	lbHeaderTitle.TextXAlignment = Enum.TextXAlignment.Left
	lbHeaderTitle.TextColor3 = Color3.fromRGB(255, 232, 112)
	lbHeaderTitle.TextStrokeColor3 = Color3.fromRGB(18, 22, 30)
	lbHeaderTitle.TextStrokeTransparency = 0.25
	lbHeaderTitle.Text = "อันดับเซิร์ฟเวอร์โลก • TOP 8"
	lbHeaderTitle.Parent = lbHeaderBar

	_lbStatusLbl = Instance.new("TextLabel")
	_lbStatusLbl.Position = UDim2.new(0.68, 0, 0, 0)
	_lbStatusLbl.Size = UDim2.new(0.32, -14, 1, 0)
	_lbStatusLbl.BackgroundTransparency = 1
	_lbStatusLbl.Font = Enum.Font.GothamBold
	_lbStatusLbl.TextSize = 14
	_lbStatusLbl.TextXAlignment = Enum.TextXAlignment.Right
	_lbStatusLbl.TextColor3 = Color3.fromRGB(255, 245, 215)
	_lbStatusLbl.Text = "อันดับสด"
	_lbStatusLbl.Parent = lbHeaderBar

	local lbDivider = Instance.new("Frame")
	lbDivider.Position = UDim2.new(0.5, -1, 0, 58)
	lbDivider.Size = UDim2.new(0, 2, 1, -70)
	lbDivider.BackgroundColor3 = Color3.fromRGB(64, 74, 96)
	lbDivider.BorderSizePixel = 0
	lbDivider.Parent = lbGui

	local winTitle = Instance.new("TextLabel")
	winTitle.Position = UDim2.fromOffset(16, 56)
	winTitle.Size = UDim2.new(0.5, -24, 0, 28)
	winTitle.BackgroundTransparency = 1
	winTitle.Font = Enum.Font.GothamBlack
	winTitle.TextSize = 19
	winTitle.TextXAlignment = Enum.TextXAlignment.Left
	winTitle.TextColor3 = Color3.fromRGB(255, 214, 72)
	winTitle.Text = "ชนะสูงสุด (WINS)"
	winTitle.Parent = lbGui

	_lbWinsLbl = Instance.new("TextLabel")
	_lbWinsLbl.Position = UDim2.fromOffset(16, 88)
	_lbWinsLbl.Size = UDim2.new(0.5, -26, 1, -98)
	_lbWinsLbl.BackgroundTransparency = 1
	_lbWinsLbl.Font = Enum.Font.GothamBold
	_lbWinsLbl.TextSize = 16
	_lbWinsLbl.LineHeight = 1.24
	_lbWinsLbl.TextXAlignment = Enum.TextXAlignment.Left
	_lbWinsLbl.TextYAlignment = Enum.TextYAlignment.Top
	_lbWinsLbl.TextTruncate = Enum.TextTruncate.AtEnd
	_lbWinsLbl.TextColor3 = Color3.fromRGB(248, 240, 206)
	_lbWinsLbl.Text = "กำลังโหลดอันดับ..."
	_lbWinsLbl.Parent = lbGui

	local killTitle = Instance.new("TextLabel")
	killTitle.Position = UDim2.new(0.5, 14, 0, 56)
	killTitle.Size = UDim2.new(0.5, -26, 0, 28)
	killTitle.BackgroundTransparency = 1
	killTitle.Font = Enum.Font.GothamBlack
	killTitle.TextSize = 19
	killTitle.TextXAlignment = Enum.TextXAlignment.Left
	killTitle.TextColor3 = Color3.fromRGB(96, 224, 255)
	killTitle.Text = "ยิงแตกสูงสุด (KILLS)"
	killTitle.Parent = lbGui

	_lbKillsLbl = Instance.new("TextLabel")
	_lbKillsLbl.Position = UDim2.new(0.5, 14, 0, 88)
	_lbKillsLbl.Size = UDim2.new(0.5, -26, 1, -98)
	_lbKillsLbl.BackgroundTransparency = 1
	_lbKillsLbl.Font = Enum.Font.GothamBold
	_lbKillsLbl.TextSize = 16
	_lbKillsLbl.LineHeight = 1.24
	_lbKillsLbl.TextXAlignment = Enum.TextXAlignment.Left
	_lbKillsLbl.TextYAlignment = Enum.TextYAlignment.Top
	_lbKillsLbl.TextTruncate = Enum.TextTruncate.AtEnd
	_lbKillsLbl.TextColor3 = Color3.fromRGB(214, 242, 255)
	_lbKillsLbl.Text = "กำลังโหลดอันดับ..."
	_lbKillsLbl.Parent = lbGui

	if #_cachedLbWins > 0 or #_cachedLbKills > 0 then
		LobbyTowerService.UpdateGlobalLeaderboard(_cachedLbWins, _cachedLbKills)
	end

	-- 6. East Wing Celestial Shrine: Hero Gacha Machine inside the East Thai Pavilion (X = +44, Z = +6, facing West!)
	local gachaModel = Instance.new("Model")
	gachaModel.Name = "GachaMachine"
	gachaModel.Parent = tower
	local gOrigin = Vector3.new(PLAZA_X + 86.0, PLAZA_Y, PLAZA_Z + 8.0)
	local gCF = CFrame.lookAt(gOrigin, Vector3.new(PLAZA_X, PLAZA_Y, PLAZA_Z + 8.0))

	makePart(gachaModel, "StageBase", Vector3.new(9.6, 0.35, 7.6), gCF * CFrame.new(0, 0.175, 0), PEARL_WHITE, true)
	makePart(gachaModel, "StageGold", Vector3.new(8.8, 0.35, 6.8), gCF * CFrame.new(0, 0.45, 0), THAI_GOLD, true)
	makePart(gachaModel, "StageCarpet", Vector3.new(7.8, 0.14, 5.8), gCF * CFrame.new(0, 0.68, 0), Color3.fromRGB(154, 108, 240), false)
	makePart(gachaModel, "StageNeonFront", Vector3.new(8.6, 0.16, 0.22), gCF * CFrame.new(0, 0.62, -3.45), NEON_GOLD, false, Enum.Material.Neon)
	makePart(gachaModel, "StageNeonL", Vector3.new(0.22, 0.16, 6.8), gCF * CFrame.new(-4.42, 0.62, 0), NEON_GOLD, false, Enum.Material.Neon)
	makePart(gachaModel, "StageNeonR", Vector3.new(0.22, 0.16, 6.8), gCF * CFrame.new(4.42, 0.62, 0), NEON_GOLD, false, Enum.Material.Neon)

	for _, ax in { -3.85, 3.85 } do
		makePart(gachaModel, "ArchPillarBase", Vector3.new(1.3, 0.75, 1.3), gCF * CFrame.new(ax, 1.05, 0.15), THAI_GOLD, true)
		makePart(gachaModel, "ArchPillar", Vector3.new(0.95, 10.0, 0.95), gCF * CFrame.new(ax, 6.42, 0.15), GACHA_RED, true)
		makePart(gachaModel, "ArchPillarCap", Vector3.new(1.35, 0.5, 1.35), gCF * CFrame.new(ax, 11.55, 0.15), THAI_GOLD, false)
	end
	makePart(gachaModel, "ArchBeam", Vector3.new(9.4, 2.25, 1.15), gCF * CFrame.new(0, 12.85, 0.15), GACHA_RED_DARK, false)
	makePart(gachaModel, "ArchGoldTop", Vector3.new(9.8, 0.32, 1.45), gCF * CFrame.new(0, 14.08, 0.15), THAI_GOLD, false)
	makePart(gachaModel, "ArchGoldBot", Vector3.new(9.6, 0.28, 1.35), gCF * CFrame.new(0, 11.70, 0.15), THAI_GOLD, false)
	for b = -3, 3 do
		makePart(gachaModel, "MarqueeBulbTop_" .. (b + 4), Vector3.new(0.32, 0.24, 0.22), gCF * CFrame.new(b * 1.35, 14.08, -0.58), NEON_GOLD, false, Enum.Material.Neon)
		makePart(gachaModel, "MarqueeBulbBot_" .. (b + 4), Vector3.new(0.32, 0.22, 0.22), gCF * CFrame.new(b * 1.35, 11.70, -0.54), NEON_GOLD, false, Enum.Material.Neon)
	end

	makePart(gachaModel, "CabinetBase", Vector3.new(5.6, 1.0, 4.2), gCF * CFrame.new(0, 1.20, 0.15), PEARL_WHITE, true)
	makePart(gachaModel, "CabinetBody", Vector3.new(5.2, 3.6, 3.8), gCF * CFrame.new(0, 3.50, 0.15), GACHA_RED, true)
	for _, sideX in { -2.55, 2.55 } do
		makePart(gachaModel, "CabinetTrim", Vector3.new(0.30, 3.6, 3.95), gCF * CFrame.new(sideX, 3.50, 0.15), THAI_GOLD, false)
	end
	makePart(gachaModel, "CoinSlotPanel", Vector3.new(2.4, 1.55, 0.32), gCF * CFrame.new(0, 4.00, -1.82), THAI_GOLD, false)
	makePart(gachaModel, "CrankHub", Vector3.new(0.82, 0.82, 0.42), gCF * CFrame.new(0, 4.00, -2.06), Color3.fromRGB(255, 248, 224), false)
	makePart(gachaModel, "CrankBar", Vector3.new(1.50, 0.26, 0.26), gCF * CFrame.new(0, 4.00, -2.22) * CFrame.Angles(0, 0, math.rad(28)), GACHA_RED_DARK, false)
	makePart(gachaModel, "DispenserChute", Vector3.new(2.5, 1.10, 0.55), gCF * CFrame.new(0, 2.40, -1.92), Color3.fromRGB(32, 30, 28), false)
	makePart(gachaModel, "DispenserRim", Vector3.new(2.8, 0.20, 0.68), gCF * CFrame.new(0, 3.00, -1.92), THAI_GOLD, false)
	makePart(gachaModel, "NeckCollar", Vector3.new(5.6, 0.60, 4.2), gCF * CFrame.new(0, 5.60, 0.15), THAI_GOLD, true)

	local domeCenterCF = gCF * CFrame.new(0, 8.20, 0.15)
	local domeCenter = domeCenterCF.Position
	local dome = Instance.new("Part")
	dome.Name = "GlassDome"
	dome.Shape = Enum.PartType.Ball
	dome.Size = Vector3.new(5.3, 5.3, 5.3)
	dome.CFrame = domeCenterCF
	dome.Material = Enum.Material.SmoothPlastic
	dome.Color = Color3.fromRGB(230, 248, 255)
	dome.Transparency = 0.70
	dome.Reflectance = 0.28
	dome.Anchored = true
	dome.CanCollide = true
	dome.CanQuery = false
	dome.CanTouch = false
	dome.CastShadow = false
	dome.Parent = gachaModel

	local domeLight = Instance.new("PointLight")
	domeLight.Name = "GachaBeaconLight"
	domeLight.Color = Color3.fromRGB(255, 226, 140)
	domeLight.Brightness = 2.0
	domeLight.Range = 24
	domeLight.Shadows = false
	domeLight.Parent = dome

	makePart(gachaModel, "TopCap", Vector3.new(4.4, 0.65, 4.4), gCF * CFrame.new(0, 10.95, 0.15), GACHA_RED, false)
	makePart(gachaModel, "TopCapGold", Vector3.new(3.0, 0.35, 3.0), gCF * CFrame.new(0, 11.42, 0.15), THAI_GOLD, false)

	gachaModel:SetAttribute("DomeCenter", domeCenter)
	for i = 1, 6 do
		local st = ArenaConfig.MarbleStyles[i]
		local orb = Instance.new("Part")
		orb.Name = "GachaOrb_" .. i
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.new(1.16, 1.16, 1.16)
		orb.Material = Enum.Material.Glass
		orb.Color = st and st.primary or Color3.new(1, 1, 1)
		orb.Reflectance = 0.35
		orb.Anchored = true
		orb.CanCollide = false
		orb.CanQuery = false
		orb.CanTouch = false
		orb.CastShadow = false
		orb.Parent = gachaModel
		local phase = (i - 1) * (math.pi * 2 / 6)
		local r = 1.35
		orb:SetAttribute("Phase", phase)
		orb:SetAttribute("Radius", r)
		orb:SetAttribute("Index", i)
		orb.CFrame = CFrame.new(domeCenter + Vector3.new(math.cos(phase) * r, (i % 2 == 0) and 0.42 or -0.42, math.sin(phase) * r))
	end

	local gAnchor = Instance.new("Part")
	gAnchor.Name = "GachaPromptAnchor"
	gAnchor.Size = Vector3.new(1, 1, 1)
	gAnchor.CFrame = gCF * CFrame.new(0, 3.6, -2.3)
	gAnchor.Transparency = 1
	gAnchor.Anchored = true
	gAnchor.CanCollide = false
	gAnchor.CanQuery = false
	gAnchor.CanTouch = false
	gAnchor.Parent = gachaModel

	local gPrompt = Instance.new("ProximityPrompt")
	gPrompt.Name = "OpenGachaPrompt"
	gPrompt.ActionText = "เปิดตู้สุ่มลูกแก้ว"
	gPrompt.ObjectText = string.format("🎰 กาชาลูกแก้ว (%d / %d เหรียญ)", GachaConfig.RollCost1, GachaConfig.RollCost5)
	gPrompt.KeyboardKeyCode = Enum.KeyCode.E
	gPrompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	gPrompt.HoldDuration = 0
	gPrompt.MaxActivationDistance = 11.0
	gPrompt.RequiresLineOfSight = false
	gPrompt.Parent = gAnchor
	gPrompt.Triggered:Connect(function(plr: Player)
		if _onOpenGacha then
			_onOpenGacha(plr)
		end
	end)

	local marqueeScreen = Instance.new("Part")
	marqueeScreen.Name = "GachaMarqueeScreen"
	marqueeScreen.Size = Vector3.new(8.8, 1.95, 0.12)
	marqueeScreen.CFrame = gCF * CFrame.new(0, 12.85, -0.48)
	marqueeScreen.Color = Color3.fromRGB(34, 14, 14)
	marqueeScreen.Material = Enum.Material.SmoothPlastic
	marqueeScreen.Anchored = true
	marqueeScreen.CanCollide = false
	marqueeScreen.CanQuery = false
	marqueeScreen.CanTouch = false
	marqueeScreen.CastShadow = false
	marqueeScreen.Parent = gachaModel

	local gSG = Instance.new("SurfaceGui")
	gSG.Name = "GachaSign"
	gSG.Face = Enum.NormalId.Front
	gSG.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gSG.PixelsPerStud = 56
	gSG.LightInfluence = 0
	gSG.Brightness = 1.25
	gSG.Parent = marqueeScreen

	local gTitle = Instance.new("TextLabel")
	gTitle.Position = UDim2.fromScale(0, 0.06)
	gTitle.Size = UDim2.fromScale(1, 0.54)
	gTitle.BackgroundTransparency = 1
	gTitle.Font = Enum.Font.GothamBlack
	gTitle.TextScaled = true
	gTitle.TextColor3 = NEON_GOLD
	gTitle.TextStrokeColor3 = Color3.new(0, 0, 0)
	gTitle.TextStrokeTransparency = 0.05
	gTitle.Text = "🎰 ตู้สุ่มลูกแก้ว • GACHA"
	gTitle.Parent = gSG

	local gSub = Instance.new("TextLabel")
	gSub.Position = UDim2.fromScale(0, 0.60)
	gSub.Size = UDim2.fromScale(1, 0.34)
	gSub.BackgroundTransparency = 1
	gSub.Font = Enum.Font.GothamBold
	gSub.TextScaled = true
	gSub.TextColor3 = Color3.fromRGB(255, 246, 224)
	gSub.TextStrokeColor3 = Color3.new(0, 0, 0)
	gSub.TextStrokeTransparency = 0.15
	gSub.Text = string.format("กด [E] สุ่ม • x1=%d | x5=%d เหรียญ", GachaConfig.RollCost1, GachaConfig.RollCost5)
	gSub.Parent = gSG

	-- 7. South Floating Cloud Islet: Interactive 24x16 Classic Stud Mini Practice Arena (Z = PLAZA_Z + 62 — off the main palace plaza!)
	local practiceModel = Instance.new("Model")
	practiceModel.Name = "PracticeTable"
	practiceModel.Parent = tower

	local ptX, ptFloorY, ptZ = PLAZA_X, PLAZA_Y, PLAZA_Z + 116.0
	local boardW, boardD = 24.0, 16.0
	local boardTopY = ptFloorY + 3.18
	local launchPos = Vector3.new(ptX, boardTopY, ptZ - 5.4)
	local holePos = Vector3.new(ptX, boardTopY, ptZ)

	practiceModel:SetAttribute("BoardCenter", Vector3.new(ptX, boardTopY, ptZ))
	practiceModel:SetAttribute("HalfWidth", boardW * 0.5 - 0.35)
	practiceModel:SetAttribute("HalfDepth", boardD * 0.5 - 0.35)
	practiceModel:SetAttribute("LaunchPos", launchPos)
	practiceModel:SetAttribute("HolePos", holePos)
	practiceModel:SetAttribute("HoleRadius", 1.05)

	makePart(practiceModel, "TableRugGold", Vector3.new(28.4, 0.05, 20.0), CFrame.new(ptX, ptFloorY + 0.025, ptZ), THAI_GOLD, false)
	makePart(practiceModel, "TableRugSky", Vector3.new(27.2, 0.05, 18.8), CFrame.new(ptX, ptFloorY + 0.075, ptZ), SKY_ACCENT, false)

	for _, lx in { -11.4, 11.4 } do
		for _, lz in { -7.4, 7.4 } do
			makePart(practiceModel, "LegFoot", Vector3.new(1.6, 0.32, 1.6), CFrame.new(ptX + lx, ptFloorY + 0.16, ptZ + lz), THAI_GOLD, true)
			makePart(practiceModel, "TableLeg", Vector3.new(1.2, 2.55, 1.2), CFrame.new(ptX + lx, ptFloorY + 1.58, ptZ + lz), PEARL_WHITE, true)
		end
	end
	makePart(practiceModel, "ApronN", Vector3.new(22.8, 0.7, 0.6), CFrame.new(ptX, ptFloorY + 2.55, ptZ - 7.4), PEARL_WHITE, false)
	makePart(practiceModel, "ApronS", Vector3.new(22.8, 0.7, 0.6), CFrame.new(ptX, ptFloorY + 2.55, ptZ + 7.4), PEARL_WHITE, false)
	makePart(practiceModel, "ApronW", Vector3.new(0.6, 0.7, 14.8), CFrame.new(ptX - 11.4, ptFloorY + 2.55, ptZ), PEARL_WHITE, false)
	makePart(practiceModel, "ApronE", Vector3.new(0.6, 0.7, 14.8), CFrame.new(ptX + 11.4, ptFloorY + 2.55, ptZ), PEARL_WHITE, false)

	makePart(practiceModel, "TableBase", Vector3.new(boardW + 1.8, 0.64, boardD + 1.8), CFrame.new(ptX, boardTopY - 0.50, ptZ), PEARL_WHITE, true)
	makePart(practiceModel, "BoardSurface", Vector3.new(boardW, 0.18, boardD), CFrame.new(ptX, boardTopY - 0.09, ptZ), Color3.fromRGB(204, 172, 128), true, Enum.Material.Plastic)

	local railH = 1.15
	local railY = boardTopY + railH * 0.5 - 0.12
	makePart(practiceModel, "Rail_N", Vector3.new(boardW + 1.6, railH, 0.8), CFrame.new(ptX, railY, ptZ - boardD * 0.5 - 0.4), THAI_GOLD, true)
	makePart(practiceModel, "Rail_S", Vector3.new(boardW + 1.6, railH, 0.8), CFrame.new(ptX, railY, ptZ + boardD * 0.5 + 0.4), THAI_GOLD, true)
	makePart(practiceModel, "Rail_W", Vector3.new(0.8, railH, boardD), CFrame.new(ptX - boardW * 0.5 - 0.4, railY, ptZ), THAI_GOLD, true)
	makePart(practiceModel, "Rail_E", Vector3.new(0.8, railH, boardD), CFrame.new(ptX + boardW * 0.5 + 0.4, railY, ptZ), THAI_GOLD, true)

	makePart(practiceModel, "LaunchLine", Vector3.new(boardW - 2.0, 0.03, 0.16), CFrame.new(ptX, boardTopY + 0.015, launchPos.Z), Color3.fromRGB(252, 248, 238), false, Enum.Material.Plastic)
	local holeRim = Instance.new("Part")
	holeRim.Name = "MiniHoleRim"
	holeRim.Shape = Enum.PartType.Cylinder
	holeRim.Size = Vector3.new(0.05, 2.48, 2.48)
	holeRim.CFrame = CFrame.new(holePos.X, boardTopY + 0.02, holePos.Z) * CFrame.Angles(0, 0, math.rad(90))
	holeRim.Color = THAI_GOLD
	holeRim.Material = Enum.Material.SmoothPlastic
	holeRim.Anchored = true
	holeRim.CanCollide = false
	holeRim.CanQuery = false
	holeRim.CastShadow = false
	holeRim.Parent = practiceModel

	local holeDisc = Instance.new("Part")
	holeDisc.Name = "MiniHoleDisc"
	holeDisc.Shape = Enum.PartType.Cylinder
	holeDisc.Size = Vector3.new(0.06, 2.10, 2.10)
	holeDisc.CFrame = CFrame.new(holePos.X, boardTopY + 0.025, holePos.Z) * CFrame.Angles(0, 0, math.rad(90))
	holeDisc.Color = Color3.fromRGB(28, 19, 13)
	holeDisc.Material = Enum.Material.SmoothPlastic
	holeDisc.Anchored = true
	holeDisc.CanCollide = false
	holeDisc.CanQuery = false
	holeDisc.CastShadow = false
	holeDisc.Parent = practiceModel

	local previewFolder = Instance.new("Folder")
	previewFolder.Name = "PreviewMarbles"
	previewFolder.Parent = practiceModel
	for i, sp in {
		{ pos = launchPos + Vector3.new(0, 0.45, 0), col = Color3.fromRGB(245, 58, 66) },
		{ pos = Vector3.new(ptX - 6.2, boardTopY + 0.45, ptZ + 3.2), col = Color3.fromRGB(28, 172, 255) },
		{ pos = Vector3.new(ptX + 5.8, boardTopY + 0.45, ptZ - 2.6), col = Color3.fromRGB(48, 214, 112) },
		{ pos = Vector3.new(ptX + 2.4, boardTopY + 0.45, ptZ + 4.8), col = Color3.fromRGB(196, 92, 255) },
	} do
		local pm = Instance.new("Part")
		pm.Name = "PreviewOrb_" .. i
		pm.Shape = Enum.PartType.Ball
		pm.Size = Vector3.new(0.90, 0.90, 0.90)
		pm.CFrame = CFrame.new(sp.pos)
		pm.Color = sp.col
		pm.Material = Enum.Material.Glass
		pm.Transparency = 0.25
		pm.Reflectance = 0.35
		pm.Anchored = true
		pm.CanCollide = false
		pm.CanQuery = false
		pm.CastShadow = false
		pm.Parent = previewFolder
	end

	local signZ = ptZ + boardD * 0.5 + 0.95
	for _, sx in { -5.8, 5.8 } do
		makePart(practiceModel, "SignPost", Vector3.new(0.65, 5.8, 0.65), CFrame.new(ptX + sx, ptFloorY + 6.0, signZ), PEARL_WHITE, false)
	end
	makePart(practiceModel, "SignFrame", Vector3.new(12.8, 2.2, 0.55), CFrame.new(ptX, ptFloorY + 8.05, signZ), PEARL_WHITE, false)
	makePart(practiceModel, "SignTopGold", Vector3.new(13.3, 0.35, 0.85), CFrame.new(ptX, ptFloorY + 9.25, signZ), THAI_GOLD, false)

	local signScreen = Instance.new("Part")
	signScreen.Name = "PracticeSignScreen"
	signScreen.Size = Vector3.new(12.0, 1.85, 0.12)
	signScreen.CFrame = CFrame.new(ptX, ptFloorY + 8.05, signZ - 0.32)
	signScreen.Color = Color3.fromRGB(22, 24, 38)
	signScreen.Material = Enum.Material.SmoothPlastic
	signScreen.Anchored = true
	signScreen.CanCollide = false
	signScreen.CanQuery = false
	signScreen.CastShadow = false
	signScreen.Parent = practiceModel

	local ptSG = Instance.new("SurfaceGui")
	ptSG.Name = "PracticeSignGui"
	ptSG.Face = Enum.NormalId.Front
	ptSG.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	ptSG.PixelsPerStud = 52
	ptSG.LightInfluence = 0
	ptSG.Brightness = 1.2
	ptSG.Parent = signScreen

	local ptTitle = Instance.new("TextLabel")
	ptTitle.Position = UDim2.fromScale(0, 0.06)
	ptTitle.Size = UDim2.fromScale(1, 0.54)
	ptTitle.BackgroundTransparency = 1
	ptTitle.Font = Enum.Font.GothamBlack
	ptTitle.TextScaled = true
	ptTitle.TextColor3 = NEON_GOLD
	ptTitle.TextStrokeColor3 = Color3.new(0, 0, 0)
	ptTitle.TextStrokeTransparency = 0.08
	ptTitle.Text = "🎯 เกาะเมฆฝึกดีด • PRACTICE ARENA"
	ptTitle.Parent = ptSG

	local ptSub = Instance.new("TextLabel")
	ptSub.Position = UDim2.fromScale(0, 0.60)
	ptSub.Size = UDim2.fromScale(1, 0.34)
	ptSub.BackgroundTransparency = 1
	ptSub.Font = Enum.Font.GothamBold
	ptSub.TextScaled = true
	ptSub.TextColor3 = Color3.fromRGB(255, 246, 224)
	ptSub.TextStrokeColor3 = Color3.new(0, 0, 0)
	ptSub.TextStrokeTransparency = 0.15
	ptSub.Text = "กด [E] ฝึกดีดเกมเพลย์จริง • ล่าลูกแก้วเป้าสุ่มเกิด!"
	ptSub.Parent = ptSG

	local ptAnchor = Instance.new("Part")
	ptAnchor.Name = "TablePromptAnchor"
	ptAnchor.Size = Vector3.new(1, 1, 1)
	ptAnchor.CFrame = CFrame.new(ptX, boardTopY + 1.1, ptZ - boardD * 0.5 - 0.6)
	ptAnchor.Transparency = 1
	ptAnchor.Anchored = true
	ptAnchor.CanCollide = false
	ptAnchor.CanQuery = false
	ptAnchor.CanTouch = false
	ptAnchor.Parent = practiceModel

	local ptPrompt = Instance.new("ProximityPrompt")
	ptPrompt.Name = "PracticeTablePrompt"
	ptPrompt.ActionText = "ฝึกดีดลูกแก้ว"
	ptPrompt.ObjectText = "🎯 เกาะเมฆฝึกดีด (ลูกแก้วเป้าสุ่มเกิด)"
	ptPrompt.KeyboardKeyCode = Enum.KeyCode.E
	ptPrompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	ptPrompt.HoldDuration = 0
	ptPrompt.MaxActivationDistance = 12.0
	ptPrompt.RequiresLineOfSight = false
	ptPrompt.Parent = ptAnchor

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
		return nil, CFrame.new(PLAZA_X, PLAZA_Y + 3.5, PLAZA_Z + 6.0)
	end
	_spawnCursor = (_spawnCursor % #_spawns) + 1
	local sp = _spawns[_spawnCursor]
	return sp, sp.CFrame + Vector3.new(0, 3.2, 0)
end

local function isInsideLobbyBounds(pos: Vector3): boolean
	return pos.Y >= PLAZA_Y - 14
		and pos.Y <= PLAZA_Y + 260
		and pos.X >= PLAZA_X - 135
		and pos.X <= PLAZA_X + 135
		and pos.Z >= PLAZA_Z - 135
		and pos.Z <= PLAZA_Z + 155
end

function LobbyTowerService.SpawnInLobby(player: Player)
	if not player or not player.Parent then return end
	_shouldBeInLobby[player] = true

	local existingChar = player.Character
	local existingHum = existingChar and existingChar:FindFirstChildOfClass("Humanoid")
	local existingRoot = existingChar and existingChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if existingChar and existingHum and existingHum.Health > 0 and existingRoot then
		if isInsideLobbyBounds(existingRoot.Position) then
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
		pcall(function()
			player.ReplicationFocus = sp
		end)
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
			if player.Character then
				player.Character:Destroy()
				player.Character = nil
			end
			return
		end

		local char = player.Character
		if not char then return end
		applyAvatarCollision(char)
		local h = char:FindFirstChildOfClass("Humanoid")
		if h then h.WalkSpeed = 22 end
		char:PivotTo(targetCF)
		pcall(function()
			player.ReplicationFocus = nil
		end)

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

function LobbyTowerService.SetMatchInProgress(inProgress: boolean)
	_matchInProgress = inProgress
	if inProgress then
		for _, st in _stations do
			st.countdown = -1
		end
	end
end

function LobbyTowerService.GetPlayerQueueSelection(player: Player): (any?, { [string]: number }?)
	for _, st in _stations do
		for _, slot in st.slots do
			for _, p in slot.players do
				if p == player then
					local teamMap: { [string]: number }? = nil
					if st.teamMode then
						teamMap = { [tostring(player.UserId)] = slot.teamId }
					end
					return {
						id = st.id,
						title = st.title,
						mapId = st.mapId,
						maxPlayers = st.maxPlayers,
						teamMode = st.teamMode,
					}, teamMap
				end
			end
		end
	end
	return nil, nil
end

function LobbyTowerService.SetSelectStyleCallback(cb: (Player, number) -> ())
	_onSelectStyle = cb
end

function LobbyTowerService.SetOpenGachaCallback(cb: (Player) -> ())
	_onOpenGacha = cb
end

function LobbyTowerService.SetQueueMatchReadyCallback(cb: (any, { Player }, { [string]: number }?) -> ())
	_onQueueMatchReady = cb
end

local function formatLbRows(rows: { any }, unit: string): string
	if type(rows) ~= "table" or #rows == 0 then
		return "ยังไม่มีสถิติ — มาเป็นอันดับ 1 เลย!"
	end
	local lines: { string } = {}
	for i, r in ipairs(rows) do
		if i > 8 then break end
		local name = tostring(r.name or "Player")
		if #name > 14 then
			name = string.sub(name, 1, 13) .. "."
		end
		table.insert(lines, string.format("#%d  %s — %d %s", i, name, math.floor(tonumber(r.value) or 0), unit))
	end
	return table.concat(lines, "\n")
end

function LobbyTowerService.UpdateGlobalLeaderboard(winsRows: { any }, killsRows: { any })
	_cachedLbWins = winsRows or {}
	_cachedLbKills = killsRows or {}
	if _lbWinsLbl then
		_lbWinsLbl.Text = formatLbRows(_cachedLbWins, "ชนะ")
	end
	if _lbKillsLbl then
		_lbKillsLbl.Text = formatLbRows(_cachedLbKills, "แตก")
	end
	if _lbStatusLbl then
		_lbStatusLbl.Text = "อันดับสด"
	end
end

function LobbyTowerService.UpdateBoard(snapshot: any)
	if not _boardPhaseLbl or not _boardSubLbl or not _boardAliveLbl or not _boardWinsLbl then
		return
	end
	local phase = tostring(snapshot.phase or "Lobby")
	local tLeft = math.ceil(tonumber(snapshot.timeLeft) or 0)
	local mapName = tostring(snapshot.mapName or "ลานดินวัดไทย")
	if phase == "Lobby" then
		_boardPhaseLbl.Text = "ลานจับคู่ • รอผู้เล่นเข้าแท่น"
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
		table.insert(aliveLines, "• เดินเหยียบแท่นนีออนเพื่อลงแข่ง!")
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

local function updateQueuePads(dt: number)
	-- Collect live lobby players + root positions once
	local liveRoots: { { player: Player, pos: Vector3 } } = {}
	for plr, inLobby in _shouldBeInLobby do
		if inLobby and plr.Parent and plr.Character then
			local root = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				table.insert(liveRoots, { player = plr, pos = root.Position })
			end
		end
	end

	local assigned: { [Player]: boolean } = {}

	for _, st in _stations do
		table.clear(st.queuedPlayers)
		local teamCounts = { [1] = 0, [2] = 0 }
		local teamMap: { [string]: number } = {}

		for _, slot in st.slots do
			table.clear(slot.players)
			for _, entry in liveRoots do
				if not assigned[entry.player] and #slot.players < slot.maxInSlot then
					local dx = math.abs(entry.pos.X - slot.center.X)
					local dz = math.abs(entry.pos.Z - slot.center.Z)
					local dy = entry.pos.Y - slot.center.Y
					if dx <= slot.halfW and dz <= slot.halfD and dy >= -1.5 and dy <= 9.0 then
						assigned[entry.player] = true
						table.insert(slot.players, entry.player)
						table.insert(st.queuedPlayers, entry.player)
						if st.teamMode and slot.teamId > 0 then
							teamCounts[slot.teamId] = (teamCounts[slot.teamId] or 0) + 1
							teamMap[tostring(entry.player.UserId)] = slot.teamId
						end
					end
				end
			end
			slot.countLbl.Text = string.format("%d/%d", #slot.players, slot.maxInSlot)
		end

		local total = #st.queuedPlayers
		st.cardCountLbl.Text = string.format("👥 %d/%d", total, st.maxPlayers)

		local readyToStart = false
		if not _matchInProgress then
			if st.teamMode then
				readyToStart = (teamCounts[1] >= 1 and teamCounts[2] >= 1)
			else
				readyToStart = (total >= st.minPlayers)
			end
		end

		local padColor = NEON_CYAN
		if _matchInProgress then
			st.countdown = -1
			padColor = NEON_BUSY
			st.cardStatusLbl.Text = "กำลังแข่ง..."
			st.cardStroke.Color = Color3.fromRGB(198, 56, 48)
		elseif readyToStart then
			local targetCd = (total >= st.maxPlayers) and 2.0 or 5.0
			if st.countdown < 0 then
				st.countdown = targetCd
			else
				if total >= st.maxPlayers and st.countdown > 2.0 then
					st.countdown = 2.0
				end
				st.countdown = math.max(0, st.countdown - dt)
			end
			padColor = NEON_GOLD
			st.cardStatusLbl.Text = string.format("เริ่มใน %ds!", math.ceil(st.countdown))
			st.cardStroke.Color = Color3.fromRGB(238, 168, 28)

			if st.countdown <= 0 and _onQueueMatchReady then
				st.countdown = -1
				_matchInProgress = true
				local playersCopy = table.clone(st.queuedPlayers)
				local teamCopy = st.teamMode and table.clone(teamMap) or nil
				_onQueueMatchReady({
					id = st.id,
					title = st.title,
					mapId = st.mapId,
					maxPlayers = st.maxPlayers,
					teamMode = st.teamMode,
				}, playersCopy, teamCopy)
			end
		else
			st.countdown = -1
			padColor = (total > 0) and NEON_GREEN or NEON_CYAN
			st.cardStatusLbl.Text = st.mapLabel
			st.cardStroke.Color = (total > 0) and Color3.fromRGB(36, 178, 96) or Color3.fromRGB(18, 22, 30)
		end

		for _, slot in st.slots do
			local slotCol = _matchInProgress and NEON_BUSY
				or (readyToStart and NEON_GOLD)
				or (#slot.players > 0 and NEON_GREEN)
				or (slot.baseColor or NEON_CYAN)
			for _, bp in slot.borderParts do
				bp.Color = slotCol
			end
		end
	end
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

	-- Queue pad polling (0.15s) + fall-safety bounds check
	task.spawn(function()
		local boundsAcc = 0
		while true do
			local dt = task.wait(0.15)
			if not _tower or not _tower.Parent then
				LobbyTowerService.BuildTower()
			end
			updateQueuePads(dt)

			boundsAcc += dt
			if boundsAcc >= 0.6 then
				boundsAcc = 0
				for plr, inLobby in _shouldBeInLobby do
					if inLobby and plr.Parent and plr.Character then
						local root = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if root and not isInsideLobbyBounds(root.Position) then
							local _, targetCF = nextSpawnCFrame()
							root.AssemblyLinearVelocity = Vector3.zero
							plr.Character:PivotTo(targetCF)
						end
					end
				end
			end
		end
	end)
end

return LobbyTowerService
