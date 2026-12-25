--!strict
-- GachaUIController: Style A — Classic Stud Toy / Retro Roblox Arcade Gacha & Inventory UI
-- Uses shared UIKit tokens, 3D beveled plastic buttons, stud-patterned headers & crisp vector icons (zero emojis).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local GachaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GachaConfig"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local T = UIKit.Theme

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GachaAction = Remotes:WaitForChild("GachaAction") :: RemoteEvent

local GachaUIController = {}

local _initialized = false
local _profile: any = {
	coins = GachaConfig.StartCoins,
	ownedMarbles = { [1] = true },
	equippedStyle = 1,
	marbleLevels = { [1] = 1 },
	pityEpic = 0,
	pityLegend = 0,
	wins = 0,
	kills = 0,
}
local _onProfileChanged: ((any) -> ())? = nil
local _isSpinning = false
local _activeTab: string? = nil -- "Gacha" | "Inventory" | "Quests" | nil
local _playTickSfx: (() -> ())? = nil
local _playWinSfx: ((string) -> ())? = nil

-- UI refs
local _topBar: Frame? = nil
local _coinLabel: TextLabel? = nil
local _bagLbl: TextLabel? = nil
local _modalOverlay: Frame? = nil
local _panelFrame: Frame? = nil
local _modalTitle: TextLabel? = nil
local _modalCoinLbl: TextLabel? = nil
local _gachaView: Frame? = nil
local _invView: Frame? = nil
local _questsView: Frame? = nil
local _questsHolder: Frame? = nil
local _questReadyDot: Frame? = nil
local _tabQuestDot: Frame? = nil
local _tabGachaCtrl: { setColors: (Color3, Color3?) -> () }? = nil
local _tabInvCtrl: { setColors: (Color3, Color3?) -> () }? = nil
local _tabQuestsCtrl: { setColors: (Color3, Color3?) -> () }? = nil
local _pityEpicFill: Frame? = nil
local _pityEpicLbl: TextLabel? = nil
local _pityLegendFill: Frame? = nil
local _pityLegendLbl: TextLabel? = nil
local _stripInner: Frame? = nil
local _hintStrip: TextLabel? = nil
local _needle: Frame? = nil
local _topCap: Frame? = nil
local _resultsHolder: Frame? = nil
local _roll1Ctrl: { setColors: (Color3, Color3?) -> () }? = nil
local _roll5Ctrl: { setColors: (Color3, Color3?) -> () }? = nil
local _invGrid: ScrollingFrame? = nil
local _saveBadge: Frame? = nil
local _saveBadgeLbl: TextLabel? = nil
local _toastFrame: Frame? = nil
local _toastLbl: TextLabel? = nil
local _toastGen = 0
local _warnedApiOff = false
local _rng = Random.new()

local TOY_RARITY = {
	Common = { face = Color3.fromRGB(36, 42, 52), lip = Color3.fromRGB(20, 24, 32), badge = Color3.fromRGB(78, 88, 106), text = "ทั่วไป" },
	Rare = { face = Color3.fromRGB(24, 44, 72), lip = Color3.fromRGB(14, 26, 46), badge = Color3.fromRGB(34, 114, 206), text = "หายาก" },
	Epic = { face = Color3.fromRGB(48, 28, 72), lip = Color3.fromRGB(28, 16, 46), badge = Color3.fromRGB(128, 62, 204), text = "มหากาพย์" },
	Legendary = { face = Color3.fromRGB(64, 48, 18), lip = Color3.fromRGB(38, 28, 10), badge = Color3.fromRGB(218, 156, 22), text = "ตำนาน" },
}

local function showToast(msg: string, accentColor: Color3?)
	if not _toastFrame or not _toastLbl then return end
	_toastGen += 1
	local gen = _toastGen
	local bg = accentColor or T.ToyYellow
	local isBright = (bg.R + bg.G + bg.B) > 1.55
	_toastLbl.Text = msg
	_toastFrame.BackgroundColor3 = bg
	_toastLbl.TextColor3 = isBright and T.TextDark or T.TextLight
	local lip = _toastFrame:FindFirstChild("ToyLip") :: Frame?
	if lip then lip.BackgroundColor3 = UIKit.Darken(bg, 0.35) end
	_toastFrame.Visible = true
	_toastFrame.Position = UDim2.new(0.5, 0, 0, 62)
	UIKit.PopIn(_toastFrame)
	TweenService:Create(_toastFrame, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 74),
	}):Play()

	task.delay(2.5, function()
		if _toastGen ~= gen or not _toastFrame then return end
		_toastFrame.Visible = false
	end)
end

local function countOwned(): number
	local c = 0
	local owned = _profile.ownedMarbles or {}
	for _, meta in GachaConfig.MarblePool do
		if owned[meta.styleIdx] or owned[tostring(meta.styleIdx)] then
			c += 1
		end
	end
	return c
end

local function isOwned(styleIdx: number): boolean
	local owned = _profile.ownedMarbles or {}
	return owned[styleIdx] == true or owned[tostring(styleIdx)] == true
end

local function getLevel(styleIdx: number): number
	local lvs = _profile.marbleLevels or {}
	return lvs[styleIdx] or lvs[tostring(styleIdx)] or 1
end

local function makeGlossMarble(parent: Instance, color: Color3, sizePx: number, pos: UDim2, anchor: Vector2, zIndex: number): Frame
	local outer = Instance.new("Frame")
	outer.AnchorPoint = anchor
	outer.Position = pos
	outer.Size = UDim2.fromOffset(sizePx, sizePx)
	outer.BackgroundColor3 = color
	outer.BorderSizePixel = 0
	outer.ZIndex = zIndex
	outer.Parent = parent
	UIKit.Corner(outer, math.floor(sizePx * 0.5))
	UIKit.Stroke(outer, T.Outline, 2)

	local swirl = Instance.new("Frame")
	swirl.AnchorPoint = Vector2.new(0.5, 0.5)
	swirl.Position = UDim2.fromScale(0.54, 0.58)
	swirl.Size = UDim2.fromScale(0.62, 0.24)
	swirl.BackgroundColor3 = UIKit.Lighten(color, 0.55)
	swirl.BackgroundTransparency = 0.25
	swirl.Rotation = -28
	swirl.BorderSizePixel = 0
	swirl.ZIndex = zIndex
	swirl.Parent = outer
	UIKit.Corner(swirl, 99)

	local shine = Instance.new("Frame")
	shine.Position = UDim2.fromScale(0.20, 0.16)
	shine.Size = UDim2.fromScale(0.32, 0.26)
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.15
	shine.BorderSizePixel = 0
	shine.ZIndex = zIndex + 1
	shine.Parent = outer
	UIKit.Corner(shine, 99)
	return outer
end

