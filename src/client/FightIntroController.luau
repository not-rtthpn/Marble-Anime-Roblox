local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local FightIntroController = {}

local localPlayer = Players.LocalPlayer
local avatarCache: { [number]: Model } = {}
local active = false
local activeRound = -1
local elapsed = 0
local duration = 3.8
local isFirstRound = true
local gongPlayed = false
local gongPlayer: AudioPlayer? = nil
local stageCF = CFrame.new(0, 0, 2)
local rigFolder: Folder? = nil
local fighterEntries = {}
local introGui: ScreenGui? = nil
local uiRefs = {}
local rng = Random.new()

local BASE_FOV = 70
local INTRO_FOV = 42

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function ensureGui()
	if introGui and introGui.Parent then return end
	local pg = localPlayer:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild("FightIntroHUD")
	if old then old:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "FightIntroHUD"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = pg

	-- Cinema Letterbox Bars
	local topBar = Instance.new("Frame")
	topBar.Name = "LetterboxTop"
	topBar.Position = UDim2.new(0, 0, 0, 0)
	topBar.Size = UDim2.new(1, 0, 0, 0)
	topBar.BackgroundColor3 = Color3.new(0, 0, 0)
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 1
	topBar.Parent = gui

	local botBar = Instance.new("Frame")
	botBar.Name = "LetterboxBottom"
	botBar.AnchorPoint = Vector2.new(0, 1)
	botBar.Position = UDim2.new(0, 0, 1, 0)
	botBar.Size = UDim2.new(1, 0, 0, 0)
	botBar.BackgroundColor3 = Color3.new(0, 0, 0)
	botBar.BorderSizePixel = 0
	botBar.ZIndex = 1
	botBar.Parent = gui

	-- Classic Mortal Kombat style Top Arcade Header (cleared below Roblox CoreGui top bar)
	local header = Instance.new("Frame")
	header.Name = "ArcadeHeader"
	header.AnchorPoint = Vector2.new(0.5, 0)
	header.Position = UDim2.new(0.5, 0, 0, 62)
	header.Size = UDim2.new(0.92, 0, 0, 74)
	header.BackgroundTransparency = 1
	header.ZIndex = 4
	header.Parent = gui

	local function buildFighterPanel(sideName: string, isLeft: boolean)
		local panel = Instance.new("Frame")
		panel.Name = sideName
		panel.AnchorPoint = Vector2.new(isLeft and 0 or 1, 0)
		panel.Position = UDim2.new(isLeft and 0 or 1, 0, 0, 0)
		panel.Size = UDim2.new(0.43, 0, 1, 0)
		panel.BackgroundTransparency = 1
		panel.ZIndex = 4
		panel.Parent = header

		local winsLbl = Instance.new("TextLabel")
		winsLbl.Name = "WinsLabel"
		winsLbl.Position = UDim2.new(0, 0, 0, 0)
		winsLbl.Size = UDim2.new(1, 0, 0, 22)
		winsLbl.BackgroundTransparency = 1
		winsLbl.Font = Enum.Font.GothamBlack
		winsLbl.TextSize = 18
		winsLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		winsLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
		winsLbl.TextStrokeTransparency = 0.15
		winsLbl.TextXAlignment = isLeft and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right
		winsLbl.Text = "WINS: 00"
		winsLbl.ZIndex = 5
		winsLbl.Parent = panel

		local barBg = Instance.new("Frame")
		barBg.Name = "EnergyBarBg"
		barBg.Position = UDim2.new(0, 0, 0, 26)
		barBg.Size = UDim2.new(1, 0, 0, 24)
		barBg.BackgroundColor3 = Color3.fromRGB(48, 8, 12)
		barBg.BorderSizePixel = 0
		barBg.ZIndex = 4
		barBg.Parent = panel
		makeCorner(barBg, 4)
		makeStroke(barBg, Color3.fromRGB(240, 200, 88), 2, 0.05)

		local barFill = Instance.new("Frame")
		barFill.Name = "EnergyFill"
		barFill.Size = UDim2.new(1, 0, 1, 0)
		barFill.BackgroundColor3 = isLeft and Color3.fromRGB(28, 118, 255) or Color3.fromRGB(235, 52, 52)
		barFill.BorderSizePixel = 0
		barFill.ZIndex = 5
		barFill.Parent = barBg
		makeCorner(barFill, 3)

		local barGrad = Instance.new("UIGradient")
		barGrad.Rotation = 90
		barGrad.Color = isLeft
			and ColorSequence.new(Color3.fromRGB(108, 198, 255), Color3.fromRGB(18, 72, 215))
			or ColorSequence.new(Color3.fromRGB(255, 132, 92), Color3.fromRGB(195, 22, 32))
		barGrad.Parent = barFill

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Name = "NameLabel"
		nameLbl.Position = UDim2.new(0, 10, 0, 0)
		nameLbl.Size = UDim2.new(1, -20, 1, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBlack
		nameLbl.TextSize = 14
		nameLbl.TextColor3 = Color3.fromRGB(255, 245, 205)
		nameLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
		nameLbl.TextStrokeTransparency = 0.2
		nameLbl.TextXAlignment = isLeft and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Text = isLeft and "PLAYER" or "OPPONENTS"
		nameLbl.ZIndex = 6
		nameLbl.Parent = barBg

		local accentLine = Instance.new("Frame")
		accentLine.Name = "AccentLine"
		accentLine.Size = UDim2.new(0.82, 0, 0, 5)
		accentLine.AnchorPoint = Vector2.new(isLeft and 0 or 1, 0)
		accentLine.Position = UDim2.new(isLeft and 0 or 1, 0, 0, 53)
		accentLine.BackgroundColor3 = Color3.fromRGB(56, 225, 92)
		accentLine.BorderSizePixel = 0
		accentLine.ZIndex = 5
		accentLine.Parent = panel
		makeCorner(accentLine, 3)

		return { panel = panel, wins = winsLbl, name = nameLbl, fill = barFill }
	end

	local leftUI = buildFighterPanel("LeftFighter", true)
	local rightUI = buildFighterPanel("RightFighter", false)

	local vsBadge = Instance.new("TextLabel")
	vsBadge.Name = "VSBadge"
	vsBadge.AnchorPoint = Vector2.new(0.5, 0)
	vsBadge.Position = UDim2.new(0.5, 0, 0, 16)
	vsBadge.Size = UDim2.new(0, 86, 0, 44)
	vsBadge.BackgroundTransparency = 1
	vsBadge.Font = Enum.Font.GothamBlack
	vsBadge.TextSize = 34
	vsBadge.TextColor3 = Color3.fromRGB(255, 214, 72)
	vsBadge.TextStrokeColor3 = Color3.fromRGB(115, 22, 12)
	vsBadge.TextStrokeTransparency = 0.05
	vsBadge.Text = "VS"
	vsBadge.ZIndex = 6
	vsBadge.Parent = header

	-- Map Name Pill bottom-center inside lower letterbox
	local mapLbl = Instance.new("TextLabel")
	mapLbl.Name = "MapNameLabel"
	mapLbl.AnchorPoint = Vector2.new(0.5, 1)
	mapLbl.Position = UDim2.new(0.5, 0, 1, -10)
	mapLbl.Size = UDim2.new(0, 320, 0, 26)
	mapLbl.BackgroundTransparency = 1
	mapLbl.Font = Enum.Font.GothamBold
	mapLbl.TextSize = 15
	mapLbl.TextColor3 = Color3.fromRGB(240, 215, 148)
	mapLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	mapLbl.TextStrokeTransparency = 0.4
	mapLbl.Text = "ลานดินวัดไทย"
	mapLbl.ZIndex = 5
	mapLbl.Parent = gui

	-- Center ROUND X / FIGHT! Callout
	local callout = Instance.new("TextLabel")
	callout.Name = "FightCallout"
	callout.AnchorPoint = Vector2.new(0.5, 0.5)
	callout.Position = UDim2.new(0.5, 0, 0.43, 0)
	callout.Size = UDim2.new(0.85, 0, 0, 110)
	callout.BackgroundTransparency = 1
	callout.Font = Enum.Font.GothamBlack
	callout.TextSize = 72
	callout.TextColor3 = Color3.fromRGB(255, 224, 68)
	callout.TextStrokeColor3 = Color3.fromRGB(155, 20, 14)
	callout.TextStrokeTransparency = 0
	callout.Text = "ROUND 1"
	callout.Visible = false
	callout.ZIndex = 8
	callout.Parent = gui

	local calloutGrad = Instance.new("UIGradient")
	calloutGrad.Rotation = 90
	calloutGrad.Color = ColorSequence.new(Color3.fromRGB(255, 248, 150), Color3.fromRGB(255, 112, 24))
	calloutGrad.Parent = callout

	local calloutScale = Instance.new("UIScale")
	calloutScale.Scale = 1
	calloutScale.Parent = callout

	introGui = gui
	uiRefs = {
		topBar = topBar,
		botBar = botBar,
		header = header,
		left = leftUI,
		right = rightUI,
		vs = vsBadge,
		mapLbl = mapLbl,
		callout = callout,
		calloutScale = calloutScale,
	}
end

local function makeLimb(parent: Instance, name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Studs
	p.BottomSurface = Enum.SurfaceType.Inlet
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.Parent = parent
	return p
end

-- Instant Classic Stud blocky fighter rig (used for bots and as instant placeholder before real avatar loads)
local function buildBlockyRig(name: string, accentColor: Color3): Model
	local model = Instance.new("Model")
	model.Name = name

	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = Vector3.new(2, 2, 1)
	hrp.Transparency = 1
	hrp.Anchored = true
	hrp.CanCollide = false
	hrp.CanQuery = false
	hrp.CanTouch = false
	hrp.Parent = model

	local skin = Color3.fromRGB(240, 206, 168)
	local pants = Color3.fromRGB(40, 44, 54)
	local torso = makeLimb(model, "Torso", Vector3.new(2, 2, 1), accentColor)
	local head = makeLimb(model, "Head", Vector3.new(1.25, 1.25, 1.25), skin)
	local lArm = makeLimb(model, "LeftArm", Vector3.new(1, 2, 1), skin)
	local rArm = makeLimb(model, "RightArm", Vector3.new(1, 2, 1), skin)
	local lLeg = makeLimb(model, "LeftLeg", Vector3.new(1, 2, 1), pants)
	local rLeg = makeLimb(model, "RightLeg", Vector3.new(1, 2, 1), pants)

	-- Simple headband matching marble color
	local band = makeLimb(model, "Headband", Vector3.new(1.32, 0.24, 1.32), accentColor)

	-- Simple eyes on -Z face
	local lEye = makeLimb(model, "EyeL", Vector3.new(0.18, 0.22, 0.08), Color3.fromRGB(20, 20, 24))
	local rEye = makeLimb(model, "EyeR", Vector3.new(0.18, 0.22, 0.08), Color3.fromRGB(20, 20, 24))
	lEye.TopSurface = Enum.SurfaceType.Smooth
	rEye.TopSurface = Enum.SurfaceType.Smooth

	torso.CFrame = hrp.CFrame
	head.CFrame = hrp.CFrame * CFrame.new(0, 1.65, 0)
	band.CFrame = hrp.CFrame * CFrame.new(0, 1.98, 0)
	lEye.CFrame = hrp.CFrame * CFrame.new(-0.24, 1.68, -0.64)
	rEye.CFrame = hrp.CFrame * CFrame.new(0.24, 1.68, -0.64)

	-- Slight fighting guard pose (tighter, natural angle)
	lArm.CFrame = hrp.CFrame * CFrame.new(-1.38, 0.12, -0.22) * CFrame.Angles(math.rad(22), math.rad(8), math.rad(-8))
	rArm.CFrame = hrp.CFrame * CFrame.new(1.38, 0.06, -0.30) * CFrame.Angles(math.rad(32), math.rad(-8), math.rad(8))
	lLeg.CFrame = hrp.CFrame * CFrame.new(-0.55, -2.0, 0.22) * CFrame.Angles(math.rad(-10), 0, 0)
	rLeg.CFrame = hrp.CFrame * CFrame.new(0.55, -2.0, -0.22) * CFrame.Angles(math.rad(10), 0, 0)

	model.PrimaryPart = hrp
	return model
end

local function prepareRealAvatar(model: Model, targetBaseCF: CFrame)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		model.PrimaryPart = hrp
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = (d == hrp)
			d.Massless = (d ~= hrp)
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end

	-- Apply subtle combat guard via Motor6D C0 offsets if present (R15 or R6)
	local function rotateJoint(name: string, ang: CFrame)
		local j = model:FindFirstChild(name, true)
		if j and j:IsA("Motor6D") then
			j.C0 = j.C0 * ang
		end
	end
	if hum and hum.RigType == Enum.HumanoidRigType.R15 then
		rotateJoint("RightShoulder", CFrame.Angles(math.rad(48), 0, math.rad(14)))
		rotateJoint("LeftShoulder", CFrame.Angles(math.rad(36), 0, math.rad(-12)))
		rotateJoint("RightElbow", CFrame.Angles(math.rad(32), 0, 0))
		rotateJoint("LeftElbow", CFrame.Angles(math.rad(28), 0, 0))
	else
		rotateJoint("Right Shoulder", CFrame.Angles(0, 0, math.rad(42)))
		rotateJoint("Left Shoulder", CFrame.Angles(0, 0, math.rad(-32)))
	end

	-- Place bottom of bounding box cleanly on floor Y of targetBaseCF
	model:PivotTo(targetBaseCF)
	local bboxCF, bboxSize = model:GetBoundingBox()
	local footY = bboxCF.Position.Y - bboxSize.Y * 0.5
	local dy = targetBaseCF.Position.Y - footY
	model:PivotTo(targetBaseCF + Vector3.new(0, dy, 0))
end

local function makePreviewOrb(parent: Instance, pos: Vector3, color: Color3): Part
	local orb = Instance.new("Part")
	orb.Name = "PreviewMarble"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(1.05, 1.05, 1.05)
	orb.Material = Enum.Material.Glass
	orb.Color = color
	orb.Transparency = 0.2
	orb.Reflectance = 0.35
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.Position = pos
	orb.Parent = parent
	return orb
end

local function buildStaggeredRightSlots(count: number): { Vector3 }
	if count <= 1 then
		return { Vector3.new(4.8, 0, 0) }
	elseif count == 2 then
		return {
			Vector3.new(4.5, 0, 0.9),
			Vector3.new(7.4, 0, -2.0),
		}
	elseif count == 3 then
		return {
			Vector3.new(4.4, 0, 1.1),
			Vector3.new(7.1, 0, -1.5),
			Vector3.new(9.6, 0, -4.1),
		}
	else
		return {
			Vector3.new(3.8, 0, 1.4),
			Vector3.new(6.0, 0, -0.5),
			Vector3.new(8.2, 0, -2.5),
			Vector3.new(10.3, 0, -4.5),
		}
	end
end

local function clearRigs()
	if rigFolder then
		rigFolder:Destroy()
		rigFolder = nil
	end
	table.clear(fighterEntries)
end

local function spawnFighterAt(entry, localOffset: Vector3, faceLeft: boolean, idx: number)
	if not rigFolder then return end
	local worldPos = (stageCF * CFrame.new(localOffset)).Position
	local lookTarget = (stageCF * CFrame.new(faceLeft and -4.8 or 4.8, 0, 0)).Position
	local flatTarget = Vector3.new(lookTarget.X, worldPos.Y, lookTarget.Z)
	local baseCF = CFrame.lookAt(worldPos, flatTarget)

	local col = Color3.new(entry.color[1], entry.color[2], entry.color[3])
	local placeholder = buildBlockyRig("Fighter_" .. entry.key, col)
	local footLift = 3.0
	local placedCF = baseCF + Vector3.new(0, footLift, 0)
	placeholder:PivotTo(placedCF)
	placeholder.Parent = rigFolder

	local orbOffset = faceLeft and Vector3.new(-1.3, 0.55, 1.05) or Vector3.new(1.3, 0.55, 1.05)
	local orb = makePreviewOrb(rigFolder, worldPos + orbOffset, col)

	local fighterRec = {
		model = placeholder,
		basePivot = placedCF,
		orb = orb,
		orbBasePos = orb.Position,
		phase = idx * 1.15,
	}
	table.insert(fighterEntries, fighterRec)

	-- Upgrade placeholder seamlessly to real player avatar if human userId > 0
	if entry.userId and entry.userId > 0 then
		local myRound = activeRound
		local myFolder = rigFolder
		task.spawn(function()
			local cached = avatarCache[entry.userId]
			if not cached then
				local ok, created = pcall(function()
					return Players:CreateHumanoidModelFromUserIdAsync(entry.userId)
				end)
				if ok and created then
					avatarCache[entry.userId] = created
					cached = created
				end
			end
			if not cached then return end
			if not active or activeRound ~= myRound or rigFolder ~= myFolder then return end

			local clone = cached:Clone()
			clone.Name = "Avatar_" .. entry.key
			prepareRealAvatar(clone, baseCF)
			local newPivot = clone:GetPivot()
			clone.Parent = myFolder

			if placeholder and placeholder.Parent then
				placeholder:Destroy()
			end
			fighterRec.model = clone
			fighterRec.basePivot = newPivot
		end)
	end
end

function FightIntroController.Start(state, gongAudioPlayer: AudioPlayer?)
	if active and activeRound == state.round then return end
	FightIntroController.Stop()

	ensureGui()
	active = true
	activeRound = state.round
	elapsed = 0
	isFirstRound = (state.round == 1)
	duration = state.introDuration or (isFirstRound and 3.8 or 1.6)
	gongPlayed = false
	gongPlayer = gongAudioPlayer

	local map = Workspace:FindFirstChild("Map_ThaiMarble_MVP")
	local refPart = map and map:FindFirstChild("Intro_Stage")
	if refPart and refPart:IsA("BasePart") then
		stageCF = refPart.CFrame
	else
		stageCF = CFrame.new(0, 0, 2)
	end

	-- Pick left fighter (self, or #1 if spectating) and line up ALL others on the right
	local board = state.scoreboard or {}
	local myKey = tostring(localPlayer.UserId)
	local leftEntry = nil
	local rightEntries = {}

	for _, e in board do
		if e.key == myKey then
			leftEntry = e
		end
	end
	if not leftEntry and #board > 0 then
		leftEntry = board[1]
	end
	for _, e in board do
		if e ~= leftEntry then
			table.insert(rightEntries, e)
		end
	end

	-- Update Arcade UI text
	local leftWins = leftEntry and (leftEntry.wins or 0) or 0
	local rightTop = rightEntries[1]
	local rightWins = rightTop and (rightTop.wins or 0) or 0
	uiRefs.left.wins.Text = string.format("WINS: %02d", leftWins)
	uiRefs.left.name.Text = leftEntry and string.upper(leftEntry.name) or "PLAYER"
	uiRefs.right.wins.Text = string.format("WINS: %02d", rightWins)
	if #rightEntries > 1 then
		uiRefs.right.name.Text = string.upper(rightTop.name) .. string.format(" (+%d)", #rightEntries - 1)
	elseif rightTop then
		uiRefs.right.name.Text = string.upper(rightTop.name)
	else
		uiRefs.right.name.Text = "OPPONENT"
	end
	uiRefs.mapLbl.Text = state.mapName or "ลานดินวัดไทย"
	uiRefs.callout.Visible = false
	uiRefs.topBar.Size = UDim2.new(1, 0, 0, 0)
	uiRefs.botBar.Size = UDim2.new(1, 0, 0, 0)

	if introGui then
		introGui.Enabled = true
	end

	rigFolder = Instance.new("Folder")
	rigFolder.Name = "ClientFightIntroRigs"
	rigFolder.Parent = Workspace

	if leftEntry then
		spawnFighterAt(leftEntry, Vector3.new(-4.8, 0, 0), false, 0)
	end
	local rightSlots = buildStaggeredRightSlots(#rightEntries)
	for i, opp in rightEntries do
		local slotPos = rightSlots[i] or Vector3.new(4.8 + (i - 1) * 2.2, 0, -(i - 1) * 1.8)
		spawnFighterAt(opp, slotPos, true, i)
	end
end

function FightIntroController.Stop()
	active = false
	clearRigs()
	if introGui then
		introGui.Enabled = false
	end
	local cam = Workspace.CurrentCamera
	if cam then
		cam.FieldOfView = BASE_FOV
	end
end

function FightIntroController.IsActive(): boolean
	return active
end

function FightIntroController.Update(dt: number): (CFrame?, number?)
	if not active then return nil, nil end
	elapsed += dt

	local t = math.clamp(elapsed / math.max(duration, 0.1), 0, 1)
	local barHeight = 50
	if t < 0.14 then
		local k = t / 0.14
		uiRefs.topBar.Size = UDim2.new(1, 0, 0, barHeight * k)
		uiRefs.botBar.Size = UDim2.new(1, 0, 0, barHeight * k)
	elseif t > 0.86 then
		local k = 1 - (t - 0.86) / 0.14
		uiRefs.topBar.Size = UDim2.new(1, 0, 0, barHeight * k)
		uiRefs.botBar.Size = UDim2.new(1, 0, 0, barHeight * k)
	else
		uiRefs.topBar.Size = UDim2.new(1, 0, 0, barHeight)
		uiRefs.botBar.Size = UDim2.new(1, 0, 0, barHeight)
	end

	-- Callout timings (ROUND X -> FIGHT!)
	local roundStartT = isFirstRound and 0.45 or 0.12
	local fightStartT = isFirstRound and 0.64 or 0.46
	local fightEndT = isFirstRound and 0.88 or 0.88
	local shake = Vector3.zero

	if t >= roundStartT and t < fightStartT then
		local sub = (t - roundStartT) / math.max(fightStartT - roundStartT, 0.01)
		uiRefs.callout.Visible = true
		uiRefs.callout.Text = "ROUND " .. tostring(activeRound)
		uiRefs.callout.TextColor3 = Color3.fromRGB(255, 244, 180)
		uiRefs.calloutScale.Scale = 1.0 + math.max(0, 1 - sub * 3.5) * 0.45
	elseif t >= fightStartT and t < fightEndT then
		local sub = (t - fightStartT) / math.max(fightEndT - fightStartT, 0.01)
		uiRefs.callout.Visible = true
		uiRefs.callout.Text = "FIGHT!"
		uiRefs.callout.TextColor3 = Color3.fromRGB(255, 212, 52)
		uiRefs.calloutScale.Scale = 1.05 + math.max(0, 1 - sub * 4.0) * 0.55
		if not gongPlayed then
			gongPlayed = true
			if gongPlayer then
				pcall(function()
					gongPlayer.TimePosition = 0
					gongPlayer:Play()
				end)
			end
		end
		if sub < 0.28 then
			local amp = (1 - sub / 0.28) * 0.32
			shake = Vector3.new(rng:NextNumber(-amp, amp), rng:NextNumber(-amp, amp), 0)
		end
	else
		uiRefs.callout.Visible = false
	end

	-- Subtle breathing bob & floating marble orbs
	for _, f in fighterEntries do
		local bob = math.sin(elapsed * 3.2 + f.phase) * 0.08
		if f.model and f.model.Parent then
			f.model:PivotTo(f.basePivot + Vector3.new(0, bob, 0))
		end
		if f.orb and f.orb.Parent then
			f.orb.Position = f.orbBasePos + Vector3.new(0, math.sin(elapsed * 4.0 + f.phase) * 0.14, 0)
		end
	end

	-- 2.5D side-view camera push-in framing arena background behind fighters
	local pushEase = 1 - (1 - t) ^ 2
	local extraBack = (#fighterEntries >= 4) and 1.2 or 0
	local camLocalPos = Vector3.new(0.4, 4.5 - pushEase * 0.35, 16.5 + extraBack - pushEase * 2.1) + shake
	local lookLocalPos = Vector3.new(0.7, 3.0, -1.5)
	local camCF = CFrame.lookAt((stageCF * CFrame.new(camLocalPos)).Position, (stageCF * CFrame.new(lookLocalPos)).Position)
	local fov = INTRO_FOV - pushEase * 2.5
	return camCF, fov
end

return FightIntroController
