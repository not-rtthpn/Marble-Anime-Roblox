--!strict
-- TitleLoadingScreen: Celestial Thai Anime Marble Loading & "Press Anywhere to Start" Screen
-- Runs in ReplicatedFirst for instant startup, preloads assets, sweeps camera across the Floating Celestial Palace,
-- and transitions cleanly into the Lobby upon any click, tap, or keypress.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local UIKit = require(script.Parent:WaitForChild("UIKit"))

pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

local localPlayer = Players.LocalPlayer
while not localPlayer do
	task.wait()
	localPlayer = Players.LocalPlayer
end
local playerGui = localPlayer:WaitForChild("PlayerGui")

localPlayer:SetAttribute("TitleScreenActive", true)

-- Suppress lobby HUDs cleanly until the player presses to start
local hiddenGuis: { ScreenGui } = {}
local function suppressOtherGuis(gui: Instance)
	if gui:IsA("ScreenGui") and gui.Name ~= "ThaiMarbleTitleScreen" then
		if gui.Enabled then
			gui.Enabled = false
			table.insert(hiddenGuis, gui)
		end
	end
end

for _, g in ipairs(playerGui:GetChildren()) do
	suppressOtherGuis(g)
end
local childAddedConn = playerGui.ChildAdded:Connect(function(g)
	if localPlayer:GetAttribute("TitleScreenActive") == true then
		suppressOtherGuis(g)
	end
end)

-- =========================================================================
-- BUILD CELESTIAL TITLE & LOADING UI (DisplayOrder = 999, IgnoreGuiInset)
-- =========================================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ThaiMarbleTitleScreen"
screenGui.IgnoreGuiInset = true
screenGui.ResetOnSpawn = false
screenGui.DisplayOrder = 999
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local GOLD = Color3.fromRGB(255, 210, 74)
local GOLD_SOFT = Color3.fromRGB(255, 236, 158)
local SKY_CYAN = Color3.fromRGB(72, 216, 255)
local ROYAL_VIOLET = Color3.fromRGB(162, 108, 255)
local DEEP_BG = Color3.fromRGB(14, 18, 36)

-- 1. Fullscreen Backdrop (opaque deep celestial twilight while loading -> fades translucent to reveal live 3D Palace!)
local backdrop = Instance.new("Frame")
backdrop.Name = "Backdrop"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = DEEP_BG
backdrop.BackgroundTransparency = 0.0
backdrop.BorderSizePixel = 0
backdrop.ZIndex = 1
backdrop.Parent = screenGui

local bgGrad = Instance.new("UIGradient")
bgGrad.Rotation = 115
bgGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(14, 22, 48)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(26, 24, 62)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(18, 28, 52)),
})
bgGrad.Parent = backdrop

-- Top & Bottom Cinematic Letterbox Vignette Bands (stay softly visible during the live 3D Palace sweep!)
local topVignette = Instance.new("Frame")
topVignette.Name = "TopVignette"
topVignette.Size = UDim2.new(1, 0, 0.34, 0)
topVignette.BackgroundColor3 = Color3.fromRGB(10, 14, 30)
topVignette.BackgroundTransparency = 0.0
topVignette.BorderSizePixel = 0
topVignette.ZIndex = 2
topVignette.Parent = screenGui
local topGrad = Instance.new("UIGradient")
topGrad.Rotation = 90
topGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0.0, 0.10),
	NumberSequenceKeypoint.new(0.55, 0.55),
	NumberSequenceKeypoint.new(1.0, 1.0),
})
topGrad.Parent = topVignette

local botVignette = Instance.new("Frame")
botVignette.Name = "BottomVignette"
botVignette.AnchorPoint = Vector2.new(0, 1)
botVignette.Position = UDim2.fromScale(0, 1)
botVignette.Size = UDim2.new(1, 0, 0.44, 0)
botVignette.BackgroundColor3 = Color3.fromRGB(10, 14, 30)
botVignette.BackgroundTransparency = 0.0
botVignette.BorderSizePixel = 0
botVignette.ZIndex = 2
botVignette.Parent = screenGui
local botGrad = Instance.new("UIGradient")
botGrad.Rotation = 270
botGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0.0, 0.05),
	NumberSequenceKeypoint.new(0.60, 0.45),
	NumberSequenceKeypoint.new(1.0, 1.0),
})
botGrad.Parent = botVignette

