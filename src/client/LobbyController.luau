--!strict
-- LobbyController: Avatar-free 3D Arena Orbit Camera + Responsive Loadout & Ready Screen
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local SkillModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkillModels"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ActivateSkill = Remotes:WaitForChild("ActivateSkill")
local LobbyAction = Remotes:WaitForChild("LobbyAction")

local LobbyController = {}

type MarblePreviewPart = {
	part: BasePart,
	localCF: CFrame,
}

local STYLE_LABELS = {
	{ short = "ทับทิม", styleTitle = "เนตรแมวทับทิม" },
	{ short = "สมุทร", styleTitle = "เนตรแมวสมุทร" },
	{ short = "ทองคำ", styleTitle = "นมหอยทองคำ" },
	{ short = "หยก", styleTitle = "เกลียวมรกต" },
	{ short = "หลุมดำ", styleTitle = "อินเดียนลุตซ์" },
}

local TRIGGER_BADGES: { [string]: { text: string, bg: Color3 } } = {
	PreFlick = { text = "🎯 เปิดก่อนดีด", bg = Color3.fromRGB(168, 56, 48) },
	Instant = { text = "🛡️ กดใช้ทันที", bg = Color3.fromRGB(178, 130, 28) },
	MidFlight = { text = "⚡ กดซ้ำกลางทาง", bg = Color3.fromRGB(36, 128, 118) },
}

local EXTRA_TIPS: { [string]: string } = {
	CrimsonDrive = "พุ่งแนวราบแรงสูง ทะลวงแนวป้องกันและชนกระเด็นไกล",
	TidalCurve = "กด [Q] สลับโค้งซ้าย/ขวา อ้อมสิ่งกีดขวางเข้าหลุมหรือดักชน",
	GoldenAegis = "กางเกราะรับการชนจาก 'อี' ฟรี 1 ครั้ง พร้อมดีดผู้ชนกระเด็น",
	JadeBrake = "กดสกิลซ้ำขณะลูกกำลังกลิ้ง/ลอย เพื่อหยุดนิ่งคาปากหลุมทันที",
	VoidVortex = "กดซ้ำกลางทางเพื่อดูดลูกแก้วศัตรูในรัศมี 11.5 Stud เข้าหาตัว",
}

local _initialized = false
local _visible = false
local _howToOpen = false
local _myKey = ""
local _selectedStyleIdx = 1
local _amReady = false
local _canPracticeBots = false
local _playClickFn: (() -> ())? = nil

local _rootGui: Frame
local _uiScale: UIScale
local _mapBadgeLbl: TextLabel
local _roomStatusLbl: TextLabel
local _countdownBadge: TextLabel
local _rosterHeaderLbl: TextLabel
local _rosterReadyPill: TextLabel
local _rosterSlots: {
	{
		frame: Frame,
		dotOuter: Frame,
		dotInner: Frame,
		nameLbl: TextLabel,
		subLbl: TextLabel,
		winsLbl: TextLabel,
		badgeLbl: TextLabel,
		stroke: UIStroke,
	}
} = {}

local _showcaseVP: ViewportFrame
local _previewStyleIdx = 0
local _previewSkillId = ""
local _previewMarbleParts: { MarblePreviewPart } = {}
local _previewMarbleContainer: Model? = nil
local _previewSkillRig: SkillModels.SkillRig? = nil

local _styleTitleLbl: TextLabel
local _skillNameLbl: TextLabel
local _triggerPill: TextLabel
local _cdPill: TextLabel
local _skillDescLbl: TextLabel
local _skillTipLbl: TextLabel

local _styleButtons: {
	{
		btn: TextButton,
		stroke: UIStroke,
		nameLbl: TextLabel,
	}
} = {}

local _readyBtn: TextButton
local _readyStroke: UIStroke
local _practiceBtn: TextButton
local _howToModal: Frame
local _howToControlsLbl: TextLabel

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function playClick()
	if _playClickFn then
		_playClickFn()
	end
end

local function getReadyPromptSuffix(): string
	local pref = UserInputService.PreferredInput
	if pref == Enum.PreferredInput.Gamepad then
		return " [A]"
	elseif pref == Enum.PreferredInput.KeyboardAndMouse then
		return " [R]"
	end
	return ""
end

local function refreshHowToControlsText()
	if not _howToControlsLbl then return end
	local pref = UserInputService.PreferredInput
	if pref == Enum.PreferredInput.Touch then
		_howToControlsLbl.Text = "📱 มือถือ: ลากซ้าย-ขวา/ขึ้น-ลงเพื่อเล็ง • กดปุ่มดีดค้างชาร์จแรง • กดปุ่มสกิล / ยิงหลอก / ปัดป้อง บนจอ"
	elseif pref == Enum.PreferredInput.Gamepad then
		_howToControlsLbl.Text = "🎮 จอย: ดันสติ๊กเล็งทิศและมุม • ค้าง R2/A ชาร์จดีด • X ใช้สกิล/ปัดป้อง • Y สลับโค้ง"
	else
		_howToControlsLbl.Text = "⌨️ PC: A/D หมุนเล็ง • W/S เงย/ก้มหัวลูก • Space ค้างชาร์จดีด • E/R สกิล • Q สลับโค้ง • F ยิงหลอก • E (นอกตา) ปัดป้อง 40%"
	end
end

local function updateResponsiveScale(screenGui: ScreenGui)
	if not _uiScale then return end
	local sz = screenGui.AbsoluteSize
	if sz.X <= 10 or sz.Y <= 10 then
		local cam = Workspace.CurrentCamera
		if cam then
			sz = cam.ViewportSize
		end
	end
	local sx = (sz.X - 20) / 784
	local sy = (sz.Y - 16) / 404
	_uiScale.Scale = math.clamp(math.min(sx, sy), 0.58, 1.15)
end

