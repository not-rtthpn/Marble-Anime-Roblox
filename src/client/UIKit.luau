--!strict
-- UIKit: Tactical Classic Stud — Serious Competitive Roblox Stud Design System
-- Dark slate brick surfaces, sharp 3-5px bevels, single-ImageLabel tiled Stud texture overlay,
-- native geometric vector icons (zero emojis, zero tofu boxes), zero RenderStepped loops.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UIKit = {}

-- Verified real round Classic Roblox Stud tile texture (single ImageLabel per surface!)
UIKit.StudTextureId = "rbxassetid://6927295847"

UIKit.Theme = {
	Outline = Color3.fromRGB(10, 13, 18),
	TextDark = Color3.fromRGB(16, 20, 28),
	TextMuted = Color3.fromRGB(152, 164, 184),
	TextLight = Color3.fromRGB(242, 246, 252),

	-- Serious Dark Slate Brick surfaces (keeps legacy key names for compatibility)
	SurfaceCream = Color3.fromRGB(24, 29, 38),
	SurfaceWarm = Color3.fromRGB(34, 41, 54),
	SurfaceInset = Color3.fromRGB(15, 19, 26),
	SurfaceTray = Color3.fromRGB(11, 14, 19),
	SurfaceLip = Color3.fromRGB(12, 15, 21),

	HeaderRed = Color3.fromRGB(184, 38, 46),
	HeaderRedLip = Color3.fromRGB(108, 18, 24),

	ToyYellow = Color3.fromRGB(228, 168, 36),
	ToyYellowLip = Color3.fromRGB(142, 98, 14),

	ToyBlue = Color3.fromRGB(36, 118, 212),
	ToyBlueLip = Color3.fromRGB(18, 66, 128),

	ToyGreen = Color3.fromRGB(34, 156, 88),
	ToyGreenLip = Color3.fromRGB(18, 92, 50),

	ToyOrange = Color3.fromRGB(212, 92, 28),
	ToyOrangeLip = Color3.fromRGB(132, 48, 12),

	ToySlate = Color3.fromRGB(58, 66, 82),
	ToySlateLip = Color3.fromRGB(32, 37, 46),

	ToyPurple = Color3.fromRGB(124, 62, 194),
	ToyPurpleLip = Color3.fromRGB(72, 32, 120),

	ToyGold = Color3.fromRGB(240, 186, 48),
	ToyGoldLip = Color3.fromRGB(152, 106, 14),
}

function UIKit.Darken(c: Color3, amount: number): Color3
	return Color3.new(
		math.clamp(c.R * (1 - amount), 0, 1),
		math.clamp(c.G * (1 - amount), 0, 1),
		math.clamp(c.B * (1 - amount), 0, 1)
	)
end

function UIKit.Lighten(c: Color3, amount: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), math.clamp(amount, 0, 1))
end

-- Sharp Classic Brick corners (clamps panels/buttons to crisp 3-5px while keeping circular icons/dots >= 20 intact)
local function brickRadius(r: number?): number
	local v = r or 4
	if v >= 20 then return v end
	return math.clamp(math.floor(v * 0.4), 3, 5)
end

function UIKit.Corner(inst: GuiObject, radius: number): UICorner
	local c = inst:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, brickRadius(radius))
	c.Parent = inst
	return c
end

function UIKit.Stroke(inst: GuiObject, color: Color3?, thickness: number?, transparency: number?): UIStroke
	local s = inst:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	s.Color = color or UIKit.Theme.Outline
	s.Thickness = thickness or 2.0
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.Parent = inst
	return s
end

-- Crisp 2px top highlight bevel (replaces cartoon oval gloss!)
function UIKit.AddGloss(parent: GuiObject, _radius: number?, alpha: number?): Frame
	local old = parent:FindFirstChild("ToyGloss")
	if old then old:Destroy() end
	local g = Instance.new("Frame")
	g.Name = "ToyGloss"
	g.Position = UDim2.new(0, 1, 0, 1)
	g.Size = UDim2.new(1, -2, 0, 2)
	g.BackgroundColor3 = Color3.new(1, 1, 1)
	g.BackgroundTransparency = math.clamp(alpha or 0.78, 0.68, 0.92)
	g.BorderSizePixel = 0
	g.ZIndex = parent.ZIndex
	g.Parent = parent
	return g
end

