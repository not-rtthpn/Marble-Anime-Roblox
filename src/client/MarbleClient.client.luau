local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local camera = Workspace.CurrentCamera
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
local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local StudFlickHands = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StudFlickHands"))
local StudHeart = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StudHeart"))
local StudExclamation = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StudExclamation"))
local SkillModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkillModels"))
local FightIntroController = require(script.Parent:WaitForChild("FightIntroController"))
local MarbleVFXController = require(script.Parent:WaitForChild("MarbleVFXController"))
local GachaUIController = require(script.Parent:WaitForChild("GachaUIController"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local T = UIKit.Theme
local MatchHUDController = require(script.Parent:WaitForChild("MatchHUDController"))

pcall(function()
	SoundService.DefaultListenerLocation = Enum.ListenerLocation.Camera
end)

local audioFolder = Instance.new("Folder")
audioFolder.Name = "MarbleAudio"
audioFolder.Parent = SoundService

local audioDeviceOutput = Instance.new("AudioDeviceOutput")
audioDeviceOutput.Parent = audioFolder

local function createAudioPlayer(name: string, assetId: string, volume: number): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Volume = volume
	local ok = pcall(function()
		player.Asset = assetId
	end)
	if not ok then
		pcall(function()
			player.AssetId = assetId
		end)
	end
	player.Parent = audioFolder

	local wire = Instance.new("Wire")
	wire.Name = "Wire_" .. name
	wire.SourceInstance = player
	wire.TargetInstance = audioDeviceOutput
	wire.Parent = audioFolder
	return player
end

local sfxPlayers = {}
for name, assetId in ArenaConfig.SFXAssets do
	if name == "ClinkHard" or name == "ClinkLight" then
		continue
	end
	local vol = (name == "Shatter") and 0.82
		or ((name == "Hole" or name == "Capture" or name == "FightGong") and 0.65 or 0.45)
	sfxPlayers[name] = createAudioPlayer("SFX_" .. name, assetId, vol)
end

local HARD_CLINK_SPEED = 22
local clinkHardPool = {
	createAudioPlayer("SFX_ClinkHard_1", ArenaConfig.SFXAssets.ClinkHard, 0.7),
	createAudioPlayer("SFX_ClinkHard_2", ArenaConfig.SFXAssets.ClinkHard, 0.7),
}
local clinkLightPool = {
	createAudioPlayer("SFX_ClinkLight_1", ArenaConfig.SFXAssets.ClinkLight, 0.5),
	createAudioPlayer("SFX_ClinkLight_2", ArenaConfig.SFXAssets.ClinkLight, 0.5),
}
local clinkHardIdx = 0
local clinkLightIdx = 0
local sfxRng = Random.new()

MarbleSFX.OnClientEvent:Connect(function(sfxName: string, _pos: Vector3?, extra: any)
	if sfxName == "Clink" then
		local speed = (type(extra) == "number") and extra or 26
		local ap: AudioPlayer
		local vol: number
		local pitch: number
		if speed >= HARD_CLINK_SPEED then
			clinkHardIdx = (clinkHardIdx % #clinkHardPool) + 1
			ap = clinkHardPool[clinkHardIdx]
			local strength = math.clamp((speed - HARD_CLINK_SPEED) / 50, 0, 1)
			vol = 0.52 + strength * 0.40
			pitch = 1.10 + strength * 0.10 + sfxRng:NextNumber(-0.04, 0.06)
		else
			clinkLightIdx = (clinkLightIdx % #clinkLightPool) + 1
			ap = clinkLightPool[clinkLightIdx]
			local strength = math.clamp(speed / HARD_CLINK_SPEED, 0, 1)
			vol = 0.30 + strength * 0.38
			pitch = 1.08 + strength * 0.10 + sfxRng:NextNumber(-0.04, 0.06)
		end
		pcall(function()
			ap.Volume = vol
			ap.PlaybackSpeed = pitch
			ap.TimePosition = 0
			ap:Play()
		end)
		return
	end

	local ap = sfxPlayers[sfxName]
	if ap then
		pcall(function()
			if sfxName == "Flick" then
				if extra == "Perfect" then
					ap.PlaybackSpeed = 1.14
					ap.Volume = 0.62
				elseif extra == "Slip" then
					ap.PlaybackSpeed = 0.85
					ap.Volume = 0.36
				else
					ap.PlaybackSpeed = 1.0
					ap.Volume = 0.45
				end
			end
			ap.TimePosition = 0
			ap:Play()
		end)
	end
	if sfxName == "Shatter" then
		clinkHardIdx = (clinkHardIdx % #clinkHardPool) + 1
		local snap = clinkHardPool[clinkHardIdx]
		pcall(function()
			snap.Volume = 0.72
			snap.PlaybackSpeed = 1.28
			snap.TimePosition = 0
			snap:Play()
		end)
	end
end)

local parryBannerTimer = 0
local parryBannerLabel: TextLabel? = nil
local feintSnapOwnerKey: string? = nil

MarbleVFX.OnClientEvent:Connect(function(kind: string, pos: Vector3, payload: any)
	if typeof(pos) ~= "Vector3" then return end
	if kind == "Shatter" then
		MarbleVFXController.PlayShatter(pos, payload)
	elseif kind == "Damage" then
		MarbleVFXController.PlayDamage(pos, payload)
	elseif kind == "Portal" then
		MarbleVFXController.PlayPortal(pos, payload)
	elseif kind == "ParryReady" then
		MarbleVFXController.PlayParryReady(pos, type(payload) == "table" and payload.color or payload)
	elseif kind == "ParryResult" then
		local ok = (type(payload) == "table" and payload.success == true)
		MarbleVFXController.PlayParryResult(pos, ok)
		if parryBannerLabel then
			local who = (type(payload) == "table" and payload.name) and (tostring(payload.name) .. " • ") or ""
			if ok then
				parryBannerLabel.Text = who .. "PARRIED!"
				parryBannerLabel.TextColor3 = Color3.fromRGB(255, 236, 98)
				parryBannerLabel.TextStrokeColor3 = Color3.fromRGB(16, 86, 128)
			else
				parryBannerLabel.Text = who .. "FAIL!"
				parryBannerLabel.TextColor3 = Color3.fromRGB(255, 88, 78)
				parryBannerLabel.TextStrokeColor3 = Color3.fromRGB(82, 12, 12)
			end
			parryBannerLabel.Visible = true
			parryBannerTimer = 1.45
		end
	elseif kind == "Feint" then
		MarbleVFXController.PlayFeint(pos)
		if type(payload) == "table" and type(payload.ownerKey) == "string" then
			feintSnapOwnerKey = payload.ownerKey
		end
	elseif kind == "Skill" then
		MarbleVFXController.PlaySkillVFX(pos, payload)
	elseif kind == "FlickLaunch" then
		MarbleVFXController.PlayFlickLaunch(pos, payload)
	end
end)

local playerGui = localPlayer:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("ThaiMarbleHUD")
if oldGui then oldGui:Destroy() end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ThaiMarbleHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local responsiveScale = Instance.new("UIScale")
responsiveScale.Name = "ResponsiveScale"
responsiveScale.Scale = 1
responsiveScale.Parent = screenGui

local function updateResponsiveScale()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then return end
	responsiveScale.Scale = math.clamp(math.min(vp.X / 1100, vp.Y / 580), 0.58, 1.0)
end
updateResponsiveScale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	local cam = workspace.CurrentCamera
	if cam then
		updateResponsiveScale()
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
	end
end)

MatchHUDController.Init(screenGui)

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

local statusFrame = Instance.new("Frame")
statusFrame.Name = "StatusPill"
statusFrame.AnchorPoint = Vector2.new(0.5, 0)
statusFrame.Position = UDim2.new(0.5, 0, 0, 4)
statusFrame.Size = UDim2.new(0, 398, 0, 62)
statusFrame.ClipsDescendants = true
statusFrame.Parent = screenGui
UIKit.StyleToyPanel(statusFrame, T.SurfaceCream, 5, 2.4, T.SurfaceLip)

local statusTopBar = Instance.new("Frame")
statusTopBar.Name = "TopStrip"
statusTopBar.Size = UDim2.new(1, 0, 0, 26)
statusTopBar.BackgroundColor3 = T.HeaderRed
statusTopBar.BorderSizePixel = 0
statusTopBar.ZIndex = statusFrame.ZIndex
statusTopBar.Parent = statusFrame
UIKit.Corner(statusTopBar, 11)
UIKit.AddStudPattern(statusTopBar, Color3.new(1, 1, 1), 1, 14)

local roundTitle = Instance.new("TextLabel")
roundTitle.Name = "RoundTitle"
roundTitle.Position = UDim2.new(0, 12, 0, 2)
roundTitle.Size = UDim2.new(1, -86, 0, 22)
roundTitle.BackgroundTransparency = 1
roundTitle.Font = Enum.Font.GothamBlack
roundTitle.TextSize = 14
roundTitle.TextColor3 = T.TextLight
roundTitle.TextStrokeColor3 = T.Outline
roundTitle.TextStrokeTransparency = 0.25
roundTitle.TextXAlignment = Enum.TextXAlignment.Left
roundTitle.Text = "รอบที่ 1 • รอเริ่ม"
roundTitle.ZIndex = 2
roundTitle.Parent = statusFrame

local phaseDesc = Instance.new("TextLabel")
phaseDesc.Name = "PhaseDesc"
phaseDesc.Position = UDim2.new(0, 12, 0, 30)
phaseDesc.Size = UDim2.new(1, -86, 0, 24)
phaseDesc.BackgroundTransparency = 1
phaseDesc.Font = Enum.Font.GothamBold
phaseDesc.TextSize = 12
phaseDesc.TextColor3 = T.TextLight
phaseDesc.TextXAlignment = Enum.TextXAlignment.Left
phaseDesc.TextTruncate = Enum.TextTruncate.AtEnd
phaseDesc.Text = "เตรียมพร้อม..."
phaseDesc.ZIndex = 2
phaseDesc.Parent = statusFrame

local timerBadge = Instance.new("TextLabel")
timerBadge.Name = "TimerBadge"
timerBadge.AnchorPoint = Vector2.new(1, 0.5)
timerBadge.Position = UDim2.new(1, -10, 0.5, -1)
timerBadge.Size = UDim2.new(0, 58, 0, 42)
timerBadge.BackgroundColor3 = T.ToyYellow
timerBadge.Font = Enum.Font.GothamBlack
timerBadge.TextSize = 21
timerBadge.TextColor3 = T.TextDark
timerBadge.Text = "10"
timerBadge.ZIndex = 3
timerBadge.Parent = statusFrame
UIKit.StyleToyPanel(timerBadge, T.ToyYellow, 10, 2.4, T.ToyYellowLip)
UIKit.AddGloss(timerBadge, 10, 0.72)

local hunterBanner = Instance.new("TextLabel")
hunterBanner.Name = "HunterBanner"
hunterBanner.AnchorPoint = Vector2.new(0.5, 0)
hunterBanner.Position = UDim2.new(0.5, 0, 0, 96)
hunterBanner.Size = UDim2.new(0, 326, 0, 30)
hunterBanner.BackgroundColor3 = T.HeaderRed
hunterBanner.Font = Enum.Font.GothamBlack
hunterBanner.TextSize = 13
hunterBanner.TextColor3 = T.TextLight
hunterBanner.TextStrokeColor3 = T.Outline
hunterBanner.TextStrokeTransparency = 0.25
hunterBanner.Text = "เป็นอี! ไล่ยิงคนอื่น (พลาด = ต้องลงหลุมใหม่)"
hunterBanner.Visible = false
hunterBanner.Parent = screenGui
UIKit.StyleToyPanel(hunterBanner, T.HeaderRed, 9, 2.4, T.HeaderRedLip)
UIKit.AddGloss(hunterBanner, 9, 0.74)

-- Personal Frameless 3D Stud Hearts (visible when alive and NOT hunter)
local heartsHud = Instance.new("Frame")
heartsHud.Name = "HeartsHUD"
heartsHud.AnchorPoint = Vector2.new(0.5, 0)
heartsHud.Position = UDim2.new(0.5, 0, 0, 94)
heartsHud.Size = UDim2.new(0, 154, 0, 44)
heartsHud.BackgroundTransparency = 1
heartsHud.BorderSizePixel = 0
heartsHud.Visible = false
heartsHud.Parent = screenGui

local heartsHudLayout = Instance.new("UIListLayout")
heartsHudLayout.FillDirection = Enum.FillDirection.Horizontal
heartsHudLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
heartsHudLayout.VerticalAlignment = Enum.VerticalAlignment.Center
heartsHudLayout.Padding = UDim.new(0, 4)
heartsHudLayout.Parent = heartsHud

local hudHeartRigs: { StudHeart.HeartRig } = {}
local hudHeartViewports: { ViewportFrame } = {}
local maxHeartsCfg = ArenaConfig.MaxHearts or 3
for i = 1, maxHeartsCfg do
	local vp = Instance.new("ViewportFrame")
	vp.Name = "StudHeartVP_" .. i
	vp.LayoutOrder = i
	vp.Size = UDim2.fromOffset(48, 44)
	vp.BackgroundTransparency = 1
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(168, 160, 165)
	vp.LightColor = Color3.fromRGB(255, 250, 246)
	vp.LightDirection = Vector3.new(-0.45, -0.70, 0.55)
	vp.Parent = heartsHud

	local vpCam = Instance.new("Camera")
	vpCam.FieldOfView = 40
	vpCam.CFrame = CFrame.lookAt(Vector3.new(0.42, 0.24, -2.05), Vector3.new(0, 0.02, 0))
	vpCam.Parent = vp
	vp.CurrentCamera = vpCam

	local rig = StudHeart.Create(vp, 1.0, true)
	hudHeartRigs[i] = rig
	hudHeartViewports[i] = vp
end

local boardFrame = Instance.new("Frame")
boardFrame.Name = "Scoreboard"
boardFrame.AnchorPoint = Vector2.new(1, 0)
boardFrame.Position = UDim2.new(1, -12, 0, 6)
boardFrame.Size = UDim2.new(0, 206, 0, 130)
boardFrame.ClipsDescendants = true
boardFrame.Visible = false
boardFrame.Parent = screenGui
UIKit.StyleToyPanel(boardFrame, T.SurfaceCream, 5, 2.2, T.SurfaceLip)

local boardTop = Instance.new("Frame")
boardTop.Size = UDim2.new(1, 0, 0, 24)
boardTop.BackgroundColor3 = T.ToyBlue
boardTop.BorderSizePixel = 0
boardTop.Parent = boardFrame
UIKit.Corner(boardTop, 10)
UIKit.AddStudPattern(boardTop, Color3.new(1, 1, 1), 1, 8)

local boardHeader = Instance.new("TextLabel")
boardHeader.Position = UDim2.new(0, 10, 0, 2)
boardHeader.Size = UDim2.new(1, -20, 0, 20)
boardHeader.BackgroundTransparency = 1
boardHeader.Font = Enum.Font.GothamBlack
boardHeader.TextSize = 11
boardHeader.TextColor3 = T.TextLight
boardHeader.TextStrokeColor3 = T.Outline
boardHeader.TextStrokeTransparency = 0.3
boardHeader.TextXAlignment = Enum.TextXAlignment.Left
boardHeader.Text = "ลำดับ • เหลือคนสุดท้ายชนะ"
boardHeader.ZIndex = 2
boardHeader.Parent = boardFrame

local boardList = Instance.new("Frame")
boardList.Name = "List"
boardList.Position = UDim2.new(0, 8, 0, 26)
boardList.Size = UDim2.new(1, -16, 1, -32)
boardList.BackgroundTransparency = 1
boardList.Parent = boardFrame

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 3)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = boardList

local powerContainer = Instance.new("Frame")
powerContainer.Name = "PowerGauge"
powerContainer.AnchorPoint = Vector2.new(0, 0.5)
powerContainer.Position = UDim2.new(0, 20, 0.54, 0)
powerContainer.Size = UDim2.new(0, 42, 0, 224)
powerContainer.BackgroundColor3 = Color3.fromRGB(246, 249, 255)
powerContainer.BorderSizePixel = 0
powerContainer.Visible = false
powerContainer.Parent = screenGui
makeCorner(powerContainer, 21)
makeStroke(powerContainer, T.Outline, 3, 0)

local powerTrack = Instance.new("Frame")
powerTrack.Name = "Track"
powerTrack.Position = UDim2.fromOffset(5, 5)
powerTrack.Size = UDim2.new(1, -10, 1, -10)
powerTrack.BackgroundColor3 = Color3.fromRGB(220, 224, 234)
powerTrack.BorderSizePixel = 0
powerTrack.ClipsDescendants = true
powerTrack.Parent = powerContainer
makeCorner(powerTrack, 16)

local trackGrad = Instance.new("UIGradient")
trackGrad.Rotation = 0
trackGrad.Color = ColorSequence.new(Color3.fromRGB(194, 200, 214), Color3.fromRGB(238, 242, 248))
trackGrad.Parent = powerTrack

local powerFill = Instance.new("Frame")
powerFill.Name = "Fill"
powerFill.AnchorPoint = Vector2.new(0.5, 1)
powerFill.Position = UDim2.new(0.5, 0, 1, 0)
powerFill.Size = UDim2.new(1, 0, 0.35, 0)
powerFill.BackgroundColor3 = Color3.new(1, 1, 1)
powerFill.BorderSizePixel = 0
powerFill.Parent = powerTrack
makeCorner(powerFill, 16)

local powerFillGradient = Instance.new("UIGradient")
powerFillGradient.Name = "FillGradient"
powerFillGradient.Rotation = 0
powerFillGradient.Color = ColorSequence.new(Color3.fromRGB(108, 250, 208), Color3.fromRGB(34, 196, 236))
powerFillGradient.Parent = powerFill

local shineStrip = Instance.new("Frame")
shineStrip.Name = "GlassShine"
shineStrip.Position = UDim2.new(0.16, 0, 0, 6)
shineStrip.Size = UDim2.new(0.24, 0, 1, -12)
shineStrip.BackgroundColor3 = Color3.new(1, 1, 1)
shineStrip.BackgroundTransparency = 0.52
shineStrip.BorderSizePixel = 0
shineStrip.ZIndex = 3
shineStrip.Parent = powerFill
makeCorner(shineStrip, 8)

local topHighlight = Instance.new("Frame")
topHighlight.Name = "TopHighlight"
topHighlight.Position = UDim2.new(0.18, 0, 0, 6)
topHighlight.Size = UDim2.new(0.32, 0, 0, 14)
topHighlight.BackgroundColor3 = Color3.new(1, 1, 1)
topHighlight.BackgroundTransparency = 0.32
topHighlight.BorderSizePixel = 0
topHighlight.ZIndex = 4
topHighlight.Parent = powerFill
makeCorner(topHighlight, 7)

local boltIcon = Instance.new("TextLabel")
boltIcon.Name = "BoltIcon"
boltIcon.AnchorPoint = Vector2.new(0.5, 1)
boltIcon.Position = UDim2.new(0.5, 0, 1, -5)
boltIcon.Size = UDim2.new(1, 0, 0, 24)
boltIcon.BackgroundTransparency = 1
boltIcon.Font = Enum.Font.GothamBlack
boltIcon.TextSize = 18
boltIcon.TextColor3 = Color3.new(1, 1, 1)
boltIcon.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
boltIcon.TextStrokeTransparency = 0.72
boltIcon.Text = "⚡"
boltIcon.ZIndex = 5
boltIcon.Parent = powerTrack

local hintPill = Instance.new("Frame")
hintPill.Name = "HintPill"
hintPill.AnchorPoint = Vector2.new(0.5, 1)
hintPill.Position = UDim2.new(0.5, 0, 1, -12)
hintPill.Size = UDim2.new(0, 410, 0, 28)
hintPill.Parent = screenGui
UIKit.StyleToyPanel(hintPill, T.SurfaceCream, 5, 2.0, T.SurfaceLip)

local hintLabel = Instance.new("TextLabel")
hintLabel.Name = "HintLabel"
hintLabel.Position = UDim2.new(0, 10, 0, 0)
hintLabel.Size = UDim2.new(1, -20, 1, -2)
hintLabel.BackgroundTransparency = 1
hintLabel.Font = Enum.Font.GothamBlack
hintLabel.TextSize = 12
hintLabel.TextColor3 = T.TextLight
hintLabel.Text = "ลากจอเพื่อเล็ง • กดค้างเพื่อชาร์จแรงดีด"
hintLabel.Parent = hintPill
hintPill.Visible = false

local flickButton = Instance.new("TextButton")
flickButton.Name = "FlickButton"
flickButton.AnchorPoint = Vector2.new(1, 1)
flickButton.Position = UDim2.new(1, -14, 1, -14)
flickButton.Size = UDim2.new(0, 162, 0, 74)
flickButton.Font = Enum.Font.GothamBlack
flickButton.TextSize = 17
flickButton.TextColor3 = T.TextLight
flickButton.TextStrokeColor3 = T.Outline
flickButton.TextStrokeTransparency = 0.25
flickButton.Text = "กดค้างเพื่อดีด"
flickButton.Visible = false
flickButton.Parent = screenGui
UIKit.StyleToyButton(flickButton, T.ToyOrange, T.ToyOrangeLip, 16, 6)

local overviewBtn = Instance.new("TextButton")
overviewBtn.Name = "OverviewButton"
overviewBtn.AnchorPoint = Vector2.new(1, 1)
overviewBtn.Position = UDim2.new(1, -14, 1, -98)
overviewBtn.Size = UDim2.new(0, 104, 0, 40)
overviewBtn.Font = Enum.Font.GothamBlack
overviewBtn.TextSize = 13
overviewBtn.TextColor3 = T.TextLight
overviewBtn.Text = "มุมสูง"
overviewBtn.Visible = false
overviewBtn.Parent = screenGui
UIKit.StyleToyButton(overviewBtn, T.SurfaceWarm, T.SurfaceLip, 4, 3)

-- Feint Button (ยิงหลอก - shown on active player's turn to bait opponent Parry!)
local feintButton = Instance.new("TextButton")
feintButton.Name = "FeintButton"
feintButton.AnchorPoint = Vector2.new(1, 1)
feintButton.Position = UDim2.new(1, -186, 1, -14)
feintButton.Size = UDim2.new(0, 138, 0, 62)
feintButton.Font = Enum.Font.GothamBlack
feintButton.TextSize = 14
feintButton.TextColor3 = T.TextLight
feintButton.TextStrokeColor3 = T.Outline
feintButton.TextStrokeTransparency = 0.25
feintButton.Text = "ยิงหลอก [F]"
feintButton.Visible = false
feintButton.Parent = screenGui
UIKit.StyleToyButton(feintButton, T.ToyPurple, T.ToyPurpleLip, 14, 5)

-- Anime Skill Widget (Frameless 3D Stud ViewportFrame + Compact Toy Action Button)
local skillWidget = Instance.new("TextButton")
skillWidget.Name = "SkillButton"
skillWidget.AnchorPoint = Vector2.new(1, 1)
skillWidget.Position = UDim2.new(1, -126, 1, -98)
skillWidget.Size = UDim2.new(0, 198, 0, 64)
skillWidget.Text = ""
skillWidget.Visible = false
skillWidget.Parent = screenGui
UIKit.StyleToyButton(skillWidget, T.SurfaceWarm, T.SurfaceLip, 5, 4)
local skillStroke = skillWidget:FindFirstChildOfClass("UIStroke") :: UIStroke
skillStroke.Thickness = 2.8

local skillViewport = Instance.new("ViewportFrame")
skillViewport.Name = "StudSkillVP"
skillViewport.AnchorPoint = Vector2.new(0, 0.5)
skillViewport.Position = UDim2.new(0, -6, 0.5, 0)
skillViewport.Size = UDim2.fromOffset(72, 72)
skillViewport.BackgroundTransparency = 1
skillViewport.BorderSizePixel = 0
skillViewport.Ambient = Color3.fromRGB(178, 174, 178)
skillViewport.LightColor = Color3.fromRGB(255, 250, 242)
skillViewport.LightDirection = Vector3.new(-0.45, -0.75, 0.50)
skillViewport.Parent = skillWidget

local skillVpCam = Instance.new("Camera")
skillVpCam.FieldOfView = 42
skillVpCam.CFrame = CFrame.lookAt(Vector3.new(1.55, 1.35, -2.55), Vector3.new(0, 0.05, 0))
skillVpCam.Parent = skillViewport
skillViewport.CurrentCamera = skillVpCam

local hudSkillId = "CrimsonDrive"
local hudSkillRig: SkillModels.SkillRig = SkillModels.Create(hudSkillId, skillViewport, 1.0, true)

local skillTitleLbl = Instance.new("TextLabel")
skillTitleLbl.Name = "SkillTitle"
skillTitleLbl.Position = UDim2.new(0, 66, 0, 8)
skillTitleLbl.Size = UDim2.new(1, -74, 0, 22)
skillTitleLbl.BackgroundTransparency = 1
skillTitleLbl.Font = Enum.Font.GothamBlack
skillTitleLbl.TextSize = 14
skillTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
skillTitleLbl.TextColor3 = T.TextLight
skillTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
skillTitleLbl.Text = "คริมสันไดรฟ์"
skillTitleLbl.ZIndex = 2
skillTitleLbl.Parent = skillWidget

local skillStateLbl = Instance.new("TextLabel")
skillStateLbl.Name = "SkillState"
skillStateLbl.Position = UDim2.new(0, 66, 0, 31)
skillStateLbl.Size = UDim2.new(1, -74, 0, 22)
skillStateLbl.BackgroundTransparency = 1
skillStateLbl.Font = Enum.Font.GothamBlack
skillStateLbl.TextSize = 11
skillStateLbl.TextXAlignment = Enum.TextXAlignment.Left
skillStateLbl.TextColor3 = Color3.fromRGB(92, 232, 142)
skillStateLbl.Text = "พร้อมใช้ [E]"
skillStateLbl.ZIndex = 2
skillStateLbl.Parent = skillWidget

local curveDirBtn = Instance.new("TextButton")
curveDirBtn.Name = "CurveDirectionButton"
curveDirBtn.AnchorPoint = Vector2.new(1, 1)
curveDirBtn.Position = UDim2.new(1, -126, 1, -156)
curveDirBtn.Size = UDim2.new(0, 148, 0, 32)
curveDirBtn.Font = Enum.Font.GothamBlack
curveDirBtn.TextSize = 12
curveDirBtn.TextColor3 = T.TextLight
curveDirBtn.Text = "ปั่นโค้งซ้าย [Q]"
curveDirBtn.Visible = false
curveDirBtn.Parent = screenGui
UIKit.StyleToyButton(curveDirBtn, T.ToyBlue, T.ToyBlueLip, 9, 3)

-- Top-left Compact 6-Marble Pattern & Bound Skill Selector (Style A Toy Tray)
local styleBar = Instance.new("Frame")
styleBar.Name = "MarbleStyleBar"
styleBar.Position = UDim2.new(0, 14, 0, 64)
styleBar.Size = UDim2.new(0, 262, 0, 58)
styleBar.Parent = screenGui
UIKit.StyleToyPanel(styleBar, T.SurfaceCream, 5, 2.2, T.SurfaceLip)

local styleBarTitle = Instance.new("TextLabel")
styleBarTitle.Name = "Label"
styleBarTitle.Position = UDim2.new(0, 10, 0, 4)
styleBarTitle.Size = UDim2.new(1, -20, 0, 16)
styleBarTitle.BackgroundTransparency = 1
styleBarTitle.Font = Enum.Font.GothamBlack
styleBarTitle.TextSize = 11
styleBarTitle.TextXAlignment = Enum.TextXAlignment.Left
styleBarTitle.TextColor3 = T.TextLight
styleBarTitle.Text = "ลายลูกแก้ว • คริมสันไดรฟ์"
styleBarTitle.Parent = styleBar

local styleDotsHolder = Instance.new("Frame")
styleDotsHolder.Name = "Dots"
styleDotsHolder.Position = UDim2.new(0, 10, 0, 23)
styleDotsHolder.Size = UDim2.new(1, -20, 0, 28)
styleDotsHolder.BackgroundTransparency = 1
styleDotsHolder.Parent = styleBar

local styleDotsLayout = Instance.new("UIListLayout")
styleDotsLayout.FillDirection = Enum.FillDirection.Horizontal
styleDotsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
styleDotsLayout.Padding = UDim.new(0, 8)
styleDotsLayout.Parent = styleDotsHolder

local styleDotButtons: { TextButton } = {}
local styleDotStrokes: { UIStroke } = {}
local styleDotLocks: { Frame } = {}
for idx = 1, #ArenaConfig.MarbleStyles do
	local stInfo = ArenaConfig.MarbleStyles[idx]
	local btn = Instance.new("TextButton")
	btn.Name = "StyleDot_" .. idx
	btn.LayoutOrder = idx
	btn.Size = UDim2.fromOffset(27, 27)
	btn.BackgroundColor3 = stInfo and stInfo.primary or Color3.new(1, 1, 1)
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.Parent = styleDotsHolder
	makeCorner(btn, 14)

	local coreDot = Instance.new("Frame")
	coreDot.AnchorPoint = Vector2.new(0.5, 0.5)
	coreDot.Position = UDim2.fromScale(0.5, 0.5)
	coreDot.Size = UDim2.fromOffset(11, 11)
	coreDot.BackgroundColor3 = stInfo and stInfo.secondary or Color3.new(1, 1, 1)
	coreDot.BorderSizePixel = 0
	coreDot.Parent = btn
	makeCorner(coreDot, 6)

	local lockLbl = Instance.new("Frame")
	lockLbl.Name = "LockBadge"
	lockLbl.Size = UDim2.fromScale(1, 1)
	lockLbl.BackgroundColor3 = Color3.fromRGB(28, 22, 18)
	lockLbl.BackgroundTransparency = 0.42
	lockLbl.BorderSizePixel = 0
	lockLbl.Visible = (idx ~= 1)
	lockLbl.Parent = btn
	makeCorner(lockLbl, 14)
	UIKit.MakeIcon("lock", 13, T.ToyYellow, lockLbl, 4).Position = UDim2.fromScale(0.5, 0.5)

	local st = Instance.new("UIStroke")
	st.Color = (idx == 1) and T.ToyYellow or T.Outline
	st.Thickness = (idx == 1) and 3 or 1.8
	st.Transparency = 0
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = btn

	btn.Activated:Connect(function()
		if GachaUIController.IsMarbleOwned(idx) then
			ActivateSkill:FireServer("SelectStyle", idx)
		else
			GachaUIController.OpenModal("Gacha")
		end
	end)
	styleDotButtons[idx] = btn
	styleDotStrokes[idx] = st
	styleDotLocks[idx] = lockLbl
end

local function refreshStyleDotLocks()
	for idx = 1, #ArenaConfig.MarbleStyles do
		local owned = GachaUIController.IsMarbleOwned(idx)
		styleDotLocks[idx].Visible = not owned
		styleDotButtons[idx].BackgroundTransparency = owned and 0 or 0.48
	end
end

GachaUIController.Init(
	screenGui,
	function()
		refreshStyleDotLocks()
	end,
	function()
		clinkLightIdx = (clinkLightIdx % #clinkLightPool) + 1
		local ap = clinkLightPool[clinkLightIdx]
		ap.Volume = 0.22
		pcall(function()
			ap.PlaybackSpeed = 1.28 + sfxRng:NextNumber(-0.08, 0.08)
			ap.TimePosition = 0
			ap:Play()
		end)
	end,
	function(rarity: string)
		local ap = (rarity == "Legendary" or rarity == "Epic") and sfxPlayers.FightGong or sfxPlayers.Capture
		if ap then
			pcall(function()
				ap.TimePosition = 0
				ap:Play()
			end)
		end
	end
)
refreshStyleDotLocks()

-- Parry Button (ปัดป้อง - Classic Stud Toy blue 3D button)
local parryButton = Instance.new("TextButton")
parryButton.Name = "ParryButton"
parryButton.AnchorPoint = Vector2.new(1, 1)
parryButton.Position = UDim2.new(1, -14, 1, -14)
parryButton.Size = UDim2.new(0, 178, 0, 74)
parryButton.Font = Enum.Font.GothamBlack
parryButton.TextSize = 16
parryButton.TextColor3 = T.TextLight
parryButton.TextStrokeColor3 = T.Outline
parryButton.TextStrokeTransparency = 0.25
parryButton.Text = "ปัดป้อง [E]"
parryButton.Visible = false
parryButton.Parent = screenGui
UIKit.StyleToyButton(parryButton, T.ToyBlue, T.ToyBlueLip, 16, 6)

-- Dramatic Center-Screen PARRIED! / FAIL! Callout Banner
local parryCallout = Instance.new("TextLabel")
parryCallout.Name = "ParryCallout"
parryCallout.AnchorPoint = Vector2.new(0.5, 0.5)
parryCallout.Position = UDim2.new(0.5, 0, 0.30, 0)
parryCallout.Size = UDim2.new(0.75, 0, 0, 72)
parryCallout.BackgroundTransparency = 1
parryCallout.Font = Enum.Font.GothamBlack
parryCallout.TextSize = 44
parryCallout.TextColor3 = Color3.fromRGB(255, 236, 98)
parryCallout.TextStrokeColor3 = Color3.fromRGB(16, 86, 128)
parryCallout.TextStrokeTransparency = 0
parryCallout.Text = "PARRIED!"
parryCallout.Visible = false
parryCallout.ZIndex = 25
parryCallout.Parent = screenGui
parryBannerLabel = parryCallout

-- Map Selection / Voting Overlay (Style A Classic Stud Toy)
local mapVoteOverlay = Instance.new("Frame")
mapVoteOverlay.Name = "MapVoteOverlay"
mapVoteOverlay.AnchorPoint = Vector2.new(0.5, 0.5)
mapVoteOverlay.Position = UDim2.new(0.5, 0, 0.52, 0)
mapVoteOverlay.Size = UDim2.new(0, 566, 0, 268)
mapVoteOverlay.ClipsDescendants = true
mapVoteOverlay.Visible = false
mapVoteOverlay.ZIndex = 20
mapVoteOverlay.Parent = screenGui
UIKit.StyleToyPanel(mapVoteOverlay, T.SurfaceCream, 5, 2.6, T.SurfaceLip)

local voteHeaderBar = Instance.new("Frame")
voteHeaderBar.Size = UDim2.new(1, 0, 0, 48)
voteHeaderBar.BackgroundColor3 = T.HeaderRed
voteHeaderBar.BorderSizePixel = 0
voteHeaderBar.ZIndex = 21
voteHeaderBar.Parent = mapVoteOverlay
UIKit.Corner(voteHeaderBar, 13)
UIKit.AddStudPattern(voteHeaderBar, Color3.new(1, 1, 1), 2, 16)
UIKit.AddGloss(voteHeaderBar, 13, 0.80)

local mapVoteTitle = Instance.new("TextLabel")
mapVoteTitle.Name = "Title"
mapVoteTitle.Position = UDim2.new(0, 18, 0, 10)
mapVoteTitle.Size = UDim2.new(1, -36, 0, 28)
mapVoteTitle.BackgroundTransparency = 1
mapVoteTitle.Font = Enum.Font.GothamBlack
mapVoteTitle.TextSize = 20
mapVoteTitle.TextColor3 = T.TextLight
mapVoteTitle.TextStrokeColor3 = T.Outline
mapVoteTitle.TextStrokeTransparency = 0.25
mapVoteTitle.TextXAlignment = Enum.TextXAlignment.Left
mapVoteTitle.Text = "เลือกแมพที่จะเล่น"
mapVoteTitle.ZIndex = 22
mapVoteTitle.Parent = mapVoteOverlay

local mapVoteSub = Instance.new("TextLabel")
mapVoteSub.Name = "Subtitle"
mapVoteSub.Position = UDim2.new(0, 18, 0, 54)
mapVoteSub.Size = UDim2.new(1, -36, 0, 18)
mapVoteSub.BackgroundTransparency = 1
mapVoteSub.Font = Enum.Font.GothamBold
mapVoteSub.TextSize = 12
mapVoteSub.TextColor3 = T.TextMuted
mapVoteSub.TextXAlignment = Enum.TextXAlignment.Left
mapVoteSub.Text = "กดเลือกแมพที่ต้องการ • หมดเวลาจะโหลดแมพที่คะแนนโหวตสูงสุด"
mapVoteSub.ZIndex = 21
mapVoteSub.Parent = mapVoteOverlay

local mapVoteCards = Instance.new("Frame")
mapVoteCards.Name = "Cards"
mapVoteCards.Position = UDim2.new(0, 16, 0, 78)
mapVoteCards.Size = UDim2.new(1, -32, 1, -94)
mapVoteCards.BackgroundTransparency = 1
mapVoteCards.ZIndex = 21
mapVoteCards.Parent = mapVoteOverlay

local mapVoteLayout = Instance.new("UIListLayout")
mapVoteLayout.FillDirection = Enum.FillDirection.Horizontal
mapVoteLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
mapVoteLayout.VerticalAlignment = Enum.VerticalAlignment.Center
mapVoteLayout.Padding = UDim.new(0, 14)
mapVoteLayout.Parent = mapVoteCards

local studioSoloBtn = UIKit.MakeToyButton({
	name = "StudioSoloButton",
	parent = screenGui,
	anchorPoint = Vector2.new(0.5, 1),
	position = UDim2.new(0.5, 0, 1, -18),
	size = UDim2.new(0, 272, 0, 46),
	faceColor = T.ToyGreen,
	lipColor = T.ToyGreenLip,
	text = "เล่นกับบอท (1 คน + 2 บอท)",
	textSize = 14,
	radius = 12,
	lipPx = 5,
	zIndex = 22,
})
studioSoloBtn.Visible = false

studioSoloBtn.Activated:Connect(function()
	RequestStudioSolo:FireServer()
end)

-- NDS-style Spectator Close-up Bar (Style A Classic Stud Toy)
local spectateOpenBtn = UIKit.MakeToyButton({
	name = "SpectateOpenButton",
	parent = screenGui,
	anchorPoint = Vector2.new(0.5, 1),
	position = UDim2.new(0.5, 0, 1, -16),
	size = UDim2.new(0, 212, 0, 44),
	faceColor = T.ToyBlue,
	lipColor = T.ToyBlueLip,
	text = "ส่องผู้เล่นมุมใกล้ [V]",
	textSize = 13,
	icon = "eye",
	iconSize = 18,
	radius = 12,
	lipPx = 5,
	zIndex = 20,
})
spectateOpenBtn.Visible = false

local spectateBar = Instance.new("Frame")
spectateBar.Name = "SpectateControlsBar"
spectateBar.AnchorPoint = Vector2.new(0.5, 1)
spectateBar.Position = UDim2.new(0.5, 0, 1, -16)
spectateBar.Size = UDim2.new(0, 418, 0, 48)
spectateBar.Visible = false
spectateBar.ZIndex = 20
spectateBar.Parent = screenGui
UIKit.StyleToyPanel(spectateBar, T.SurfaceCream, 5, 2.4, T.SurfaceLip)

local specPrevBtn = UIKit.MakeToyButton({
	name = "PrevButton",
	parent = spectateBar,
	anchorPoint = Vector2.new(0, 0.5),
	position = UDim2.new(0, 8, 0.5, -1),
	size = UDim2.fromOffset(36, 32),
	faceColor = T.ToyYellow,
	lipColor = T.ToyYellowLip,
	textColor = T.TextDark,
	text = "",
	icon = "arrowL",
	iconSize = 16,
	radius = 8,
	lipPx = 3,
	zIndex = 21,
})

local specTargetLbl = Instance.new("TextLabel")
specTargetLbl.Name = "TargetLabel"
specTargetLbl.Position = UDim2.fromOffset(50, 0)
specTargetLbl.Size = UDim2.fromOffset(208, 44)
specTargetLbl.BackgroundTransparency = 1
specTargetLbl.Font = Enum.Font.GothamBlack
specTargetLbl.TextSize = 13
specTargetLbl.TextTruncate = Enum.TextTruncate.AtEnd
specTargetLbl.TextColor3 = T.TextLight
specTargetLbl.Text = "กำลังส่อง..."
specTargetLbl.ZIndex = 21
specTargetLbl.Parent = spectateBar

local specNextBtn = UIKit.MakeToyButton({
	name = "NextButton",
	parent = spectateBar,
	anchorPoint = Vector2.new(0, 0.5),
	position = UDim2.new(0, 264, 0.5, -1),
	size = UDim2.fromOffset(36, 32),
	faceColor = T.ToyYellow,
	lipColor = T.ToyYellowLip,
	textColor = T.TextDark,
	text = "",
	icon = "arrowR",
	iconSize = 16,
	radius = 8,
	lipPx = 3,
	zIndex = 21,
})

local specExitBtn = UIKit.MakeToyButton({
	name = "ReturnSalaButton",
	parent = spectateBar,
	anchorPoint = Vector2.new(1, 0.5),
	position = UDim2.new(1, -8, 0.5, -1),
	size = UDim2.fromOffset(102, 32),
	faceColor = T.HeaderRed,
	lipColor = T.HeaderRedLip,
	text = "กลับศาลา",
	textSize = 12,
	radius = 8,
	lipPx = 3,
	zIndex = 21,
})

local aimFolder = Instance.new("Folder")
aimFolder.Name = "ClientAimVisuals"
aimFolder.Parent = Workspace

local ARC_DASH_COUNT = 6
local ARC_DASH_LEN = 0.46
local ARC_MAX_DIST = 6.2

local function makeDashPart(name: string, thickness: number, length: number, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromRGB(20, 175, 200)
	p.Transparency = transparency
	p.Size = Vector3.new(thickness, thickness, length)
	p.CFrame = CFrame.new(0, -100, 0)
	p.Parent = aimFolder
	return p
end

local arcDashes: { Part } = {}
for i = 1, ARC_DASH_COUNT do
	arcDashes[i] = makeDashPart("ArcDash_" .. i, 0.20, ARC_DASH_LEN, 1)
end

local function makeHollowRing(name: string, sizeStud: number, strokePx: number, color: Color3): (Part, UIStroke)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(sizeStud, 0.05, sizeStud)
	p.CFrame = CFrame.new(0, -100, 0)
	p.Parent = aimFolder

	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(128, 128)
	sg.LightInfluence = 0
	sg.AlwaysOnTop = false
	sg.Enabled = false
	sg.Parent = p

	local circle = Instance.new("Frame")
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromOffset(104, 104)
	circle.BackgroundColor3 = color
	circle.BackgroundTransparency = 0.85
	circle.BorderSizePixel = 0
	circle.Parent = sg
	makeCorner(circle, 52)

	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = strokePx
	stroke.Transparency = 0.1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = circle

	return p, stroke
end

local groundShadowRing, groundShadowStroke = makeHollowRing("GroundShadowRing", 1.25, 4, Color3.fromRGB(36, 28, 20))
local groundShadowGui = groundShadowRing:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
local groundShadowCircle = groundShadowGui:FindFirstChildOfClass("Frame") :: Frame
groundShadowCircle.BackgroundColor3 = Color3.fromRGB(36, 28, 20)
groundShadowCircle.BackgroundTransparency = 0.50
groundShadowStroke.Transparency = 0.45

local activeHighlight = Instance.new("Highlight")
activeHighlight.Name = "ActiveMarbleHighlight"
activeHighlight.FillTransparency = 0.85
activeHighlight.OutlineTransparency = 0.0
activeHighlight.OutlineColor = Color3.fromRGB(255, 238, 120)
activeHighlight.FillColor = Color3.fromRGB(255, 255, 255)
activeHighlight.Enabled = false
activeHighlight.Parent = aimFolder

local function hideArcVisuals()
	for _, d in arcDashes do
		d.Transparency = 1
	end
end

type HandTrack = {
	rig: StudFlickHands.HandRig,
	wasHovering: boolean,
	snapTimer: number,
	lastPos: Vector3,
	lastFlatDir: Vector3,
	lastPitch: number,
	accent: Color3,
}

local handTracks: { [string]: HandTrack } = {}
local SNAP_DURATION = 0.28

local function hideAllFlickHands()
	for _, tr in handTracks do
		tr.wasHovering = false
		tr.snapTimer = 0
		StudFlickHands.SetVisible(tr.rig, false)
	end
end

type MarbleTag = {
	exclamationRig: StudExclamation.ExclamationRig,
	heartRigs: { StudHeart.HeartRig },
	lastHearts: number,
	flashTimer: number,
}
local marbleTags: { [string]: MarbleTag } = {}

local function getOrCreateMarbleTag(key: string): MarbleTag
	local existing = marbleTags[key]
	if existing and existing.exclamationRig.model.Parent then
		return existing
	end

	-- 3D Sculta-sculpted Classic Stud "!" overhead indicator when player is Hunter ("อี")
	local exclamationRig = StudExclamation.Create(aimFolder, 1.05)
	exclamationRig.model.Name = "StudExclamation3D_" .. key
	StudExclamation.SetVisible(exclamationRig, false, 0)

	-- 3 Frameless floating 3D Stud Heart models above each non-hunter marble
	local rigs: { StudHeart.HeartRig } = {}
	for i = 1, (ArenaConfig.MaxHearts or 3) do
		local rig = StudHeart.Create(aimFolder, 0.36, false)
		rig.model.Name = "StudHeart3D_" .. key .. "_" .. i
		StudHeart.SetState(rig, false, true, 0)
		rigs[i] = rig
	end

	local tag: MarbleTag = {
		exclamationRig = exclamationRig,
		heartRigs = rigs,
		lastHearts = ArenaConfig.MaxHearts or 3,
		flashTimer = 0,
	}
	marbleTags[key] = tag
	return tag
end

local function hideAllMarbleTags()
	for _, tag in marbleTags do
		StudExclamation.SetVisible(tag.exclamationRig, false, 0)
		for _, rig in tag.heartRigs do
			StudHeart.SetState(rig, false, rig.active, 0)
		end
	end
end

local lastHudHearts = ArenaConfig.MaxHearts or 3
local hudDamageFlash = 0

local state = {
	round = 0,
	phase = "Lobby",
	timeLeft = 0,
	turnUserId = 0,
	turnKey = "",
	turnName = "",
	turnIsHunter = false,
	message = "",
	holeCenter = Vector3.new(0, 0, 0),
	lagSubmitted = {},
	scoreboard = {},
	parryCooldownLeft = {},
	parryActiveLeft = {},
	feintCooldownLeft = {},
}
local lastSnapshotClock = os.clock()
local parryShieldRings: { [string]: Part } = {}

local function getOrCreateParryShield(key: string): Part
	local existing = parryShieldRings[key]
	if existing and existing.Parent then
		return existing
	end
	local shield = Instance.new("Part")
	shield.Name = "ParryShield_" .. key
	shield.Shape = Enum.PartType.Ball
	shield.Size = Vector3.new(2.15, 2.15, 2.15)
	shield.Material = Enum.Material.ForceField
	shield.Color = Color3.fromRGB(82, 232, 255)
	shield.Transparency = 1
	shield.Anchored = true
	shield.CanCollide = false
	shield.CanQuery = false
	shield.CanTouch = false
	shield.CastShadow = false
	shield.Parent = aimFolder
	parryShieldRings[key] = shield
	return shield
end

local minPitchRad = math.rad(ArenaConfig.MinPitchDeg or -10)
local maxPitchRad = math.rad(ArenaConfig.MaxPitchDeg or 24)
local defaultPitchRad = math.rad(ArenaConfig.DefaultPitchDeg or 8)

local aimYaw = 0
local aimPitch = defaultPitchRad
local lastSentYaw = 0
local lastSentPitch = defaultPitchRad
local lastPoseSendTime = 0
local aimInitializedForKey = ""
local overviewMode = false
local closeSpectateMode = false
local spectateCursor = 1
local frozenWalkHumanoid: Humanoid? = nil
local isCharging = false
local flickStep = "Idle" -- "Idle" | "Charging" | "Accuracy"
local chargePower = 0.35
local lockedPower = 0.35
local chargeDir = 1
local needlePos = 0.0
local needleDir = 1
local needleBounces = 0

local function getPangyaCfg()
	local cfg = ArenaConfig.PangyaBar
	return {
		sweetSpot = (cfg and cfg.SweetSpot) or 0.50,
		perfectThreshold = (cfg and cfg.PerfectThreshold) or 0.085,
		goodThreshold = (cfg and cfg.GoodThreshold) or 0.22,
		baseNeedleSpeed = (cfg and cfg.BaseNeedleSpeed) or 0.85,
		powerSpeedScale = (cfg and cfg.PowerSpeedScale) or 0.65,
	}
end

local function classifyPangyaGrade(absOffset: number): string
	local cfg = getPangyaCfg()
	if absOffset <= cfg.perfectThreshold then
		return "Perfect"
	elseif absOffset <= cfg.goodThreshold then
		return "Good"
	end
	return "Slip"
end
local isDragging = false
local activeTouchObj: InputObject? = nil
local chargeInputObj: InputObject? = nil
local lastDragPos: Vector2? = nil
local keyTurnLeft = false
local keyTurnRight = false
local keyPitchUp = false
local keyPitchDown = false

local myKey = tostring(localPlayer.UserId)

local function getActiveMap(): Instance?
	return Workspace:FindFirstChild("ActiveMap") or Workspace:FindFirstChild("Map_ThaiMarble_MVP")
end

local function getMarbleByKey(ownerKey: string): BasePart?
	if ownerKey == "" then return nil end
	local map = getActiveMap()
	if not map then return nil end
	local container = map:FindFirstChild("Gameplay_Runtime") and map.Gameplay_Runtime:FindFirstChild("ActiveMarbles")
	if not container then return nil end
	for _, m in container:GetChildren() do
		if m:IsA("BasePart") and m:GetAttribute("OwnerKey") == ownerKey then
			return m
		end
	end
	return nil
end

local function getMyMarble(): BasePart?
	return getMarbleByKey(myKey)
end

local function getTurnMarble(): BasePart?
	return getMarbleByKey(state.turnKey)
end

local function getSalaHumanoid(): Humanoid?
	local char = localPlayer.Character
	if not char or not char.Parent then return nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		return hum
	end
	return nil
end

local function isLiveMatchPhase(): boolean
	return state.phase == "LagPhase"
		or state.phase == "WaitLagStop"
		or state.phase == "PlayerTurn"
		or state.phase == "WaitMarblesStop"
end

local function getAliveSpectateTargets()
	local list = {}
	for _, entry in (state.scoreboard or {}) do
		if not entry.eliminated then
			table.insert(list, entry)
		end
	end
	return list
end

local function setCloseSpectateMode(enabled: boolean)
	closeSpectateMode = enabled
	local hum = getSalaHumanoid()
	if enabled and hum then
		frozenWalkHumanoid = hum
		hum.WalkSpeed = 0
		hum.JumpPower = 0
	else
		if frozenWalkHumanoid and frozenWalkHumanoid.Parent then
			frozenWalkHumanoid.WalkSpeed = 22
			frozenWalkHumanoid.JumpPower = 50
		end
		if hum then
			hum.WalkSpeed = 16
			hum.JumpPower = 50
		end
		frozenWalkHumanoid = nil
	end
end

local function isParticipant(): boolean
	for _, entry in (state.scoreboard or {}) do
		if entry.key == myKey and not entry.eliminated then
			return true
		end
	end
	return false
end

local function isSpectator(): boolean
	if state.phase == "Lobby" or state.phase == "MapVote" or state.phase == "RoundEnd" then
		return false
	end
	if #(state.scoreboard or {}) == 0 then
		return false
	end
	for _, entry in state.scoreboard do
		if entry.key == myKey then
			return false
		end
	end
	return true
end

local function canShootNow(): boolean
	if state.phase == "LagPhase" then
		local submitted = state.lagSubmitted and state.lagSubmitted[myKey] == true
		return isParticipant() and not submitted
	end
	return state.phase == "PlayerTurn" and state.turnUserId == localPlayer.UserId
end

local function getFlatAimDirection(): Vector3
	return Vector3.new(math.sin(aimYaw), 0, math.cos(aimYaw)).Unit
end

local function getAimDirection(): Vector3
	local cp = math.cos(aimPitch)
	return Vector3.new(math.sin(aimYaw) * cp, math.sin(aimPitch), math.cos(aimYaw) * cp).Unit
end

local function computeLaunchVelocity(power: number): Vector3
	local effPitch = ArenaConfig.ComputeEffectivePitchRad(aimPitch, power)
	local cp = math.cos(effPitch)
	local dir = Vector3.new(math.sin(aimYaw) * cp, math.sin(effPitch), math.cos(aimYaw) * cp).Unit
	local speed = ArenaConfig.MinLaunchSpeed + power * (ArenaConfig.MaxLaunchSpeed - ArenaConfig.MinLaunchSpeed)
	local vel = dir * speed
	local maxVy = ArenaConfig.MaxVerticalSpeed or 48
	if vel.Y > maxVy then
		vel = Vector3.new(vel.X, maxVy, vel.Z)
	elseif vel.Y < -maxVy then
		vel = Vector3.new(vel.X, -maxVy, vel.Z)
	end
	if vel.Magnitude > ArenaConfig.MaxLaunchSpeed then
		vel = vel.Unit * ArenaConfig.MaxLaunchSpeed
	end
	return vel
end

local function updateDashedTrajectory(startPos: Vector3, launchVel: Vector3, color: Color3, armedSkillId: string?, curveSign: number?)
	local g = Workspace.Gravity
	local groundY = (ArenaConfig.SurfaceY or 0) + (ArenaConfig.MarbleDiameter or 1.0) * 0.5
	local stepDt = 0.012
	local maxSteps = 80
	local wallLimit = 29.5

	local isCrimson = (armedSkillId == "CrimsonDrive")
	local isThunder = (armedSkillId == "ThunderFlash")
	local isStraightBoost = isCrimson or isThunder
	local isTidal = (armedSkillId == "TidalCurve")
	local cSign = curveSign or 1
	local simVel = launchVel
	if isStraightBoost then
		local spdScale = isThunder and 1.32 or 1.28
		simVel = Vector3.new(simVel.X * spdScale, math.clamp(simVel.Y * 0.25, -1.0, 4.0), simVel.Z * spdScale)
		if simVel.Magnitude > 138 then
			simVel = simVel.Unit * 138
		end
	end

	local pts = { startPos }
	local cumLen = { 0 }
	local totalLen = 0
	local prev = startPos
	local curPos = startPos
	local curVel = simVel

	for s = 1, maxSteps do
		local t = s * stepDt
		local flatTime = isThunder and 0.42 or 0.44
		local gravScale = (isStraightBoost and t <= flatTime) and 0.06 or 1.0
		curVel = Vector3.new(curVel.X, curVel.Y - g * gravScale * stepDt, curVel.Z)
		if isTidal and t <= 0.95 then
			local planar = Vector2.new(curVel.X, curVel.Z).Magnitude
			if planar > 2.0 then
				local ny = math.atan2(curVel.X, curVel.Z) + cSign * 1.55 * stepDt
				curVel = Vector3.new(math.sin(ny) * planar, curVel.Y, math.cos(ny) * planar)
			end
		end
		local p = curPos + curVel * stepDt
		curPos = p
		if math.abs(p.X) >= wallLimit or math.abs(p.Z) >= wallLimit or p.Y <= groundY then
			break
		end
		totalLen += (p - prev).Magnitude
		table.insert(pts, p)
		table.insert(cumLen, totalLen)
		prev = p
		if totalLen >= ARC_MAX_DIST then
			break
		end
	end

	local function sampleAtDist(dist: number): (Vector3, Vector3)
		for i = 2, #pts do
			if cumLen[i] >= dist then
				local segLen = cumLen[i] - cumLen[i - 1]
				local a = (segLen > 0.0001) and ((dist - cumLen[i - 1]) / segLen) or 0
				local pos = pts[i - 1]:Lerp(pts[i], a)
				local tan = pts[i] - pts[i - 1]
				if tan.Magnitude < 0.0001 then tan = Vector3.new(0, 0, -1) end
				return pos, tan.Unit
			end
		end
		local last = pts[#pts]
		local dir = (#pts >= 2) and (last - pts[#pts - 1]).Unit or Vector3.new(0, 0, -1)
		return last, dir
	end

	local arcColor = color:Lerp(Color3.fromRGB(20, 20, 24), 0.14)
	local startDist = 0.85
	local spacing = 0.92
	for i = 1, ARC_DASH_COUNT do
		local d = startDist + (i - 1) * spacing
		if d > totalLen - 0.10 or totalLen < 0.9 then
			arcDashes[i].Transparency = 1
		else
			local pos, tan = sampleAtDist(d)
			local dash = arcDashes[i]
			dash.Size = Vector3.new(0.20, 0.20, ARC_DASH_LEN)
			dash.CFrame = CFrame.lookAt(pos, pos + tan)
			dash.Color = arcColor
			dash.Transparency = 0.06 + ((i - 1) / math.max(1, ARC_DASH_COUNT - 1)) * 0.72
		end
	end
end

local function powerGradientColors(p: number): (Color3, Color3)
	if p < 0.28 then
		return Color3.fromRGB(62, 214, 255), Color3.fromRGB(26, 114, 238)
	elseif p < 0.52 then
		return Color3.fromRGB(108, 250, 208), Color3.fromRGB(34, 196, 236)
	elseif p < 0.72 then
		return Color3.fromRGB(255, 240, 118), Color3.fromRGB(255, 166, 36)
	elseif p < 0.88 then
		return Color3.fromRGB(255, 182, 92), Color3.fromRGB(255, 82, 98)
	else
		return Color3.fromRGB(255, 92, 150), Color3.fromRGB(194, 18, 128)
	end
end

local function powerColor(p: number): Color3
	local c0, c1 = powerGradientColors(p)
	return c0:Lerp(c1, 0.5)
end

local function refreshControlsText()
	local pref = UserInputService.PreferredInput
	if pref == Enum.PreferredInput.Touch then
		hintLabel.Text = "ลากจอเล็ง • กดค้างชาร์จ → ปล่อย → แตะซ้ำหยุดเข็ม"
	elseif pref == Enum.PreferredInput.Gamepad then
		hintLabel.Text = "ดันสติ๊กเล็ง • กดค้าง R2/A ชาร์จ → ปล่อย → กดซ้ำหยุดเข็ม"
	elseif pref == Enum.PreferredInput.KeyboardAndMouse then
		hintLabel.Text = "WASD เล็ง • กดค้าง Space ชาร์จ → ปล่อย → กด Space หยุดเข็ม"
	else
		hintLabel.Text = "ลากจอเล็ง • กดค้างชาร์จ → ปล่อย → แตะซ้ำหยุดเข็ม"
	end

	if flickStep == "Accuracy" then
		flickButton.Text = "กดหยุด! [Space]"
		UIKit.StyleToyButton(flickButton, T.ToyYellow, T.ToyYellowLip, 16, 6)
		return
	end
	UIKit.StyleToyButton(flickButton, T.ToyOrange, T.ToyOrangeLip, 16, 6)

	if state.phase == "LagPhase" then
		if state.lagSubmitted and state.lagSubmitted[myKey] then
			flickButton.Text = "รอเพื่อนโยน..."
		else
			flickButton.Text = "กดค้างเพื่อโยน"
		end
	elseif pref == Enum.PreferredInput.KeyboardAndMouse then
		flickButton.Text = "กดค้าง [Space]"
	else
		flickButton.Text = "กดค้างเพื่อดีด"
	end
end

refreshControlsText()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshControlsText)

local function resetFlickState()
	isCharging = false
	flickStep = "Idle"
	chargeInputObj = nil
	needlePos = 0.0
	needleDir = 1
	needleBounces = 0
	MatchHUDController.UpdatePangyaBar(false, 0, 0, "Slip")
	refreshControlsText()
end

local function lockAccuracyAndFlick()
	if flickStep ~= "Accuracy" then return end
	if not canShootNow() then
		resetFlickState()
		return
	end
	local cfg = getPangyaCfg()
	local signedOffset = math.clamp(needlePos - cfg.sweetSpot, -0.5, 0.5)
	local grade = classifyPangyaGrade(math.abs(signedOffset))
	local launchPower = lockedPower
	local dir = getAimDirection()
	local myMarbleNow = getMyMarble()

	resetFlickState()
	MatchHUDController.ShowFlickGrade(grade, myMarbleNow and myMarbleNow.Position or nil, camera)
	local tr = handTracks[myKey]
	if tr then
		tr.wasHovering = false
		tr.snapTimer = SNAP_DURATION
	end
	RequestFlick:FireServer(dir.X, dir.Y, dir.Z, launchPower, signedOffset)
end

local function beginChargeOrLock()
	if not canShootNow() then return end
	if flickStep == "Accuracy" then
		lockAccuracyAndFlick()
		return
	end
	if flickStep ~= "Idle" then return end
	isCharging = true
	flickStep = "Charging"
	chargePower = 0.12
	lockedPower = 0.12
	chargeDir = 1
end

local function releaseChargeToAccuracy()
	if flickStep ~= "Charging" then return end
	isCharging = false
	chargeInputObj = nil
	if not canShootNow() then
		resetFlickState()
		return
	end
	lockedPower = chargePower
	flickStep = "Accuracy"
	needlePos = 0.0
	needleDir = 1
	needleBounces = 0
	refreshControlsText()
end

flickButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if flickStep == "Accuracy" then
			lockAccuracyAndFlick()
		else
			chargeInputObj = input
			beginChargeOrLock()
		end
	end
end)

flickButton.InputEnded:Connect(function(input)
	if flickStep == "Charging" and (input == chargeInputObj or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		releaseChargeToAccuracy()
	end
end)

overviewBtn.Activated:Connect(function()
	overviewMode = not overviewMode
	overviewBtn.Text = overviewMode and "มุมเล็ง" or "มุมสูง"
end)

local function canParryNow(): boolean
	if state.phase ~= "PlayerTurn" and state.phase ~= "WaitMarblesStop" then
		return false
	end
	if not isParticipant() or isSpectator() then
		return false
	end
	return state.turnKey ~= myKey
end

local function triggerParry()
	if not canParryNow() then return end
	local cdTurns = (state.parryCooldownTurns and state.parryCooldownTurns[myKey])
		or (state.parryCooldownLeft and state.parryCooldownLeft[myKey])
		or 0
	if cdTurns > 0 then return end
	RequestParry:FireServer()
end

local function triggerFeint()
	if state.phase ~= "PlayerTurn" or not canShootNow() then return end
	local elapsedSinceSnap = os.clock() - lastSnapshotClock
	local fcd = math.max(0, (state.feintCooldownLeft and state.feintCooldownLeft[myKey] or 0) - elapsedSinceSnap)
	if fcd > 0.05 then return end
	RequestFeint:FireServer()
end

local function getMyEntry(): any?
	for _, entry in (state.scoreboard or {}) do
		if entry.key == myKey then
			return entry
		end
	end
	return nil
end

local function triggerSkill()
	if state.phase ~= "PlayerTurn" and state.phase ~= "WaitMarblesStop" then return end
	if state.turnKey ~= myKey then return end
	local me = getMyEntry()
	if not me or me.eliminated then return end
	if (me.skillCooldown or 0) > 0 then return end
	ActivateSkill:FireServer("Use")
end

local function flipSkillCurve()
	local me = getMyEntry()
	if not me or me.eliminated then return end
	if me.skillId == "TidalCurve" then
		ActivateSkill:FireServer("FlipCurve")
	end
end

spectateOpenBtn.Activated:Connect(function()
	if isLiveMatchPhase() and not isParticipant() and #getAliveSpectateTargets() > 0 then
		setCloseSpectateMode(true)
	end
end)

specExitBtn.Activated:Connect(function()
	setCloseSpectateMode(false)
end)

specPrevBtn.Activated:Connect(function()
	local targets = getAliveSpectateTargets()
	if #targets > 0 then
		spectateCursor = ((spectateCursor - 2) % #targets) + 1
	end
end)

specNextBtn.Activated:Connect(function()
	local targets = getAliveSpectateTargets()
	if #targets > 0 then
		spectateCursor = (spectateCursor % #targets) + 1
	end
end)

parryButton.Activated:Connect(triggerParry)
feintButton.Activated:Connect(triggerFeint)
skillWidget.Activated:Connect(triggerSkill)
curveDirBtn.Activated:Connect(flipSkillCurve)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonR2 then
		beginChargeOrLock()
	elseif input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
		keyTurnLeft = true
	elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
		keyTurnRight = true
	elseif input.KeyCode == Enum.KeyCode.W or input.KeyCode == Enum.KeyCode.Up then
		keyPitchUp = true
	elseif input.KeyCode == Enum.KeyCode.S or input.KeyCode == Enum.KeyCode.Down then
		keyPitchDown = true
	elseif input.KeyCode == Enum.KeyCode.V then
		if isLiveMatchPhase() and not isParticipant() and #getAliveSpectateTargets() > 0 then
			setCloseSpectateMode(not closeSpectateMode)
		else
			overviewMode = not overviewMode
			overviewBtn.Text = overviewMode and "มุมเล็ง" or "มุมสูง"
		end
	elseif input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX then
		if state.turnKey == myKey then
			triggerSkill()
		else
			triggerParry()
		end
	elseif input.KeyCode == Enum.KeyCode.R then
		triggerSkill()
	elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonY then
		flipSkillCurve()
	elseif input.KeyCode == Enum.KeyCode.F then
		triggerFeint()
	elseif input.UserInputType == Enum.UserInputType.Touch then
		if isParticipant() and isLiveMatchPhase() and not activeTouchObj then
			activeTouchObj = input
			lastDragPos = Vector2.new(input.Position.X, input.Position.Y)
			isDragging = true
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		if isParticipant() and isLiveMatchPhase() then
			isDragging = true
			lastDragPos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not isDragging or not lastDragPos then return end
	if input.UserInputType == Enum.UserInputType.Touch and input == activeTouchObj then
		local cur = Vector2.new(input.Position.X, input.Position.Y)
		local delta = cur - lastDragPos
		lastDragPos = cur
		aimYaw -= delta.X * 0.0065
		if canShootNow() then
			aimPitch = math.clamp(aimPitch - delta.Y * 0.0045, minPitchRad, maxPitchRad)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseMovement then
		local cur = Vector2.new(input.Position.X, input.Position.Y)
		local delta = cur - lastDragPos
		lastDragPos = cur
		aimYaw -= delta.X * 0.006
		if canShootNow() then
			aimPitch = math.clamp(aimPitch - delta.Y * 0.0040, minPitchRad, maxPitchRad)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if chargeInputObj and input == chargeInputObj then
		releaseChargeToAccuracy()
	end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonR2 then
		releaseChargeToAccuracy()
	elseif input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
		keyTurnLeft = false
	elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
		keyTurnRight = false
	elseif input.KeyCode == Enum.KeyCode.W or input.KeyCode == Enum.KeyCode.Up then
		keyPitchUp = false
	elseif input.KeyCode == Enum.KeyCode.S or input.KeyCode == Enum.KeyCode.Down then
		keyPitchDown = false
	elseif input.UserInputType == Enum.UserInputType.Touch and input == activeTouchObj then
		activeTouchObj = nil
		isDragging = false
		lastDragPos = nil
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		isDragging = false
		lastDragPos = nil
	end
end)

local function updateScoreboard(board)
	for _, c in boardList:GetChildren() do
		if c:IsA("Frame") then c:Destroy() end
	end
	for idx, entry in board do
		local row = Instance.new("Frame")
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, 0, 0, 22)
		row.BackgroundColor3 = (entry.key == state.turnKey and state.phase == "PlayerTurn") and T.ToyYellow or T.SurfaceWarm
		row.BackgroundTransparency = entry.eliminated and 0.45 or 0
		row.BorderSizePixel = 0
		row.Parent = boardList
		makeCorner(row, 6)
		makeStroke(row, T.Outline, 1.4, entry.eliminated and 0.5 or 0.1)

		local rankLbl = Instance.new("TextLabel")
		rankLbl.Position = UDim2.new(0, 4, 0, 0)
		rankLbl.Size = UDim2.new(0, 20, 1, 0)
		rankLbl.BackgroundTransparency = 1
		rankLbl.Font = Enum.Font.GothamBlack
		rankLbl.TextSize = 11
		rankLbl.TextColor3 = T.TextMuted
		rankLbl.Text = "#" .. tostring(entry.turnOrder or idx)
		rankLbl.Parent = row

		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0, 0.5)
		dot.Position = UDim2.new(0, 25, 0.5, 0)
		dot.Size = UDim2.new(0, 10, 0, 10)
		dot.BackgroundColor3 = Color3.new(entry.color[1], entry.color[2], entry.color[3])
		dot.BorderSizePixel = 0
		dot.Parent = row
		makeCorner(dot, 5)
		makeStroke(dot, T.Outline, 1, 0.2)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.new(0, 39, 0, 0)
		nameLbl.Size = UDim2.new(1, -96, 1, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 11
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextColor3 = entry.eliminated and T.TextMuted or ((entry.key == state.turnKey and state.phase == "PlayerTurn") and T.TextDark or T.TextLight)
		local suffix = entry.isHunter and " [อี]" or ""
		if state.phase == "LagPhase" and state.lagSubmitted and state.lagSubmitted[entry.key] then
			suffix = " ✓"
		end
		nameLbl.Text = entry.name .. suffix
		nameLbl.Parent = row

		local hpLbl = Instance.new("TextLabel")
		hpLbl.AnchorPoint = Vector2.new(1, 0)
		hpLbl.Position = UDim2.new(1, -30, 0, 0)
		hpLbl.Size = UDim2.new(0, 28, 1, 0)
		hpLbl.BackgroundTransparency = 1
		hpLbl.Font = Enum.Font.GothamBold
		hpLbl.TextSize = 10
		hpLbl.TextXAlignment = Enum.TextXAlignment.Right
		if entry.eliminated or entry.isHunter then
			hpLbl.Text = ""
		else
			hpLbl.TextColor3 = Color3.fromRGB(255, 86, 98)
			hpLbl.Text = "♥" .. tostring(entry.hearts or (ArenaConfig.MaxHearts or 3))
		end
		hpLbl.Parent = row

		local scoreLbl = Instance.new("TextLabel")
		scoreLbl.AnchorPoint = Vector2.new(1, 0)
		scoreLbl.Position = UDim2.new(1, -6, 0, 0)
		scoreLbl.Size = UDim2.new(0, 24, 1, 0)
		scoreLbl.BackgroundTransparency = 1
		scoreLbl.Font = Enum.Font.GothamBlack
		scoreLbl.TextSize = 12
		scoreLbl.TextXAlignment = Enum.TextXAlignment.Right
		scoreLbl.TextColor3 = entry.eliminated and Color3.fromRGB(255, 110, 100) or Color3.fromRGB(255, 224, 120)
		scoreLbl.Text = entry.eliminated and "แตก" or tostring(entry.score)
		scoreLbl.Parent = row
	end
	boardFrame.Size = UDim2.new(0, 200, 0, 34 + math.max(1, #board) * 25)
end

local function updateMapVoteUI()
	local showVote = (state.phase == "MapVote")
	mapVoteOverlay.Visible = showVote
	if not showVote then return end

	mapVoteTitle.Text = string.format("เลือกแมพที่จะเล่น (%ds)", math.ceil(state.timeLeft or 0))
	for _, c in mapVoteCards:GetChildren() do
		if c:IsA("TextButton") then c:Destroy() end
	end

	local opts = state.mapOptions or {}
	local counts = state.mapVoteCounts or {}
	local myVotedId = state.mapVotesByKey and state.mapVotesByKey[myKey] or ""
	local cardW = (#opts <= 2) and 254 or 166

	for idx, opt in opts do
		local isSelected = (myVotedId == opt.id)
		local colArr = opt.accentColor or { 0.85, 0.55, 0.25 }
		local accent = Color3.new(colArr[1], colArr[2], colArr[3])
		local votes = counts[opt.id] or 0

		local card = Instance.new("TextButton")
		card.Name = "MapCard_" .. opt.id
		card.LayoutOrder = idx
		card.Size = UDim2.new(0, cardW, 1, 0)
		card.Text = ""
		card.ZIndex = 22
		card.Parent = mapVoteCards
		UIKit.StyleToyButton(card, isSelected and Color3.fromRGB(58, 48, 22) or T.SurfaceWarm, isSelected and T.ToyYellowLip or T.SurfaceInset, 5, 3)
		if isSelected then
			UIKit.Stroke(card, T.ToyGold, 2.6)
		end

		local banner = Instance.new("Frame")
		banner.Size = UDim2.new(1, 0, 0, 32)
		banner.BackgroundColor3 = accent
		banner.BorderSizePixel = 0
		banner.ZIndex = 23
		banner.Parent = card
		UIKit.Corner(banner, 10)
		UIKit.AddGloss(banner, 10, 0.78)

		local hazardTag = Instance.new("TextLabel")
		hazardTag.Position = UDim2.new(0, 10, 0, 0)
		hazardTag.Size = UDim2.new(1, -20, 1, 0)
		hazardTag.BackgroundTransparency = 1
		hazardTag.Font = Enum.Font.GothamBlack
		hazardTag.TextSize = 11
		hazardTag.TextColor3 = T.TextLight
		hazardTag.TextStrokeColor3 = T.Outline
		hazardTag.TextStrokeTransparency = 0.35
		hazardTag.TextXAlignment = Enum.TextXAlignment.Left
		hazardTag.Text = (opt.hazard == "TempleDog") and "พิเศษ: หมาวัดนอนขวาง"
			or ((opt.hazard == "SchoolBall") and "พิเศษ: บอลกลิ้งผ่าน"
			or ((opt.hazard == "CornerPortals") and "พิเศษ: ประตูมิติ 4 มุม" or "สนามคลาสสิก"))
		hazardTag.ZIndex = 24
		hazardTag.Parent = banner

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.new(0, 12, 0, 40)
		titleLbl.Size = UDim2.new(1, -24, 0, 26)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBlack
		titleLbl.TextSize = 15
		titleLbl.TextColor3 = T.TextLight
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.Text = opt.name
		titleLbl.ZIndex = 23
		titleLbl.Parent = card

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.new(0, 12, 0, 68)
		subLbl.Size = UDim2.new(1, -24, 0, 38)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.GothamBold
		subLbl.TextSize = 11
		subLbl.TextColor3 = T.TextMuted
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.TextYAlignment = Enum.TextYAlignment.Top
		subLbl.TextWrapped = true
		subLbl.Text = opt.subtitle or ""
		subLbl.ZIndex = 23
		subLbl.Parent = card

		local votePill = Instance.new("TextLabel")
		votePill.AnchorPoint = Vector2.new(0.5, 1)
		votePill.Position = UDim2.new(0.5, 0, 1, -11)
		votePill.Size = UDim2.new(1, -20, 0, 28)
		votePill.Font = Enum.Font.GothamBlack
		votePill.TextSize = 12
		votePill.TextColor3 = isSelected and T.TextDark or T.TextLight
		votePill.Text = isSelected and string.format("เลือกแล้ว (%d)", votes) or string.format("โหวต (%d)", votes)
		votePill.ZIndex = 23
		votePill.Parent = card
		UIKit.StyleToyPanel(votePill, isSelected and T.ToyYellow or T.ToyBlue, 8, 2, isSelected and T.ToyYellowLip or T.ToyBlueLip)

		card.Activated:Connect(function()
			VoteMap:FireServer(opt.id)
		end)
	end
end

GameStateUpdate.OnClientEvent:Connect(function(snapshot)
	state = snapshot
	lastSnapshotClock = os.clock()

	local spectating = isSpectator()
	local phaseLabel = "รอเริ่ม"
	if spectating then
		phaseLabel = "กำลังชมเกม • รอคิวรอบถัดไป"
	elseif state.phase == "MapVote" then
		phaseLabel = "โหวตเลือกแมพ!"
	elseif state.phase == "RoundStart" then
		phaseLabel = "เตรียมลาน"
	elseif state.phase == "LagPhase" then
		phaseLabel = "โยนเข้าหลุมจัดลำดับ!"
	elseif state.phase == "WaitLagStop" then
		phaseLabel = "รอจัดลำดับ..."
	elseif state.phase == "PlayerTurn" then
		phaseLabel = (state.turnUserId == localPlayer.UserId) and "ตาของคุณ!" or ("ตาของ " .. state.turnName)
	elseif state.phase == "WaitMarblesStop" then
		phaseLabel = "รอให้ลูกแก้วหยุด..."
	elseif state.phase == "RoundEnd" then
		phaseLabel = "จบรอบ!"
	end

	roundTitle.Text = (state.phase == "Lobby" or state.phase == "MapVote")
		and string.format("%s • %s", state.mapName or "ลานดินวัดไทย", phaseLabel)
		or string.format("รอบที่ %d • %s", state.round, phaseLabel)
	phaseDesc.Text = spectating and string.format("ผู้เล่นเต็ม %d คน • คุณจะได้เข้ารอบถัดไป", state.maxPlayers or 6) or state.message
	timerBadge.Text = tostring(math.ceil(state.timeLeft))

	local inIntro = (state.phase == "RoundStart") and (#(state.scoreboard or {}) > 0) and (not spectating)
	local inLobbyOrVote = (state.phase == "Lobby" or state.phase == "MapVote")
	if inIntro then
		FightIntroController.Start(state, sfxPlayers.FightGong)
	else
		FightIntroController.Stop()
	end

	local aliveParticipant = isParticipant() and (not inLobbyOrVote) and (state.phase ~= "RoundEnd")
	if aliveParticipant or (not isLiveMatchPhase()) or (#getAliveSpectateTargets() == 0) then
		if closeSpectateMode then
			setCloseSpectateMode(false)
		end
	end

	local inMatchHud = (not inIntro) and (not inLobbyOrVote) and (state.phase ~= "RoundEnd")
	statusFrame.Visible = (not inIntro) and (not inMatchHud)
	boardFrame.Visible = false
	MatchHUDController.UpdateState(state, myKey, inMatchHud)
	overviewBtn.Visible = (not inIntro) and (not inLobbyOrVote) and aliveParticipant
	studioSoloBtn.Visible = (state.phase == "Lobby") and (RunService:IsStudio() or #Players:GetPlayers() < (ArenaConfig.MinPlayersToStart or 2))
	GachaUIController.SetLobbyMode((not inIntro) and (inLobbyOrVote or state.phase == "RoundEnd" or (not aliveParticipant)))
	updateMapVoteUI()

	local myEntry = nil
	for _, entry in (state.scoreboard or {}) do
		if entry.key == myKey then
			myEntry = entry
			break
		end
	end

	local shootable = canShootNow()
	local myIsHunter = (myEntry ~= nil and myEntry.isHunter == true and not myEntry.eliminated)
	local showLagBanner = (state.phase == "LagPhase" and isParticipant() and not spectating)
	local showHunterBanner = (not inIntro) and (showLagBanner or (myIsHunter and not spectating))
	hunterBanner.Visible = showHunterBanner
	if showLagBanner then
		hunterBanner.Size = UDim2.new(0, 290, 0, 28)
		hunterBanner.BackgroundColor3 = Color3.fromRGB(48, 128, 210)
		hunterBanner.Text = "ใครลงหลุมก่อน = เริ่มดีด #1 + เป็นอี!"
	else
		hunterBanner.Size = UDim2.new(0, 326, 0, 28)
		hunterBanner.BackgroundColor3 = Color3.fromRGB(215, 58, 42)
		hunterBanner.Text = "เป็นอี! ไล่ยิงคนอื่น (พลาด = ต้องลงหลุมใหม่)"
	end

	local showHeartsHud = false
	heartsHud.Visible = showHeartsHud
	if myEntry then
		local curH = myEntry.hearts or (ArenaConfig.MaxHearts or 3)
		if curH < lastHudHearts then
			hudDamageFlash = 0.45
		end
		lastHudHearts = curH
		for i, rig in hudHeartRigs do
			StudHeart.SetState(rig, true, i <= curH, 0)
		end
	end

	local showParry = (not inIntro) and (not inLobbyOrVote) and canParryNow()
	local showFeint = (not inIntro) and (not inLobbyOrVote) and (not spectating) and (state.phase == "PlayerTurn") and shootable
	local showSkill = (not inIntro)
		and (not inLobbyOrVote)
		and (not spectating)
		and (myEntry ~= nil and not myEntry.eliminated)
		and (state.phase ~= "RoundEnd")
	parryButton.Visible = showParry
	feintButton.Visible = showFeint
	skillWidget.Visible = showSkill
	styleBar.Visible = false

	-- Refresh active marble style dot & bound skill HUD model
	local activeStyleIdx = (state.preferredStyles and state.preferredStyles[myKey]) or 1
	if myEntry and myEntry.styleName then
		for i = 1, #ArenaConfig.MarbleStyles do
			local st = ArenaConfig.MarbleStyles[i]
			if st and st.name == myEntry.styleName then
				activeStyleIdx = i
				break
			end
		end
	end
	local chosenStyle = ArenaConfig.MarbleStyles[activeStyleIdx] or ArenaConfig.MarbleStyles[1]
	local skillMap = ArenaConfig.MarbleSkills or {}
	local curSkillCfg = skillMap[chosenStyle.name] or skillMap.CatsEye_Ruby
	for i = 1, #ArenaConfig.MarbleStyles do
		styleDotStrokes[i].Color = (i == activeStyleIdx) and T.ToyYellow or T.Outline
		styleDotStrokes[i].Transparency = 0
		styleDotStrokes[i].Thickness = (i == activeStyleIdx) and 3 or 1.8
	end
	refreshStyleDotLocks()
	if curSkillCfg then
		styleBarTitle.Text = string.format("ลายลูกแก้ว • %s", curSkillCfg.thName)
		skillTitleLbl.Text = curSkillCfg.thName
		if hudSkillId ~= curSkillCfg.id then
			hudSkillId = curSkillCfg.id
			SkillModels.Destroy(hudSkillRig)
			hudSkillRig = SkillModels.Create(hudSkillId, skillViewport, 1.0, true)
		end

		local cd = (myEntry and myEntry.skillCooldown) or 0
		local armed = (myEntry and myEntry.armedSkill == curSkillCfg.id)
		local shielded = (myEntry and myEntry.shieldActive == true and curSkillCfg.id == "GoldenAegis")
		local isMyActiveTurn = (state.turnKey == myKey and (state.phase == "PlayerTurn" or state.phase == "WaitMarblesStop"))
		if shielded then
			skillStateLbl.Text = "เกราะทำงานอยู่!"
			skillStateLbl.TextColor3 = Color3.fromRGB(184, 118, 12)
			skillStroke.Color = T.ToyYellow
			skillWidget.BackgroundTransparency = 0
		elseif cd > 0 then
			skillStateLbl.Text = string.format("คูลดาวน์ %d ตา", cd)
			skillStateLbl.TextColor3 = T.TextMuted
			skillStroke.Color = T.ToySlate
			skillWidget.BackgroundTransparency = 0.25
		elseif state.phase == "WaitMarblesStop" and isMyActiveTurn and (curSkillCfg.id == "JadeBrake" or curSkillCfg.id == "VoidVortex" or curSkillCfg.id == "SolarNova" or curSkillCfg.id == "CrescentWave") then
			local midLabels = {
				JadeBrake = "กดเบรกทันที! [E]",
				VoidVortex = "กดดูดทันที! [E]",
				SolarNova = "กดระเบิดทันที! [E]",
				CrescentWave = "ปล่อยคลื่นทันที! [E]",
			}
			skillStateLbl.Text = midLabels[curSkillCfg.id] or "กดใช้ทันที! [E]"
			skillStateLbl.TextColor3 = Color3.fromRGB(24, 146, 62)
			skillStroke.Color = curSkillCfg.color
			skillWidget.BackgroundTransparency = 0
		elseif armed then
			skillStateLbl.Text = "เปิดสกิลแล้ว! [E]"
			skillStateLbl.TextColor3 = T.HeaderRed
			skillStroke.Color = T.HeaderRed
			skillWidget.BackgroundTransparency = 0
		elseif isMyActiveTurn and state.phase == "PlayerTurn" then
			skillStateLbl.Text = "พร้อมใช้ [E]"
			skillStateLbl.TextColor3 = Color3.fromRGB(24, 146, 62)
			skillStroke.Color = curSkillCfg.color
			skillWidget.BackgroundTransparency = 0
		else
			skillStateLbl.Text = curSkillCfg.shortTag .. " (รอตาเรา)"
			skillStateLbl.TextColor3 = T.TextMuted
			skillStroke.Color = T.Outline
			skillWidget.BackgroundTransparency = 0.12
		end

		local cSign = (myEntry and myEntry.curveSign) or 1
		curveDirBtn.Visible = showSkill and (curSkillCfg.id == "TidalCurve") and (state.turnKey == myKey and state.phase == "PlayerTurn")
		curveDirBtn.Text = (cSign >= 0) and "ปั่นโค้งซ้าย [Q]" or "ปั่นโค้งขวา [Q]"
	end

	flickButton.Visible = (not inIntro) and (not inLobbyOrVote) and aliveParticipant and (not showParry)
	flickButton.BackgroundTransparency = shootable and 0 or 0.55
	flickButton.Active = shootable
	local showPower = (not inIntro) and (not inLobbyOrVote) and aliveParticipant and (shootable or state.phase == "WaitMarblesStop" or state.phase == "WaitLagStop")
	powerContainer.Visible = false
	hintPill.Visible = showPower
	refreshControlsText()

	if shootable then
		local initToken = state.round .. "_" .. state.phase .. "_" .. state.turnKey
		if aimInitializedForKey ~= initToken then
			aimInitializedForKey = initToken
			local m = getMyMarble()
			if m then
				local toHole = Vector3.new(state.holeCenter.X - m.Position.X, 0, state.holeCenter.Z - m.Position.Z)
				if toHole.Magnitude > 0.1 then
					aimYaw = math.atan2(toHole.X, toHole.Z)
				end
				aimPitch = defaultPitchRad
				lastSentYaw = aimYaw
				lastSentPitch = aimPitch
			end
		end
	else
		if flickStep ~= "Idle" then
			resetFlickState()
		end
		isCharging = false
		if state.phase ~= "WaitMarblesStop" and state.phase ~= "WaitLagStop" then
			aimInitializedForKey = ""
		end
	end

	updateScoreboard(state.scoreboard or {})
end)

local uiAnimAcc = 0
RunService.RenderStepped:Connect(function(dt: number)
	if FightIntroController.IsActive() then
		hideArcVisuals()
		hideAllFlickHands()
		hideAllMarbleTags()
		MatchHUDController.UpdatePangyaBar(false, 0, 0, "Slip")
		MarbleVFXController.SyncMarbleSkills(nil, false, 0)
		groundShadowGui.Enabled = false
		activeHighlight.Enabled = false
		camera.CameraType = Enum.CameraType.Scriptable
		local introCF, introFov = FightIntroController.Update(dt)
		if introCF then
			camera.CFrame = introCF
		end
		if introFov then
			camera.FieldOfView = introFov
		end
		return
	end
	local nowClock = os.clock()
	local elapsedSinceSnap = nowClock - lastSnapshotClock

	if parryBannerTimer > 0 then
		parryBannerTimer = math.max(0, parryBannerTimer - dt)
		if parryBannerTimer <= 0 and parryBannerLabel then
			parryBannerLabel.Visible = false
		end
	end

	-- Live Parry (2-turn cooldown!) & Feint cooldown labels on buttons
	if parryButton.Visible then
		local cdTurns = (state.parryCooldownTurns and state.parryCooldownTurns[myKey])
			or (state.parryCooldownLeft and state.parryCooldownLeft[myKey])
			or 0
		local actLeft = math.max(0, (state.parryActiveLeft and state.parryActiveLeft[myKey] or 0) - elapsedSinceSnap)
		if actLeft > 0.05 then
			parryButton.Text = string.format("กำลังปัดป้อง! (%.1fs)", actLeft)
			parryButton.BackgroundColor3 = T.ToyYellow
			parryButton.BackgroundTransparency = 0
		elseif cdTurns > 0 then
			parryButton.Text = string.format("รอแพรี่ (%d ตา)", math.ceil(cdTurns))
			parryButton.BackgroundColor3 = T.ToySlate
			parryButton.BackgroundTransparency = 0.15
		else
			parryButton.Text = "ปัดป้อง [E] (40%)"
			parryButton.BackgroundColor3 = T.ToyBlue
			parryButton.BackgroundTransparency = 0
		end
	end
	if feintButton.Visible then
		local fcdLeft = math.max(0, (state.feintCooldownLeft and state.feintCooldownLeft[myKey] or 0) - elapsedSinceSnap)
		if fcdLeft > 0.05 then
			feintButton.Text = string.format("ยิงหลอก (%.0fs)", math.ceil(fcdLeft))
			feintButton.BackgroundTransparency = 0.25
		else
			feintButton.Text = "ยิงหลอก [F]"
			feintButton.BackgroundTransparency = 0
		end
	end

	if hudDamageFlash > 0 then
		hudDamageFlash = math.max(0, hudDamageFlash - dt)
	end
	uiAnimAcc += dt
	local doSlowAnim = (uiAnimAcc >= 0.033) -- ~30Hz throttle for Viewports + Sala showcase!
	if doSlowAnim then
		uiAnimAcc = 0
		local hudPulse = (hudDamageFlash > 0) and (math.sin(hudDamageFlash * 44) * 0.5 + 0.5) or 0
		if heartsHud.Visible then
			for i, rig in hudHeartRigs do
				local bob = math.sin(nowClock * 3.0 + i * 0.8) * 0.04
				local shake = (hudDamageFlash > 0) and (math.sin(hudDamageFlash * 55 + i) * 0.07) or 0
				StudHeart.SetPivot(rig, CFrame.new(shake, bob, 0) * CFrame.Angles(0, math.sin(nowClock * 1.4 + i * 0.6) * 0.12, 0))
				StudHeart.SetState(rig, true, i <= lastHudHearts, hudPulse)
			end
		end
		-- Client-only Plaza pedestal & gacha orb animation (only runs when camera is near Plaza at (0, 320, 480)!)
		if (camera.CFrame.Position - Vector3.new(0, 325, 480)).Magnitude < 160 then
			local tower = Workspace:FindFirstChild("Lobby_ViewingTower")
			if tower then
				local stands = tower:FindFirstChild("StyleStands")
				if stands then
					for idx = 1, 5 do
						local sm = stands:FindFirstChild("StyleStand_" .. idx)
						if sm then
							local base = sm:GetAttribute("OrbCenter")
							if typeof(base) == "Vector3" then
								local bob = math.sin(nowClock * 2.1 + idx * 0.9) * 0.14
								local cPos = base + Vector3.new(0, bob, 0)
								local orbM = sm:FindFirstChild("ShowcaseMarble")
								if orbM and orbM:IsA("Model") then
									orbM:PivotTo(CFrame.new(cPos) * CFrame.Angles(math.rad(14), nowClock * 0.9 + idx, math.rad(8)))
								end
								for _, ch in sm:GetChildren() do
									if ch:IsA("Model") and string.sub(ch.Name, 1, 10) == "StudSkill_" then
										ch:PivotTo(CFrame.new(cPos) * CFrame.Angles(0, nowClock * 0.65 + idx * 0.7, 0))
										break
									end
								end
							end
						end
					end
				end
				local gm = tower:FindFirstChild("GachaMachine")
				if gm then
					local dc = gm:GetAttribute("DomeCenter")
					if typeof(dc) == "Vector3" then
						for i = 1, 6 do
							local orb = gm:FindFirstChild("GachaOrb_" .. i)
							if orb and orb:IsA("BasePart") then
								local ph = orb:GetAttribute("Phase") or ((i - 1) * math.pi / 3)
								local r = orb:GetAttribute("Radius") or 0.95
								local ang = nowClock * 1.45 + ph
								local yOff = math.sin(nowClock * 2.6 + i * 1.1) * 0.58
								orb.CFrame = CFrame.new(dc + Vector3.new(math.cos(ang) * r, yOff, math.sin(ang) * r))
							end
						end
					end
				end
			end
		end
	end
	if math.abs(camera.FieldOfView - 70) > 0.1 then
		camera.FieldOfView = camera.FieldOfView + (70 - camera.FieldOfView) * math.clamp(dt * 8.0, 0, 1)
	end

	local shootable = canShootNow()
	local spectating = isSpectator()

	local myMarble = getMyMarble()
	local turnMarble = getTurnMarble()

	if shootable or myMarble then
		if keyTurnLeft then aimYaw += dt * 1.9 end
		if keyTurnRight then aimYaw -= dt * 1.9 end
	end
	if shootable then
		if keyPitchUp then aimPitch = math.clamp(aimPitch + dt * 0.9, minPitchRad, maxPitchRad) end
		if keyPitchDown then aimPitch = math.clamp(aimPitch - dt * 0.9, minPitchRad, maxPitchRad) end
		local now = os.clock()
		if (math.abs(aimYaw - lastSentYaw) >= 0.015 or math.abs(aimPitch - lastSentPitch) >= 0.012) and (now - lastPoseSendTime) >= 0.06 then
			lastSentYaw = aimYaw
			lastSentPitch = aimPitch
			lastPoseSendTime = now
			local poseDir = getAimDirection()
			UpdateAimPose:FireServer(poseDir.X, poseDir.Y, poseDir.Z)
		end
	end

	if flickStep == "Charging" and shootable then
		chargePower += chargeDir * dt * 1.15
		if chargePower >= 1.0 then
			chargePower = 1.0
			chargeDir = -1
		elseif chargePower <= 0.1 then
			chargePower = 0.1
			chargeDir = 1
		end
		MatchHUDController.UpdatePangyaBar(false, 0, chargePower, "Slip")
	elseif flickStep == "Accuracy" and shootable then
		local cfg = getPangyaCfg()
		local speed = cfg.baseNeedleSpeed + lockedPower * cfg.powerSpeedScale
		needlePos += needleDir * dt * speed
		if needlePos >= 1.0 then
			needlePos = 1.0
			needleDir = -1
			needleBounces += 1
		elseif needlePos <= 0.0 then
			needlePos = 0.0
			needleDir = 1
			needleBounces += 1
			if needleBounces >= 2 then
				lockAccuracyAndFlick()
			end
		end
		if flickStep == "Accuracy" then
			local absOff = math.abs(needlePos - cfg.sweetSpot)
			MatchHUDController.UpdatePangyaBar(true, needlePos, lockedPower, classifyPangyaGrade(absOff))
		end
	else
		if flickStep ~= "Idle" then
			resetFlickState()
		else
			MatchHUDController.UpdatePangyaBar(false, 0, 0, "Slip")
		end
	end

	local displayPower = (flickStep == "Accuracy") and lockedPower or chargePower
	local c0, c1 = powerGradientColors(displayPower)
	local pCol = c0:Lerp(c1, 0.5)
	powerFill.Size = UDim2.new(1, 0, math.clamp(displayPower, 0.14, 1.0), 0)
	powerFillGradient.Color = ColorSequence.new(c0, c1)

	local aliveInHud = isParticipant() and (state.phase ~= "Lobby" and state.phase ~= "MapVote" and state.phase ~= "RoundEnd" and state.phase ~= "RoundStart")
	local showCurvedPower = aliveInHud and (shootable or state.phase == "WaitMarblesStop" or state.phase == "WaitLagStop")
	MatchHUDController.UpdateCurvedPower(showCurvedPower, displayPower, c0, c1, myMarble and myMarble.Position or nil, camera, dt)

	local baseY = (ArenaConfig.SurfaceY or 0) + (ArenaConfig.MarbleDiameter or 1.0) * 0.5
	local hoverThreshold = baseY + 0.18
	if myMarble and (myMarble.Anchored or myMarble.Position.Y > hoverThreshold) then
		local shadowY = myMarble.Anchored and math.clamp(myMarble.Position.Y - 2.07, -0.44, 2.2) or 0.03
		groundShadowRing.CFrame = CFrame.new(myMarble.Position.X, shadowY, myMarble.Position.Z)
		groundShadowGui.Enabled = true
	else
		groundShadowGui.Enabled = false
	end

	-- Update Classic Stud Two-Handed Flick Rigs for all hovering / just-flicked marbles
	local accentByKey: { [string]: Color3 } = {}
	local entryByKey: { [string]: any } = {}
	for _, entry in (state.scoreboard or {}) do
		entryByKey[entry.key] = entry
		if entry.color then
			accentByKey[entry.key] = Color3.new(entry.color[1], entry.color[2], entry.color[3])
		end
	end
	local showTags = (state.phase ~= "Lobby" and state.phase ~= "MapVote" and state.phase ~= "RoundEnd" and state.phase ~= "RoundStart")
	local seenKeys: { [string]: boolean } = {}
	local mapObj = getActiveMap()
	local activeFolder = mapObj and mapObj:FindFirstChild("Gameplay_Runtime") and mapObj.Gameplay_Runtime:FindFirstChild("ActiveMarbles")
	if activeFolder and state.phase ~= "Lobby" and state.phase ~= "MapVote" and state.phase ~= "RoundEnd" then
		for _, m in activeFolder:GetChildren() do
			if not m:IsA("BasePart") then continue end
			local ownerKey = tostring(m:GetAttribute("OwnerKey") or "")
			if ownerKey == "" then continue end
			seenKeys[ownerKey] = true

			local e = entryByKey[ownerKey]
			if showTags and e and not e.eliminated then
				local tag = getOrCreateMarbleTag(ownerKey)
				if e.isHunter then
					-- Float the 3D Sculta Stud "!" cleanly above the Hunter's marble facing the camera
					local bob = math.sin(nowClock * 4.8) * 0.09
					local pulse = math.sin(nowClock * 6.5) * 0.5 + 0.5
					local sway = math.sin(nowClock * 2.6) * 0.08
					local baseCenter = m.Position + Vector3.new(0, 1.58 + bob, 0)
					local camPos = camera.CFrame.Position
					local flatLookTarget = Vector3.new(camPos.X, baseCenter.Y, camPos.Z)
					local facingCF = ((flatLookTarget - baseCenter).Magnitude > 0.05)
						and CFrame.lookAt(baseCenter, flatLookTarget)
						or CFrame.new(baseCenter)
					StudExclamation.SetPivot(tag.exclamationRig, facingCF * CFrame.Angles(0, 0, sway))
					StudExclamation.SetVisible(tag.exclamationRig, true, pulse)
					for _, rig in tag.heartRigs do
						StudHeart.SetState(rig, false, rig.active, 0)
					end
				else
					StudExclamation.SetVisible(tag.exclamationRig, false, 0)
					local curH = e.hearts or (ArenaConfig.MaxHearts or 3)
					if curH < tag.lastHearts then
						tag.flashTimer = 0.45
					end
					tag.lastHearts = curH
					if tag.flashTimer > 0 then
						tag.flashTimer = math.max(0, tag.flashTimer - dt)
					end
					local pulse = (tag.flashTimer > 0) and (math.sin(tag.flashTimer * 44) * 0.5 + 0.5) or 0

					local baseCenter = m.Position + Vector3.new(0, 1.18, 0)
					local camPos = camera.CFrame.Position
					local flatLookTarget = Vector3.new(camPos.X, baseCenter.Y, camPos.Z)
					local facingCF = ((flatLookTarget - baseCenter).Magnitude > 0.05)
						and CFrame.lookAt(baseCenter, flatLookTarget)
						or CFrame.new(baseCenter)
					local count = #tag.heartRigs
					local spacing = 0.48
					for hi, rig in tag.heartRigs do
						local offsetX = (hi - (count + 1) * 0.5) * spacing
						local bob = math.sin(nowClock * 3.2 + hi * 0.7) * 0.04
						local bounce = (tag.flashTimer > 0) and (pulse * 0.14) or 0
						-- In facingCF local space, -Z points to camera, +X is camera-left -> negate offsetX so heart #1 sits on viewer's left
						local hCF = facingCF * CFrame.new(-offsetX, bob + bounce, 0)
						StudHeart.SetPivot(rig, hCF)
						StudHeart.SetState(rig, true, hi <= curH, pulse)
					end
				end
			end

			-- Render glowing ForceField Parry Shield around any marble currently parrying!
			local pAct = math.max(0, (state.parryActiveLeft and state.parryActiveLeft[ownerKey] or 0) - elapsedSinceSnap)
			local shield = getOrCreateParryShield(ownerKey)
			if pAct > 0.05 then
				local pulseS = 2.05 + math.sin(nowClock * 12) * 0.14
				shield.Size = Vector3.new(pulseS, pulseS, pulseS)
				shield.CFrame = CFrame.new(m.Position)
				shield.Transparency = 0.15
			else
				shield.Transparency = 1
			end

			local accent = accentByKey[ownerKey] or Color3.fromRGB(245, 48, 56)
			local tr = handTracks[ownerKey]
			if not tr then
				local newRig = StudFlickHands.Create(aimFolder, accent)
				StudFlickHands.SetVisible(newRig, false)
				tr = {
					rig = newRig,
					wasHovering = false,
					snapTimer = 0,
					lastPos = m.Position,
					lastFlatDir = Vector3.new(0, 0, -1),
					lastPitch = defaultPitchRad,
					accent = accent,
				}
				handTracks[ownerKey] = tr
			end
			tr.accent = accent

			-- Trigger fake-shot snap animation if this marble just feinted!
			if feintSnapOwnerKey == ownerKey then
				feintSnapOwnerKey = nil
				tr.snapTimer = SNAP_DURATION
			end

			local hovering = m.Anchored and (m.Position.Y > (ArenaConfig.SurfaceY or 0) + 0.85)
			if hovering then
				local flat: Vector3
				local pitch: number
				local chargeAlpha = 0
				if ownerKey == myKey and shootable then
					flat = getFlatAimDirection()
					pitch = aimPitch
					chargeAlpha = isCharging and math.clamp((chargePower - 0.1) / 0.9, 0, 1) or 0
				else
					local lv = m.CFrame.LookVector
					local f = Vector3.new(lv.X, 0, lv.Z)
					flat = (f.Magnitude > 0.01) and f.Unit or Vector3.new(0, 0, -1)
					pitch = math.asin(math.clamp(lv.Y, -0.85, 0.85))
				end
				tr.wasHovering = true
				tr.lastPos = m.Position
				tr.lastFlatDir = flat
				tr.lastPitch = pitch
				StudFlickHands.SetVisible(tr.rig, true)
				if tr.snapTimer > 0 then
					-- Playing Feint fake-flick snap animation while marble stays hovering!
					tr.snapTimer = math.max(0, tr.snapTimer - dt)
					local el = SNAP_DURATION - tr.snapTimer
					local snapAlpha = math.clamp(el / 0.055, 0, 1)
					StudFlickHands.Pose(tr.rig, m.Position, flat, pitch, 0, snapAlpha, accent)
				else
					StudFlickHands.Pose(tr.rig, m.Position, flat, pitch, chargeAlpha, 0, accent)
				end
			else
				if tr.wasHovering then
					tr.wasHovering = false
					tr.snapTimer = SNAP_DURATION
				end
				if tr.snapTimer > 0 then
					tr.snapTimer = math.max(0, tr.snapTimer - dt)
					local elapsed = SNAP_DURATION - tr.snapTimer
					local snapAlpha = math.clamp(elapsed / 0.055, 0, 1)
					StudFlickHands.SetVisible(tr.rig, tr.snapTimer > 0)
					StudFlickHands.Pose(tr.rig, tr.lastPos, tr.lastFlatDir, tr.lastPitch, 0, snapAlpha, accent)
				else
					StudFlickHands.SetVisible(tr.rig, false)
				end
			end
		end
	end
	for k, tag in marbleTags do
		local e = entryByKey[k]
		if (not showTags) or (not seenKeys[k]) or (not e) or e.eliminated then
			StudExclamation.SetVisible(tag.exclamationRig, false, 0)
			for _, rig in tag.heartRigs do
				StudHeart.SetState(rig, false, rig.active, 0)
			end
		end
	end
	for k, shield in parryShieldRings do
		if not seenKeys[k] then
			shield.Transparency = 1
		end
	end
	for k, tr in handTracks do
		if not seenKeys[k] then
			if tr.snapTimer > 0 then
				tr.snapTimer = math.max(0, tr.snapTimer - dt)
				local elapsed = SNAP_DURATION - tr.snapTimer
				local snapAlpha = math.clamp(elapsed / 0.055, 0, 1)
				StudFlickHands.SetVisible(tr.rig, tr.snapTimer > 0)
				StudFlickHands.Pose(tr.rig, tr.lastPos, tr.lastFlatDir, tr.lastPitch, 0, snapAlpha, tr.accent)
			else
				tr.wasHovering = false
				StudFlickHands.SetVisible(tr.rig, false)
			end
		end
	end

	if doSlowAnim and skillWidget.Visible and hudSkillRig then
		local me = entryByKey[myKey]
		local cd = (me and me.skillCooldown) or 0
		local cSign = (me and me.curveSign) or 1
		SkillModels.SetPivot(hudSkillRig, CFrame.new(), nowClock, cSign)
		SkillModels.SetTransparency(hudSkillRig, (cd > 0) and 0.45 or 0)
	end

	MarbleVFXController.SyncMarbleSkills(
		activeFolder,
		showTags,
		nowClock,
		myKey,
		shootable and getFlatAimDirection() or nil
	)
	local hunterKeyNow: string? = nil
	for _, entry in (state.scoreboard or {}) do
		if entry.isHunter and not entry.eliminated then
			hunterKeyNow = entry.key
			break
		end
	end
	MarbleVFXController.SyncRollingVFX(activeFolder, hunterKeyNow)

	if shootable and myMarble then
		local me = entryByKey[myKey]
		local myArmed = (me and me.armedSkill) or ""
		local myCurveSign = (me and me.curveSign) or 1
		local arcCol = pCol
		if myArmed == "CrimsonDrive" then
			arcCol = Color3.fromRGB(255, 64, 52)
		elseif myArmed == "ThunderFlash" then
			arcCol = Color3.fromRGB(255, 222, 36)
		elseif myArmed == "TidalCurve" then
			arcCol = Color3.fromRGB(22, 198, 255)
		elseif myArmed == "SolarNova" then
			arcCol = Color3.fromRGB(52, 214, 255)
		elseif myArmed == "ShadowSplit" then
			arcCol = Color3.fromRGB(250, 122, 26)
		elseif myArmed == "RubberRicochet" then
			arcCol = Color3.fromRGB(255, 118, 144)
		elseif myArmed == "AeroGyro" then
			arcCol = Color3.fromRGB(46, 240, 210)
		elseif myArmed == "CrescentWave" then
			arcCol = Color3.fromRGB(41, 209, 255)
		elseif myArmed == "ClapSwap" then
			arcCol = Color3.fromRGB(188, 66, 255)
		elseif myArmed == "ChronoFreeze" then
			arcCol = Color3.fromRGB(42, 238, 134)
		end
		local launchVel = computeLaunchVelocity(chargePower)
		updateDashedTrajectory(myMarble.Position, launchVel, arcCol, myArmed, myCurveSign)

		activeHighlight.Adornee = myMarble
		activeHighlight.OutlineColor = (state.phase == "LagPhase")
			and Color3.fromRGB(115, 220, 255)
			or (state.turnIsHunter and Color3.fromRGB(255, 80, 60) or Color3.fromRGB(255, 238, 120))
		activeHighlight.Enabled = true
	else
		hideArcVisuals()
		if turnMarble and state.phase == "PlayerTurn" then
			activeHighlight.Adornee = turnMarble
			activeHighlight.OutlineColor = state.turnIsHunter and Color3.fromRGB(255, 80, 60) or Color3.fromRGB(160, 225, 255)
			activeHighlight.Enabled = true
		else
			activeHighlight.Enabled = false
		end
	end

	local salaHum = getSalaHumanoid()
	local aliveInMatch = isParticipant() and (state.phase ~= "Lobby" and state.phase ~= "MapVote" and state.phase ~= "RoundEnd")
	local canCloseSpectate = (not aliveInMatch) and isLiveMatchPhase() and (#getAliveSpectateTargets() > 0)
	if not canCloseSpectate and closeSpectateMode then
		setCloseSpectateMode(false)
	end

	spectateOpenBtn.Visible = canCloseSpectate and (salaHum ~= nil) and (not closeSpectateMode)
	spectateBar.Visible = canCloseSpectate and closeSpectateMode

	-- If player is on the Sala as an Avatar and NOT using close-up spectate cam, hand control to Roblox Custom camera!
	if (not aliveInMatch) and salaHum and (not closeSpectateMode) then
		if localPlayer:GetAttribute("PracticeTableActive") == true or localPlayer:GetAttribute("TitleScreenActive") == true then
			return
		end
		if frozenWalkHumanoid and frozenWalkHumanoid.Parent then
			frozenWalkHumanoid.WalkSpeed = 22
			frozenWalkHumanoid.JumpPower = 50
			frozenWalkHumanoid = nil
		end
		if camera.CameraType ~= Enum.CameraType.Custom then
			camera.CameraType = Enum.CameraType.Custom
		end
		if camera.CameraSubject ~= salaHum then
			camera.CameraSubject = salaHum
		end
		return
	end

	camera.CameraType = Enum.CameraType.Scriptable
	local targetCF: CFrame
	if canCloseSpectate and closeSpectateMode then
		local targets = getAliveSpectateTargets()
		if spectateCursor > #targets then
			spectateCursor = 1
		end
		local chosen = targets[spectateCursor]
		local specMarble = chosen and getMarbleByKey(chosen.key) or turnMarble
		if chosen then
			local statusTag = chosen.isHunter and "เป็นอี!" or string.format("♥%d", chosen.hearts or 3)
			specTargetLbl.Text = string.format("%s • %s", tostring(chosen.name), statusTag)
		end
		if specMarble then
			local focusPos = Vector3.new(specMarble.Position.X, math.max(0.25, specMarble.Position.Y), specMarble.Position.Z)
			local vel = specMarble.AssemblyLinearVelocity
			local planar = Vector3.new(vel.X, 0, vel.Z)
			local dir: Vector3
			if planar.Magnitude > 1.5 then
				dir = planar.Unit
			else
				local toHole = Vector3.new(state.holeCenter.X - focusPos.X, 0, state.holeCenter.Z - focusPos.Z)
				dir = (toHole.Magnitude > 0.1) and toHole.Unit or Vector3.new(0, 0, -1)
			end
			local camPos = focusPos - dir * 11.2 + Vector3.new(0, 7.6, 0)
			targetCF = CFrame.lookAt(camPos, focusPos + dir * 4.2)
		else
			targetCF = CFrame.lookAt(Vector3.new(0, 38, 30), Vector3.new(0, 0, 0))
		end
	elseif (not aliveInMatch) and (state.phase == "Lobby" or state.phase == "MapVote" or state.phase == "RoundEnd") then
		-- Smooth Matchmaking Plaza vista while Avatar finishes loading onto the Plaza (0, 320, 480)
		targetCF = CFrame.lookAt(Vector3.new(0, 334.0, 502.0), Vector3.new(0, 322.5, 456.0))
	elseif spectating or overviewMode or state.phase == "RoundStart" then
		targetCF = CFrame.lookAt(Vector3.new(0, 44, 34), Vector3.new(0, 0, -2))
	elseif myMarble then
		local flatDir = getFlatAimDirection()
		local focusPos = Vector3.new(myMarble.Position.X, math.max(0.25, myMarble.Position.Y), myMarble.Position.Z)
		if shootable then
			-- Slightly offset third-person aiming view so elevation and curve read clearly in 3D
			local rightDir = flatDir:Cross(Vector3.yAxis).Unit
			local camPos = focusPos - flatDir * 11.2 + rightDir * 2.4 + Vector3.new(0, 5.6, 0)
			targetCF = CFrame.lookAt(camPos, focusPos + flatDir * 8.2 + Vector3.new(0, -0.7, 0))
		else
			-- Third-person marble follow cam while rolling / waiting for other turns
			local camPos = focusPos - flatDir * 11.5 + Vector3.new(0, 7.8, 0)
			targetCF = CFrame.lookAt(camPos, focusPos + flatDir * 4.0)
		end
	elseif turnMarble then
		local focusPos = Vector3.new(turnMarble.Position.X, math.max(0.25, turnMarble.Position.Y), turnMarble.Position.Z)
		local toHole = Vector3.new(state.holeCenter.X - focusPos.X, 0, state.holeCenter.Z - focusPos.Z)
		local dir = (toHole.Magnitude > 0.1) and toHole.Unit or Vector3.new(0, 0, -1)
		local camPos = focusPos - dir * 11.5 + Vector3.new(0, 8.2, 0)
		targetCF = CFrame.lookAt(camPos, focusPos + dir * 5.0)
	else
		targetCF = CFrame.lookAt(Vector3.new(0, 38, 30), Vector3.new(0, 0, 0))
	end

	local nextCF = camera.CFrame:Lerp(targetCF, math.clamp(dt * 8.0, 0, 1))
	local shakeOffset = MarbleVFXController.GetCameraShakeOffset(dt)
	camera.CFrame = nextCF * CFrame.new(shakeOffset)
end)