local function rebuildPreviewMarble(styleIdx: number)
	if _previewStyleIdx == styleIdx and _previewMarbleContainer and _previewMarbleContainer.Parent then
		return
	end
	_previewStyleIdx = styleIdx
	if _previewMarbleContainer then
		_previewMarbleContainer:Destroy()
		_previewMarbleContainer = nil
	end
	table.clear(_previewMarbleParts)

	local style = ArenaConfig.MarbleStyles[styleIdx] or ArenaConfig.MarbleStyles[1]
	local model = Instance.new("Model")
	model.Name = "PreviewMarble"
	model.Parent = _showcaseVP
	_previewMarbleContainer = model

	local function addPart(name: string, shape: Enum.PartType, size: Vector3, localCF: CFrame, mat: Enum.Material, col: Color3, trans: number, reflect: number?)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size
		p.Material = mat
		p.Color = col
		p.Transparency = trans
		p.Reflectance = reflect or 0
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		table.insert(_previewMarbleParts, { part = p, localCF = localCF })
		return p
	end

	-- Outer glossy glass marble shell (diameter 1.04)
	addPart(
		"GlassShell",
		Enum.PartType.Ball,
		Vector3.new(1.04, 1.04, 1.04),
		CFrame.new(),
		Enum.Material.Glass,
		style.shellColor,
		0.46,
		0.32
	)

	if style.kind == "CatsEye" then
		for i = 0, 2 do
			local angle = math.rad(i * 60)
			local col = (i % 2 == 0) and style.primary or style.secondary
			local vane = addPart(
				"Vane_" .. i,
				Enum.PartType.Block,
				Vector3.new(0.86, 0.22, 0.58),
				CFrame.Angles(math.rad(20), angle, math.rad(12)),
				Enum.Material.SmoothPlastic,
				col,
				0
			)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = vane
		end
		addPart("Core", Enum.PartType.Ball, Vector3.new(0.30, 0.30, 0.30), CFrame.new(), Enum.Material.Neon, style.accent, 0.15)
	elseif style.kind == "Clambroth" then
		addPart("Base", Enum.PartType.Ball, Vector3.new(0.86, 0.86, 0.86), CFrame.new(), Enum.Material.SmoothPlastic, style.primary, 0)
		local bands = {
			{ cf = CFrame.Angles(0, 0, 0), col = style.secondary },
			{ cf = CFrame.Angles(0, 0, math.rad(90)), col = style.accent },
			{ cf = CFrame.Angles(0, math.rad(90), 0), col = style.secondary },
		}
		for bIdx, b in bands do
			addPart("Band_" .. bIdx, Enum.PartType.Cylinder, Vector3.new(0.12, 0.90, 0.90), b.cf, Enum.Material.SmoothPlastic, b.col, 0)
		end
	elseif style.kind == "Lutz" then
		addPart("Base", Enum.PartType.Ball, Vector3.new(0.86, 0.86, 0.86), CFrame.new(), Enum.Material.SmoothPlastic, style.primary, 0)
		addPart("GoldA", Enum.PartType.Cylinder, Vector3.new(0.12, 0.90, 0.90), CFrame.Angles(0, 0, 0), Enum.Material.Metal, style.secondary, 0, 0.25)
		addPart("GoldB", Enum.PartType.Cylinder, Vector3.new(0.12, 0.90, 0.90), CFrame.Angles(0, math.rad(90), 0), Enum.Material.Metal, style.secondary, 0, 0.25)
		addPart("Core", Enum.PartType.Ball, Vector3.new(0.90, 0.90, 0.90), CFrame.new(), Enum.Material.Neon, style.accent, 0.72)
	end
end

local function refreshLoadoutCard(styleIdx: number)
	_selectedStyleIdx = math.clamp(styleIdx, 1, 5)
	local style = ArenaConfig.MarbleStyles[_selectedStyleIdx] or ArenaConfig.MarbleStyles[1]
	local skills = ArenaConfig.MarbleSkills or {}
	local skillCfg = skills[style.name] or skills.CatsEye_Ruby
	local meta = STYLE_LABELS[_selectedStyleIdx] or STYLE_LABELS[1]

	rebuildPreviewMarble(_selectedStyleIdx)
	if _previewSkillId ~= skillCfg.id then
		_previewSkillId = skillCfg.id
		SkillModels.Destroy(_previewSkillRig)
		_previewSkillRig = SkillModels.Create(skillCfg.id, _showcaseVP, 0.96, true)
	end

	_styleTitleLbl.Text = string.format("ลายลูกแก้ว: %s", meta.styleTitle)
	_skillNameLbl.Text = string.format("%s (%s)", skillCfg.thName, skillCfg.name)
	_skillNameLbl.TextColor3 = skillCfg.color:Lerp(Color3.new(1, 1, 1), 0.28)

	local trig = TRIGGER_BADGES[skillCfg.trigger] or TRIGGER_BADGES.PreFlick
	_triggerPill.Text = trig.text
	_triggerPill.BackgroundColor3 = trig.bg
	_cdPill.Text = string.format("⏳ คูลดาวน์ %d ตา", skillCfg.cooldownTurns or 2)

	_skillDescLbl.Text = skillCfg.desc
	_skillTipLbl.Text = EXTRA_TIPS[skillCfg.id] or ""

	for i, sb in _styleButtons do
		local active = (i == _selectedStyleIdx)
		sb.stroke.Color = active and Color3.fromRGB(255, 224, 102) or Color3.fromRGB(110, 100, 88)
		sb.stroke.Thickness = active and 2.5 or 1
		sb.stroke.Transparency = active and 0 or 0.45
		sb.btn.BackgroundColor3 = active and Color3.fromRGB(68, 56, 38) or Color3.fromRGB(38, 33, 28)
		sb.nameLbl.TextColor3 = active and Color3.fromRGB(255, 238, 174) or Color3.fromRGB(214, 206, 194)
	end
end

local function refreshActionButtons()
	local suffix = getReadyPromptSuffix()
	if _amReady then
		_readyBtn.Text = "✓ พร้อมแล้ว! (กดเพื่อยกเลิก)" .. suffix
		_readyBtn.BackgroundColor3 = Color3.fromRGB(216, 152, 32)
		_readyStroke.Color = Color3.fromRGB(255, 236, 156)
	else
		_readyBtn.Text = "พร้อมเล่น!" .. suffix
		_readyBtn.BackgroundColor3 = Color3.fromRGB(42, 158, 78)
		_readyStroke.Color = Color3.fromRGB(194, 255, 210)
	end

	_practiceBtn.Visible = _canPracticeBots
	if _canPracticeBots then
		_readyBtn.Size = UDim2.new(1, -206, 1, 0)
	else
		_readyBtn.Size = UDim2.new(1, 0, 1, 0)
	end
end