-- Full-coverage tiled Classic Roblox Stud Texture overlay (single ImageLabel!)
function UIKit.AddStudOverlay(parent: GuiObject, transparency: number?, tileSize: number?, tint: Color3?): ImageLabel
	local old = parent:FindFirstChild("StudPattern")
	if old then old:Destroy() end
	local sz = tileSize or 24
	local img = Instance.new("ImageLabel")
	img.Name = "StudPattern"
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.Image = UIKit.StudTextureId
	img.ImageColor3 = tint or Color3.new(1, 1, 1)
	img.ImageTransparency = transparency or 0.78
	img.ScaleType = Enum.ScaleType.Tile
	img.TileSize = UDim2.fromOffset(sz, sz)
	img.ClipsDescendants = true
	img.ZIndex = parent.ZIndex
	img.Parent = parent
	return img
end

-- Kept name for callers; uses genuine round Classic Roblox Stud texture
function UIKit.AddStudPattern(parent: GuiObject, studColor: Color3?, _rows: number?, _cols: number?)
	UIKit.AddStudOverlay(parent, 0.68, 24, studColor or Color3.new(1, 1, 1))
end

-- Crisp geometric vector icons (guaranteed zero tofu boxes across all platforms!)
function UIKit.MakeIcon(kind: string, sizePx: number, color: Color3?, parent: Instance?, zIndex: number?): Frame
	local root = Instance.new("Frame")
	root.Name = "Icon_" .. kind
	root.Size = UDim2.fromOffset(sizePx, sizePx)
	root.BackgroundTransparency = 1
	root.ZIndex = zIndex or 5
	if parent then root.Parent = parent end
	local z = root.ZIndex
	local col = color or Color3.new(1, 1, 1)

	local function part(szScale: UDim2, posScale: UDim2, bg: Color3, rad: number?, anchor: Vector2?, rot: number?): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
		f.Position = posScale
		f.Size = szScale
		f.BackgroundColor3 = bg
		f.BorderSizePixel = 0
		f.Rotation = rot or 0
		f.ZIndex = z
		f.Parent = root
		if rad and rad > 0 then
			UIKit.Corner(f, rad)
		end
		return f
	end

	if kind == "coin" then
		local rim = part(UDim2.fromScale(0.92, 0.92), UDim2.fromScale(0.5, 0.5), UIKit.Theme.ToyYellowLip, 99)
		UIKit.Stroke(rim, UIKit.Theme.Outline, 1.8)
		local inner = part(UDim2.fromScale(0.72, 0.72), UDim2.fromScale(0.5, 0.46), UIKit.Theme.ToyYellow, 99)
		UIKit.Stroke(inner, UIKit.Lighten(UIKit.Theme.ToyYellow, 0.45), 1.2, 0.25)
		part(UDim2.fromScale(0.24, 0.42), UDim2.fromScale(0.5, 0.46), UIKit.Theme.ToyYellowLip, 3)
		part(UDim2.fromScale(0.18, 0.14), UDim2.fromScale(0.36, 0.28), Color3.new(1, 1, 1), 99)
	elseif kind == "spin" then
		local orb = part(UDim2.fromScale(0.88, 0.88), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1), 99)
		orb.ClipsDescendants = true
		UIKit.Stroke(orb, UIKit.Theme.Outline, 1.8)
		local topHalf = Instance.new("Frame")
		topHalf.Size = UDim2.fromScale(1, 0.5)
		topHalf.BackgroundColor3 = UIKit.Theme.HeaderRed
		topHalf.BorderSizePixel = 0
		topHalf.ZIndex = z
		topHalf.Parent = orb
		local band = Instance.new("Frame")
		band.AnchorPoint = Vector2.new(0, 0.5)
		band.Position = UDim2.fromScale(0, 0.5)
		band.Size = UDim2.new(1, 0, 0.14, 0)
		band.BackgroundColor3 = UIKit.Theme.Outline
		band.BorderSizePixel = 0
		band.ZIndex = z + 1
		band.Parent = orb
		local knob = part(UDim2.fromScale(0.30, 0.30), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1), 99)
		knob.ZIndex = z + 2
		UIKit.Stroke(knob, UIKit.Theme.Outline, 1.6)
	elseif kind == "bag" then
		part(UDim2.fromScale(0.42, 0.24), UDim2.fromScale(0.5, 0.20), col, 99)
		local body = part(UDim2.fromScale(0.76, 0.64), UDim2.fromScale(0.5, 0.60), col, 6)
		UIKit.Stroke(body, UIKit.Theme.Outline, 1.6)
		part(UDim2.fromScale(0.54, 0.11), UDim2.fromScale(0.5, 0.30), UIKit.Theme.ToyYellow, 3)
		part(UDim2.fromScale(0.24, 0.24), UDim2.fromScale(0.5, 0.62), UIKit.Lighten(col, 0.35), 99)
	elseif kind == "lock" then
		local shackle = part(UDim2.fromScale(0.50, 0.44), UDim2.fromScale(0.5, 0.34), Color3.new(1, 1, 1), 99)
		shackle.BackgroundTransparency = 1
		UIKit.Stroke(shackle, col, 2.2)
		local body = part(UDim2.fromScale(0.70, 0.52), UDim2.fromScale(0.5, 0.66), col, 4)
		UIKit.Stroke(body, UIKit.Theme.Outline, 1.4)
		part(UDim2.fromScale(0.18, 0.22), UDim2.fromScale(0.5, 0.66), UIKit.Theme.Outline, 99)
	elseif kind == "star" then
		local d1 = part(UDim2.fromScale(0.62, 0.62), UDim2.fromScale(0.5, 0.5), col, 3, nil, 0)
		local d2 = part(UDim2.fromScale(0.62, 0.62), UDim2.fromScale(0.5, 0.5), col, 3, nil, 45)
		UIKit.Stroke(d1, UIKit.Theme.Outline, 1.2, 0.35)
		UIKit.Stroke(d2, UIKit.Theme.Outline, 1.2, 0.35)
	elseif kind == "close" then
		part(UDim2.fromScale(0.78, 0.20), UDim2.fromScale(0.5, 0.5), col, 3, nil, 45)
		part(UDim2.fromScale(0.78, 0.20), UDim2.fromScale(0.5, 0.5), col, 3, nil, -45)
	elseif kind == "check" then
		part(UDim2.fromScale(0.36, 0.18), UDim2.fromScale(0.34, 0.60), col, 3, nil, 45)
		part(UDim2.fromScale(0.64, 0.18), UDim2.fromScale(0.60, 0.48), col, 3, nil, -45)
	elseif kind == "shield" then
		local s = part(UDim2.fromScale(0.72, 0.80), UDim2.fromScale(0.5, 0.48), col, 6)
		UIKit.Stroke(s, UIKit.Theme.Outline, 1.6)
		part(UDim2.fromScale(0.32, 0.36), UDim2.fromScale(0.5, 0.48), Color3.new(1, 1, 1), 99)
	elseif kind == "arrowL" then
		part(UDim2.fromScale(0.52, 0.18), UDim2.fromScale(0.48, 0.35), col, 3, nil, -42)
		part(UDim2.fromScale(0.52, 0.18), UDim2.fromScale(0.48, 0.65), col, 3, nil, 42)
	elseif kind == "arrowR" then
		part(UDim2.fromScale(0.52, 0.18), UDim2.fromScale(0.52, 0.35), col, 3, nil, 42)
		part(UDim2.fromScale(0.52, 0.18), UDim2.fromScale(0.52, 0.65), col, 3, nil, -42)
	elseif kind == "eye" then
		local outer = part(UDim2.fromScale(0.88, 0.54), UDim2.fromScale(0.5, 0.5), col, 99)
		UIKit.Stroke(outer, UIKit.Theme.Outline, 1.5)
		local iris = part(UDim2.fromScale(0.38, 0.38), UDim2.fromScale(0.5, 0.5), UIKit.Theme.ToyBlue, 99)
		part(UDim2.fromScale(0.18, 0.18), UDim2.fromScale(0.5, 0.5), UIKit.Theme.Outline, 99)
		iris.ZIndex = z + 1
	elseif kind == "bolt" then
		part(UDim2.fromScale(0.44, 0.22), UDim2.fromScale(0.54, 0.30), col, 2, nil, -28)
		part(UDim2.fromScale(0.48, 0.20), UDim2.fromScale(0.50, 0.50), col, 2, nil, 0)
		part(UDim2.fromScale(0.44, 0.22), UDim2.fromScale(0.46, 0.70), col, 2, nil, -28)
	elseif kind == "dice" then
		local d = part(UDim2.fromScale(0.84, 0.84), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1), 5)
		UIKit.Stroke(d, UIKit.Theme.Outline, 1.8)
		part(UDim2.fromScale(0.19, 0.19), UDim2.fromScale(0.32, 0.32), UIKit.Theme.Outline, 99)
		part(UDim2.fromScale(0.19, 0.19), UDim2.fromScale(0.68, 0.68), UIKit.Theme.Outline, 99)
		part(UDim2.fromScale(0.19, 0.19), UDim2.fromScale(0.50, 0.50), UIKit.Theme.Outline, 99)
	end

	return root
