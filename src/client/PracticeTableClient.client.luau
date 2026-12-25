--!strict
-- PracticeTableClient: Real Thai Marble Gameplay on the Floor 2 Mini Practice Arena!
-- Uses the exact real-game controls, 3rd-person behind-the-marble camera, StudFlickHands,
-- 3D parabolic arc + landing ring, StudExclamation (!), StudHeart, and randomly spawning target marbles!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaConfig = require(Shared:WaitForChild("ArenaConfig"))
local StudFlickHands = require(Shared:WaitForChild("StudFlickHands"))
local StudHeart = require(Shared:WaitForChild("StudHeart"))
local StudExclamation = require(Shared:WaitForChild("StudExclamation"))
local MarbleVFXController = require(script.Parent:WaitForChild("MarbleVFXController"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local T = UIKit.Theme

local MARBLE_RADIUS = 0.45
local TARGET_COUNT = 3
local MINI_GRAVITY = 72.0
local FRICTION_DECAY = 1.05
local LINEAR_FRICTION = 5.0
local WALL_RESTITUTION = 0.72
local FLOOR_RESTITUTION = 0.36
local MARBLE_RESTITUTION = 0.88
local STOP_SPEED = 0.25
local MAX_ROLL_TIME = 5.0
local MIN_LAUNCH_SPEED = 8.5
local MAX_LAUNCH_SPEED = 30.0
local MIN_PITCH_RAD = math.rad(3)
local MAX_PITCH_RAD = math.rad(46)
local DEFAULT_PITCH_RAD = math.rad(9)

type TargetMarble = {
	id: number,
	shell: Part,
	core: Part,
	band: Part,
	heartRig: any,
	pos: Vector3,
	vel: Vector3,
	rot: CFrame,
	color: Color3,
	alive: boolean,
	dyingTimer: number,
}

type TableGeom = {
	model: Model,
	boardCenter: Vector3,
	halfW: number,
	halfD: number,
	launchPos: Vector3,
	holePos: Vector3,
	holeRadius: number,
	prompt: ProximityPrompt,
}

local isActive = false
local activeTable: TableGeom? = nil
local overviewMode = false

-- Real gameplay state
local statScore = 0
local statHits = 0
local statStreak = 0
local isHunter = false

-- Aim & charge state (exact MarbleClient controls!)
local aimYaw = 0.0
local aimPitch = DEFAULT_PITCH_RAD
local isCharging = false
local chargePower = 0.25
local chargeDir = 1
local snapTimer = 0.0
local snapDuration = 0.22
local lastFlatDir = Vector3.new(0, 0, 1)
local lastPitch = DEFAULT_PITCH_RAD

-- Input flags
local keyTurnLeft = false
local keyTurnRight = false
local keyPitchUp = false
local keyPitchDown = false
local mouseDragging = false
local lastMousePos = Vector2.zero

-- Simulation state
local phase: "Aiming" | "Rolling" | "HolePop" = "Aiming"
local holePopTimer = 0.0
local rollElapsed = 0.0
local hitAnyThisShot = false
local playerPos = Vector3.zero
local playerVel = Vector3.zero
local playerRot = CFrame.identity
local playerAccent = Color3.fromRGB(245, 58, 66)
local playerSecondary = Color3.fromRGB(255, 236, 178)

-- Visuals
local simFolder: Folder? = nil
local playerShell: Part? = nil
local playerCore: Part? = nil
local playerBand: Part? = nil
local handRig: any = nil
local exclRig: any = nil
local arcDots: { Part } = {}
local landingRing: Part? = nil
local targets: { TargetMarble } = {}
local nextTargetId = 0

-- Avatar & HUD restore state
local frozenHum: Humanoid? = nil
local savedWalkSpeed = 16
local savedJumpPower = 50
local hiddenHud: ScreenGui? = nil
local hookedPrompt: ProximityPrompt? = nil
local promptConn: RBXScriptConnection? = nil

local function playTone(soundId: string, volume: number, pitch: number)
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.Parent = SoundService
	s:Play()
	task.delay(1.2, function()
		if s.Parent then s:Destroy() end
	end)
end

local function powerGradientColors(power: number): (Color3, Color3)
	if power < 0.5 then
		local t = power * 2
		return Color3.fromRGB(56, 214, 245):Lerp(Color3.fromRGB(252, 206, 64), t),
			Color3.fromRGB(36, 165, 225):Lerp(Color3.fromRGB(242, 148, 36), t)
	else
		local t = (power - 0.5) * 2
		return Color3.fromRGB(252, 206, 64):Lerp(Color3.fromRGB(255, 68, 52), t),
			Color3.fromRGB(242, 148, 36):Lerp(Color3.fromRGB(196, 28, 32), t)
	end
end

-- Build Practice HUD matching MarbleClient's exact Thai game UI aesthetic!
local gui = Instance.new("ScreenGui")
gui.Name = "PracticeTableUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.Enabled = false
gui.DisplayOrder = 18
gui.Parent = playerGui
UIKit.AttachResponsiveScale(gui)

local DARK_BG = T.SurfaceCream
local GOLD = T.ToyGold
local CREAM = T.TextLight
local ACCENT_RED = T.HeaderRed

local function styleCard(frame: GuiObject, radius: number, _strokeCol: Color3?)
	UIKit.StyleToyPanel(frame, frame.BackgroundColor3, radius, 2.2, T.SurfaceLip)
end

-- Top Center Status Banner (same look as MarbleClient match header!)
local topBanner = Instance.new("Frame")
topBanner.Name = "TopBanner"
topBanner.AnchorPoint = Vector2.new(0.5, 0)
topBanner.Position = UDim2.new(0.5, 0, 0, 18)
topBanner.Size = UDim2.fromOffset(520, 74)
topBanner.BackgroundColor3 = DARK_BG
topBanner.BackgroundTransparency = 0.14
topBanner.Parent = gui
styleCard(topBanner, 16, GOLD)

local titleLbl = Instance.new("TextLabel")
titleLbl.Position = UDim2.fromOffset(18, 9)
titleLbl.Size = UDim2.fromOffset(310, 28)
titleLbl.BackgroundTransparency = 1
titleLbl.Font = Enum.Font.GothamBlack
titleLbl.TextSize = 18
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.TextColor3 = GOLD
titleLbl.Text = "โต๊ะฝึกดีด • ล่าเป้าสุ่มเกิด"
titleLbl.Parent = topBanner

local subLbl = Instance.new("TextLabel")
subLbl.Position = UDim2.fromOffset(18, 39)
subLbl.Size = UDim2.fromOffset(325, 24)
subLbl.BackgroundTransparency = 1
subLbl.Font = Enum.Font.GothamBold
subLbl.TextSize = 13
subLbl.TextXAlignment = Enum.TextXAlignment.Left
subLbl.TextColor3 = CREAM
subLbl.Text = "เป้าที่ชน: 0  •  แต้ม: 0  •  คอมโบ: 0"
subLbl.Parent = topBanner

local resetBtn = Instance.new("TextButton")
resetBtn.Position = UDim2.fromOffset(348, 19)
resetBtn.Size = UDim2.fromOffset(78, 36)
resetBtn.BackgroundColor3 = Color3.fromRGB(178, 122, 36)
resetBtn.Font = Enum.Font.GothamBold
resetBtn.TextSize = 13
resetBtn.TextColor3 = Color3.new(1, 1, 1)
resetBtn.Text = "สุ่มใหม่ [R]"
resetBtn.Parent = topBanner
UIKit.StyleToyButton(resetBtn, T.ToyYellow, T.ToyYellowLip, 4, 3)

local exitBtn = Instance.new("TextButton")
exitBtn.Position = UDim2.fromOffset(434, 19)
exitBtn.Size = UDim2.fromOffset(72, 36)
exitBtn.BackgroundColor3 = ACCENT_RED
exitBtn.Font = Enum.Font.GothamBlack
exitBtn.TextSize = 13
exitBtn.TextColor3 = Color3.new(1, 1, 1)
exitBtn.Text = "ออก [Q]"
exitBtn.Parent = topBanner
UIKit.StyleToyButton(exitBtn, T.HeaderRed, T.HeaderRedLip, 4, 3)

-- Left-Side Vertical Power Bar (Tactical Classic Stud)
local powerFrame = Instance.new("Frame")
powerFrame.Name = "PowerBarFrame"
powerFrame.AnchorPoint = Vector2.new(0, 0.5)
powerFrame.Position = UDim2.new(0, 22, 0.56, 0)
powerFrame.Size = UDim2.fromOffset(44, 240)
powerFrame.BackgroundColor3 = T.SurfaceInset
powerFrame.BackgroundTransparency = 0.04
powerFrame.ClipsDescendants = true
powerFrame.Parent = gui
UIKit.StyleToyPanel(powerFrame, T.SurfaceInset, 5, 2.4, T.SurfaceLip)

local powerFill = Instance.new("Frame")
powerFill.AnchorPoint = Vector2.new(0, 1)
powerFill.Position = UDim2.fromScale(0, 1)
powerFill.Size = UDim2.new(1, 0, 0.25, 0)
powerFill.BackgroundColor3 = Color3.fromRGB(56, 214, 245)
powerFill.BorderSizePixel = 0
powerFill.Parent = powerFrame
local pfCorner = Instance.new("UICorner")
pfCorner.CornerRadius = UDim.new(0, 3)
pfCorner.Parent = powerFill

local powerIcon = Instance.new("TextLabel")
powerIcon.AnchorPoint = Vector2.new(0.5, 1)
powerIcon.Position = UDim2.new(0.5, 0, 1, -10)
powerIcon.Size = UDim2.fromOffset(30, 30)
powerIcon.BackgroundTransparency = 1
powerIcon.Font = Enum.Font.GothamBlack
powerIcon.TextSize = 11
powerIcon.TextColor3 = GOLD
powerIcon.Text = "PWR"
powerIcon.ZIndex = 3
powerIcon.Parent = powerFrame

-- Bottom-Right Controls (exact same layout as MarbleClient: มุมสูง + กดค้าง [Space])
local camBtn = Instance.new("TextButton")
camBtn.AnchorPoint = Vector2.new(1, 1)
camBtn.Position = UDim2.new(1, -22, 1, -108)
camBtn.Size = UDim2.fromOffset(128, 44)
camBtn.BackgroundColor3 = DARK_BG
camBtn.BackgroundTransparency = 0.14
camBtn.Font = Enum.Font.GothamBold
camBtn.TextSize = 15
camBtn.TextColor3 = CREAM
camBtn.Text = "มุมสูง [V]"
camBtn.Parent = gui
UIKit.StyleToyButton(camBtn, T.SurfaceWarm, T.SurfaceLip, 4, 3)

local flickBtn = Instance.new("TextButton")
flickBtn.AnchorPoint = Vector2.new(1, 1)
flickBtn.Position = UDim2.new(1, -22, 1, -22)
flickBtn.Size = UDim2.fromOffset(172, 76)
flickBtn.BackgroundColor3 = T.ToyOrange
flickBtn.Font = Enum.Font.GothamBlack
flickBtn.TextSize = 17
flickBtn.TextColor3 = Color3.new(1, 1, 1)
flickBtn.Text = "กดค้าง [Space]"
flickBtn.Parent = gui
UIKit.StyleToyButton(flickBtn, T.ToyOrange, T.ToyOrangeLip, 5, 4)

-- Bottom Center Hint Pill (Tactical Classic Stud)
local hintPill = Instance.new("TextLabel")
hintPill.AnchorPoint = Vector2.new(0.5, 1)
hintPill.Position = UDim2.new(0.5, 0, 1, -18)
hintPill.Size = UDim2.fromOffset(470, 32)
hintPill.BackgroundColor3 = DARK_BG
hintPill.BackgroundTransparency = 0.06
hintPill.Font = Enum.Font.GothamBold
hintPill.TextSize = 13
hintPill.TextColor3 = T.TextLight
hintPill.Text = "WASD / ลากเมาส์เล็งทิศและมุมเงย • กดค้าง Space ดีด • ลงหลุม = เป็นอี (x2)"
hintPill.Parent = gui
UIKit.StyleToyPanel(hintPill, DARK_BG, 5, 2.0, T.SurfaceLip)

-- Floating Toast Feedback
local toastLbl = Instance.new("TextLabel")
toastLbl.AnchorPoint = Vector2.new(0.5, 0.5)
toastLbl.Position = UDim2.new(0.5, 0, 0.22, 0)
toastLbl.Size = UDim2.fromOffset(440, 44)
toastLbl.BackgroundTransparency = 1
toastLbl.Font = Enum.Font.GothamBlack
toastLbl.TextSize = 24
toastLbl.TextColor3 = GOLD
toastLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
toastLbl.TextStrokeTransparency = 0.08
toastLbl.TextTransparency = 1
toastLbl.Text = ""
toastLbl.Parent = gui

local toastToken = 0
local function showToast(msg: string, col: Color3?)
	toastToken += 1
	local myTok = toastToken
	toastLbl.Text = msg
	toastLbl.TextColor3 = col or GOLD
	toastLbl.TextTransparency = 0
	toastLbl.Position = UDim2.new(0.5, 0, 0.23, 0)
	TweenService:Create(toastLbl, TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0.19, 0),
	}):Play()
	task.delay(1.3, function()
		if toastToken ~= myTok then return end
		TweenService:Create(toastLbl, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			TextTransparency = 1,
		}):Play()
	end)