function LobbyController.Init(screenGui: ScreenGui, opts: { onPlayClickSfx: (() -> ())? }?)
	if _initialized then return end
	_initialized = true
	_myKey = tostring(Players.LocalPlayer.UserId)
	if opts and opts.onPlayClickSfx then
		_playClickFn = opts.onPlayClickSfx
	end

	_rootGui = Instance.new("Frame")
	_rootGui.Name = "LobbyOverlay"
	_rootGui.Size = UDim2.fromScale(1, 1)
	_rootGui.BackgroundTransparency = 1
	_rootGui.Visible = false
	_rootGui.ZIndex = 15
	_rootGui.Parent = screenGui

	local stage = Instance.new("Frame")
	stage.Name = "LobbyStage"
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Size = UDim2.fromOffset(776, 396)
	stage.BackgroundTransparency = 1
	stage.ZIndex = 15
	stage.Parent = _rootGui

	_uiScale = Instance.new("UIScale")
	_uiScale.Parent = stage
	updateResponsiveScale(screenGui)
	screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		updateResponsiveScale(screenGui)
	end)

	-- 1. Top Header Bar
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(1, 0, 0, 54)
	topBar.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	topBar.BackgroundTransparency = 0.14
	topBar.ZIndex = 16
	topBar.Parent = stage
	makeCorner(topBar, 14)
	makeStroke(topBar, Color3.fromRGB(236, 196, 118), 2, 0.2)

	local gameTitle = Instance.new("TextLabel")
	gameTitle.Position = UDim2.fromOffset(16, 6)
	gameTitle.Size = UDim2.fromOffset(250, 22)
	gameTitle.BackgroundTransparency = 1
	gameTitle.Font = Enum.Font.GothamBlack
	gameTitle.TextSize = 18
	gameTitle.TextXAlignment = Enum.TextXAlignment.Left
	gameTitle.TextColor3 = Color3.fromRGB(255, 228, 144)
	gameTitle.Text = "ดีดลูกแก้ว • THAI MARBLE"
	gameTitle.ZIndex = 17
	gameTitle.Parent = topBar

	_mapBadgeLbl = Instance.new("TextLabel")
	_mapBadgeLbl.Position = UDim2.fromOffset(16, 28)
	_mapBadgeLbl.Size = UDim2.fromOffset(250, 18)
	_mapBadgeLbl.BackgroundTransparency = 1
	_mapBadgeLbl.Font = Enum.Font.GothamMedium
	_mapBadgeLbl.TextSize = 12
	_mapBadgeLbl.TextXAlignment = Enum.TextXAlignment.Left
	_mapBadgeLbl.TextColor3 = Color3.fromRGB(214, 204, 186)
	_mapBadgeLbl.Text = "สนามฉากหลัง: ลานดินวัดไทย"
	_mapBadgeLbl.ZIndex = 17
	_mapBadgeLbl.Parent = topBar

	_roomStatusLbl = Instance.new("TextLabel")
	_roomStatusLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	_roomStatusLbl.Position = UDim2.new(0.51, 0, 0.5, 0)
	_roomStatusLbl.Size = UDim2.fromOffset(270, 36)
	_roomStatusLbl.BackgroundColor3 = Color3.fromRGB(40, 34, 28)
	_roomStatusLbl.BackgroundTransparency = 0.2
	_roomStatusLbl.Font = Enum.Font.GothamBold
	_roomStatusLbl.TextSize = 13
	_roomStatusLbl.TextColor3 = Color3.fromRGB(248, 242, 228)
	_roomStatusLbl.Text = "รอผู้เล่นเข้าห้อง... (1/2 คน)"
	_roomStatusLbl.ZIndex = 17
	_roomStatusLbl.Parent = topBar
	makeCorner(_roomStatusLbl, 10)

	_countdownBadge = Instance.new("TextLabel")
	_countdownBadge.AnchorPoint = Vector2.new(1, 0.5)
	_countdownBadge.Position = UDim2.new(1, -118, 0.5, 0)
	_countdownBadge.Size = UDim2.fromOffset(68, 36)
	_countdownBadge.BackgroundColor3 = Color3.fromRGB(56, 48, 38)
	_countdownBadge.Font = Enum.Font.GothamBlack
	_countdownBadge.TextSize = 16
	_countdownBadge.TextColor3 = Color3.fromRGB(255, 232, 138)
	_countdownBadge.Text = "รอคน"
	_countdownBadge.ZIndex = 17
	_countdownBadge.Parent = topBar
	makeCorner(_countdownBadge, 10)

	local howToBtn = Instance.new("TextButton")
	howToBtn.Name = "HowToPlayButton"
	howToBtn.AnchorPoint = Vector2.new(1, 0.5)
	howToBtn.Position = UDim2.new(1, -12, 0.5, 0)
	howToBtn.Size = UDim2.fromOffset(96, 36)
	howToBtn.BackgroundColor3 = Color3.fromRGB(58, 50, 42)
	howToBtn.AutoButtonColor = true
	howToBtn.Font = Enum.Font.GothamBold
	howToBtn.TextSize = 13
	howToBtn.TextColor3 = Color3.fromRGB(255, 242, 208)
	howToBtn.Text = "? กติกา"
	howToBtn.ZIndex = 17
	howToBtn.Parent = topBar
	makeCorner(howToBtn, 10)
	makeStroke(howToBtn, Color3.fromRGB(220, 192, 138), 1.5, 0.35)

	-- 2. Left Panel: 6-Slot Player Roster
	local rosterCard = Instance.new("Frame")
	rosterCard.Name = "RosterCard"
	rosterCard.Position = UDim2.fromOffset(0, 64)
	rosterCard.Size = UDim2.fromOffset(264, 332)
	rosterCard.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	rosterCard.BackgroundTransparency = 0.14
	rosterCard.ZIndex = 16
	rosterCard.Parent = stage
	makeCorner(rosterCard, 14)
	makeStroke(rosterCard, Color3.fromRGB(236, 196, 118), 1.5, 0.35)

	_rosterHeaderLbl = Instance.new("TextLabel")
	_rosterHeaderLbl.Position = UDim2.fromOffset(14, 10)
	_rosterHeaderLbl.Size = UDim2.fromOffset(156, 22)
	_rosterHeaderLbl.BackgroundTransparency = 1
	_rosterHeaderLbl.Font = Enum.Font.GothamBlack
	_rosterHeaderLbl.TextSize = 14
	_rosterHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
	_rosterHeaderLbl.TextColor3 = Color3.fromRGB(255, 228, 152)
	_rosterHeaderLbl.Text = "ผู้เล่นในห้อง (1/6)"
	_rosterHeaderLbl.ZIndex = 17
	_rosterHeaderLbl.Parent = rosterCard

	_rosterReadyPill = Instance.new("TextLabel")
	_rosterReadyPill.AnchorPoint = Vector2.new(1, 0)
	_rosterReadyPill.Position = UDim2.new(1, -12, 0, 10)
	_rosterReadyPill.Size = UDim2.fromOffset(78, 22)
	_rosterReadyPill.BackgroundColor3 = Color3.fromRGB(44, 58, 46)
	_rosterReadyPill.Font = Enum.Font.GothamBold
	_rosterReadyPill.TextSize = 11
	_rosterReadyPill.TextColor3 = Color3.fromRGB(162, 248, 182)
	_rosterReadyPill.Text = "พร้อม 0/1"
	_rosterReadyPill.ZIndex = 17
	_rosterReadyPill.Parent = rosterCard
	makeCorner(_rosterReadyPill, 8)

	local slotsHolder = Instance.new("Frame")
	slotsHolder.Position = UDim2.fromOffset(10, 40)
	slotsHolder.Size = UDim2.new(1, -20, 1, -50)
	slotsHolder.BackgroundTransparency = 1
	slotsHolder.ZIndex = 17
	slotsHolder.Parent = rosterCard

	local slotsLayout = Instance.new("UIListLayout")
	slotsLayout.Padding = UDim.new(0, 5)
	slotsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	slotsLayout.Parent = slotsHolder

	local maxSlots = ArenaConfig.MaxPlayersPerMatch or 6
	for i = 1, maxSlots do
		local row = Instance.new("Frame")
		row.Name = "Slot_" .. i
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0, 43)
		row.BackgroundColor3 = Color3.fromRGB(40, 35, 30)
		row.BackgroundTransparency = 0.25
		row.ZIndex = 17
		row.Parent = slotsHolder
		makeCorner(row, 10)
		local rowStroke = makeStroke(row, Color3.fromRGB(120, 108, 92), 1, 0.55)

		local dotOuter = Instance.new("Frame")
		dotOuter.AnchorPoint = Vector2.new(0, 0.5)
		dotOuter.Position = UDim2.new(0, 10, 0.5, 0)
		dotOuter.Size = UDim2.fromOffset(22, 22)
		dotOuter.BackgroundColor3 = Color3.fromRGB(92, 86, 80)
		dotOuter.ZIndex = 18
		dotOuter.Parent = row
		makeCorner(dotOuter, 11)

		local dotInner = Instance.new("Frame")
		dotInner.AnchorPoint = Vector2.new(0.5, 0.5)
		dotInner.Position = UDim2.fromScale(0.5, 0.5)
		dotInner.Size = UDim2.fromOffset(9, 9)
		dotInner.BackgroundColor3 = Color3.fromRGB(168, 160, 150)
		dotInner.ZIndex = 19
		dotInner.Parent = dotOuter
		makeCorner(dotInner, 5)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(40, 4)
		nameLbl.Size = UDim2.fromOffset(124, 18)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 12
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextColor3 = Color3.fromRGB(168, 160, 150)
		nameLbl.Text = "รอผู้เล่น..."
		nameLbl.ZIndex = 18
		nameLbl.Parent = row

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(40, 22)
		subLbl.Size = UDim2.fromOffset(124, 16)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.GothamMedium
		subLbl.TextSize = 10
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd
		subLbl.TextColor3 = Color3.fromRGB(184, 176, 164)
		subLbl.Text = ""
		subLbl.ZIndex = 18
		subLbl.Parent = row

		local winsLbl = Instance.new("TextLabel")
		winsLbl.AnchorPoint = Vector2.new(1, 0)
		winsLbl.Position = UDim2.new(1, -8, 0, 3)
		winsLbl.Size = UDim2.fromOffset(68, 15)
		winsLbl.BackgroundTransparency = 1
		winsLbl.Font = Enum.Font.GothamBold
		winsLbl.TextSize = 10
		winsLbl.TextXAlignment = Enum.TextXAlignment.Right
		winsLbl.TextColor3 = Color3.fromRGB(255, 218, 108)
		winsLbl.Text = ""
		winsLbl.ZIndex = 18
		winsLbl.Parent = row

		local badgeLbl = Instance.new("TextLabel")
		badgeLbl.AnchorPoint = Vector2.new(1, 1)
		badgeLbl.Position = UDim2.new(1, -8, 1, -5)
		badgeLbl.Size = UDim2.fromOffset(68, 18)
		badgeLbl.BackgroundColor3 = Color3.fromRGB(56, 50, 44)
		badgeLbl.Font = Enum.Font.GothamBold
		badgeLbl.TextSize = 10
		badgeLbl.TextColor3 = Color3.fromRGB(190, 184, 174)
		badgeLbl.Text = "ว่าง"
		badgeLbl.ZIndex = 18
		badgeLbl.Parent = row
		makeCorner(badgeLbl, 6)

		_rosterSlots[i] = {
			frame = row,
			dotOuter = dotOuter,
			dotInner = dotInner,
			nameLbl = nameLbl,
			subLbl = subLbl,
			winsLbl = winsLbl,
			badgeLbl = badgeLbl,
			stroke = rowStroke,
		}
	end

	-- 3. Right Loadout & 3D Marble + Stud Skill Showcase Card
	local loadoutCard = Instance.new("Frame")
	loadoutCard.Name = "LoadoutCard"
	loadoutCard.Position = UDim2.fromOffset(276, 64)
	loadoutCard.Size = UDim2.fromOffset(500, 268)
	loadoutCard.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	loadoutCard.BackgroundTransparency = 0.14
	loadoutCard.ZIndex = 16
	loadoutCard.Parent = stage
	makeCorner(loadoutCard, 14)
	makeStroke(loadoutCard, Color3.fromRGB(236, 196, 118), 1.5, 0.35)

	-- Frameless 3D ViewportFrame on left side of LoadoutCard
	_showcaseVP = Instance.new("ViewportFrame")
	_showcaseVP.Name = "ShowcaseVP"
	_showcaseVP.Position = UDim2.fromOffset(10, 10)
	_showcaseVP.Size = UDim2.fromOffset(196, 180)
	_showcaseVP.BackgroundColor3 = Color3.fromRGB(18, 16, 15)
	_showcaseVP.BackgroundTransparency = 0.35
	_showcaseVP.BorderSizePixel = 0
	_showcaseVP.Ambient = Color3.fromRGB(178, 174, 176)
	_showcaseVP.LightColor = Color3.fromRGB(255, 248, 236)
	_showcaseVP.LightDirection = Vector3.new(-0.45, -0.78, 0.48)
	_showcaseVP.ZIndex = 17
	_showcaseVP.Parent = loadoutCard
	makeCorner(_showcaseVP, 12)
	makeStroke(_showcaseVP, Color3.fromRGB(154, 134, 102), 1, 0.55)

	local vpCam = Instance.new("Camera")
	vpCam.FieldOfView = 40
	vpCam.CFrame = CFrame.lookAt(Vector3.new(1.92, 1.48, -2.92), Vector3.new(0, -0.02, 0))
	vpCam.Parent = _showcaseVP
	_showcaseVP.CurrentCamera = vpCam

	-- Classic Roblox Stud Display Pedestal underneath the hovering marble + skill rig
	local pedestal = Instance.new("Part")
	pedestal.Name = "StudPedestal"
	pedestal.Size = Vector3.new(2.2, 0.24, 2.2)
	pedestal.CFrame = CFrame.new(0, -0.82, 0)
	pedestal.Color = Color3.fromRGB(112, 86, 62)
	pedestal.Material = Enum.Material.Plastic
	pedestal.TopSurface = Enum.SurfaceType.Studs
	pedestal.BottomSurface = Enum.SurfaceType.Inlet
	pedestal.Anchored = true
	pedestal.CanCollide = false
	pedestal.Parent = _showcaseVP

	local pedestalTrim = Instance.new("Part")
	pedestalTrim.Name = "StudPedestalTrim"
	pedestalTrim.Size = Vector3.new(2.5, 0.14, 2.5)
	pedestalTrim.CFrame = CFrame.new(0, -1.01, 0)
	pedestalTrim.Color = Color3.fromRGB(76, 58, 42)
	pedestalTrim.Material = Enum.Material.Plastic
	pedestalTrim.TopSurface = Enum.SurfaceType.Studs
	pedestalTrim.BottomSurface = Enum.SurfaceType.Inlet
	pedestalTrim.Anchored = true
	pedestalTrim.CanCollide = false
	pedestalTrim.Parent = _showcaseVP

	-- Skill Details on right side of LoadoutCard
	_styleTitleLbl = Instance.new("TextLabel")
	_styleTitleLbl.Position = UDim2.fromOffset(218, 12)
	_styleTitleLbl.Size = UDim2.fromOffset(268, 18)
	_styleTitleLbl.BackgroundTransparency = 1
	_styleTitleLbl.Font = Enum.Font.GothamBold
	_styleTitleLbl.TextSize = 12
	_styleTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	_styleTitleLbl.TextColor3 = Color3.fromRGB(224, 206, 168)
	_styleTitleLbl.Text = "ลายลูกแก้ว: เนตรแมวทับทิม"
	_styleTitleLbl.ZIndex = 17
	_styleTitleLbl.Parent = loadoutCard

	_skillNameLbl = Instance.new("TextLabel")
	_skillNameLbl.Position = UDim2.fromOffset(218, 31)
	_skillNameLbl.Size = UDim2.fromOffset(268, 26)
	_skillNameLbl.BackgroundTransparency = 1
	_skillNameLbl.Font = Enum.Font.GothamBlack
	_skillNameLbl.TextSize = 19
	_skillNameLbl.TextXAlignment = Enum.TextXAlignment.Left
	_skillNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	_skillNameLbl.TextColor3 = Color3.fromRGB(255, 118, 118)
	_skillNameLbl.Text = "คริมสันไดรฟ์ (Crimson Drive)"
	_skillNameLbl.ZIndex = 17
	_skillNameLbl.Parent = loadoutCard

	_triggerPill = Instance.new("TextLabel")
	_triggerPill.Position = UDim2.fromOffset(218, 63)
	_triggerPill.Size = UDim2.fromOffset(132, 24)
	_triggerPill.BackgroundColor3 = Color3.fromRGB(168, 56, 48)
	_triggerPill.Font = Enum.Font.GothamBold
	_triggerPill.TextSize = 11
	_triggerPill.TextColor3 = Color3.new(1, 1, 1)
	_triggerPill.Text = "🎯 เปิดก่อนดีด"
	_triggerPill.ZIndex = 17
	_triggerPill.Parent = loadoutCard
	makeCorner(_triggerPill, 8)

	_cdPill = Instance.new("TextLabel")
	_cdPill.Position = UDim2.fromOffset(356, 63)
	_cdPill.Size = UDim2.fromOffset(128, 24)
	_cdPill.BackgroundColor3 = Color3.fromRGB(52, 46, 40)
	_cdPill.Font = Enum.Font.GothamBold
	_cdPill.TextSize = 11
	_cdPill.TextColor3 = Color3.fromRGB(238, 226, 198)
	_cdPill.Text = "⏳ คูลดาวน์ 2 ตา"
	_cdPill.ZIndex = 17
	_cdPill.Parent = loadoutCard
	makeCorner(_cdPill, 8)

	_skillDescLbl = Instance.new("TextLabel")
	_skillDescLbl.Position = UDim2.fromOffset(218, 96)
	_skillDescLbl.Size = UDim2.fromOffset(268, 24)
	_skillDescLbl.BackgroundTransparency = 1
	_skillDescLbl.Font = Enum.Font.GothamBold
	_skillDescLbl.TextSize = 14
	_skillDescLbl.TextXAlignment = Enum.TextXAlignment.Left
	_skillDescLbl.TextColor3 = Color3.fromRGB(252, 246, 234)
	_skillDescLbl.Text = "ยิงเส้นตรงไม่ย้อย เร็ว+ชนแรง"
	_skillDescLbl.ZIndex = 17
	_skillDescLbl.Parent = loadoutCard

	_skillTipLbl = Instance.new("TextLabel")
	_skillTipLbl.Position = UDim2.fromOffset(218, 122)
	_skillTipLbl.Size = UDim2.fromOffset(268, 62)
	_skillTipLbl.BackgroundTransparency = 1
	_skillTipLbl.Font = Enum.Font.GothamMedium
	_skillTipLbl.TextSize = 12
	_skillTipLbl.TextXAlignment = Enum.TextXAlignment.Left
	_skillTipLbl.TextYAlignment = Enum.TextYAlignment.Top
	_skillTipLbl.TextWrapped = true
	_skillTipLbl.TextColor3 = Color3.fromRGB(198, 190, 176)
	_skillTipLbl.Text = ""
	_skillTipLbl.ZIndex = 17
	_skillTipLbl.Parent = loadoutCard

	-- 5 Marble Style Selector Strip at bottom of LoadoutCard
	local selectorRow = Instance.new("Frame")
	selectorRow.Position = UDim2.fromOffset(10, 198)
	selectorRow.Size = UDim2.new(1, -20, 0, 58)
	selectorRow.BackgroundTransparency = 1
	selectorRow.ZIndex = 17
	selectorRow.Parent = loadoutCard

	local selLayout = Instance.new("UIListLayout")
	selLayout.FillDirection = Enum.FillDirection.Horizontal
	selLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	selLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	selLayout.Padding = UDim.new(0, 7)
	selLayout.Parent = selectorRow

	for idx = 1, 5 do
		local st = ArenaConfig.MarbleStyles[idx]
		local sk = (ArenaConfig.MarbleSkills or {})[st.name]
		local meta = STYLE_LABELS[idx]

		local btn = Instance.new("TextButton")
		btn.Name = "StyleCard_" .. idx
		btn.LayoutOrder = idx
		btn.Size = UDim2.fromOffset(90, 54)
		btn.BackgroundColor3 = Color3.fromRGB(38, 33, 28)
		btn.AutoButtonColor = true
		btn.Text = ""
		btn.ZIndex = 18
		btn.Parent = selectorRow
		makeCorner(btn, 10)
		local stStroke = makeStroke(btn, Color3.fromRGB(110, 100, 88), 1, 0.45)

		local swatch = Instance.new("Frame")
		swatch.AnchorPoint = Vector2.new(0, 0.5)
		swatch.Position = UDim2.new(0, 8, 0.5, 0)
		swatch.Size = UDim2.fromOffset(22, 22)
		swatch.BackgroundColor3 = st.primary
		swatch.ZIndex = 19
		swatch.Parent = btn
		makeCorner(swatch, 11)

		local core = Instance.new("Frame")
		core.AnchorPoint = Vector2.new(0.5, 0.5)
		core.Position = UDim2.fromScale(0.5, 0.5)
		core.Size = UDim2.fromOffset(9, 9)
		core.BackgroundColor3 = st.secondary
		core.ZIndex = 20
		core.Parent = swatch
		makeCorner(core, 5)

		local nameL = Instance.new("TextLabel")
		nameL.Position = UDim2.fromOffset(35, 7)
		nameL.Size = UDim2.fromOffset(50, 18)
		nameL.BackgroundTransparency = 1
		nameL.Font = Enum.Font.GothamBlack
		nameL.TextSize = 12
		nameL.TextXAlignment = Enum.TextXAlignment.Left
		nameL.TextColor3 = Color3.fromRGB(244, 236, 220)
		nameL.Text = meta.short
		nameL.ZIndex = 19
		nameL.Parent = btn

		local tagL = Instance.new("TextLabel")
		tagL.Position = UDim2.fromOffset(35, 26)
		tagL.Size = UDim2.fromOffset(52, 18)
		tagL.BackgroundTransparency = 1
		tagL.Font = Enum.Font.GothamMedium
		tagL.TextSize = 9
		tagL.TextXAlignment = Enum.TextXAlignment.Left
		tagL.TextTruncate = Enum.TextTruncate.AtEnd
		tagL.TextColor3 = (sk and sk.color or Color3.new(1, 1, 1)):Lerp(Color3.new(1, 1, 1), 0.35)
		tagL.Text = sk and sk.shortTag or ""
		tagL.ZIndex = 19
		tagL.Parent = btn

		btn.Activated:Connect(function()
			playClick()
			refreshLoadoutCard(idx)
			ActivateSkill:FireServer("SelectStyle", idx)
		end)

		_styleButtons[idx] = {
			btn = btn,
			stroke = stStroke,
			nameLbl = nameL,
		}
	end

	-- 4. Bottom-Right Action Buttons (Ready + Practice vs Bots)
	local actionRow = Instance.new("Frame")
	actionRow.Name = "ActionRow"
	actionRow.Position = UDim2.fromOffset(276, 342)
	actionRow.Size = UDim2.fromOffset(500, 54)
	actionRow.BackgroundTransparency = 1
	actionRow.ZIndex = 16
	actionRow.Parent = stage

	_readyBtn = Instance.new("TextButton")
	_readyBtn.Name = "ReadyButton"
	_readyBtn.Position = UDim2.fromOffset(0, 0)
	_readyBtn.Size = UDim2.new(1, -206, 1, 0)
	_readyBtn.BackgroundColor3 = Color3.fromRGB(42, 158, 78)
	_readyBtn.AutoButtonColor = true
	_readyBtn.Font = Enum.Font.GothamBlack
	_readyBtn.TextSize = 17
	_readyBtn.TextColor3 = Color3.new(1, 1, 1)
	_readyBtn.Text = "พร้อมเล่น!"
	_readyBtn.ZIndex = 17
	_readyBtn.Parent = actionRow
	makeCorner(_readyBtn, 14)
	_readyStroke = makeStroke(_readyBtn, Color3.fromRGB(194, 255, 210), 2.5, 0.1)

	_practiceBtn = Instance.new("TextButton")
	_practiceBtn.Name = "PracticeBotButton"
	_practiceBtn.AnchorPoint = Vector2.new(1, 0)
	_practiceBtn.Position = UDim2.new(1, 0, 0, 0)
	_practiceBtn.Size = UDim2.fromOffset(196, 54)
	_practiceBtn.BackgroundColor3 = Color3.fromRGB(48, 98, 168)
	_practiceBtn.AutoButtonColor = true
	_practiceBtn.Font = Enum.Font.GothamBlack
	_practiceBtn.TextSize = 15
	_practiceBtn.TextColor3 = Color3.new(1, 1, 1)
	_practiceBtn.Text = "🤖 ซ้อมกับบอท"
	_practiceBtn.ZIndex = 17
	_practiceBtn.Parent = actionRow
	makeCorner(_practiceBtn, 14)
	makeStroke(_practiceBtn, Color3.fromRGB(186, 224, 255), 2, 0.2)

	_readyBtn.Activated:Connect(function()
		playClick()
		LobbyAction:FireServer("ToggleReady")
	end)

	_practiceBtn.Activated:Connect(function()
		playClick()
		LobbyAction:FireServer("StartPracticeBots")
	end)

	-- 5. How-To-Play Modal Overlay
	_howToModal = Instance.new("Frame")
	_howToModal.Name = "HowToPlayModal"
	_howToModal.AnchorPoint = Vector2.new(0.5, 0.5)
	_howToModal.Position = UDim2.fromScale(0.5, 0.5)
	_howToModal.Size = UDim2.fromOffset(536, 306)
	_howToModal.BackgroundColor3 = Color3.fromRGB(22, 19, 16)
	_howToModal.BackgroundTransparency = 0.04
	_howToModal.Visible = false
	_howToModal.ZIndex = 30
	_howToModal.Parent = stage
	makeCorner(_howToModal, 16)
	makeStroke(_howToModal, Color3.fromRGB(246, 206, 122), 2.5, 0.08)

	local modalTitle = Instance.new("TextLabel")
	modalTitle.Position = UDim2.fromOffset(20, 14)
	modalTitle.Size = UDim2.fromOffset(380, 26)
	modalTitle.BackgroundTransparency = 1
	modalTitle.Font = Enum.Font.GothamBlack
	modalTitle.TextSize = 19
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.TextColor3 = Color3.fromRGB(255, 228, 142)
	modalTitle.Text = "กติกาดีดลูกแก้ว & วิธีบังคับ"
	modalTitle.ZIndex = 31
	modalTitle.Parent = _howToModal

	local closeModalBtn = Instance.new("TextButton")
	closeModalBtn.Name = "CloseHowToButton"
	closeModalBtn.AnchorPoint = Vector2.new(1, 0)
	closeModalBtn.Position = UDim2.new(1, -14, 0, 12)
	closeModalBtn.Size = UDim2.fromOffset(96, 30)
	closeModalBtn.BackgroundColor3 = Color3.fromRGB(196, 72, 48)
	closeModalBtn.Font = Enum.Font.GothamBold
	closeModalBtn.TextSize = 13
	closeModalBtn.TextColor3 = Color3.new(1, 1, 1)
	closeModalBtn.Text = "✕ ปิด"
	closeModalBtn.ZIndex = 31
	closeModalBtn.Parent = _howToModal
	makeCorner(closeModalBtn, 8)

	local rulesText = Instance.new("TextLabel")
	rulesText.Position = UDim2.fromOffset(20, 50)
	rulesText.Size = UDim2.new(1, -40, 0, 164)
	rulesText.BackgroundTransparency = 1
	rulesText.Font = Enum.Font.GothamMedium
	rulesText.TextSize = 13
	rulesText.LineHeight = 1.25
	rulesText.TextXAlignment = Enum.TextXAlignment.Left
	rulesText.TextYAlignment = Enum.TextYAlignment.Top
	rulesText.TextWrapped = true
	rulesText.TextColor3 = Color3.fromRGB(242, 236, 224)
	rulesText.Text = table.concat({
		"1. โยนชิงลำดับ: เริ่มรอบทุกคนโยนเข้าหลุมกลาง ใครลงหลุมก่อน = เริ่มดีดคนแรก + เป็น 'อี'!",
		"2. กติกาไล่ล่า (เป็นอี): อีต้องดีดชนลูกคนอื่นเพื่อลดหัวใจ ถ้ายิงพลาดหรือหมดเวลาจะ 'หลุดจากอี' ต้องกลับไปลงหลุมใหม่ถึงจะไล่ยิงต่อได้",
		"3. หัวใจ 3 ดวง: คนที่ไม่ใช่อีมี 3 หัวใจ (♥♥♥) โดนอีชนครบ 3 ครั้งลูกแก้วจะแตก! เหลือรอดเป็นคนสุดท้ายชนะ",
		"4. สกิล & จิตวิทยา: ลูกแก้วแต่ละลายมีสกิลเฉพาะตัว (คูลดาวน์ 2 ตา) ใช้ 'ยิงหลอก [F]' หลอกให้ศัตรูกด 'ปัดป้อง [E]' ฟรีได้!",
	}, "\n\n")
	rulesText.ZIndex = 31
	rulesText.Parent = _howToModal

	_howToControlsLbl = Instance.new("TextLabel")
	_howToControlsLbl.AnchorPoint = Vector2.new(0.5, 1)
	_howToControlsLbl.Position = UDim2.new(0.5, 0, 1, -14)
	_howToControlsLbl.Size = UDim2.new(1, -32, 0, 54)
	_howToControlsLbl.BackgroundColor3 = Color3.fromRGB(38, 33, 28)
	_howToControlsLbl.Font = Enum.Font.GothamBold
	_howToControlsLbl.TextSize = 12
	_howToControlsLbl.TextColor3 = Color3.fromRGB(168, 238, 255)
	_howToControlsLbl.TextWrapped = true
	_howToControlsLbl.ZIndex = 31
	_howToControlsLbl.Parent = _howToModal
	makeCorner(_howToControlsLbl, 10)

	howToBtn.Activated:Connect(function()
		playClick()
		_howToOpen = not _howToOpen
		_howToModal.Visible = _howToOpen
	end)

	closeModalBtn.Activated:Connect(function()
		playClick()
		_howToOpen = false
		_howToModal.Visible = false
	end)

	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		refreshHowToControlsText()
		refreshActionButtons()
	end)

	refreshHowToControlsText()
	refreshLoadoutCard(1)
	refreshActionButtons()