end

function UIKit.StyleToyButton(
	btn: TextButton,
	faceColor: Color3,
	lipColor: Color3?,
	radius: number?,
	lipPx: number?
): { setColors: (face: Color3, lip: Color3?) -> () }
	local r = brickRadius(radius)
	local lip = lipColor or UIKit.Darken(faceColor, 0.38)
	local lp = math.min(lipPx or 3, 4)

	btn.AutoButtonColor = false
	btn.BorderSizePixel = 0
	btn.BackgroundColor3 = faceColor
	UIKit.Corner(btn, r)
	UIKit.Stroke(btn, UIKit.Theme.Outline, 2.0)

	-- Full-coverage genuine Classic Roblox Stud texture on every button!
	UIKit.AddStudOverlay(btn, 0.74, 22, Color3.new(1, 1, 1))

	local lipFrame = btn:FindFirstChild("ToyLip") :: Frame?
	if not lipFrame then
		lipFrame = Instance.new("Frame")
		lipFrame.Name = "ToyLip"
		lipFrame.AnchorPoint = Vector2.new(0, 1)
		lipFrame.Position = UDim2.new(0, 0, 1, 0)
		lipFrame.Size = UDim2.new(1, 0, 0, lp)
		lipFrame.BorderSizePixel = 0
		lipFrame.ZIndex = btn.ZIndex
		lipFrame.Parent = btn
	end
	lipFrame.Size = UDim2.new(1, 0, 0, lp)
	lipFrame.BackgroundColor3 = lip
	UIKit.Corner(lipFrame, math.max(2, r - 1))

	UIKit.AddGloss(btn, r, 0.78)

	local scale = btn:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = btn

	local infoFast = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local infoSnap = TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	if not btn:GetAttribute("_ToyWired") then
		btn:SetAttribute("_ToyWired", true)
		btn.MouseEnter:Connect(function()
			if btn.Active then
				TweenService:Create(scale, infoSnap, { Scale = 1.03 }):Play()
			end
		end)
		btn.MouseLeave:Connect(function()
			TweenService:Create(scale, infoFast, { Scale = 1.0 }):Play()
		end)
		btn.InputBegan:Connect(function(inp)
			if not btn.Active then return end
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				TweenService:Create(scale, infoFast, { Scale = 0.96 }):Play()
			end
		end)
		btn.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				TweenService:Create(scale, infoSnap, { Scale = 1.0 }):Play()
			end
		end)
	end

	return {
		setColors = function(newFace: Color3, newLip: Color3?)
			btn.BackgroundColor3 = newFace
			if lipFrame then
				lipFrame.BackgroundColor3 = newLip or UIKit.Darken(newFace, 0.38)
			end
		end,
	}