-- Animated Floating Decorative Glass Marbles in Background
local orbsLayer = Instance.new("Frame")
orbsLayer.Name = "FloatingOrbs"
orbsLayer.Size = UDim2.fromScale(1, 1)
orbsLayer.BackgroundTransparency = 1
orbsLayer.ZIndex = 3
orbsLayer.Parent = screenGui

type FloatOrb = { frame: Frame, baseX: number, baseY: number, ampX: number, ampY: number, speed: number, phase: number }
local floatOrbs: { FloatOrb } = {}
local orbPalette = {
	Color3.fromRGB(245, 62, 74),
	Color3.fromRGB(48, 198, 255),
	Color3.fromRGB(255, 206, 62),
	Color3.fromRGB(168, 96, 255),
	Color3.fromRGB(62, 224, 134),
	Color3.fromRGB(255, 118, 174),
	Color3.fromRGB(92, 168, 255),
	Color3.fromRGB(255, 164, 58),
}
local orbSpecs = {
	{ 0.12, 0.24, 58, 0.018, 0.025, 0.9 },
	{ 0.86, 0.22, 64, 0.020, 0.022, 0.8 },
	{ 0.18, 0.72, 44, 0.015, 0.028, 1.1 },
	{ 0.84, 0.70, 52, 0.016, 0.024, 1.0 },
	{ 0.07, 0.50, 34, 0.012, 0.020, 1.3 },
	{ 0.92, 0.48, 38, 0.014, 0.022, 1.2 },
	{ 0.30, 0.14, 28, 0.014, 0.018, 1.4 },
	{ 0.72, 0.15, 32, 0.016, 0.018, 1.15 },
}
for i, sp in ipairs(orbSpecs) do
	local col = orbPalette[i]
	local orb = Instance.new("Frame")
	orb.Name = "BgOrb_" .. i
	orb.AnchorPoint = Vector2.new(0.5, 0.5)
	orb.Position = UDim2.fromScale(sp[1], sp[2])
	orb.Size = UDim2.fromOffset(sp[3], sp[3])
	orb.BackgroundColor3 = col
	orb.BackgroundTransparency = 0.28
	orb.BorderSizePixel = 0
	orb.ZIndex = 3
	orb.Parent = orbsLayer
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = orb
	local st = Instance.new("UIStroke")
	st.Color = Color3.new(1, 1, 1)
	st.Thickness = 2.0
	st.Transparency = 0.45
	st.Parent = orb
	local band = Instance.new("Frame")
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(0.5, 0.5)
	band.Size = UDim2.fromScale(0.76, 0.24)
	band.Rotation = -28
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	band.BackgroundTransparency = 0.38
	band.BorderSizePixel = 0
	band.ZIndex = 4
	band.Parent = orb
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(1, 0)
	bc.Parent = band
	local gloss = Instance.new("Frame")
	gloss.Position = UDim2.fromScale(0.20, 0.16)
	gloss.Size = UDim2.fromScale(0.28, 0.20)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.30
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 5
	gloss.Parent = orb
	local gc = Instance.new("UICorner")
	gc.CornerRadius = UDim.new(1, 0)
	gc.Parent = gloss

	table.insert(floatOrbs, {
		frame = orb,
		baseX = sp[1],
		baseY = sp[2],
		ampX = sp[4],
		ampY = sp[5],
		speed = sp[6],
		phase = i * 1.15,
	})
end

-- =========================================================================
-- 2. HERO LOGO CONTAINER (Center-Top)
-- =========================================================================
local contentRoot = Instance.new("Frame")
contentRoot.Name = "ContentRoot"
contentRoot.Size = UDim2.fromScale(1, 1)
contentRoot.BackgroundTransparency = 1
contentRoot.ZIndex = 10
contentRoot.Parent = screenGui
UIKit.AttachResponsiveScale(contentRoot)