local function rebuildInventory()
	if not _invGrid then return end
	for _, ch in _invGrid:GetChildren() do
		if ch:IsA("Frame") then ch:Destroy() end
	end

	local eqIdx = tonumber(_profile.equippedStyle) or 1
	local petList: { number } = (type(_profile.petMarbles) == "table") and _profile.petMarbles or {}
	local petSlotMap: { [number]: number } = {}
	for sIdx, pStyle in ipairs(petList) do
		if type(pStyle) == "number" then
			petSlotMap[math.floor(pStyle)] = sIdx
		end
	end
	local petCount = #petList

	for order, meta in GachaConfig.MarblePool do
		local idx = meta.styleIdx
		local st = ArenaConfig.MarbleStyles[idx] or ArenaConfig.MarbleStyles[1]
		local sk = ArenaConfig.MarbleSkills and ArenaConfig.MarbleSkills[meta.styleName]
		local rToy = TOY_RARITY[meta.rarity] or TOY_RARITY.Common
		local owned = isOwned(idx)
		local equipped = (idx == eqIdx) and owned
		local lv = getLevel(idx)

		local card = Instance.new("Frame")
		card.Name = "InvCard_" .. idx
		card.LayoutOrder = order
		card.ZIndex = 43
		card.Parent = _invGrid
		UIKit.StyleToyPanel(
			card,
			owned and rToy.face or Color3.fromRGB(22, 26, 33),
			5,
			equipped and 2.6 or 2.0,
			owned and rToy.lip or Color3.fromRGB(12, 15, 20)
		)
		if equipped then
			UIKit.Stroke(card, T.ToyGold, 2.4)
		end

		local banner = Instance.new("Frame")
		banner.Size = UDim2.new(1, 0, 0, 20)
		banner.BackgroundColor3 = owned and rToy.badge or Color3.fromRGB(48, 54, 66)
		banner.BorderSizePixel = 0
		banner.ZIndex = 44
		banner.Parent = card
		UIKit.Corner(banner, 4)
		UIKit.AddStudOverlay(banner, 0.84, 16, Color3.new(1, 1, 1))
		UIKit.AddGloss(banner, 4, 0.78)

		local rBadge = Instance.new("TextLabel")
		rBadge.Position = UDim2.fromOffset(7, 0)
		rBadge.Size = UDim2.new(0.6, 0, 1, 0)
		rBadge.BackgroundTransparency = 1
		rBadge.Font = Enum.Font.GothamBlack
		rBadge.TextSize = 10
		rBadge.TextXAlignment = Enum.TextXAlignment.Left
		rBadge.TextColor3 = T.TextLight
		rBadge.TextStrokeColor3 = T.Outline
		rBadge.TextStrokeTransparency = 0.45
		rBadge.Text = rToy.text
		rBadge.ZIndex = 45
		rBadge.Parent = banner

		local lvBadge = Instance.new("TextLabel")
		lvBadge.AnchorPoint = Vector2.new(1, 0)
		lvBadge.Position = UDim2.new(1, -7, 0, 0)
		lvBadge.Size = UDim2.fromOffset(76, 20)
		lvBadge.BackgroundTransparency = 1
		lvBadge.Font = Enum.Font.GothamBlack
		lvBadge.TextSize = 10
		lvBadge.TextXAlignment = Enum.TextXAlignment.Right
		lvBadge.TextColor3 = owned and Color3.fromRGB(255, 244, 156) or Color3.fromRGB(235, 232, 224)
		local petSlot = owned and petSlotMap[idx] or nil
		lvBadge.Text = owned and (petSlot and string.format("P#%d Lv.%d", petSlot, lv) or string.format("Lv.%d", lv)) or "ล็อก"
		lvBadge.ZIndex = 45
		lvBadge.Parent = banner

		local dot = makeGlossMarble(card, st.primary, 36, UDim2.fromOffset(26, 44), Vector2.new(0.5, 0.5), 45)
		if not owned then
			dot.BackgroundTransparency = 0.52
			UIKit.MakeIcon("lock", 16, T.ToyYellow, dot, 47).Position = UDim2.fromScale(0.5, 0.5)
		end

		local nameL = Instance.new("TextLabel")
		nameL.Position = UDim2.fromOffset(49, 25)
		nameL.Size = UDim2.new(1, -54, 0, 18)
		nameL.BackgroundTransparency = 1
		nameL.Font = Enum.Font.GothamBlack
		nameL.TextSize = 13
		nameL.TextXAlignment = Enum.TextXAlignment.Left
		nameL.TextTruncate = Enum.TextTruncate.AtEnd
		nameL.TextColor3 = owned and T.TextLight or T.TextMuted
		nameL.Text = meta.thName
		nameL.ZIndex = 44
		nameL.Parent = card

		local skillL = Instance.new("TextLabel")
		skillL.Position = UDim2.fromOffset(49, 43)
		skillL.Size = UDim2.new(1, -54, 0, 15)
		skillL.BackgroundTransparency = 1
		skillL.Font = Enum.Font.GothamBold
		skillL.TextSize = 10
		skillL.TextXAlignment = Enum.TextXAlignment.Left
		skillL.TextTruncate = Enum.TextTruncate.AtEnd
		skillL.TextColor3 = owned and Color3.fromRGB(196, 208, 226) or T.TextMuted
		skillL.Text = sk and (sk.thName .. " • " .. sk.shortTag) or ""
		skillL.ZIndex = 44
		skillL.Parent = card

		local bonusL = Instance.new("TextLabel")
		bonusL.Position = UDim2.fromOffset(8, 65)
		bonusL.Size = UDim2.new(1, -16, 0, 14)
		bonusL.BackgroundTransparency = 1
		bonusL.Font = Enum.Font.GothamBold
		bonusL.TextSize = 10
		bonusL.TextXAlignment = Enum.TextXAlignment.Left
		bonusL.TextColor3 = owned and Color3.fromRGB(92, 224, 142) or T.TextMuted
		bonusL.Text = owned and GachaConfig.GetLevelTag(lv) or "สุ่มได้ที่ตู้กาชาในล็อบบี้"
		bonusL.ZIndex = 44
		bonusL.Parent = card

		if owned then
			local eqBtn = UIKit.MakeToyButton({
				parent = card,
				position = UDim2.new(0, 7, 1, -62),
				size = UDim2.new(0.47, -8, 0, 25),
				faceColor = equipped and T.ToyGreen or T.ToyBlue,
				lipColor = equipped and T.ToyGreenLip or T.ToyBlueLip,
				text = equipped and "ใส่อยู่" or "สวมใส่",
				textSize = 11,
				radius = 7,
				lipPx = 3,
				zIndex = 45,
			})
			eqBtn.Active = not equipped
			if not equipped then
				eqBtn.Activated:Connect(function()
					GachaAction:FireServer("Equip", idx)
				end)
			end

			if lv >= GachaConfig.MaxLevel then
				local maxBtn = UIKit.MakeToyButton({
					parent = card,
					anchorPoint = Vector2.new(1, 0),
					position = UDim2.new(1, -7, 1, -62),
					size = UDim2.new(0.53, -8, 0, 25),
					faceColor = T.ToySlate,
					lipColor = T.ToySlateLip,
					text = "MAX",
					textSize = 11,
					radius = 7,
					lipPx = 3,
					zIndex = 45,
				})
				maxBtn.Active = false
			else
				local cost = GachaConfig.GetUpgradeCost(lv + 1) or 200
				local canAfford = (_profile.coins or 0) >= cost
				local upBtn = UIKit.MakeToyButton({
					parent = card,
					anchorPoint = Vector2.new(1, 0),
					position = UDim2.new(1, -7, 1, -62),
					size = UDim2.new(0.53, -8, 0, 25),
					faceColor = canAfford and T.ToyYellow or T.ToySlate,
					lipColor = canAfford and T.ToyYellowLip or T.ToySlateLip,
					textColor = canAfford and T.TextDark or T.TextLight,
					text = string.format("อัป %d", cost),
					textSize = 10,
					radius = 7,
					lipPx = 3,
					zIndex = 45,
				})
				if canAfford then
					upBtn.TextStrokeTransparency = 1
				end
				upBtn.Activated:Connect(function()
					GachaAction:FireServer("Upgrade", idx)
				end)
			end

			-- Dedicated Floating Pet Marble Toggle Button (Max 3 slots!)
			local isPet = petSlot ~= nil
			local petFull = (not isPet) and (petCount >= 3)
			local petBtn = UIKit.MakeToyButton({
				parent = card,
				position = UDim2.new(0, 7, 1, -32),
				size = UDim2.new(1, -14, 0, 24),
				faceColor = isPet and Color3.fromRGB(48, 198, 244) or (petFull and T.ToySlate or Color3.fromRGB(132, 96, 232)),
				lipColor = isPet and Color3.fromRGB(24, 134, 184) or (petFull and T.ToySlateLip or Color3.fromRGB(84, 56, 168)),
				text = isPet and string.format("โชว์ Pet #%d (กดถอด)", petSlot)
					or (petFull and string.format("Pet เต็ม (%d/3)", petCount) or string.format("ลอยเป็น Pet (%d/3)", petCount)),
				textSize = 10,
				radius = 7,
				lipPx = 3,
				zIndex = 45,
			})
			petBtn.Activated:Connect(function()
				GachaAction:FireServer("TogglePet", idx)
			end)
		else
			local goBtn = UIKit.MakeToyButton({
				parent = card,
				position = UDim2.new(0, 7, 1, -34),
				size = UDim2.new(1, -14, 0, 26),
				faceColor = T.HeaderRed,
				lipColor = T.HeaderRedLip,
				text = "ไปสุ่มลูกแก้วนี้",
				textSize = 11,
				icon = "spin",
				iconSize = 14,
				radius = 7,
				lipPx = 3,
				zIndex = 45,
			})
			goBtn.Activated:Connect(function()
				GachaUIController.OpenModal("Gacha")
			end)
		end
	end