end

function LobbyController.IsVisible(): boolean
	return _visible
end

function LobbyController.ToggleReadyShortcut()
	if not _visible then return end
	playClick()
	LobbyAction:FireServer("ToggleReady")
end

function LobbyController.ApplyState(state: any, myKey: string)
	if not _initialized then return end
	_myKey = myKey
	local show = (state.phase == "Lobby")
	_visible = show
	_rootGui.Visible = show
	if not show then
		_howToOpen = false
		_howToModal.Visible = false
		return
	end

	_mapBadgeLbl.Text = string.format("สนามฉากหลัง: %s", state.mapName or "ลานดินวัดไทย")
	_roomStatusLbl.Text = state.message or "รอผู้เล่นเข้าห้อง..."

	local lobbyPlayers = state.lobbyPlayers or {}
	local maxP = state.maxPlayers or (ArenaConfig.MaxPlayersPerMatch or 6)
	local minP = state.minPlayers or (ArenaConfig.MinPlayersToStart or 2)
	local totalCount = #lobbyPlayers
	local readyCount = 0
	for _, lp in lobbyPlayers do
		if lp.ready then
			readyCount += 1
		end
	end

	if totalCount >= minP and (state.timeLeft or 0) > 0 then
		_countdownBadge.Text = string.format("เริ่ม %ds", math.ceil(state.timeLeft))
		_countdownBadge.BackgroundColor3 = Color3.fromRGB(44, 134, 68)
		_countdownBadge.TextColor3 = Color3.new(1, 1, 1)
	else
		_countdownBadge.Text = string.format("%d/%d คน", totalCount, minP)
		_countdownBadge.BackgroundColor3 = Color3.fromRGB(56, 48, 38)
		_countdownBadge.TextColor3 = Color3.fromRGB(255, 232, 138)
	end

	_rosterHeaderLbl.Text = string.format("ผู้เล่นในห้อง (%d/%d)", totalCount, maxP)
	_rosterReadyPill.Text = string.format("พร้อม %d/%d", readyCount, math.max(1, totalCount))

	local myPreferredIdx = (state.preferredStyles and state.preferredStyles[myKey]) or nil
	_amReady = (state.lobbyReadyByKey and state.lobbyReadyByKey[myKey] == true) or false
	_canPracticeBots = (state.canPracticeBots == true)

	for i, slot in _rosterSlots do
		local lp = lobbyPlayers[i]
		if lp then
			local st = ArenaConfig.MarbleStyles[lp.styleIdx or 1] or ArenaConfig.MarbleStyles[1]
			local isMe = (lp.key == myKey)
			if isMe and not myPreferredIdx then
				myPreferredIdx = lp.styleIdx
			end
			slot.frame.BackgroundTransparency = 0.12
			slot.frame.BackgroundColor3 = isMe and Color3.fromRGB(56, 46, 32) or Color3.fromRGB(40, 35, 30)
			slot.stroke.Color = isMe and Color3.fromRGB(255, 214, 102) or Color3.fromRGB(120, 108, 92)
			slot.stroke.Transparency = isMe and 0.1 or 0.5

			slot.dotOuter.BackgroundColor3 = st.primary
			slot.dotInner.BackgroundColor3 = st.secondary
			slot.nameLbl.Text = isMe and (lp.name .. " (คุณ)") or lp.name
			slot.nameLbl.TextColor3 = isMe and Color3.fromRGB(255, 236, 154) or Color3.fromRGB(248, 244, 236)
			slot.subLbl.Text = "⚡ " .. tostring(lp.skillThName or "คริมสันไดรฟ์")
			slot.winsLbl.Text = (lp.wins and lp.wins > 0) and string.format("🏆 %d ชนะ", lp.wins) or ""

			if not lp.loaded then
				slot.badgeLbl.Text = "กำลังโหลด"
				slot.badgeLbl.BackgroundColor3 = Color3.fromRGB(98, 76, 34)
				slot.badgeLbl.TextColor3 = Color3.fromRGB(255, 228, 154)
			elseif lp.ready then
				slot.badgeLbl.Text = "✓ พร้อม"
				slot.badgeLbl.BackgroundColor3 = Color3.fromRGB(40, 142, 70)
				slot.badgeLbl.TextColor3 = Color3.new(1, 1, 1)
			else
				slot.badgeLbl.Text = "เลือกของ..."
				slot.badgeLbl.BackgroundColor3 = Color3.fromRGB(62, 56, 50)
				slot.badgeLbl.TextColor3 = Color3.fromRGB(214, 206, 194)
			end
		else
			slot.frame.BackgroundTransparency = 0.45
			slot.frame.BackgroundColor3 = Color3.fromRGB(34, 30, 26)
			slot.stroke.Color = Color3.fromRGB(96, 88, 78)
			slot.stroke.Transparency = 0.68
			slot.dotOuter.BackgroundColor3 = Color3.fromRGB(76, 70, 64)
			slot.dotInner.BackgroundColor3 = Color3.fromRGB(124, 116, 108)
			slot.nameLbl.Text = "รอผู้เล่น..."
			slot.nameLbl.TextColor3 = Color3.fromRGB(152, 144, 134)
			slot.subLbl.Text = ""
			slot.winsLbl.Text = ""
			slot.badgeLbl.Text = "ว่าง"
			slot.badgeLbl.BackgroundColor3 = Color3.fromRGB(48, 44, 40)
			slot.badgeLbl.TextColor3 = Color3.fromRGB(150, 144, 136)
		end
	end

	if myPreferredIdx and myPreferredIdx ~= _selectedStyleIdx then
		refreshLoadoutCard(myPreferredIdx)
	end
	refreshActionButtons()