local logoBox = Instance.new("Frame")
logoBox.Name = "LogoBox"
logoBox.AnchorPoint = Vector2.new(0.5, 0.5)
logoBox.Position = UDim2.fromScale(0.5, 0.33)
logoBox.Size = UDim2.fromOffset(620, 210)
logoBox.BackgroundTransparency = 1
logoBox.ZIndex = 12
logoBox.Parent = contentRoot

-- Top Celestial Tag Pill
local crestPill = Instance.new("Frame")
crestPill.AnchorPoint = Vector2.new(0.5, 0)
crestPill.Position = UDim2.new(0.5, 0, 0, 6)
crestPill.Size = UDim2.fromOffset(310, 30)
crestPill.BackgroundColor3 = Color3.fromRGB(22, 28, 54)
crestPill.BackgroundTransparency = 0.14
crestPill.ZIndex = 13
crestPill.Parent = logoBox
local cpCorner = Instance.new("UICorner")
cpCorner.CornerRadius = UDim.new(1, 0)
cpCorner.Parent = crestPill
local cpStroke = Instance.new("UIStroke")
cpStroke.Color = GOLD
cpStroke.Thickness = 2.0
cpStroke.Parent = crestPill

local crestLbl = Instance.new("TextLabel")
crestLbl.Size = UDim2.fromScale(1, 1)
crestLbl.BackgroundTransparency = 1
crestLbl.Font = Enum.Font.GothamBlack
crestLbl.TextSize = 13
crestLbl.TextColor3 = GOLD_SOFT
crestLbl.Text = "★  วังลอยฟ้า • THAI CELESTIAL ARENA  ★"
crestLbl.ZIndex = 14
crestLbl.Parent = crestPill

-- Main Title Shadow + Gleaming White-to-Gold Thai Title
local titleShadow = Instance.new("TextLabel")
titleShadow.AnchorPoint = Vector2.new(0.5, 0)
titleShadow.Position = UDim2.new(0.5, 0, 0, 48)
titleShadow.Size = UDim2.new(1, 0, 0, 86)
titleShadow.BackgroundTransparency = 1
titleShadow.Font = Enum.Font.GothamBlack
titleShadow.TextScaled = true
titleShadow.TextColor3 = Color3.fromRGB(16, 12, 28)
titleShadow.TextTransparency = 0.25
titleShadow.Text = "ลูกแก้วอนิเมะ"
titleShadow.ZIndex = 13
titleShadow.Parent = logoBox

local titleMain = Instance.new("TextLabel")
titleMain.Name = "TitleMain"
titleMain.AnchorPoint = Vector2.new(0.5, 0)
titleMain.Position = UDim2.new(0.5, 0, 0, 42)
titleMain.Size = UDim2.new(1, 0, 0, 86)
titleMain.BackgroundTransparency = 1
titleMain.Font = Enum.Font.GothamBlack
titleMain.TextScaled = true
titleMain.TextColor3 = Color3.new(1, 1, 1)
titleMain.TextStrokeColor3 = Color3.fromRGB(26, 20, 44)
titleMain.TextStrokeTransparency = 0.05
titleMain.Text = "ลูกแก้วอนิเมะ"
titleMain.ZIndex = 14
titleMain.Parent = logoBox
local tGrad = Instance.new("UIGradient")
tGrad.Rotation = 90
tGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 238, 172)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 192, 62)),
})
tGrad.Parent = titleMain

local subTitle = Instance.new("TextLabel")
subTitle.AnchorPoint = Vector2.new(0.5, 0)
subTitle.Position = UDim2.new(0.5, 0, 0, 130)
subTitle.Size = UDim2.new(1, 0, 0, 26)
subTitle.BackgroundTransparency = 1
subTitle.Font = Enum.Font.GothamBlack
subTitle.TextSize = 18
subTitle.TextColor3 = SKY_CYAN
subTitle.TextStrokeColor3 = Color3.fromRGB(10, 16, 32)
subTitle.TextStrokeTransparency = 0.10
subTitle.Text = "A N I M E   M A R B L E   C L A S H"
subTitle.ZIndex = 14
subTitle.Parent = logoBox