end

local function hasClaimableQuest(): boolean
	local prog = _profile.dailyProgress or {}
	local claimed = _profile.dailyClaimed or {}
	for _, q in (GachaConfig.DailyQuests or {}) do
		local cur = tonumber(prog[q.id]) or 0
		if cur >= q.target and not claimed[q.id] then
			return true
		end
	end
	return false
end

local function rebuildQuests()
	if not _questsHolder then return end
	for _, ch in _questsHolder:GetChildren() do
		if ch:IsA("Frame") then ch:Destroy() end
	end
	local prog = _profile.dailyProgress or {}
	local claimed = _profile.dailyClaimed or {}
	for order, q in (GachaConfig.DailyQuests or {}) do
		local cur = math.min(q.target, math.floor(tonumber(prog[q.id]) or 0))
		local isDone = (cur >= q.target)
		local isClaimed = (claimed[q.id] == true)
		local cardBg = isClaimed and Color3.fromRGB(36, 40, 48) or (isDone and Color3.fromRGB(28, 56, 42) or T.SurfaceWarm)
		local cardLip = isClaimed and Color3.fromRGB(20, 24, 30) or (isDone and Color3.fromRGB(16, 34, 24) or T.SurfaceInset)

		local card = Instance.new("Frame")
		card.Name = "Quest_" .. q.id
		card.LayoutOrder = order
		card.Size = UDim2.new(1, 0, 0, 74)
		card.ZIndex = 43
		card.Parent = _questsHolder
		UIKit.StyleToyPanel(card, cardBg, 10, 2.2, cardLip)

		local iconWrap = Instance.new("Frame")
		iconWrap.AnchorPoint = Vector2.new(0, 0.5)
		iconWrap.Position = UDim2.new(0, 12, 0.5, -1)
		iconWrap.Size = UDim2.fromOffset(42, 42)
		iconWrap.BackgroundColor3 = isClaimed and T.ToySlate or (isDone and T.ToyGreen or T.ToyPurple)
		iconWrap.BorderSizePixel = 0
		iconWrap.ZIndex = 44
		iconWrap.Parent = card
		UIKit.Corner(iconWrap, 9)
		UIKit.Stroke(iconWrap, T.Outline, 2)
		local qIcon = UIKit.MakeIcon(isClaimed and "check" or "star", 24, T.TextLight, iconWrap, 45)
		qIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		qIcon.Position = UDim2.fromScale(0.5, 0.5)

		local titleL = Instance.new("TextLabel")
		titleL.Position = UDim2.fromOffset(64, 8)
		titleL.Size = UDim2.new(1, -210, 0, 20)
		titleL.BackgroundTransparency = 1
		titleL.Font = Enum.Font.GothamBlack
		titleL.TextSize = 14
		titleL.TextXAlignment = Enum.TextXAlignment.Left
		titleL.TextColor3 = T.TextLight
		titleL.Text = q.title
		titleL.ZIndex = 44
		titleL.Parent = card

		local descL = Instance.new("TextLabel")
		descL.Position = UDim2.fromOffset(64, 27)
		descL.Size = UDim2.new(1, -210, 0, 16)
		descL.BackgroundTransparency = 1
		descL.Font = Enum.Font.GothamBold
		descL.TextSize = 11
		descL.TextXAlignment = Enum.TextXAlignment.Left
		descL.TextTruncate = Enum.TextTruncate.AtEnd
		descL.TextColor3 = T.TextMuted
		descL.Text = q.desc
		descL.ZIndex = 44
		descL.Parent = card

		local barBg = Instance.new("Frame")
		barBg.Position = UDim2.fromOffset(64, 48)
		barBg.Size = UDim2.new(1, -216, 0, 16)
		barBg.BackgroundColor3 = T.SurfaceInset
		barBg.BorderSizePixel = 0
		barBg.ClipsDescendants = true
		barBg.ZIndex = 44
		barBg.Parent = card
		UIKit.Corner(barBg, 6)
		UIKit.Stroke(barBg, T.Outline, 1.6)

		local barFill = Instance.new("Frame")
		barFill.Size = UDim2.fromScale(math.clamp(cur / math.max(1, q.target), 0, 1), 1)
		barFill.BackgroundColor3 = isClaimed and T.ToySlate or (isDone and T.ToyGreen or T.ToyYellow)
		barFill.BorderSizePixel = 0
		barFill.ZIndex = 45
		barFill.Parent = barBg
		UIKit.Corner(barFill, 5)

		local barLbl = Instance.new("TextLabel")
		barLbl.Size = UDim2.fromScale(1, 1)
		barLbl.BackgroundTransparency = 1
		barLbl.Font = Enum.Font.GothamBlack
		barLbl.TextSize = 10
		barLbl.TextColor3 = T.TextLight
		barLbl.TextStrokeColor3 = T.Outline
		barLbl.TextStrokeTransparency = 0.3
		barLbl.Text = string.format("%d / %d", cur, q.target)
		barLbl.ZIndex = 46
		barLbl.Parent = barBg

		local rewardPill = Instance.new("Frame")
		rewardPill.AnchorPoint = Vector2.new(1, 0)
		rewardPill.Position = UDim2.new(1, -12, 0, 8)
		rewardPill.Size = UDim2.fromOffset(118, 22)
		rewardPill.BackgroundColor3 = T.ToyYellow
		rewardPill.BorderSizePixel = 0
		rewardPill.ZIndex = 44
		rewardPill.Parent = card
		UIKit.Corner(rewardPill, 6)
		UIKit.Stroke(rewardPill, T.Outline, 1.6)
		local rcIcon = UIKit.MakeIcon("coin", 14, T.ToyYellow, rewardPill, 45)
		rcIcon.AnchorPoint = Vector2.new(0, 0.5)
		rcIcon.Position = UDim2.new(0, 6, 0.5, 0)
		local rcLbl = Instance.new("TextLabel")
		rcLbl.Position = UDim2.fromOffset(24, 0)
		rcLbl.Size = UDim2.new(1, -28, 1, 0)
		rcLbl.BackgroundTransparency = 1
		rcLbl.Font = Enum.Font.GothamBlack
		rcLbl.TextSize = 11
		rcLbl.TextXAlignment = Enum.TextXAlignment.Left
		rcLbl.TextColor3 = T.TextDark
		rcLbl.Text = string.format("+%d เหรียญ", q.rewardCoins)
		rcLbl.ZIndex = 45
		rcLbl.Parent = rewardPill

		local btnText = isClaimed and "รับแล้ว" or (isDone and "รับรางวัล" or "กำลังทำ")
		local btnFace = isClaimed and T.ToySlate or (isDone and T.ToyGreen or T.SurfaceTray)
		local btnLip = isClaimed and T.ToySlateLip or (isDone and T.ToyGreenLip or T.SurfaceInset)
		local qBtn = UIKit.MakeToyButton({
			name = "ClaimBtn_" .. q.id,
			parent = card,
			anchorPoint = Vector2.new(1, 1),
			position = UDim2.new(1, -12, 1, -10),
			size = UDim2.fromOffset(118, 28),
			faceColor = btnFace,
			lipColor = btnLip,
			textColor = T.TextLight,
			text = btnText,
			textSize = 12,
			radius = 7,
			lipPx = 3,
			zIndex = 44,
		})
		if isDone and not isClaimed then
			qBtn.Activated:Connect(function()
				GachaAction:FireServer("ClaimQuest", q.id)
			end)
		end
	end
end