end

function LobbyController.Step(_dt: number, nowClock: number)
	if not _initialized or not _visible then return end

	local bobY = 0.08 + math.sin(nowClock * 2.2) * 0.05
	local marbleRoot = CFrame.new(0, bobY, 0) * CFrame.Angles(math.rad(14), nowClock * 0.85, math.rad(8))
	for _, entry in _previewMarbleParts do
		if entry.part.Parent then
			entry.part.CFrame = marbleRoot * entry.localCF
		end
	end

	if _previewSkillRig then
		local skillRoot = CFrame.new(0, bobY, 0) * CFrame.Angles(0, nowClock * 0.55, 0)
		SkillModels.SetPivot(_previewSkillRig, skillRoot, nowClock, 1)
	end
end

function LobbyController.GetCameraCFrame(nowClock: number, holeCenter: Vector3?): CFrame
	local hc = holeCenter or Vector3.zero
	local focus = Vector3.new(hc.X * 0.35, 1.0, hc.Z * 0.35)
	local angle = nowClock * 0.11
	local radius = 29.5
	local height = 18.5 + math.sin(nowClock * 0.42) * 1.4
	local camPos = Vector3.new(
		focus.X + math.cos(angle) * radius,
		height,
		focus.Z + math.sin(angle) * radius
	)
	return CFrame.lookAt(camPos, focus)
end

return LobbyController