-- 3 Orbiting Signature Mini-Marble Emblems beneath Title
local emblemRow = Instance.new("Frame")
emblemRow.AnchorPoint = Vector2.new(0.5, 0)
emblemRow.Position = UDim2.new(0.5, 0, 0, 166)
emblemRow.Size = UDim2.fromOffset(180, 34)
emblemRow.BackgroundTransparency = 1
emblemRow.ZIndex = 14
emblemRow.Parent = logoBox

local emblemOrbs: { Frame } = {}
local emblemCols = { Color3.fromRGB(245, 58, 68), SKY_CYAN, ROYAL_VIOLET }
for i = 1, 3 do
	local e = Instance.new("Frame")
	e.AnchorPoint = Vector2.new(0.5, 0.5)
	e.Position = UDim2.new(0.5, (i - 2) * 44, 0.5, 0)
	e.Size = UDim2.fromOffset(22, 22)
	e.BackgroundColor3 = emblemCols[i]
	e.ZIndex = 15
	e.Parent = emblemRow
	local ec = Instance.new("UICorner")
	ec.CornerRadius = UDim.new(1, 0)
	ec.Parent = e
	local es = Instance.new("UIStroke")
	es.Color = Color3.new(1, 1, 1)
	es.Thickness = 2
	es.Parent = e
	table.insert(emblemOrbs, e)
end

-- =========================================================================
-- 3. LOADING PROGRESS BAR SECTION (Phase 1)
-- =========================================================================
local loadingContainer = Instance.new("Frame")
loadingContainer.Name = "LoadingContainer"
loadingContainer.AnchorPoint = Vector2.new(0.5, 1)
loadingContainer.Position = UDim2.new(0.5, 0, 0.86, 0)
loadingContainer.Size = UDim2.fromOffset(480, 74)
loadingContainer.BackgroundTransparency = 1
loadingContainer.ZIndex = 15
loadingContainer.Parent = contentRoot

local loadStatusLbl = Instance.new("TextLabel")
loadStatusLbl.Position = UDim2.fromOffset(4, 0)
loadStatusLbl.Size = UDim2.new(0.75, 0, 0, 24)
loadStatusLbl.BackgroundTransparency = 1
loadStatusLbl.Font = Enum.Font.GothamBold
loadStatusLbl.TextSize = 14
loadStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
loadStatusLbl.TextColor3 = Color3.fromRGB(238, 244, 255)
loadStatusLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
loadStatusLbl.TextStrokeTransparency = 0.25
loadStatusLbl.Text = "กำลังเตรียมวังลอยฟ้า..."
loadStatusLbl.ZIndex = 16
loadStatusLbl.Parent = loadingContainer

local loadPctLbl = Instance.new("TextLabel")
loadPctLbl.AnchorPoint = Vector2.new(1, 0)
loadPctLbl.Position = UDim2.new(1, -4, 0, 0)
loadPctLbl.Size = UDim2.new(0.24, 0, 0, 24)
loadPctLbl.BackgroundTransparency = 1
loadPctLbl.Font = Enum.Font.GothamBlack
loadPctLbl.TextSize = 15
loadPctLbl.TextXAlignment = Enum.TextXAlignment.Right
loadPctLbl.TextColor3 = GOLD
loadPctLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
loadPctLbl.TextStrokeTransparency = 0.2
loadPctLbl.Text = "0%"
loadPctLbl.ZIndex = 16
loadPctLbl.Parent = loadingContainer

local barTrack = Instance.new("Frame")
barTrack.Position = UDim2.fromOffset(0, 30)
barTrack.Size = UDim2.new(1, 0, 0, 22)
barTrack.BackgroundColor3 = Color3.fromRGB(18, 24, 44)
barTrack.BackgroundTransparency = 0.08
barTrack.ClipsDescendants = true
barTrack.ZIndex = 16
barTrack.Parent = loadingContainer
local btCorner = Instance.new("UICorner")
btCorner.CornerRadius = UDim.new(1, 0)
btCorner.Parent = barTrack
local btStroke = Instance.new("UIStroke")
btStroke.Color = GOLD
btStroke.Thickness = 2.4
btStroke.Parent = barTrack