end

local function updateHudText()
	local hunterTag = isHunter and "  •  🔥 เป็นอี (x2)" or ""
	local comboTag = (statStreak >= 2) and string.format("  •  คอมโบ %d🔥", statStreak) or ""
	subLbl.Text = string.format("เป้าที่ชน: %d  •  แต้ม: %d%s%s", statHits, statScore, comboTag, hunterTag)
end

local function spawnBurstVFX(pos: Vector3, col: Color3, count: number)
	if not simFolder then return end
	for i = 1, count do
		local ang = (i / count) * math.pi * 2 + math.random() * 0.4
		local spd = 2.6 + math.random() * 3.4
		local p = Instance.new("Part")
		p.Size = Vector3.new(0.24, 0.24, 0.24)
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.Neon
		p.Color = col
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		p.CFrame = CFrame.new(pos)
		p.Parent = simFolder

		local target = pos + Vector3.new(math.cos(ang) * spd * 0.45, 0.7 + math.random() * 1.1, math.sin(ang) * spd * 0.45)
		TweenService:Create(p, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(target),
			Transparency = 1,
			Size = Vector3.new(0.04, 0.04, 0.04),
		}):Play()
		task.delay(0.46, function()
			if p.Parent then p:Destroy() end
		end)
	end
end

local function spawnRingPopVFX(pos: Vector3, col: Color3)
	if not simFolder then return end
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.08, 0.4, 0.4)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Material = Enum.Material.Neon
	ring.Color = col
	ring.Transparency = 0.15
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CastShadow = false
	ring.Parent = simFolder

	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.04, 2.8, 2.8),
		Transparency = 1,
	}):Play()
	task.delay(0.48, function()
		if ring.Parent then ring:Destroy() end
	end)