local function refreshProfileUI()
	local coins = tonumber(_profile.coins) or 0
	if _coinLabel then
		_coinLabel.Text = tostring(coins)
	end
	if _modalCoinLbl then
		_modalCoinLbl.Text = string.format("%d", coins)
	end
	if _bagLbl then
		_bagLbl.Text = string.format("คลัง (%d/%d)", countOwned(), #GachaConfig.MarblePool)
	end
	if _saveBadge and _saveBadgeLbl then
		local isCloud = (_profile.saveMode == "Cloud") and (not _profile.memoryFallback)
		if isCloud then
			_saveBadge.BackgroundColor3 = T.ToyGreen
			_saveBadgeLbl.TextColor3 = T.TextLight
			_saveBadgeLbl.Text = "Cloud Saved ✓"
		else
			_saveBadge.BackgroundColor3 = Color3.fromRGB(238, 74, 58)
			_saveBadgeLbl.TextColor3 = T.TextLight
			_saveBadgeLbl.Text = "ยังไม่เซฟ! เปิด Studio API"
		end
	end
	local pe = tonumber(_profile.pityEpic) or 0
	local pl = tonumber(_profile.pityLegend) or 0
	if _pityEpicLbl then
		_pityEpicLbl.Text = string.format("การันตี Epic+: %d/%d", pe, GachaConfig.PityEpic)
	end
	if _pityEpicFill then
		_pityEpicFill.Size = UDim2.new(math.clamp(pe / GachaConfig.PityEpic, 0, 1), 0, 1, 0)
	end
	if _pityLegendLbl then
		_pityLegendLbl.Text = string.format("การันตี Legendary: %d/%d", pl, GachaConfig.PityLegend)
	end
	if _pityLegendFill then
		_pityLegendFill.Size = UDim2.new(math.clamp(pl / GachaConfig.PityLegend, 0, 1), 0, 1, 0)
	end
	if _roll1Ctrl then
		if not _isSpinning and coins >= GachaConfig.RollCost1 then
			_roll1Ctrl.setColors(T.ToyYellow, T.ToyYellowLip)
		else
			_roll1Ctrl.setColors(T.ToySlate, T.ToySlateLip)
		end
	end
	if _roll5Ctrl then
		if not _isSpinning and coins >= GachaConfig.RollCost5 then
			_roll5Ctrl.setColors(T.HeaderRed, T.HeaderRedLip)
		else
			_roll5Ctrl.setColors(T.ToySlate, T.ToySlateLip)
		end
	end
	if _activeTab == "Inventory" then
		rebuildInventory()
	elseif _activeTab == "Quests" then
		rebuildQuests()
	end
	local ready = hasClaimableQuest()
	if _questReadyDot then _questReadyDot.Visible = ready end
	if _tabQuestDot then _tabQuestDot.Visible = ready end
	if _onProfileChanged then
		_onProfileChanged(_profile)
	end
end

local function populateResults(results: { any })
	if not _resultsHolder then return end
	for _, ch in _resultsHolder:GetChildren() do
		if ch:IsA("Frame") then ch:Destroy() end
	end
	local count = #results
	local cardW = (count == 1) and 220 or 98
	for i, res in results do
		local rToy = TOY_RARITY[res.rarity] or TOY_RARITY.Common
		local colArr = res.color or { 1, 1, 1 }
		local col = Color3.new(colArr[1], colArr[2], colArr[3])

		local card = Instance.new("Frame")
		card.LayoutOrder = i
		card.Size = UDim2.new(0, cardW, 1, 0)
		card.ZIndex = 43
		card.Parent = _resultsHolder
		UIKit.StyleToyPanel(card, rToy.face, 10, 2.2, rToy.lip)

		local strip = Instance.new("Frame")
		strip.Size = UDim2.new(1, 0, 0, 16)
		strip.BackgroundColor3 = rToy.badge
		strip.BorderSizePixel = 0
		strip.ZIndex = 44
		strip.Parent = card
		UIKit.Corner(strip, 8)

		local rLbl = Instance.new("TextLabel")
		rLbl.Size = UDim2.fromScale(1, 1)
		rLbl.BackgroundTransparency = 1
		rLbl.Font = Enum.Font.GothamBlack
		rLbl.TextSize = 9
		rLbl.TextColor3 = T.TextLight
		rLbl.Text = rToy.text
		rLbl.ZIndex = 45
		rLbl.Parent = strip

		makeGlossMarble(card, col, (count == 1) and 38 or 28, UDim2.new(0.5, 0, 0, (count == 1) and 40 or 35), Vector2.new(0.5, 0.5), 45)

		local titleL = Instance.new("TextLabel")
		titleL.Position = UDim2.new(0, 4, 0, (count == 1) and 60 or 51)
		titleL.Size = UDim2.new(1, -8, 0, 17)
		titleL.BackgroundTransparency = 1
		titleL.Font = Enum.Font.GothamBlack
		titleL.TextSize = (count == 1) and 13 or 10
		titleL.TextTruncate = Enum.TextTruncate.AtEnd
		titleL.TextColor3 = T.TextLight
		titleL.Text = res.thName
		titleL.ZIndex = 44
		titleL.Parent = card

		local subL = Instance.new("TextLabel")
		subL.Position = UDim2.new(0, 4, 0, (count == 1) and 75 or 66)
		subL.Size = UDim2.new(1, -8, 0, 14)
		subL.BackgroundTransparency = 1
		subL.Font = Enum.Font.GothamBlack
		subL.TextSize = (count == 1) and 10 or 9
		subL.TextColor3 = res.isNew and Color3.fromRGB(92, 232, 142) or Color3.fromRGB(246, 198, 72)
		subL.Text = res.isNew and "ลูกใหม่!" or string.format("ซ้ำ +%d", res.refund or 75)
		subL.ZIndex = 44
		subL.Parent = card
	end
end

local function playRouletteAnimation(results: { any })
	if not _stripInner then
		populateResults(results)
		return
	end
	if _hintStrip then
		_hintStrip.Visible = false
	end
	if _needle then _needle.Visible = true end
	if _topCap then _topCap.Visible = true end
	_isSpinning = true
	refreshProfileUI()

	for _, ch in _stripInner:GetChildren() do
		if ch:IsA("Frame") then ch:Destroy() end
	end

	local rankMap = { Common = 1, Rare = 2, Epic = 3, Legendary = 4 }
	local showcase = results[1]
	for _, r in results do
		if (rankMap[r.rarity] or 0) > (rankMap[showcase.rarity] or 0) then
			showcase = r
		end
	end

	local CARD_W = 88
	local GAP = 6
	local STEP = CARD_W + GAP
	local TOTAL_CARDS = 30
	local WIN_INDEX = 23

	for i = 1, TOTAL_CARDS do
		local entryData
		if i == WIN_INDEX then
			entryData = showcase
		else
			local meta = GachaConfig.MarblePool[_rng:NextInteger(1, #GachaConfig.MarblePool)]
			local st = ArenaConfig.MarbleStyles[meta.styleIdx]
			entryData = {
				thName = meta.thName,
				rarity = meta.rarity,
				color = st and { st.primary.R, st.primary.G, st.primary.B } or { 1, 1, 1 },
			}
		end
		local rToy = TOY_RARITY[entryData.rarity] or TOY_RARITY.Common
		local colArr = entryData.color or { 1, 1, 1 }

		local cell = Instance.new("Frame")
		cell.Position = UDim2.fromOffset((i - 1) * STEP, 5)
		cell.Size = UDim2.fromOffset(CARD_W, 74)
		cell.ZIndex = 44
		cell.Parent = _stripInner
		UIKit.StyleToyPanel(cell, rToy.face, 9, 2, rToy.lip)

		local topBand = Instance.new("Frame")
		topBand.Size = UDim2.new(1, 0, 0, 8)
		topBand.BackgroundColor3 = rToy.badge
		topBand.BorderSizePixel = 0
		topBand.ZIndex = 45
		topBand.Parent = cell
		UIKit.Corner(topBand, 7)

		makeGlossMarble(cell, Color3.new(colArr[1], colArr[2], colArr[3]), 30, UDim2.new(0.5, 0, 0, 30), Vector2.new(0.5, 0.5), 46)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(3, 49)
		lbl.Size = UDim2.new(1, -6, 0, 18)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 10
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.TextColor3 = T.TextLight
		lbl.Text = entryData.thName
		lbl.ZIndex = 45
		lbl.Parent = cell
	end

	local stripWidth = 516
	local targetCenterX = (WIN_INDEX - 1) * STEP + CARD_W * 0.5 + _rng:NextNumber(-18, 18)
	local startX = 0
	local endX = stripWidth * 0.5 - targetCenterX
	_stripInner.Position = UDim2.fromOffset(startX, 0)

	local duration = 2.45
	local elapsed = 0
	local lastIdx = -1
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		local t = math.clamp(elapsed / duration, 0, 1)
		local eased = 1 - (1 - t) ^ 3.4
		local curX = startX + (endX - startX) * eased
		if _stripInner then
			_stripInner.Position = UDim2.fromOffset(math.floor(curX), 0)
		end
		local idxUnderNeedle = math.floor((stripWidth * 0.5 - curX) / STEP)
		if idxUnderNeedle ~= lastIdx then
			lastIdx = idxUnderNeedle
			if _playTickSfx then
				_playTickSfx()
			end
		end
		if t >= 1 then
			conn:Disconnect()
			_isSpinning = false
			populateResults(results)
			refreshProfileUI()
			if _playWinSfx then
				_playWinSfx(showcase.rarity)
			end
			if showcase.rarity == "Legendary" then
				showToast("ตำนาน! ได้รับ " .. showcase.thName, T.ToyGold)
			elseif showcase.rarity == "Epic" then
				showToast("มหากาพย์! ได้รับ " .. showcase.thName, UIKit.Lighten(T.ToyPurple, 0.35))
			elseif showcase.isNew then
				showToast("ลูกแก้วใหม่: " .. showcase.thName, T.ToyGreen)
			else
				showToast("ได้รับ " .. showcase.thName .. " (คืนเหรียญซ้ำ)", T.ToyYellow)
			end
		end
	end)
end

function GachaUIController.OpenModal(tab: string)
	if not _modalOverlay then return end
	if tab == "Inventory" then
		_activeTab = "Inventory"
	elseif tab == "Quests" then
		_activeTab = "Quests"
	else
		_activeTab = "Gacha"
	end
	local wasHidden = not _modalOverlay.Visible
	_modalOverlay.Visible = true
	if wasHidden and _panelFrame then
		UIKit.PopIn(_panelFrame)
	end
	if _gachaView then _gachaView.Visible = (_activeTab == "Gacha") end
	if _invView then _invView.Visible = (_activeTab == "Inventory") end
	if _questsView then _questsView.Visible = (_activeTab == "Quests") end
	if _modalTitle then
		if _activeTab == "Gacha" then
			_modalTitle.Text = "ตู้สุ่มลูกแก้ว"
		elseif _activeTab == "Inventory" then
			_modalTitle.Text = "คลังลูกแก้ว & อัปเกรด"
		else
			_modalTitle.Text = "ภารกิจประจำวัน"
		end
	end
	if _tabGachaCtrl then
		if _activeTab == "Gacha" then
			_tabGachaCtrl.setColors(T.ToyYellow, T.ToyYellowLip)
		else
			_tabGachaCtrl.setColors(T.SurfaceWarm, T.SurfaceInset)
		end
	end
	if _tabInvCtrl then
		if _activeTab == "Inventory" then
			_tabInvCtrl.setColors(T.ToyBlue, T.ToyBlueLip)
		else
			_tabInvCtrl.setColors(T.SurfaceWarm, T.SurfaceInset)
		end
	end
	if _tabQuestsCtrl then
		if _activeTab == "Quests" then
			local pLip = T.ToyPurpleLip or UIKit.Darken(T.ToyPurple, 0.35)
			_tabQuestsCtrl.setColors(T.ToyPurple, pLip)
		else
			_tabQuestsCtrl.setColors(T.SurfaceWarm, T.SurfaceInset)
		end
	end
	if _activeTab == "Inventory" then
		rebuildInventory()
	elseif _activeTab == "Quests" then
		rebuildQuests()
	end
	refreshProfileUI()
	if _profile.memoryFallback and not _warnedApiOff then
		_warnedApiOff = true
		showToast("ต้องเปิด Game Settings > Security > Enable Studio Access to API Services เพื่อเซฟ!", Color3.fromRGB(238, 74, 58))
	end
end

function GachaUIController.CloseModal()
	if _isSpinning then return end
	_activeTab = nil
	if _modalOverlay then
		_modalOverlay.Visible = false
	end
end

function GachaUIController.SetLobbyMode(inLobby: boolean)
	if _topBar then
		_topBar.Visible = inLobby
	end
	if not inLobby and _activeTab and not _isSpinning then
		GachaUIController.CloseModal()
	end
end

function GachaUIController.GetProfile()
	return _profile
end

function GachaUIController.IsMarbleOwned(styleIdx: number): boolean
	return isOwned(styleIdx)
end

function GachaUIController.Init(
	screenGui: ScreenGui,
	onProfileChanged: ((any) -> ())?,
	playTickSfx: (() -> ())?,
	playWinSfx: ((string) -> ())?
)
	if _initialized then return end
	_initialized = true
	_onProfileChanged = onProfileChanged
	_playTickSfx = playTickSfx
	_playWinSfx = playWinSfx

	local topBar = Instance.new("Frame")
	topBar.Name = "GachaTopBar"
	topBar.Position = UDim2.new(0, 14, 0, 64)
	topBar.Size = UDim2.fromOffset(406, 36)
	topBar.BackgroundTransparency = 1
	topBar.Parent = screenGui
	_topBar = topBar

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = topBar

	local coinPill = Instance.new("Frame")
	coinPill.Name = "CoinPill"
	coinPill.Size = UDim2.fromOffset(92, 34)
	coinPill.ZIndex = 10
	coinPill.Parent = topBar
	UIKit.StyleToyPanel(coinPill, T.ToyYellow, 10, 2.4, T.ToyYellowLip)
	UIKit.AddGloss(coinPill, 10, 0.72)

	local topCoinIcon = UIKit.MakeIcon("coin", 20, T.ToyYellow, coinPill, 12)
	topCoinIcon.AnchorPoint = Vector2.new(0, 0.5)
	topCoinIcon.Position = UDim2.new(0, 7, 0.5, -1)
	local coinLbl = Instance.new("TextLabel")
	coinLbl.Position = UDim2.fromOffset(31, 0)
	coinLbl.Size = UDim2.new(1, -36, 1, -3)
	coinLbl.BackgroundTransparency = 1
	coinLbl.Font = Enum.Font.GothamBlack
	coinLbl.TextSize = 14
	coinLbl.TextXAlignment = Enum.TextXAlignment.Left
	coinLbl.TextColor3 = T.TextDark
	coinLbl.Text = "300"
	coinLbl.ZIndex = 12
	coinLbl.Parent = coinPill
	_coinLabel = coinLbl

	local gachaBtn = UIKit.MakeToyButton({
		name = "OpenGachaButton",
		parent = topBar,
		size = UDim2.fromOffset(88, 34),
		faceColor = T.HeaderRed,
		lipColor = T.HeaderRedLip,
		text = "สุ่ม",
		textSize = 13,
		icon = "spin",
		iconSize = 18,
		radius = 10,
		lipPx = 4,
		zIndex = 10,
	})
	gachaBtn.Activated:Connect(function()
		GachaUIController.OpenModal("Gacha")
	end)

	local bagBtn = UIKit.MakeToyButton({
		name = "OpenInventoryButton",
		parent = topBar,
		size = UDim2.fromOffset(116, 34),
		faceColor = T.ToyBlue,
		lipColor = T.ToyBlueLip,
		text = string.format("คลัง (1/%d)", #GachaConfig.MarblePool),
		textSize = 12,
		icon = "bag",
		iconSize = 18,
		radius = 10,
		lipPx = 4,
		zIndex = 10,
	})
	local bagContent = bagBtn:FindFirstChild("Content")
	_bagLbl = bagContent and bagContent:FindFirstChild("Label") :: TextLabel?
	bagBtn.Activated:Connect(function()
		GachaUIController.OpenModal("Inventory")
	end)

	local questBtn = UIKit.MakeToyButton({
		name = "OpenQuestsButton",
		parent = topBar,
		size = UDim2.fromOffset(86, 34),
		faceColor = T.ToyPurple,
		lipColor = T.ToyPurpleLip or UIKit.Darken(T.ToyPurple, 0.35),
		text = "ภารกิจ",
		textSize = 12,
		icon = "star",
		iconSize = 17,
		radius = 10,
		lipPx = 4,
		zIndex = 10,
	})
	local qDot = Instance.new("Frame")
	qDot.Name = "QuestReadyDot"
	qDot.AnchorPoint = Vector2.new(1, 0)
	qDot.Position = UDim2.new(1, -2, 0, -2)
	qDot.Size = UDim2.fromOffset(11, 11)
	qDot.BackgroundColor3 = T.ToyGreen
	qDot.BorderSizePixel = 0
	qDot.Visible = false
	qDot.ZIndex = 14
	qDot.Parent = questBtn
	UIKit.Corner(qDot, 99)
	UIKit.Stroke(qDot, T.Outline, 1.8)
	_questReadyDot = qDot
	questBtn.Activated:Connect(function()
		GachaUIController.OpenModal("Quests")
	end)

	local toast = Instance.new("Frame")
	toast.Name = "GachaToast"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 70)
	toast.Size = UDim2.fromOffset(476, 36)
	toast.Visible = false
	toast.ZIndex = 60
	toast.Parent = screenGui
	UIKit.StyleToyPanel(toast, T.ToyYellow, 10, 2.4, T.ToyYellowLip)
	UIKit.AddGloss(toast, 10, 0.72)
	_toastFrame = toast

	local toastLbl = Instance.new("TextLabel")
	toastLbl.Size = UDim2.new(1, -16, 1, -4)
	toastLbl.Position = UDim2.fromOffset(8, 0)
	toastLbl.BackgroundTransparency = 1
	toastLbl.Font = Enum.Font.GothamBlack
	toastLbl.TextSize = 13
	toastLbl.TextColor3 = T.TextDark
	toastLbl.ZIndex = 62
	toastLbl.Parent = toast
	_toastLbl = toastLbl

	local overlay = Instance.new("Frame")
	overlay.Name = "GachaModalOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
	overlay.BackgroundTransparency = 0.42
	overlay.Visible = false
	overlay.ZIndex = 40
	overlay.Parent = screenGui
	_modalOverlay = overlay

	local outsideClose = Instance.new("TextButton")
	outsideClose.Name = "ClickOutsideClose"
	outsideClose.Size = UDim2.fromScale(1, 1)
	outsideClose.BackgroundTransparency = 1
	outsideClose.Text = ""
	outsideClose.AutoButtonColor = false
	outsideClose.ZIndex = 40
	outsideClose.Parent = overlay
	outsideClose.Activated:Connect(function()
		if not _isSpinning then
			GachaUIController.CloseModal()
		end
	end)

	local panel = Instance.new("Frame")
	panel.Name = "GachaPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(552, 412)
	panel.ClipsDescendants = true
	panel.ZIndex = 41
	panel.Parent = overlay
	UIKit.StyleToyPanel(panel, T.SurfaceCream, 5, 2.6, T.SurfaceLip)
	_panelFrame = panel

	local headerBar = Instance.new("Frame")
	headerBar.Name = "StudHeader"
	headerBar.Size = UDim2.new(1, 0, 0, 50)
	headerBar.BackgroundColor3 = T.HeaderRed
	headerBar.BorderSizePixel = 0
	headerBar.ZIndex = 42
	headerBar.Parent = panel
	UIKit.Corner(headerBar, 13)
	UIKit.AddStudPattern(headerBar, Color3.new(1, 1, 1), 2, 16)
	UIKit.AddGloss(headerBar, 13, 0.80)

	local headerBottomLine = Instance.new("Frame")
	headerBottomLine.AnchorPoint = Vector2.new(0, 1)
	headerBottomLine.Position = UDim2.fromScale(0, 1)
	headerBottomLine.Size = UDim2.new(1, 0, 0, 4)
	headerBottomLine.BackgroundColor3 = T.HeaderRedLip
	headerBottomLine.BorderSizePixel = 0
	headerBottomLine.ZIndex = 42
	headerBottomLine.Parent = headerBar

	local hIcon = UIKit.MakeIcon("spin", 26, T.TextLight, headerBar, 44)
	hIcon.AnchorPoint = Vector2.new(0, 0.5)
	hIcon.Position = UDim2.new(0, 14, 0.5, -1)

	local headerTitle = Instance.new("TextLabel")
	headerTitle.Position = UDim2.fromOffset(48, 0)
	headerTitle.Size = UDim2.fromOffset(250, 46)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Font = Enum.Font.GothamBlack
	headerTitle.TextSize = 20
	headerTitle.TextXAlignment = Enum.TextXAlignment.Left
	headerTitle.TextColor3 = T.TextLight
	headerTitle.TextStrokeColor3 = T.Outline
	headerTitle.TextStrokeTransparency = 0.25
	headerTitle.Text = "ตู้สุ่มลูกแก้ว"
	headerTitle.ZIndex = 44
	headerTitle.Parent = headerBar
	_modalTitle = headerTitle

	local mCoinWrap = Instance.new("Frame")
	mCoinWrap.AnchorPoint = Vector2.new(1, 0.5)
	mCoinWrap.Position = UDim2.new(1, -56, 0.5, -1)
	mCoinWrap.Size = UDim2.fromOffset(96, 30)
	mCoinWrap.ZIndex = 43
	mCoinWrap.Parent = headerBar
	UIKit.StyleToyPanel(mCoinWrap, T.ToyYellow, 9, 2.2, T.ToyYellowLip)
	local mCoinIcon = UIKit.MakeIcon("coin", 18, T.ToyYellow, mCoinWrap, 45)
	mCoinIcon.AnchorPoint = Vector2.new(0, 0.5)
	mCoinIcon.Position = UDim2.new(0, 6, 0.5, -1)

	local mCoin = Instance.new("TextLabel")
	mCoin.Position = UDim2.fromOffset(28, 0)
	mCoin.Size = UDim2.new(1, -34, 1, -2)
	mCoin.BackgroundTransparency = 1
	mCoin.Font = Enum.Font.GothamBlack
	mCoin.TextSize = 14
	mCoin.TextXAlignment = Enum.TextXAlignment.Left
	mCoin.TextColor3 = T.TextDark
	mCoin.Text = "300"
	mCoin.ZIndex = 45
	mCoin.Parent = mCoinWrap
	_modalCoinLbl = mCoin

	local closeBtn = UIKit.MakeToyButton({
		name = "CloseButton",
		parent = headerBar,
		anchorPoint = Vector2.new(1, 0.5),
		position = UDim2.new(1, -12, 0.5, -1),
		size = UDim2.fromOffset(34, 30),
		faceColor = Color3.fromRGB(255, 118, 108),
		lipColor = Color3.fromRGB(162, 34, 28),
		text = "",
		icon = "close",
		iconSize = 15,
		radius = 8,
		lipPx = 3,
		zIndex = 44,
	})
	closeBtn.Activated:Connect(GachaUIController.CloseModal)

	local tabG, tabGCtrl = UIKit.MakeToyButton({
		parent = panel,
		position = UDim2.fromOffset(18, 58),
		size = UDim2.fromOffset(118, 30),
		faceColor = T.ToyYellow,
		lipColor = T.ToyYellowLip,
		textColor = T.TextLight,
		text = "สุ่มลูกแก้ว",
		textSize = 11,
		icon = "spin",
		iconSize = 15,
		radius = 4,
		lipPx = 3,
		zIndex = 43,
	})
	tabG.Activated:Connect(function()
		if not _isSpinning then GachaUIController.OpenModal("Gacha") end
	end)
	_tabGachaCtrl = tabGCtrl

	local tabI, tabICtrl = UIKit.MakeToyButton({
		parent = panel,
		position = UDim2.fromOffset(142, 58),
		size = UDim2.fromOffset(126, 30),
		faceColor = T.SurfaceWarm,
		lipColor = T.SurfaceInset,
		textColor = T.TextLight,
		text = "คลัง & อัปเกรด",
		textSize = 11,
		icon = "bag",
		iconSize = 15,
		radius = 4,
		lipPx = 3,
		zIndex = 43,
	})
	tabI.Activated:Connect(function()
		if not _isSpinning then GachaUIController.OpenModal("Inventory") end
	end)
	_tabInvCtrl = tabICtrl

	local tabQ, tabQCtrl = UIKit.MakeToyButton({
		name = "TabQuestsButton",
		parent = panel,
		position = UDim2.fromOffset(274, 58),
		size = UDim2.fromOffset(102, 30),
		faceColor = T.SurfaceWarm,
		lipColor = T.SurfaceInset,
		textColor = T.TextLight,
		text = "ภารกิจ",
		textSize = 11,
		icon = "star",
		iconSize = 15,
		radius = 4,
		lipPx = 3,
		zIndex = 43,
	})
	local tqDot = Instance.new("Frame")
	tqDot.Name = "TabQuestDot"
	tqDot.AnchorPoint = Vector2.new(1, 0)
	tqDot.Position = UDim2.new(1, -2, 0, -2)
	tqDot.Size = UDim2.fromOffset(10, 10)
	tqDot.BackgroundColor3 = T.ToyGreen
	tqDot.BorderSizePixel = 0
	tqDot.Visible = false
	tqDot.ZIndex = 46
	tqDot.Parent = tabQ
	UIKit.Corner(tqDot, 99)
	UIKit.Stroke(tqDot, T.Outline, 1.6)
	_tabQuestDot = tqDot
	tabQ.Activated:Connect(function()
		if not _isSpinning then GachaUIController.OpenModal("Quests") end
	end)
	_tabQuestsCtrl = tabQCtrl

	local saveBadge = Instance.new("Frame")
	saveBadge.Name = "SaveStatusBadge"
	saveBadge.AnchorPoint = Vector2.new(1, 0)
	saveBadge.Position = UDim2.new(1, -18, 0, 61)
	saveBadge.Size = UDim2.fromOffset(152, 24)
	saveBadge.BackgroundColor3 = T.ToyYellow
	saveBadge.BorderSizePixel = 0
	saveBadge.ZIndex = 43
	saveBadge.Parent = panel
	UIKit.Corner(saveBadge, 6)
	UIKit.Stroke(saveBadge, T.Outline, 1.8)
	_saveBadge = saveBadge

	local saveBadgeLbl = Instance.new("TextLabel")
	saveBadgeLbl.Size = UDim2.new(1, -10, 1, 0)
	saveBadgeLbl.Position = UDim2.fromOffset(5, 0)
	saveBadgeLbl.BackgroundTransparency = 1
	saveBadgeLbl.Font = Enum.Font.GothamBlack
	saveBadgeLbl.TextSize = 9
	saveBadgeLbl.TextColor3 = T.TextDark
	saveBadgeLbl.Text = "Studio Local • เปิด API Access"
	saveBadgeLbl.ZIndex = 44
	saveBadgeLbl.Parent = saveBadge
	_saveBadgeLbl = saveBadgeLbl

	local gView = Instance.new("Frame")
	gView.Position = UDim2.fromOffset(18, 96)
	gView.Size = UDim2.new(1, -36, 1, -110)
	gView.BackgroundTransparency = 1
	gView.ZIndex = 42
	gView.Parent = panel
	_gachaView = gView

	local oddsL = Instance.new("TextLabel")
	oddsL.Size = UDim2.new(1, 0, 0, 18)
	oddsL.BackgroundTransparency = 1
	oddsL.Font = Enum.Font.GothamBlack
	oddsL.TextSize = 11
	oddsL.TextColor3 = T.TextMuted
	oddsL.Text = "อัตรา:  ทั่วไป 55%  •  หายาก 30%  •  มหากาพย์ 12%  •  ตำนาน 3%   (ซ้ำคืน 75 เหรียญ)"
	oddsL.ZIndex = 42
	oddsL.Parent = gView

	local function makePityBar(xOff: number, color: Color3, labelText: string): (Frame, TextLabel)
		local wrap = Instance.new("Frame")
		wrap.Position = UDim2.fromOffset(xOff, 22)
		wrap.Size = UDim2.fromOffset(252, 22)
		wrap.BackgroundColor3 = T.SurfaceInset
		wrap.BorderSizePixel = 0
		wrap.ClipsDescendants = true
		wrap.ZIndex = 42
		wrap.Parent = gView
		UIKit.Corner(wrap, 7)
		UIKit.Stroke(wrap, T.Outline, 2)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = color
		fill.BorderSizePixel = 0
		fill.ZIndex = 43
		fill.Parent = wrap
		UIKit.Corner(fill, 6)
		UIKit.AddGloss(fill, 6, 0.72)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 11
		lbl.TextColor3 = T.TextLight
		lbl.TextStrokeColor3 = T.Outline
		lbl.TextStrokeTransparency = 0.35
		lbl.Text = labelText
		lbl.ZIndex = 44
		lbl.Parent = wrap
		return fill, lbl
	end
	_pityEpicFill, _pityEpicLbl = makePityBar(0, T.ToyPurple, "การันตี Epic+: 0/10")
	_pityLegendFill, _pityLegendLbl = makePityBar(264, T.ToyYellow, "การันตี Legendary: 0/30")

	local stripOuter = Instance.new("Frame")
	stripOuter.Position = UDim2.fromOffset(0, 52)
	stripOuter.Size = UDim2.new(1, 0, 0, 84)
	stripOuter.BackgroundColor3 = T.SurfaceTray
	stripOuter.ClipsDescendants = true
	stripOuter.ZIndex = 42
	stripOuter.Parent = gView
	UIKit.Corner(stripOuter, 11)
	UIKit.Stroke(stripOuter, T.Outline, 2.8)

	local stripInner = Instance.new("Frame")
	stripInner.Size = UDim2.new(0, 3000, 1, 0)
	stripInner.BackgroundTransparency = 1
	stripInner.ZIndex = 43
	stripInner.Parent = stripOuter
	_stripInner = stripInner

	local hintStrip = Instance.new("TextLabel")
	hintStrip.Size = UDim2.fromScale(1, 1)
	hintStrip.BackgroundTransparency = 1
	hintStrip.Font = Enum.Font.GothamBlack
	hintStrip.TextSize = 14
	hintStrip.TextColor3 = T.TextMuted
	hintStrip.Text = "กดปุ่มสุ่มด้านล่างเพื่อหมุนตู้กาชา!"
	hintStrip.ZIndex = 42
	hintStrip.Parent = stripOuter
	_hintStrip = hintStrip

	local needle = Instance.new("Frame")
	needle.AnchorPoint = Vector2.new(0.5, 0)
	needle.Position = UDim2.new(0.5, 0, 0, 0)
	needle.Size = UDim2.new(0, 4, 1, 0)
	needle.BackgroundColor3 = T.ToyGold
	needle.BorderSizePixel = 0
	needle.Visible = false
	needle.ZIndex = 46
	needle.Parent = stripOuter
	UIKit.Stroke(needle, T.Outline, 1)
	_needle = needle

	local topCap = Instance.new("Frame")
	topCap.AnchorPoint = Vector2.new(0.5, 0.5)
	topCap.Position = UDim2.new(0.5, 0, 0, 3)
	topCap.Size = UDim2.fromOffset(12, 12)
	topCap.BackgroundColor3 = T.ToyGold
	topCap.Rotation = 45
	topCap.BorderSizePixel = 0
	topCap.Visible = false
	topCap.ZIndex = 47
	topCap.Parent = stripOuter
	UIKit.Stroke(topCap, T.Outline, 1.8)
	_topCap = topCap

	local resHolder = Instance.new("Frame")
	resHolder.Position = UDim2.fromOffset(0, 146)
	resHolder.Size = UDim2.new(1, 0, 0, 96)
	resHolder.BackgroundTransparency = 1
	resHolder.ZIndex = 42
	resHolder.Parent = gView
	_resultsHolder = resHolder

	local resLayout = Instance.new("UIListLayout")
	resLayout.FillDirection = Enum.FillDirection.Horizontal
	resLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	resLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	resLayout.Padding = UDim.new(0, 6)
	resLayout.Parent = resHolder

	local r1, r1Ctrl = UIKit.MakeToyButton({
		name = "Roll1Button",
		parent = gView,
		position = UDim2.new(0, 36, 1, -50),
		size = UDim2.fromOffset(212, 46),
		faceColor = T.ToyYellow,
		lipColor = T.ToyYellowLip,
		textColor = T.TextDark,
		text = string.format("สุ่ม x1 (%d G)", GachaConfig.RollCost1),
		textSize = 15,
		icon = "dice",
		iconSize = 20,
		radius = 12,
		lipPx = 5,
		zIndex = 43,
	})
	local r1Content = r1:FindFirstChild("Content")
	local r1Lbl = r1Content and r1Content:FindFirstChild("Label") :: TextLabel?
	if r1Lbl then r1Lbl.TextStrokeTransparency = 1 end
	r1.Activated:Connect(function()
		if _isSpinning then return end
		GachaAction:FireServer("Roll1")
	end)
	_roll1Ctrl = r1Ctrl

	local r5, r5Ctrl = UIKit.MakeToyButton({
		name = "Roll5Button",
		parent = gView,
		anchorPoint = Vector2.new(1, 0),
		position = UDim2.new(1, -36, 1, -50),
		size = UDim2.fromOffset(212, 46),
		faceColor = T.HeaderRed,
		lipColor = T.HeaderRedLip,
		textColor = T.TextLight,
		text = string.format("สุ่ม x5 (%d G)", GachaConfig.RollCost5),
		textSize = 15,
		icon = "star",
		iconSize = 20,
		radius = 12,
		lipPx = 5,
		zIndex = 43,
	})
	r5.Activated:Connect(function()
		if _isSpinning then return end
		GachaAction:FireServer("Roll5")
	end)
	_roll5Ctrl = r5Ctrl

	local iView = Instance.new("Frame")
	iView.Position = UDim2.fromOffset(18, 96)
	iView.Size = UDim2.new(1, -36, 1, -110)
	iView.BackgroundTransparency = 1
	iView.Visible = false
	iView.ZIndex = 42
	iView.Parent = panel
	_invView = iView

	local grid = Instance.new("ScrollingFrame")
	grid.Name = "InventoryScrollGrid"
	grid.Size = UDim2.new(1, 0, 1, -44)
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.CanvasSize = UDim2.new(0, 0, 0, 0)
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.ScrollBarThickness = 5
	grid.ScrollBarImageColor3 = T.Outline
	grid.ZIndex = 42
	grid.Parent = iView
	_invGrid = grid

	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(164, 150)
	gl.CellPadding = UDim2.fromOffset(8, 9)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid

	local codeRow = Instance.new("Frame")
	codeRow.AnchorPoint = Vector2.new(0, 1)
	codeRow.Position = UDim2.fromScale(0, 1)
	codeRow.Size = UDim2.new(1, 0, 0, 36)
	codeRow.ZIndex = 42
	codeRow.Parent = iView
	UIKit.StyleToyPanel(codeRow, T.SurfaceWarm, 9, 2.2, T.SurfaceInset)

	local codeBox = Instance.new("TextBox")
	codeBox.Position = UDim2.fromOffset(10, 2)
	codeBox.Size = UDim2.new(1, -120, 1, -6)
	codeBox.BackgroundTransparency = 1
	codeBox.Font = Enum.Font.GothamBlack
	codeBox.TextSize = 13
	codeBox.TextXAlignment = Enum.TextXAlignment.Left
	codeBox.PlaceholderText = "ใส่โค้ดรับเหรียญฟรี (WELCOME, THUNDER, WAVE2)"
	codeBox.PlaceholderColor3 = T.TextMuted
	codeBox.TextColor3 = T.TextLight
	codeBox.ClearTextOnFocus = false
	codeBox.Text = ""
	codeBox.ZIndex = 44
	codeBox.Parent = codeRow

	local codeBtn = UIKit.MakeToyButton({
		parent = codeRow,
		anchorPoint = Vector2.new(1, 0.5),
		position = UDim2.new(1, -5, 0.5, -1),
		size = UDim2.fromOffset(98, 26),
		faceColor = T.ToyGreen,
		lipColor = T.ToyGreenLip,
		text = "แลกโค้ด",
		textSize = 12,
		radius = 7,
		lipPx = 3,
		zIndex = 44,
	})
	codeBtn.Activated:Connect(function()
		local txt = codeBox.Text
		if txt ~= "" then
			GachaAction:FireServer("RedeemCode", txt)
			codeBox.Text = ""
		end
	end)

	local qView = Instance.new("Frame")
	qView.Name = "QuestsView"
	qView.Position = UDim2.fromOffset(18, 96)
	qView.Size = UDim2.new(1, -36, 1, -110)
	qView.BackgroundTransparency = 1
	qView.Visible = false
	qView.ZIndex = 42
	qView.Parent = panel
	_questsView = qView

	local qSub = Instance.new("TextLabel")
	qSub.Size = UDim2.new(1, 0, 0, 22)
	qSub.BackgroundTransparency = 1
	qSub.Font = Enum.Font.GothamBlack
	qSub.TextSize = 11
	qSub.TextXAlignment = Enum.TextXAlignment.Left
	qSub.TextColor3 = T.TextMuted
	qSub.Text = "รีเซ็ตทุกวันเวลา 00:00 UTC (07:00 ไทย) • นับทั้งโหมดผู้เล่นและบอท"
	qSub.ZIndex = 42
	qSub.Parent = qView

	local qHolder = Instance.new("Frame")
	qHolder.Name = "QuestsList"
	qHolder.Position = UDim2.fromOffset(0, 28)
	qHolder.Size = UDim2.new(1, 0, 1, -28)
	qHolder.BackgroundTransparency = 1
	qHolder.ZIndex = 42
	qHolder.Parent = qView
	_questsHolder = qHolder

	local qLayout = Instance.new("UIListLayout")
	qLayout.FillDirection = Enum.FillDirection.Vertical
	qLayout.Padding = UDim.new(0, 10)
	qLayout.SortOrder = Enum.SortOrder.LayoutOrder
	qLayout.Parent = qHolder

	GachaAction.OnClientEvent:Connect(function(evtType: string, payload: any)
		if type(payload) ~= "table" then return end
		if payload.profile then
			_profile = payload.profile
		end
		if evtType == "Profile" then
			refreshProfileUI()
			if payload.toast then
				local col = nil
				if type(payload.toastColor) == "table" then
					col = Color3.new(payload.toastColor[1], payload.toastColor[2], payload.toastColor[3])
				end
				showToast(tostring(payload.toast), col)
			end
		elseif evtType == "OpenModal" then
			refreshProfileUI()
			GachaUIController.OpenModal(tostring(payload.tab or "Gacha"))
		elseif evtType == "RollResult" then
			refreshProfileUI()
			if type(payload.results) == "table" then
				playRouletteAnimation(payload.results)
			end
		elseif evtType == "Error" then
			refreshProfileUI()
			showToast(tostring(payload.message or "เกิดข้อผิดพลาด"), Color3.fromRGB(255, 134, 120))
		end
	end)

	local localPlr = Players.LocalPlayer
	if localPlr then
		localPlr:GetAttributeChangedSignal("Coins"):Connect(function()
			local attrCoins = localPlr:GetAttribute("Coins")
			if type(attrCoins) == "number" then
				_profile.coins = attrCoins
				if _coinLabel then _coinLabel.Text = tostring(attrCoins) end
				if _modalCoinLbl then _modalCoinLbl.Text = string.format("%d", attrCoins) end
			end
		end)
	end

	refreshProfileUI()
	GachaAction:FireServer("GetProfile")
end

return GachaUIController