local barFill = Instance.new("Frame")
barFill.Name = "BarFill"
barFill.Size = UDim2.new(0.04, 0, 1, 0)
barFill.BackgroundColor3 = Color3.new(1, 1, 1)
barFill.BorderSizePixel = 0
barFill.ZIndex = 17
barFill.Parent = barTrack
local bfCorner = Instance.new("UICorner")
bfCorner.CornerRadius = UDim.new(1, 0)
bfCorner.Parent = barFill
local bfGrad = Instance.new("UIGradient")
bfGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, SKY_CYAN),
	ColorSequenceKeypoint.new(0.55, GOLD),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 108, 92)),
})
bfGrad.Parent = barFill

local barShimmer = Instance.new("Frame")
barShimmer.Position = UDim2.fromScale(-0.3, 0)
barShimmer.Size = UDim2.fromScale(0.28, 1)
barShimmer.BackgroundColor3 = Color3.new(1, 1, 1)
barShimmer.BackgroundTransparency = 0.55
barShimmer.BorderSizePixel = 0
barShimmer.ZIndex = 18
barShimmer.Parent = barFill

-- =========================================================================
-- 4. "PRESS ANYWHERE TO START" PROMPT (Phase 2 — Revealed at 100%)
-- =========================================================================
local pressContainer = Instance.new("Frame")
pressContainer.Name = "PressAnywhereContainer"
pressContainer.AnchorPoint = Vector2.new(0.5, 1)
pressContainer.Position = UDim2.new(0.5, 0, 0.85, 0)
pressContainer.Size = UDim2.fromOffset(520, 86)
pressContainer.BackgroundTransparency = 1
pressContainer.Visible = false
pressContainer.ZIndex = 18
pressContainer.Parent = contentRoot

local pressPill = Instance.new("Frame")
pressPill.Name = "PressPill"
pressPill.AnchorPoint = Vector2.new(0.5, 0.5)
pressPill.Position = UDim2.fromScale(0.5, 0.5)
pressPill.Size = UDim2.fromOffset(440, 64)
pressPill.BackgroundColor3 = Color3.fromRGB(16, 22, 42)
pressPill.BackgroundTransparency = 0.22
pressPill.ZIndex = 19
pressPill.Parent = pressContainer
local ppCorner = Instance.new("UICorner")
ppCorner.CornerRadius = UDim.new(1, 0)
ppCorner.Parent = pressPill
local ppStroke = Instance.new("UIStroke")
ppStroke.Color = GOLD
ppStroke.Thickness = 2.8
ppStroke.Parent = pressPill

local pressThaiLbl = Instance.new("TextLabel")
pressThaiLbl.Position = UDim2.fromOffset(0, 7)
pressThaiLbl.Size = UDim2.new(1, 0, 0, 30)
pressThaiLbl.BackgroundTransparency = 1
pressThaiLbl.Font = Enum.Font.GothamBlack
pressThaiLbl.TextSize = 23
pressThaiLbl.TextColor3 = Color3.new(1, 1, 1)
pressThaiLbl.TextStrokeColor3 = Color3.fromRGB(16, 14, 30)
pressThaiLbl.TextStrokeTransparency = 0.08
pressThaiLbl.Text = "✨ แตะหน้าจอเพื่อเข้าสู่เกม ✨"
pressThaiLbl.ZIndex = 20
pressThaiLbl.Parent = pressPill