end

function UIKit.MakeToyButton(opts: {
	name: string?,
	parent: Instance?,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	faceColor: Color3,
	lipColor: Color3?,
	textColor: Color3?,
	text: string,
	textSize: number?,
	icon: string?,
	iconSize: number?,
	radius: number?,
	lipPx: number?,
	zIndex: number?,
}): (TextButton, { setColors: (Color3, Color3?) -> () })
	local btn = Instance.new("TextButton")
	btn.Name = opts.name or "ToyButton"
	btn.Size = opts.size
	btn.Position = opts.position or UDim2.new()
	btn.AnchorPoint = opts.anchorPoint or Vector2.new()
	btn.Font = Enum.Font.GothamBlack
	btn.TextSize = opts.textSize or 14
	local tc = opts.textColor or UIKit.Theme.TextLight
	local isDarkText = (tc.R + tc.G + tc.B) < 1.35
	btn.TextColor3 = tc
	btn.TextStrokeColor3 = UIKit.Theme.Outline
	btn.TextStrokeTransparency = isDarkText and 1 or 0.35
	btn.Text = opts.icon and "" or opts.text
	btn.ZIndex = opts.zIndex or 10
	if opts.parent then btn.Parent = opts.parent end

	local ctrl = UIKit.StyleToyButton(btn, opts.faceColor, opts.lipColor, opts.radius or 10, opts.lipPx or 4)

	if opts.icon then
		local iSize = opts.iconSize or 18
		local row = Instance.new("Frame")
		row.Name = "Content"
		row.Size = UDim2.new(1, -12, 1, -(opts.lipPx or 4))
		row.Position = UDim2.fromOffset(6, 0)
		row.BackgroundTransparency = 1
		row.ZIndex = btn.ZIndex + 1
		row.Parent = btn

		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		lay.VerticalAlignment = Enum.VerticalAlignment.Center
		lay.Padding = UDim.new(0, 6)
		lay.Parent = row

		UIKit.MakeIcon(opts.icon, iSize, opts.textColor or UIKit.Theme.TextLight, row, btn.ZIndex + 2)

		if opts.text ~= "" then
			local lbl = Instance.new("TextLabel")
			lbl.Name = "Label"
			lbl.AutomaticSize = Enum.AutomaticSize.X
			lbl.Size = UDim2.fromOffset(0, iSize + 4)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBlack
			lbl.TextSize = opts.textSize or 14
			lbl.TextColor3 = tc
			lbl.TextStrokeColor3 = UIKit.Theme.Outline
			lbl.TextStrokeTransparency = isDarkText and 1 or 0.35
			lbl.Text = opts.text
			lbl.ZIndex = btn.ZIndex + 2
			lbl.Parent = row
		end
	end

	return btn, ctrl
