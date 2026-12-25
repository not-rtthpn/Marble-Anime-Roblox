--!strict
-- LightingController: Zero-Lag Smart Dynamic Lighting (Celestial Palace Golden Hour vs Crisp Arena Daylight)
-- Includes a 1-click Graphics Toggle ("สวย" vs "ลื่นพิเศษ") for smooth 60 FPS on both PC and mobile!

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

-- Ensure Lighting post-processing effects exist locally
local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
if dof then dof.Enabled = false end

local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
if not atmo then
	atmo = Instance.new("Atmosphere")
	atmo.Name = "Atmosphere"
	atmo.Parent = Lighting
end

local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
if not bloom then
	bloom = Instance.new("BloomEffect")
	bloom.Name = "Bloom"
	bloom.Parent = Lighting
end

local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
if not sunRays then
	sunRays = Instance.new("SunRaysEffect")
	sunRays.Name = "SunRays"
	sunRays.Parent = Lighting
end

local colorCorr = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
if not colorCorr then
	colorCorr = Instance.new("ColorCorrectionEffect")
	colorCorr.Name = "ColorCorrection"
	colorCorr.Parent = Lighting
end

-- =========================================================================
-- LIGHTING PRESETS
-- =========================================================================
local PRESETS = {
	Lobby = {
		lighting = {
			ClockTime = 14.8,
			Brightness = 1.35,
			ExposureCompensation = -0.35,
			ShadowSoftness = 0.16,
			EnvironmentDiffuseScale = 0.30,
			EnvironmentSpecularScale = 0.35,
			Ambient = Color3.fromRGB(68, 72, 92),
			OutdoorAmbient = Color3.fromRGB(88, 94, 118),
			ColorShift_Top = Color3.fromRGB(255, 255, 255),
			ColorShift_Bottom = Color3.fromRGB(0, 0, 0),
		},
		atmo = {
			Density = 0.12,
			Offset = 0.25,
			Color = Color3.fromRGB(190, 214, 248),
			Decay = Color3.fromRGB(152, 174, 212),
			Glare = 0.0,
			Haze = 0.15,
		},
		bloomHigh = { Intensity = 0.04, Size = 12, Threshold = 3.5 },
		bloomLow = { Intensity = 0.0, Size = 10, Threshold = 4.0 },
		sunHigh = { Intensity = 0.015, Spread = 0.30 },
		cc = { Brightness = 0.0, Contrast = 0.08, Saturation = 0.08, TintColor = Color3.fromRGB(255, 255, 255) },
	},
	Arena = {
		lighting = {
			ClockTime = 13.8,
			Brightness = 1.95,
			ExposureCompensation = -0.10,
			ShadowSoftness = 0.18,
			EnvironmentDiffuseScale = 0.45,
			EnvironmentSpecularScale = 0.45,
			Ambient = Color3.fromRGB(72, 74, 86),
			OutdoorAmbient = Color3.fromRGB(98, 104, 118),
			ColorShift_Top = Color3.fromRGB(255, 248, 232),
			ColorShift_Bottom = Color3.fromRGB(92, 102, 124),
		},
		atmo = {
			Density = 0.12,
			Offset = 0.10,
			Color = Color3.fromRGB(200, 222, 252),
			Decay = Color3.fromRGB(186, 206, 234),
			Glare = 0.0,
			Haze = 0.15,
		},
		bloomHigh = { Intensity = 0.08, Size = 12, Threshold = 2.4 },
		bloomLow = { Intensity = 0.03, Size = 10, Threshold = 2.8 },
		sunHigh = { Intensity = 0.015, Spread = 0.30 },
		cc = { Brightness = 0.0, Contrast = 0.08, Saturation = 0.10, TintColor = Color3.fromRGB(255, 255, 255) },
	},
}

local currentZone: string = ""
local lowSpecMode = false
localPlayer:SetAttribute("LowSpecGraphics", false)