local pressEngLbl = Instance.new("TextLabel")
pressEngLbl.Position = UDim2.fromOffset(0, 38)
pressEngLbl.Size = UDim2.new(1, 0, 0, 18)
pressEngLbl.BackgroundTransparency = 1
pressEngLbl.Font = Enum.Font.GothamBold
pressEngLbl.TextSize = 12
pressEngLbl.TextColor3 = GOLD_SOFT
pressEngLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
pressEngLbl.TextStrokeTransparency = 0.25
pressEngLbl.Text = "PRESS ANYWHERE TO START  •  คลิก / แตะ / กดปุ่มใดก็ได้"
pressEngLbl.ZIndex = 20
pressEngLbl.Parent = pressPill

-- Bottom Rotating Thai Gameplay Tips + Version Footer
local tipLbl = Instance.new("TextLabel")
tipLbl.AnchorPoint = Vector2.new(0.5, 1)
tipLbl.Position = UDim2.new(0.5, 0, 1, -24)
tipLbl.Size = UDim2.new(0.85, 0, 0, 24)
tipLbl.BackgroundTransparency = 1
tipLbl.Font = Enum.Font.GothamBold
tipLbl.TextSize = 13
tipLbl.TextColor3 = Color3.fromRGB(220, 232, 250)
tipLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
tipLbl.TextStrokeTransparency = 0.2
tipLbl.Text = "💡 เคล็ดลับ: เดินเหยียบแท่นนีออน (1v1 / 2-6 / 2v2) หน้าวังลอยฟ้าเพื่อลงแข่ง!"
tipLbl.ZIndex = 16
tipLbl.Parent = contentRoot

local verLbl = Instance.new("TextLabel")
verLbl.AnchorPoint = Vector2.new(1, 1)
verLbl.Position = UDim2.new(1, -18, 1, -12)
verLbl.Size = UDim2.fromOffset(190, 18)
verLbl.BackgroundTransparency = 1
verLbl.Font = Enum.Font.GothamMedium
verLbl.TextSize = 11
verLbl.TextXAlignment = Enum.TextXAlignment.Right
verLbl.TextColor3 = Color3.fromRGB(185, 200, 224)
verLbl.Text = "v0.8 • วังลอยฟ้า & Pet Marbles"
verLbl.ZIndex = 16
verLbl.Parent = contentRoot

-- Golden Transition Flash Overlay
local flashOverlay = Instance.new("Frame")
flashOverlay.Size = UDim2.fromScale(1, 1)
flashOverlay.BackgroundColor3 = GOLD_SOFT
flashOverlay.BackgroundTransparency = 1
flashOverlay.BorderSizePixel = 0
flashOverlay.ZIndex = 50
flashOverlay.Parent = screenGui

-- Fullscreen Invisible Click/Tap Catcher ("Press Anywhere")
local clickCatcher = Instance.new("TextButton")
clickCatcher.Name = "PressAnywhereCatcher"
clickCatcher.Size = UDim2.fromScale(1, 1)
clickCatcher.BackgroundTransparency = 1
clickCatcher.Text = ""
clickCatcher.AutoButtonColor = false
clickCatcher.Visible = false
clickCatcher.ZIndex = 40
clickCatcher.Parent = screenGui

-- =========================================================================
-- 5. ANIMATION, REAL LOADING SEQUENCE & LIVE 3D PALACE CAMERA SWEEP
-- =========================================================================
local TIPS = {
	"💡 เคล็ดลับ: เดินเหยียบแท่นนีออน (1v1 / 2-6 / 2v2) หน้าวังลอยฟ้าเพื่อลงแข่ง!",
	"💡 เคล็ดลับ: ลงหลุมก่อนจะเป็น 'อี' (ขึ้น ! 3D) ไล่ชนลูกแก้วคนอื่นให้หัวใจหมด!",
	"💡 เคล็ดลับ: กดปัดป้อง [E] (Parry) ลดโอกาสเสียหัวใจ 40% คูลดาวน์ 2 ตา!",
	"💡 เคล็ดลับ: ใส่ลูกแก้ว Pet ลอยข้างตัวโชว์เอฟเฟกต์สกิลได้สูงสุด 3 ลูกในคลัง!",
	"💡 เคล็ดลับ: เดินข้ามสะพานเมฆด้านหลังวังไปซ้อมดีดที่เกาะฝึกมินิได้เลย!",
}