end

local function setPreviewMarblesVisible(tbl: TableGeom, visible: boolean)
	local prev = tbl.model:FindFirstChild("PreviewMarbles")
	if not prev then return end
	for _, ch in prev:GetChildren() do
		if ch:IsA("BasePart") then
			ch.Transparency = visible and 0.25 or 1
		end
	end
end

local function createMarbleTriplet(parent: Instance, style: any, namePrefix: string): (Part, Part, Part)
	local shell = Instance.new("Part")
	shell.Name = namePrefix .. "_Shell"
	shell.Shape = Enum.PartType.Ball
	shell.Size = Vector3.new(MARBLE_RADIUS * 2, MARBLE_RADIUS * 2, MARBLE_RADIUS * 2)
	shell.Material = Enum.Material.Glass
	shell.Color = style and style.shellColor or Color3.fromRGB(235, 248, 255)
	shell.Transparency = 0.50
	shell.Reflectance = 0.35
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CastShadow = false
	shell.Parent = parent

	local core = Instance.new("Part")
	core.Name = namePrefix .. "_Core"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(MARBLE_RADIUS * 1.44, MARBLE_RADIUS * 1.44, MARBLE_RADIUS * 1.44)
	core.Material = Enum.Material.Neon
	core.Color = style and style.primary or Color3.fromRGB(245, 58, 66)
	core.Transparency = 0.12
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CastShadow = false
	core.Parent = parent

	local band = Instance.new("Part")
	band.Name = namePrefix .. "_Band"
	band.Shape = Enum.PartType.Cylinder
	band.Size = Vector3.new(MARBLE_RADIUS * 0.24, MARBLE_RADIUS * 1.62, MARBLE_RADIUS * 1.62)
	band.Material = Enum.Material.SmoothPlastic
	band.Color = style and style.secondary or Color3.fromRGB(255, 242, 214)
	band.Anchored = true
	band.CanCollide = false
	band.CanQuery = false
	band.CastShadow = false
	band.Parent = parent

	return shell, core, band
end

local function syncMarbleTriplet(shell: Part, core: Part, band: Part, pos: Vector3, rot: CFrame)
	local cf = CFrame.new(pos) * rot
	shell.CFrame = cf
	core.CFrame = cf
	band.CFrame = cf * CFrame.Angles(0, 0, math.rad(90))
end

local function destroyTarget(t: TargetMarble)
	if t.shell.Parent then t.shell:Destroy() end
	if t.core.Parent then t.core:Destroy() end
	if t.band.Parent then t.band:Destroy() end
	if t.heartRig and t.heartRig.model and t.heartRig.model.Parent then
		t.heartRig.model:Destroy()
	end
end

local function clearTargets()
	for _, t in targets do
		destroyTarget(t)
	end
	table.clear(targets)
end

-- Pick a fair random spawn point on the mini-arena (clear of rails, center hole, player marble, and other targets!)
local function pickRandomTargetPos(tbl: TableGeom): Vector3
	local yBall = tbl.boardCenter.Y + MARBLE_RADIUS
	local margin = 1.35
	local bestPos = Vector3.new(tbl.boardCenter.X + 4.5, yBall, tbl.boardCenter.Z + 3.0)
	local bestScore = -1

	for _ = 1, 32 do
		local rx = tbl.boardCenter.X + (math.random() * 2 - 1) * (tbl.halfW - margin)
		local rz = tbl.boardCenter.Z + (math.random() * 2 - 1) * (tbl.halfD - margin)
		local cand = Vector3.new(rx, yBall, rz)

		local dHole = Vector3.new(rx - tbl.holePos.X, 0, rz - tbl.holePos.Z).Magnitude
		local dPlayer = Vector3.new(rx - playerPos.X, 0, rz - playerPos.Z).Magnitude
		local minOther = 999
		for _, t in targets do
			if t.alive then
				local d = Vector3.new(rx - t.pos.X, 0, rz - t.pos.Z).Magnitude
				if d < minOther then minOther = d end
			end
		end

		if dHole >= 2.3 and dPlayer >= 3.6 and minOther >= 3.2 then
			return cand
		end
		local score = math.min(dHole, dPlayer, minOther)
		if score > bestScore then
			bestScore = score
			bestPos = cand
		end
	end

	return bestPos
end