local function applyZoneLighting(zone: string, instant: boolean?)
	local cfg = PRESETS[zone]
	if not cfg then return end
	currentZone = zone

	local dur = instant and 0.01 or 1.15
	local ti = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	TweenService:Create(Lighting, ti, cfg.lighting):Play()
	TweenService:Create(atmo, ti, cfg.atmo):Play()
	TweenService:Create(colorCorr, ti, cfg.cc):Play()

	if dof then
		dof.Enabled = false
	end

	if lowSpecMode then
		Lighting.GlobalShadows = false
		sunRays.Enabled = false
		bloom.Enabled = true
		TweenService:Create(bloom, ti, cfg.bloomLow):Play()
	else
		Lighting.GlobalShadows = true
		sunRays.Enabled = true
		bloom.Enabled = true
		TweenService:Create(bloom, ti, cfg.bloomHigh):Play()
		TweenService:Create(sunRays, ti, cfg.sunHigh):Play()
	end
end

-- =========================================================================
-- COMPACT 1-CLICK GRAPHICS TOGGLE PILL (Top-Right)
-- =========================================================================
local oldGui = playerGui:FindFirstChild("GraphicsToggleHUD")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "GraphicsToggleHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 15
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local btn = Instance.new("TextButton")
btn.Name = "GraphicsModeBtn"
btn.AnchorPoint = Vector2.new(1, 0)
btn.Position = UDim2.new(1, -16, 0, 12)
btn.Size = UDim2.fromOffset(132, 32)
btn.BackgroundColor3 = Color3.fromRGB(22, 26, 42)
btn.BackgroundTransparency = 0.14
btn.Font = Enum.Font.GothamBlack
btn.TextSize = 12
btn.TextColor3 = Color3.fromRGB(255, 232, 146)
btn.TextStrokeColor3 = Color3.new(0, 0, 0)
btn.TextStrokeTransparency = 0.35
btn.Text = "✨ กราฟิก: สวย"
btn.AutoButtonColor = false
btn.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = btn

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(250, 198, 52)
stroke.Thickness = 2.0
stroke.Transparency = 0.15
stroke.Parent = btn

local function refreshBtnVisual()
	if lowSpecMode then
		btn.Text = "⚡ กราฟิก: ลื่นพิเศษ"
		btn.TextColor3 = Color3.fromRGB(118, 248, 178)
		btn.BackgroundColor3 = Color3.fromRGB(18, 34, 30)
		stroke.Color = Color3.fromRGB(72, 236, 152)
	else
		btn.Text = "✨ กราฟิก: สวย"
		btn.TextColor3 = Color3.fromRGB(255, 232, 146)
		btn.BackgroundColor3 = Color3.fromRGB(22, 26, 42)
		stroke.Color = Color3.fromRGB(250, 198, 52)
	end
end

btn.MouseEnter:Connect(function()
	TweenService:Create(btn, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(138, 34),
	}):Play()
end)
btn.MouseLeave:Connect(function()
	TweenService:Create(btn, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(132, 32),
	}):Play()
end)

btn.Activated:Connect(function()
	lowSpecMode = not lowSpecMode
	localPlayer:SetAttribute("LowSpecGraphics", lowSpecMode)
	refreshBtnVisual()
	applyZoneLighting(currentZone ~= "" and currentZone or "Lobby", false)
end)

-- =========================================================================
-- AUTOMATIC ZONE DETECTION (Sky Celestial Palace Y >= 160 vs Arena Y < 160)
-- =========================================================================
applyZoneLighting("Lobby", true)

local accum = 0
RunService.Heartbeat:Connect(function(dt: number)
	accum += dt
	if accum < 0.25 then return end
	accum = 0

	local onTitle = (localPlayer:GetAttribute("TitleScreenActive") == true)
	gui.Enabled = not onTitle

	local desiredZone = "Lobby"
	if not onTitle then
		local cam = Workspace.CurrentCamera
		local ch = localPlayer.Character
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and hrp.Position.Y >= 160 then
			desiredZone = "Lobby"
		elseif cam and cam.CFrame.Position.Y < 160 then
			desiredZone = "Arena"
		end
	end

	if desiredZone ~= currentZone then
		applyZoneLighting(desiredZone, false)
	end
end)