local isReady = false
local isDismissed = false
local startClock = os.clock()
local plazaOrigin = Vector3.new(0, 320, 480)
local palaceVisible = false

local renderConn: RBXScriptConnection? = nil
local inputConn: RBXScriptConnection? = nil

local function playStartChime()
	pcall(function()
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://9119713951"
		s.Volume = 0.55
		s.PlaybackSpeed = 1.1
		s.Parent = SoundService
		s:Play()
		task.delay(2.0, function()
			if s.Parent then s:Destroy() end
		end)
	end)
end

local function dismissTitleScreen()
	if not isReady or isDismissed then return end
	isDismissed = true
	clickCatcher.Visible = false

	playStartChime()

	-- Restore other HUDs cleanly
	localPlayer:SetAttribute("TitleScreenActive", false)
	if childAddedConn then childAddedConn:Disconnect() end
	if inputConn then inputConn:Disconnect() end

	-- Soft golden flash + smooth zoom-up fade out!
	flashOverlay.BackgroundTransparency = 0.55
	TweenService:Create(flashOverlay, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()

	TweenService:Create(logoBox, TweenInfo.new(0.48, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
		Position = UDim2.fromScale(0.5, 0.22),
	}):Play()
	TweenService:Create(pressContainer, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0.94, 0),
	}):Play()
	TweenService:Create(backdrop, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	TweenService:Create(topVignette, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	TweenService:Create(botVignette, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()

	for _, desc in ipairs(screenGui:GetDescendants()) do
		if desc:IsA("TextLabel") then
			TweenService:Create(desc, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				TextTransparency = 1,
				TextStrokeTransparency = 1,
			}):Play()
		elseif desc:IsA("UIStroke") then
			TweenService:Create(desc, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
			}):Play()
		elseif desc:IsA("Frame") and desc ~= flashOverlay and desc ~= backdrop and desc ~= topVignette and desc ~= botVignette then
			TweenService:Create(desc, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			}):Play()
		end
	end

	-- Return camera smoothly to player avatar
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		local ch = localPlayer.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
	end

	for _, g in ipairs(hiddenGuis) do
		if g and g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hiddenGuis)

	task.delay(0.55, function()
		if screenGui and screenGui.Parent then
			screenGui:Destroy()
		end
	end)
end

clickCatcher.Activated:Connect(dismissTitleScreen)
inputConn = UserInputService.InputBegan:Connect(function(input: InputObject, _gpe: boolean)
	if not isReady or isDismissed then return end
	local ut = input.UserInputType
	if ut == Enum.UserInputType.MouseButton1
		or ut == Enum.UserInputType.Touch
		or ut == Enum.UserInputType.Keyboard
		or ut == Enum.UserInputType.Gamepad1 then
		dismissTitleScreen()
	end
end)