local function spawnRandomTarget(tbl: TableGeom, withVFX: boolean)
	if not simFolder then return end
	nextTargetId += 1
	local styles = ArenaConfig.MarbleStyles or {}
	local pickIdx = math.random(1, math.max(1, #styles))
	local st = styles[pickIdx]
	local pos = pickRandomTargetPos(tbl)
	local shell, core, band = createMarbleTriplet(simFolder, st, "Target_" .. nextTargetId)
	local hRig = StudHeart.Create(simFolder, 0.72, false)
	local col = (st and st.primary) or Color3.fromRGB(48, 210, 128)
	syncMarbleTriplet(shell, core, band, pos, CFrame.identity)

	local t: TargetMarble = {
		id = nextTargetId,
		shell = shell,
		core = core,
		band = band,
		heartRig = hRig,
		pos = pos,
		vel = Vector3.zero,
		rot = CFrame.identity,
		color = col,
		alive = true,
		dyingTimer = 0,
	}
	table.insert(targets, t)
	if withVFX then
		spawnRingPopVFX(Vector3.new(pos.X, tbl.boardCenter.Y + 0.05, pos.Z), col)
	end
end

local function getFlatAimDir(): Vector3
	return Vector3.new(math.sin(aimYaw), 0, math.cos(aimYaw)).Unit
end

local function computeLaunchVelocity(power: number): Vector3
	local effPitch = ArenaConfig.ComputeEffectivePitchRad(aimPitch, power)
	local cp = math.cos(effPitch)
	local dir = Vector3.new(math.sin(aimYaw) * cp, math.sin(effPitch), math.cos(aimYaw) * cp).Unit
	local speed = MIN_LAUNCH_SPEED + power * (MAX_LAUNCH_SPEED - MIN_LAUNCH_SPEED)
	return dir * speed
end

-- Aim toward nearest target (or hole) when resetting so the camera immediately frames action!
local function autoAimTowardBestTarget(tbl: TableGeom)
	local targetPoint = tbl.holePos
	if isHunter or #targets > 0 then
		local bestDist = math.huge
		for _, t in targets do
			if t.alive then
				local d = Vector3.new(t.pos.X - playerPos.X, 0, t.pos.Z - playerPos.Z).Magnitude
				if d < bestDist then
					bestDist = d
					targetPoint = t.pos
				end
			end
		end
	end
	local toT = Vector3.new(targetPoint.X - playerPos.X, 0, targetPoint.Z - playerPos.Z)
	if toT.Magnitude > 0.1 then
		aimYaw = math.atan2(toT.X, toT.Z)
	else
		aimYaw = 0
	end
	aimPitch = DEFAULT_PITCH_RAD
end

local function resetArena(tbl: TableGeom)
	local yBall = tbl.boardCenter.Y + MARBLE_RADIUS
	playerPos = Vector3.new(tbl.launchPos.X, yBall, tbl.launchPos.Z)
	playerVel = Vector3.zero
	playerRot = CFrame.identity
	phase = "Aiming"
	isCharging = false
	chargePower = 0.25
	isHunter = false
	statStreak = 0
	hitAnyThisShot = false
	if playerShell and playerCore and playerBand then
		syncMarbleTriplet(playerShell, playerCore, playerBand, playerPos, playerRot)
	end
	clearTargets()
	for _ = 1, TARGET_COUNT do
		spawnRandomTarget(tbl, true)
	end
	autoAimTowardBestTarget(tbl)
	updateHudText()
end

local function updateTrajectoryArc(tbl: TableGeom)
	local show = (phase == "Aiming")
	if not show then
		for _, d in arcDots do
			d.Transparency = 1
		end
		if landingRing then landingRing.Transparency = 1 end
		return
	end

	local launchVel = computeLaunchVelocity(chargePower)
	local yGround = tbl.boardCenter.Y + MARBLE_RADIUS
	local p = playerPos
	local v = launchVel
	local stepDt = 0.014
	local totalSteps = 34
	local dotInterval = 2
	local dotIdx = 0
	local landedPos = p
	local arcCol = isHunter and Color3.fromRGB(255, 86, 60) or GOLD

	local minX = tbl.boardCenter.X - tbl.halfW + MARBLE_RADIUS
	local maxX = tbl.boardCenter.X + tbl.halfW - MARBLE_RADIUS
	local minZ = tbl.boardCenter.Z - tbl.halfD + MARBLE_RADIUS
	local maxZ = tbl.boardCenter.Z + tbl.halfD - MARBLE_RADIUS

	local landedMarked = false
	for s = 1, totalSteps do
		if p.Y > yGround or v.Y > 0 then
			v += Vector3.new(0, -MINI_GRAVITY * stepDt, 0)
		end
		p += v * stepDt
		if p.X < minX then
			p = Vector3.new(minX, p.Y, p.Z); v = Vector3.new(-v.X * WALL_RESTITUTION, v.Y, v.Z)
		elseif p.X > maxX then
			p = Vector3.new(maxX, p.Y, p.Z); v = Vector3.new(-v.X * WALL_RESTITUTION, v.Y, v.Z)
		end
		if p.Z < minZ then
			p = Vector3.new(p.X, p.Y, minZ); v = Vector3.new(v.X, v.Y, -v.Z * WALL_RESTITUTION)
		elseif p.Z > maxZ then
			p = Vector3.new(p.X, p.Y, maxZ); v = Vector3.new(v.X, v.Y, -v.Z * WALL_RESTITUTION)
		end
		if p.Y <= yGround then
			p = Vector3.new(p.X, yGround, p.Z)
			if not landedMarked then
				landedPos = p
				landedMarked = true
			end
			v = Vector3.new(v.X * 0.96, 0, v.Z * 0.96)
		end

		if s % dotInterval == 0 and dotIdx < #arcDots then
			dotIdx += 1
			local dot = arcDots[dotIdx]
			local frac = dotIdx / #arcDots
			dot.CFrame = CFrame.new(p)
			dot.Color = arcCol
			dot.Transparency = 0.10 + frac * 0.58
		end
		if not landedMarked then
			landedPos = p
		end
	end

	for i = dotIdx + 1, #arcDots do
		arcDots[i].Transparency = 1
	end
	if landingRing then
		landingRing.CFrame = CFrame.new(landedPos.X, tbl.boardCenter.Y + 0.04, landedPos.Z) * CFrame.Angles(0, 0, math.rad(90))
		landingRing.Color = arcCol
		landingRing.Transparency = 0.25
	end
end

local function releaseFlick()
	if not isActive or phase ~= "Aiming" or not isCharging then return end
	isCharging = false
	lastFlatDir = getFlatAimDir()
	lastPitch = aimPitch
	snapTimer = snapDuration
	playerVel = computeLaunchVelocity(chargePower)
	phase = "Rolling"
	rollElapsed = 0.0
	hitAnyThisShot = false
	local dirU = (playerVel.Magnitude > 0.01) and playerVel.Unit or lastFlatDir
	MarbleVFXController.PlayFlickLaunch(playerPos, {
		dir = { dirU.X, dirU.Y, dirU.Z },
		speed = playerVel.Magnitude * 1.8,
		primary = { playerAccent.R, playerAccent.G, playerAccent.B },
		secondary = { playerSecondary.R, playerSecondary.G, playerSecondary.B },
		isHunter = isHunter,
	})
	playTone("rbxassetid://12221967", 0.38, 1.25 + chargePower * 0.40)
end

local function exitPractice()
	if not isActive then return end
	isActive = false
	isCharging = false
	keyTurnLeft = false
	keyTurnRight = false
	keyPitchUp = false
	keyPitchDown = false
	mouseDragging = false
	gui.Enabled = false

	localPlayer:SetAttribute("PracticeTableActive", false)

	if hiddenHud and hiddenHud.Parent then
		hiddenHud.Enabled = true
	end
	hiddenHud = nil

	if activeTable then
		setPreviewMarblesVisible(activeTable, true)
		activeTable.prompt.Enabled = true
	end
	activeTable = nil

	clearTargets()
	table.clear(arcDots)
	if simFolder and simFolder.Parent then
		simFolder:Destroy()
	end
	simFolder = nil
	playerShell = nil
	playerCore = nil
	playerBand = nil
	handRig = nil
	exclRig = nil
	landingRing = nil

	if frozenHum and frozenHum.Parent then
		frozenHum.WalkSpeed = savedWalkSpeed
		frozenHum.JumpPower = savedJumpPower
	end
	frozenHum = nil

	local cam = Workspace.CurrentCamera
	if cam then
		local ch = localPlayer.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = hum
		end
	end
end

local function enterPractice(tbl: TableGeom)
	if isActive then return end
	local ch = localPlayer.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not ch or not hum or hum.Health <= 0 or not root or (root.Position - tbl.boardCenter).Magnitude > 26 then
		return
	end

	isActive = true
	activeTable = tbl
	overviewMode = false
	localPlayer:SetAttribute("PracticeTableActive", true)

	local mainHud = playerGui:FindFirstChild("ThaiMarbleHUD") or playerGui:FindFirstChild("MarbleHUD")
	if mainHud and mainHud:IsA("ScreenGui") and mainHud.Enabled then
		hiddenHud = mainHud
		mainHud.Enabled = false
	end

	frozenHum = hum
	savedWalkSpeed = (hum.WalkSpeed > 0) and hum.WalkSpeed or 16
	savedJumpPower = (hum.JumpPower > 0) and hum.JumpPower or 50
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	root.AssemblyLinearVelocity = Vector3.zero

	tbl.prompt.Enabled = false
	setPreviewMarblesVisible(tbl, false)

	local folder = Instance.new("Folder")
	folder.Name = "ClientPracticeArena"
	folder.Parent = Workspace
	simFolder = folder

	local styleIdx = tonumber(localPlayer:GetAttribute("EquippedStyle")) or 1
	local st = ArenaConfig.MarbleStyles[styleIdx] or ArenaConfig.MarbleStyles[1]
	playerAccent = (st and st.primary) or Color3.fromRGB(245, 58, 66)
	playerSecondary = (st and st.secondary) or Color3.fromRGB(255, 236, 178)
	playerShell, playerCore, playerBand = createMarbleTriplet(folder, st, "PracticePlayer")

	-- Real StudFlickHands + StudExclamation (!) right on the practice arena!
	handRig = StudFlickHands.Create(folder, playerAccent)
	StudFlickHands.SetVisible(handRig, false)
	exclRig = StudExclamation.Create(folder, 0.90)
	StudExclamation.SetVisible(exclRig, false, 0)

	table.clear(arcDots)
	for i = 1, 16 do
		local dot = Instance.new("Part")
		dot.Name = "ArcDot_" .. i
		dot.Shape = Enum.PartType.Ball
		dot.Size = Vector3.new(0.20, 0.20, 0.20)
		dot.Material = Enum.Material.Neon
		dot.Color = GOLD
		dot.Anchored = true
		dot.CanCollide = false
		dot.CanQuery = false
		dot.CastShadow = false
		dot.Transparency = 1
		dot.Parent = folder
		table.insert(arcDots, dot)
	end

	local ring = Instance.new("Part")
	ring.Name = "LandingRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.05, 1.15, 1.15)
	ring.Material = Enum.Material.Neon
	ring.Color = GOLD
	ring.Transparency = 1
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CastShadow = false
	ring.Parent = folder
	landingRing = ring

	resetArena(tbl)
	gui.Enabled = true
	showToast("🎯 ยิงลูกแก้วเป้าที่สุ่มเกิดได้เลย!", GOLD)
end

-- UI Button Events
camBtn.Activated:Connect(function()
	if not isActive then return end
	overviewMode = not overviewMode
	camBtn.Text = overviewMode and "มุมหลังลูก [V]" or "มุมสูง [V]"
end)

resetBtn.Activated:Connect(function()
	if not isActive or not activeTable then return end
	resetArena(activeTable)
	showToast("🔄 สุ่มเป้าใหม่แล้ว!", CREAM)
end)

exitBtn.Activated:Connect(function()
	exitPractice()
end)

flickBtn.MouseButton1Down:Connect(function()
	if isActive and phase == "Aiming" and not isCharging then
		isCharging = true
		chargePower = 0.12
		chargeDir = 1
	end
end)
flickBtn.MouseButton1Up:Connect(function()
	releaseFlick()
end)

-- Real-Game Keyboard & Mouse Orbit Input (exact MarbleClient controls!)
UserInputService.InputBegan:Connect(function(input, gp)
	if not isActive then return end
	if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.Escape then
		exitPractice()
		return
	end
	if gp then return end
	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
		keyTurnLeft = true
	elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
		keyTurnRight = true
	elseif input.KeyCode == Enum.KeyCode.W or input.KeyCode == Enum.KeyCode.Up then
		keyPitchUp = true
	elseif input.KeyCode == Enum.KeyCode.S or input.KeyCode == Enum.KeyCode.Down then
		keyPitchDown = true
	elseif input.KeyCode == Enum.KeyCode.Space then
		if phase == "Aiming" and not isCharging then
			isCharging = true
			chargePower = 0.12
			chargeDir = 1
		end
	elseif input.KeyCode == Enum.KeyCode.V then
		overviewMode = not overviewMode
		camBtn.Text = overviewMode and "มุมหลังลูก [V]" or "มุมสูง [V]"
	elseif input.KeyCode == Enum.KeyCode.R then
		if activeTable then
			resetArena(activeTable)
			showToast("🔄 สุ่มเป้าใหม่แล้ว!", CREAM)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		mouseDragging = true
		lastMousePos = Vector2.new(input.Position.X, input.Position.Y)
	end
end)

UserInputService.InputChanged:Connect(function(input, _gp)
	if not isActive or not mouseDragging then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local cur = Vector2.new(input.Position.X, input.Position.Y)
		local delta = cur - lastMousePos
		lastMousePos = cur
		aimYaw -= delta.X * 0.0065
		if phase == "Aiming" then
			aimPitch = math.clamp(aimPitch - delta.Y * 0.0045, MIN_PITCH_RAD, MAX_PITCH_RAD)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input, _gp)
	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
		keyTurnLeft = false
	elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
		keyTurnRight = false
	elseif input.KeyCode == Enum.KeyCode.W or input.KeyCode == Enum.KeyCode.Up then
		keyPitchUp = false
	elseif input.KeyCode == Enum.KeyCode.S or input.KeyCode == Enum.KeyCode.Down then
		keyPitchDown = false
	elseif input.KeyCode == Enum.KeyCode.Space then
		releaseFlick()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		mouseDragging = false
	end
end)

localPlayer.CharacterRemoving:Connect(function()
	if isActive then
		exitPractice()
	end
end)

-- 3D Mini-Arena Physics (Gravity + Ground Bounce + Wooden Rail Rebound + Elastic Target Knockback + Hole Capture)
local function step3DPhysics(dt: number, tbl: TableGeom)
	local substeps = 4
	local sdt = dt / substeps
	local yGround = tbl.boardCenter.Y + MARBLE_RADIUS
	local minX = tbl.boardCenter.X - tbl.halfW + MARBLE_RADIUS
	local maxX = tbl.boardCenter.X + tbl.halfW - MARBLE_RADIUS
	local minZ = tbl.boardCenter.Z - tbl.halfD + MARBLE_RADIUS
	local maxZ = tbl.boardCenter.Z + tbl.halfD - MARBLE_RADIUS
	local decay = math.exp(-FRICTION_DECAY * sdt)

	rollElapsed += dt

	for _ = 1, substeps do
		-- 1. Player marble 3D motion (zero Y-deadzone: always gravity when above ground, always dirt friction when grounded!)
		if phase == "Rolling" then
			if playerPos.Y > yGround or playerVel.Y > 0 then
				playerVel += Vector3.new(0, -MINI_GRAVITY * sdt, 0)
			end
			playerPos += playerVel * sdt

			-- Floor contact, bounce, and realistic Thai dirt rolling friction (exponential + linear Coulomb drag!)
			if playerPos.Y <= yGround + 0.01 and playerVel.Y <= 0.1 then
				playerPos = Vector3.new(playerPos.X, yGround, playerPos.Z)
				if playerVel.Y < -2.4 then
					playerVel = Vector3.new(playerVel.X * 0.88, -playerVel.Y * FLOOR_RESTITUTION, playerVel.Z * 0.88)
					playTone("rbxassetid://12221967", 0.14, 1.55)
				else
					local hx, hz = playerVel.X, playerVel.Z
					local hSpd = math.sqrt(hx * hx + hz * hz)
					if hSpd > 0.001 then
						local nextSpd = math.max(0, hSpd * decay - LINEAR_FRICTION * sdt)
						local ratio = nextSpd / hSpd
						playerVel = Vector3.new(hx * ratio, 0, hz * ratio)
					else
						playerVel = Vector3.zero
					end
				end
			end

			-- Wooden rail bounces
			local hitWall = false
			if playerPos.X < minX then
				playerPos = Vector3.new(minX, playerPos.Y, playerPos.Z)
				if playerVel.X < 0 then playerVel = Vector3.new(-playerVel.X * WALL_RESTITUTION, playerVel.Y, playerVel.Z); hitWall = true end
			elseif playerPos.X > maxX then
				playerPos = Vector3.new(maxX, playerPos.Y, playerPos.Z)
				if playerVel.X > 0 then playerVel = Vector3.new(-playerVel.X * WALL_RESTITUTION, playerVel.Y, playerVel.Z); hitWall = true end
			end
			if playerPos.Z < minZ then
				playerPos = Vector3.new(playerPos.X, playerPos.Y, minZ)
				if playerVel.Z < 0 then playerVel = Vector3.new(playerVel.X, playerVel.Y, -playerVel.Z * WALL_RESTITUTION); hitWall = true end
			elseif playerPos.Z > maxZ then
				playerPos = Vector3.new(playerPos.X, playerPos.Y, maxZ)
				if playerVel.Z > 0 then playerVel = Vector3.new(playerVel.X, playerVel.Y, -playerVel.Z * WALL_RESTITUTION); hitWall = true end
			end
			if hitWall and playerVel.Magnitude > 2.0 then
				playTone("rbxassetid://12221967", 0.16, 1.85)
			end

			local horiz = Vector3.new(playerVel.X, 0, playerVel.Z)
			if playerPos.Y <= yGround + 0.02 and horiz.Magnitude < STOP_SPEED then
				playerVel = Vector3.zero
			end

			local spd = horiz.Magnitude
			if spd > 0.05 then
				local axis = Vector3.new(horiz.Z, 0, -horiz.X).Unit
				playerRot = CFrame.fromAxisAngle(axis, (spd * sdt) / MARBLE_RADIUS) * playerRot
			end

			-- Center hole capture (gives Hunter "อี" status + 3D Sculta ! and x2 points!)
			if playerPos.Y <= yGround + 0.35 then
				local toHole = Vector3.new(tbl.holePos.X - playerPos.X, 0, tbl.holePos.Z - playerPos.Z)
				local hDist = toHole.Magnitude
				if hDist < tbl.holeRadius * 1.15 then
					if hDist > 0.02 then
						playerVel += toHole.Unit * (16.0 * sdt)
					end
					if hDist < tbl.holeRadius * 0.85 and horiz.Magnitude < 21.0 then
						phase = "HolePop"
						holePopTimer = 0.65
						playerVel = Vector3.zero
						playerPos = Vector3.new(tbl.holePos.X, tbl.boardCenter.Y - 0.15, tbl.holePos.Z)
						isHunter = true
						statScore += 2
						updateHudText()
						spawnBurstVFX(tbl.holePos + Vector3.new(0, 0.4, 0), GOLD, 14)
						playTone("rbxassetid://12222253", 0.48, 1.28)
						showToast("🔥 ลงหลุม! เป็นอีแล้ว (ยิงเป้าแต้ม x2!)", Color3.fromRGB(255, 118, 62))
					end
				end
			end

			-- Player vs Randomly Spawned Target Marbles (3D sphere collision!)
			for _, t in targets do
				if t.alive then
					local delta = t.pos - playerPos
					local dist = delta.Magnitude
					local minDist = MARBLE_RADIUS * 2
					if dist > 1e-5 and dist < minDist then
						local n = Vector3.new(delta.X, 0, delta.Z)
						if n.Magnitude < 1e-4 then n = Vector3.new(0, 0, 1) else n = n.Unit end
						local overlap = (minDist - dist) * 0.55
						playerPos -= n * overlap
						t.pos += n * overlap

						local relV = Vector3.new(playerVel.X - t.vel.X, 0, playerVel.Z - t.vel.Z)
						local vn = relV:Dot(n)
						if vn > 0 then
							local imp = ((1 + MARBLE_RESTITUTION) * 0.5) * vn
							playerVel = Vector3.new(playerVel.X - n.X * imp, playerVel.Y, playerVel.Z - n.Z * imp)
							t.vel = Vector3.new(t.vel.X + n.X * imp * 1.35, 2.2, t.vel.Z + n.Z * imp * 1.35)
						else
							t.vel = n * 9.0 + Vector3.new(0, 2.0, 0)
						end

						-- Target hit! Mark dying for brief knockback flight before shattering & respawning randomly!
						t.alive = false
						t.dyingTimer = 0.24
						hitAnyThisShot = true
						statHits += 1
						statStreak += 1
						local pts = isHunter and 2 or 1
						statScore += pts
						updateHudText()
						spawnBurstVFX((playerPos + t.pos) * 0.5 + Vector3.new(0, 0.2, 0), t.color, 10)
						playTone("rbxassetid://12221967", 0.45, 1.05 + math.min(statStreak, 6) * 0.08)
						if isHunter then
							showToast(string.format("🔥 อีสอยเป้าแตก! +%d แต้ม (คอมโบ x%d)", pts, statStreak), Color3.fromRGB(255, 198, 78))
						else
							showToast(string.format("💥 ชนเป้าแตก! +%d แต้ม (คอมโบ x%d)", pts, statStreak), Color3.fromRGB(120, 245, 175))
						end
					end
				end
			end
		end

		-- 2. Move knocked targets briefly before shatter
		for _, t in targets do
			if not t.alive and t.dyingTimer > 0 then
				t.vel += Vector3.new(0, -MINI_GRAVITY * sdt, 0)
				t.pos += t.vel * sdt
				if t.pos.Y < yGround then
					t.pos = Vector3.new(t.pos.X, yGround, t.pos.Z)
					t.vel = Vector3.new(t.vel.X * 0.85, 0, t.vel.Z * 0.85)
				end
			end
		end
	end

	-- Process dying targets -> shatter VFX & spawn a fresh random target somewhere else!
	local respawnCount = 0
	for i = #targets, 1, -1 do
		local t = targets[i]
		if not t.alive then
			t.dyingTimer -= dt
			if t.dyingTimer <= 0 then
				spawnBurstVFX(t.pos + Vector3.new(0, 0.2, 0), t.color, 12)
				destroyTarget(t)
				table.remove(targets, i)
				respawnCount += 1
			end
		end
	end
	for _ = 1, respawnCount do
		spawnRandomTarget(tbl, true)
	end

	-- Sync player & target visuals
	if playerShell and playerCore and playerBand then
		syncMarbleTriplet(playerShell, playerCore, playerBand, playerPos, playerRot)
	end
	for _, t in targets do
		syncMarbleTriplet(t.shell, t.core, t.band, t.pos, t.rot)
	end

	-- When player marble stops rolling (or hits safety max roll time), immediately resume aiming from where it landed!
	local grounded = playerPos.Y <= yGround + 0.04 and math.abs(playerVel.Y) < 0.5
	local horizSpeed = Vector3.new(playerVel.X, 0, playerVel.Z).Magnitude
	if phase == "Rolling" and ((grounded and horizSpeed <= STOP_SPEED) or rollElapsed >= MAX_ROLL_TIME) then
		playerPos = Vector3.new(playerPos.X, yGround, playerPos.Z)
		playerVel = Vector3.zero
		phase = "Aiming"
		if not hitAnyThisShot then
			statStreak = 0
			if isHunter then
				isHunter = false
				showToast("💨 พลาดเป้า • หลุดสถานะอี", Color3.fromRGB(235, 180, 140))
			end
			updateHudText()
		end
		autoAimTowardBestTarget(tbl)
	end
end

-- Discover & hook PracticeTablePrompt whenever Lobby_ViewingTower exists or rebuilds
local function tryHookPracticeTable()
	local tower = Workspace:FindFirstChild("Lobby_ViewingTower")
	local pt = tower and tower:FindFirstChild("PracticeTable") :: Model?
	if not pt then return end
	local prompt = pt:FindFirstChild("PracticeTablePrompt", true) :: ProximityPrompt?
	if not prompt or prompt == hookedPrompt then return end

	if promptConn then
		promptConn:Disconnect()
		promptConn = nil
	end
	hookedPrompt = prompt
	promptConn = prompt.Triggered:Connect(function(plr: Player)
		if plr ~= localPlayer then return end
		local bc = pt:GetAttribute("BoardCenter")
		local hw = tonumber(pt:GetAttribute("HalfWidth")) or 11.65
		local hd = tonumber(pt:GetAttribute("HalfDepth")) or 7.65
		local lp = pt:GetAttribute("LaunchPos")
		local hp = pt:GetAttribute("HolePos")
		local hr = tonumber(pt:GetAttribute("HoleRadius")) or 1.05
		if typeof(bc) ~= "Vector3" or typeof(lp) ~= "Vector3" or typeof(hp) ~= "Vector3" then
			return
		end
		enterPractice({
			model = pt,
			boardCenter = bc,
			halfW = hw,
			halfD = hd,
			launchPos = lp,
			holePos = hp,
			holeRadius = hr,
			prompt = prompt,
		})
	end)
end

task.spawn(function()
	while true do
		tryHookPracticeTable()
		task.wait(1.0)
	end
end)

-- Main Practice RenderStepped Loop
RunService.RenderStepped:Connect(function(dt: number)
	if not isActive then return end
	local tbl = activeTable
	if not tbl or not tbl.model.Parent then
		exitPractice()
		return
	end
	local ch = localPlayer.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not ch or not hum or hum.Health <= 0 then
		exitPractice()
		return
	end

	local cdt = math.min(dt, 0.05)
	local nowClock = os.clock()

	-- WASD aim yaw & pitch (exact MarbleClient feel!)
	if keyTurnLeft then aimYaw += cdt * 1.9 end
	if keyTurnRight then aimYaw -= cdt * 1.9 end
	if phase == "Aiming" then
		if keyPitchUp then aimPitch = math.clamp(aimPitch + cdt * 0.9, MIN_PITCH_RAD, MAX_PITCH_RAD) end
		if keyPitchDown then aimPitch = math.clamp(aimPitch - cdt * 0.9, MIN_PITCH_RAD, MAX_PITCH_RAD) end

		if isCharging then
			chargePower += chargeDir * cdt * 1.15
			if chargePower >= 1.0 then
				chargePower = 1.0
				chargeDir = -1
			elseif chargePower <= 0.1 then
				chargePower = 0.1
				chargeDir = 1
			end
		end
	elseif phase == "Rolling" then
		step3DPhysics(cdt, tbl)
	elseif phase == "HolePop" then
		holePopTimer -= cdt
		if holePopTimer <= 0 then
			-- Pop marble cleanly right beside the hole facing nearest target (just like real game!)
			local yBall = tbl.boardCenter.Y + MARBLE_RADIUS
			local ang = math.random() * math.pi * 2
			playerPos = Vector3.new(tbl.holePos.X + math.cos(ang) * 1.85, yBall, tbl.holePos.Z + math.sin(ang) * 1.85)
			playerVel = Vector3.zero
			if playerShell and playerCore and playerBand then
				syncMarbleTriplet(playerShell, playerCore, playerBand, playerPos, playerRot)
			end
			phase = "Aiming"
			autoAimTowardBestTarget(tbl)
		end
	end

	-- Power bar visual (vertical left gauge)
	local c0, _ = powerGradientColors(chargePower)
	powerFill.BackgroundColor3 = c0
	powerFill.Size = UDim2.new(1, 0, math.clamp(chargePower, 0.12, 1.0), 0)

	-- StudFlickHands pose & snap animation (exact MarbleClient feel!)
	if handRig then
		if snapTimer > 0 then
			snapTimer = math.max(0, snapTimer - cdt)
			local snapAlpha = 1 - (snapTimer / snapDuration)
			StudFlickHands.SetVisible(handRig, true)
			StudFlickHands.Pose(handRig, playerPos, lastFlatDir, lastPitch, 0, snapAlpha, playerAccent)
		elseif phase == "Aiming" then
			local chargeAlpha = isCharging and math.clamp((chargePower - 0.1) / 0.9, 0, 1) or 0
			StudFlickHands.SetVisible(handRig, true)
			StudFlickHands.Pose(handRig, playerPos, getFlatAimDir(), aimPitch, chargeAlpha, 0, playerAccent)
		else
			StudFlickHands.SetVisible(handRig, false)
		end
	end

	-- Real 3rd-Person Behind-The-Marble Camera (matching MarbleClient lines 2462-2474!)
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
		local flatDir = getFlatAimDir()
		local targetCF: CFrame
		if overviewMode then
			targetCF = CFrame.lookAt(
				tbl.boardCenter + Vector3.new(0, 17.0, -14.0),
				tbl.boardCenter + Vector3.new(0, 0, 0.5)
			)
		elseif phase == "Aiming" then
			local rightDir = flatDir:Cross(Vector3.yAxis).Unit
			local camPos = playerPos - flatDir * 7.6 + rightDir * 1.5 + Vector3.new(0, 4.1, 0)
			targetCF = CFrame.lookAt(camPos, playerPos + flatDir * 5.8 + Vector3.new(0, -0.45, 0))
		else
			local camPos = playerPos - flatDir * 8.2 + Vector3.new(0, 5.4, 0)
			targetCF = CFrame.lookAt(camPos, playerPos + flatDir * 3.4)
		end
		cam.CFrame = cam.CFrame:Lerp(targetCF, math.clamp(cdt * 8.5, 0, 1))

		-- Floating 3D StudExclamation (!) above player marble when Hunter & 3D StudHearts above targets!
		local camPosNow = cam.CFrame.Position
		if exclRig then
			if isHunter and phase ~= "HolePop" then
				local bob = math.sin(nowClock * 4.2) * 0.10
				local sway = math.sin(nowClock * 3.1) * 0.06
				local baseC = playerPos + Vector3.new(0, 1.38 + bob, 0)
				local flatLook = Vector3.new(camPosNow.X, baseC.Y, camPosNow.Z)
				if (flatLook - baseC).Magnitude < 0.05 then flatLook = baseC + Vector3.new(0, 0, 1) end
				StudExclamation.SetPivot(exclRig, CFrame.lookAt(baseC, flatLook) * CFrame.Angles(0, 0, sway))
				StudExclamation.SetVisible(exclRig, true, 0.5 + 0.5 * math.sin(nowClock * 6.5))
			else
				StudExclamation.SetVisible(exclRig, false, 0)
			end
		end

		for _, t in targets do
			if t.heartRig then
				if t.alive then
					local bob = math.sin(nowClock * 3.2 + t.id) * 0.06
					local baseC = t.pos + Vector3.new(0, 1.12 + bob, 0)
					local flatLook = Vector3.new(camPosNow.X, baseC.Y, camPosNow.Z)
					if (flatLook - baseC).Magnitude < 0.05 then flatLook = baseC + Vector3.new(0, 0, 1) end
					StudHeart.SetPivot(t.heartRig, CFrame.lookAt(baseC, flatLook))
					StudHeart.SetState(t.heartRig, true, true, 0)
				else
					StudHeart.SetState(t.heartRig, false, false, 0)
				end
			end
		end
	end

	-- Sync player rolling VFX (tapered ribbon trail, kinetic sparks, dirt dust & Hunter blaze!)
	if playerShell then
		local onGround = playerPos.Y <= (tbl.boardCenter.Y + MARBLE_RADIUS + 0.05)
		local vfxVel = (phase == "Rolling") and (playerVel * 1.4) or Vector3.zero
		MarbleVFXController.UpdatePracticeMarbleVFX(playerShell, vfxVel, isHunter, onGround, playerAccent, playerSecondary)
	end

	updateTrajectoryArc(tbl)
end)