end

function UIKit.StyleToyPanel(frame: GuiObject, bg: Color3?, radius: number?, strokeThick: number?, lipColor: Color3?)
	local r = brickRadius(radius)
	local fill = bg or UIKit.Theme.SurfaceCream
	frame.BackgroundColor3 = fill
	frame.BorderSizePixel = 0
	UIKit.Corner(frame, r)
	UIKit.Stroke(frame, UIKit.Theme.Outline, math.min(strokeThick or 2.2, 2.6))

	-- Full-coverage genuine Classic Roblox Stud texture on every panel!
	local isBright = (fill.R + fill.G + fill.B) > 1.8
	UIKit.AddStudOverlay(frame, isBright and 0.72 or 0.78, 24, Color3.new(1, 1, 1))
	UIKit.AddGloss(frame, r, isBright and 0.72 or 0.84)

	local lip = frame:FindFirstChild("ToyLip") :: Frame?
	local lpCol = lipColor or UIKit.Darken(fill, 0.42)
	if not lip then
		lip = Instance.new("Frame")
		lip.Name = "ToyLip"
		lip.AnchorPoint = Vector2.new(0, 1)
		lip.Position = UDim2.new(0, 0, 1, 0)
		lip.Size = UDim2.new(1, 0, 0, 3)
		lip.BorderSizePixel = 0
		lip.ZIndex = frame.ZIndex
		lip.Parent = frame
	end
	lip.Size = UDim2.new(1, 0, 0, 3)
	lip.BackgroundColor3 = lpCol
	UIKit.Corner(lip, math.max(2, r - 1))
end

function UIKit.PopIn(frame: GuiObject)
	local scale = frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Scale = 0.94
	scale.Parent = frame
	TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
end

function UIKit.AttachResponsiveScale(target: Instance): UIScale
	local existing = target:FindFirstChild("ResponsiveScale")
	local uiScale: UIScale
	if existing and existing:IsA("UIScale") then
		uiScale = existing
	else
		uiScale = Instance.new("UIScale")
		uiScale.Name = "ResponsiveScale"
		uiScale.Parent = target
	end

	local vpConn: RBXScriptConnection? = nil
	local function updateScale()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		if vp.X <= 0 or vp.Y <= 0 then return end
		uiScale.Scale = math.clamp(math.min(vp.X / 1100, vp.Y / 580), 0.58, 1.0)
	end

	local function bindCamera()
		if vpConn then
			vpConn:Disconnect()
			vpConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
		end
		updateScale()
	end

	local camChangedConn = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
	target.Destroying:Connect(function()
		if vpConn then vpConn:Disconnect() end
		camChangedConn:Disconnect()
	end)
	bindCamera()
	return uiScale
end

return UIKit