-- Live Animation Loop: floating orbs, orbiting emblems, pulsing Press Anywhere & 3D Celestial Palace Camera Sweep!
renderConn = RunService.RenderStepped:Connect(function()
	local t = os.clock() - startClock

	-- Animate background orbs
	for _, fo in ipairs(floatOrbs) do
		local x = fo.baseX + math.sin(t * fo.speed + fo.phase) * fo.ampX
		local y = fo.baseY + math.cos(t * fo.speed * 0.85 + fo.phase) * fo.ampY
		fo.frame.Position = UDim2.fromScale(x, y)
	end

	-- Animate 3 mini-marble emblems under Logo
	for i, e in ipairs(emblemOrbs) do
		local dy = math.sin(t * 3.0 + i * 1.4) * 5.5
		e.Position = UDim2.new(0.5, (i - 2) * 44, 0.5, dy)
	end

	-- Shimmer across progress bar while loading
	if loadingContainer.Visible then
		local sx = ((t * 0.95) % 1.6) - 0.3
		barShimmer.Position = UDim2.fromScale(sx, 0)
	end

	-- Rotate gameplay tips every 3.5 seconds
	local tipIdx = (math.floor(t / 3.5) % #TIPS) + 1
	tipLbl.Text = TIPS[tipIdx]

	-- Pulse "Press Anywhere to Start" pill smoothly once ready
	if isReady and pressContainer.Visible then
		local pulse = 0.5 + 0.5 * math.sin(t * 3.4)
		pressThaiLbl.TextTransparency = 0.02 + pulse * 0.18
		ppStroke.Thickness = 2.4 + pulse * 1.4
		pressPill.Size = UDim2.fromOffset(440 + math.floor(pulse * 12), 64 + math.floor(pulse * 4))
	end

	-- Slow majestic 3D camera sweep in front of our Floating Thai Celestial Palace!
	if palaceVisible and not isDismissed then
		local cam = Workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
			local ang = math.sin(t * 0.22) * 0.38
			local dist = 148.0
			local camPos = plazaOrigin + Vector3.new(math.sin(ang) * dist, 62.0 + math.sin(t * 0.4) * 4.0, 88.0 + math.cos(ang) * 48.0)
			local lookAt = plazaOrigin + Vector3.new(0, 44.0, -56.0)
			cam.CFrame = CFrame.lookAt(camPos, lookAt)
		end
	end
end)

-- =========================================================================
-- 6. REAL ASSET & LOBBY LOADING PROGRESSION -> MORPH INTO "PRESS ANYWHERE"
-- =========================================================================
local function setProgress(pct: number, statusText: string)
	local clamped = math.clamp(pct, 0, 100)
	loadStatusLbl.Text = statusText
	loadPctLbl.Text = string.format("%d%%", math.floor(clamped + 0.5))
	TweenService:Create(barFill, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.new(math.max(0.04, clamped / 100), 0, 1, 0),
	}):Play()
end

task.spawn(function()
	setProgress(12, "กำลังเชื่อมต่อเซิร์ฟเวอร์...")
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	setProgress(35, "กำลังโหลดสกิลและลูกแก้ว...")

	-- Preload Shared modules/assets non-blockingly with a short safety timeout
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	if sharedFolder then
		local preloadDone = false
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(sharedFolder:GetDescendants())
			end)
			preloadDone = true
		end)
		local pWait = os.clock()
		while not preloadDone and (os.clock() - pWait) < 0.7 do
			task.wait(0.05)
		end
	end
	setProgress(64, "กำลังเตรียมวังลอยฟ้าบนก้อนเมฆ...")

	-- Wait for Floating Celestial Palace Lobby & Origin attribute (capped at 1.4s so it never stalls!)
	local t0 = os.clock()
	local tower: Instance? = Workspace:FindFirstChild("Lobby_ViewingTower")
	while not tower and (os.clock() - t0) < 1.4 do
		task.wait(0.08)
		tower = Workspace:FindFirstChild("Lobby_ViewingTower")
	end
	if tower then
		local origAttr = tower:GetAttribute("PlazaOrigin")
		if typeof(origAttr) == "Vector3" then
			plazaOrigin = origAttr
		end
	end
	setProgress(88, "กำลังจัดเตรียมลูกแก้ว Pet และเอฟเฟกต์...")
	task.wait(0.35)
	setProgress(100, "พร้อมเข้าสู่วังลอยฟ้าแล้ว!")
	task.wait(0.28)

	-- Reveal the live 3D Floating Thai Celestial Palace behind the Title Logo!
	palaceVisible = true
	TweenService:Create(backdrop, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 0.78,
	}):Play()
	TweenService:Create(orbsLayer, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0, -0.04),
	}):Play()
	for _, desc in ipairs(orbsLayer:GetDescendants()) do
		if desc:IsA("Frame") then
			TweenService:Create(desc, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			}):Play()
		elseif desc:IsA("UIStroke") then
			TweenService:Create(desc, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
			}):Play()
		end
	end

	-- Swap Progress Bar -> Pulsing "PRESS ANYWHERE TO START" Prompt!
	loadingContainer.Visible = false
	pressContainer.Visible = true
	clickCatcher.Visible = true
	task.delay(0.25, function()
		if not isDismissed then
			isReady = true
		end
	end)
end)
