--!strict
-- MatchHUDController: New In-Game Match HUD matching the user's custom wireframe!
-- 1. Top-Center 3-Compartment Turn & Timer Bar: [Current Shooter Portrait + Hearts + Name | 02 Timer | Next Portrait + Hearts + Next]
-- 2. Left-Side Player Roster: [Clickable Marble Pic -> Skill Popover | Hearts + Name | Parry Cooldown/Ready Circle (2-turn system)]
-- 3. Center-Left Curved Power Arc `(` hugging the player's marble with the exact original cyan -> gold -> crimson gradient!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaConfig = require(Shared:WaitForChild("ArenaConfig"))
local GachaConfig = require(Shared:WaitForChild("GachaConfig"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local T = UIKit.Theme

local MatchHUDController = {}

local SKILL_DESCRIPTIONS: { [string]: { title: string, desc: string, cdTurns: number } } = {
	CrimsonDrive = {
		title = "คริมสันไดรฟ์ (Crimson Drive)",
		desc = "พุ่งตรงไร้แรงโน้มถ่วงความเร็วสูง ชนเป้าหมายกระเด็นแรงและลดแรงต้านอากาศ เหมาะสำหรับยิงสไนป์ระยะไกล!",
		cdTurns = 2,
	},
	TidalCurve = {
		title = "คลื่นปั่นโค้ง (Tidal Curve)",
		desc = "ปั่นลูกแก้วโค้งซ้าย/ขวาอ้อมก้อนอิฐและสิ่งกีดขวาง กด [Q] เพื่อสลับทิศโค้งก่อนดีด!",
		cdTurns = 2,
	},
	GoldenAegis = {
		title = "เกราะทองคำ (Golden Aegis)",
		desc = "สร้างเกราะทองรอบลูกแก้ว กันการโดนชนจาก 'อี' ได้ 1 ครั้งเต็ม ๆ พร้อมดีดผู้โจมตีกระเด็นกลับ!",
		cdTurns = 3,
	},
	JadeBrake = {
		title = "หยกเบรกสั่งตาย (Jade Brake)",
		desc = "กด [E] ระหว่างลูกแก้วกำลังกลิ้งเพื่อเบรกหยุดกึกทันที เหมาะสำหรับหยุดลูกให้ลงหลุมหรือหลบตกขอบ!",
		cdTurns = 2,
	},
	VoidVortex = {
		title = "หลุมดำดูด (Void Vortex)",
		desc = "กด [E] ระหว่างลูกแก้วกลิ้งเพื่อสร้างแรงดึงดูดหลุมดำ ดึงลูกแก้วศัตรูรอบข้างเข้ามาหาตัว!",
		cdTurns = 3,
	},
}

local STYLE_THAI_NAMES: { [string]: string } = {
	CatsEye_Ruby = "เนตรแมวทับทิม",
	CatsEye_Ocean = "เนตรแมวสมุทร",
	Milky_Clambroth = "นมหอยทองคำ",
	Emerald_Swirl = "เกลียวมรกต",
	Indian_Lutz = "อินเดียนลุตซ์",
	Sunset_Tangerine = "เนตรแมวส้มตะวัน",
}

local _initialized = false
local _root: Frame? = nil
local _uiScale: UIScale? = nil
local _topTurnBar: Frame? = nil

local function getHudScale(): number
	if not _uiScale and _root and _root.Parent then
		_uiScale = _root.Parent:FindFirstChild("ResponsiveScale") :: UIScale?
	end
	return (_uiScale and _uiScale.Scale > 0) and _uiScale.Scale or 1
end
local _leftRoster: Frame? = nil
local _skillPopover: Frame? = nil
local _arcHolder: Frame? = nil

-- Top Turn Bar refs
local _curHeartsLbl: TextLabel? = nil
local _curAvatarImg: ImageLabel? = nil
local _curBotIcon: Frame? = nil
local _curNameLbl: TextLabel? = nil
local _timerNumLbl: TextLabel? = nil
local _timerSubLbl: TextLabel? = nil
local _nextHeartsLbl: TextLabel? = nil
local _nextAvatarImg: ImageLabel? = nil
local _nextBotIcon: Frame? = nil
local _nextNameLbl: TextLabel? = nil

-- Skill Popover refs
local _popMarbleBg: Frame? = nil
local _popMarbleBand: Frame? = nil
local _popSkillName: TextLabel? = nil
local _popMetaLbl: TextLabel? = nil
local _popDescLbl: TextLabel? = nil
local _openPopoverKey: string? = nil

-- Curved Power Arc refs
local ARC_SEGMENTS = 20
local ARC_RADIUS = 92
local ARC_START_DEG = 136 -- bottom-left of marble
local ARC_END_DEG = 224 -- top-left of marble (smooth `(` curve!)
local _arcTrackSegs: { Frame } = {}
local _arcFillSegs: { Frame } = {}
local _arcBoltLbl: TextLabel? = nil
local _arcCurrentCenter = Vector2.new(420, 360)

-- Pangya-style 2-step horizontal accuracy bar + release grade popup
local PANGYA_BAR_W = 388
local PANGYA_BAR_H = 78
local PANGYA_TRACK_W = 358
local PANGYA_TRACK_H = 20
local FOCUS_PERFECT_COLOR = Color3.fromRGB(82, 245, 152)
local FOCUS_PERFECT_GOLD = Color3.fromRGB(255, 224, 74)
local FOCUS_GOOD_COLOR = Color3.fromRGB(56, 198, 250)
local FOCUS_SLIP_COLOR = Color3.fromRGB(238, 72, 62)

local _pangyaHolder: Frame? = nil
local _pangyaTitleLbl: TextLabel? = nil
local _pangyaPowerLbl: TextLabel? = nil
local _pangyaNeedle: Frame? = nil
local _pangyaNeedleStroke: UIStroke? = nil
local _pangyaZoneGood: Frame? = nil
local _pangyaZonePerfect: Frame? = nil
local _pangyaBarStroke: UIStroke? = nil
local _gradePopupLbl: TextLabel? = nil
local _gradePopupToken = 0

-- Avatar thumbnail cache
local _thumbCache: { [number]: string } = {}
local _thumbPending: { [number]: boolean } = {}

-- Reusable roster row pool (up to 6 players)
type RosterRow = {
	frame: Frame,
	stroke: UIStroke,
	marbleBtn: TextButton,
	marbleCore: Frame,
	marbleBand: Frame,
	marbleStroke: UIStroke,
	heartsLbl: TextLabel,
	nameLbl: TextLabel,
	parryCircle: Frame,
	parryStroke: UIStroke,
	parryTopLbl: TextLabel,
	parryBotLbl: TextLabel,
	entryRef: any,
}
local _rosterRows: { RosterRow } = {}

local DARK_CARD = T.SurfaceCream
local GOLD = T.ToyGold
local CREAM = T.TextLight
local HEART_RED = Color3.fromRGB(238, 66, 78)
local CYAN_READY = Color3.fromRGB(58, 194, 245)
local AMBER_CD = T.ToyYellow

local function makeCorner(inst: GuiObject, r: number)
	UIKit.Corner(inst, r)
end

local function makeStroke(inst: GuiObject, col: Color3, thick: number, trans: number?): UIStroke
	return UIKit.Stroke(inst, col, thick, trans)
end

local function formatHeartsText(entry: any?): (string, Color3)
	if not entry then return "", CREAM end
	if entry.eliminated then
		return "💥 แตก", Color3.fromRGB(255, 110, 100)
	end
	if entry.isHunter then
		return "🔥 เป็นอี!", Color3.fromRGB(255, 110, 56)
	end
	local curH = math.max(0, tonumber(entry.hearts) or 3)
	local maxH = math.max(curH, tonumber(entry.maxHearts) or 3)
	local full = string.rep("♥", curH)
	local empty = string.rep("♡", math.max(0, maxH - curH))
	return full .. empty, HEART_RED
end

local function applyAvatarToSlot(img: ImageLabel, botIcon: Frame, entry: any?)
	if not entry then
		img.Visible = false
		botIcon.Visible = false
		return
	end
	local uid = tonumber(entry.userId) or 0
	local colArr = entry.color or { 0.9, 0.3, 0.3 }
	local col = Color3.new(colArr[1], colArr[2], colArr[3])
	if uid > 0 and not entry.isBot then
		botIcon.Visible = false
		img.Visible = true
		if _thumbCache[uid] then
			img.Image = _thumbCache[uid]
		elseif not _thumbPending[uid] then
			_thumbPending[uid] = true
			img.Image = ""
			task.spawn(function()
				local ok, url = pcall(function()
					return Players:GetUserThumbnailAsync(uid, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
				end)
				_thumbPending[uid] = false
				if ok and type(url) == "string" and url ~= "" then
					_thumbCache[uid] = url
					img.Image = url
				end
			end)
		end
	else
		img.Visible = false
		botIcon.Visible = true
		botIcon.BackgroundColor3 = col
	end
end

local function showSkillPopover(entry: any, anchorY: number)
	if not _skillPopover or not _popMarbleBg or not _popMarbleBand or not _popSkillName or not _popMetaLbl or not _popDescLbl then
		return
	end
	if _openPopoverKey == entry.key and _skillPopover.Visible then
		_skillPopover.Visible = false
		_openPopoverKey = nil
		return
	end
	_openPopoverKey = entry.key

	local styleName = tostring(entry.styleName or "CatsEye_Ruby")
	local skillId = tostring(entry.skillId or "CrimsonDrive")
	local skillMap = ArenaConfig.MarbleSkills or {}
	local skCfg = skillMap[styleName] or skillMap.CatsEye_Ruby
	local info = SKILL_DESCRIPTIONS[skillId]
	local descText = (skCfg and skCfg.desc) or (info and info.desc) or ""
	local baseCd = (skCfg and skCfg.cooldownTurns) or (info and info.cdTurns) or 2
	local marbleLv = tonumber(entry.marbleLevel) or 1
	local effCd = GachaConfig.GetEffectiveCooldown(baseCd, marbleLv)
	local colArr = entry.color or { 0.95, 0.25, 0.28 }
	local secArr = entry.secondaryColor or { 1, 0.95, 0.85 }
	local colA = Color3.new(colArr[1], colArr[2], colArr[3])
	local colB = Color3.new(secArr[1], secArr[2], secArr[3])

	_popMarbleBg.BackgroundColor3 = colA
	_popMarbleBand.BackgroundColor3 = colB
	_popSkillName.Text = (skCfg and skCfg.thName) or (info and info.title) or skillId
	_popSkillName.TextColor3 = colA:Lerp(Color3.new(1, 1, 1), 0.35)

	local meta = GachaConfig.GetMarbleMeta(tonumber(entry.styleIdx) or 1)
	local rar = GachaConfig.GetRarityInfo(meta.rarity)
	local marbleTh = (meta and meta.thName) or STYLE_THAI_NAMES[styleName] or styleName
	_popMetaLbl.Text = string.format("%s • ★ %s • Lv.%d • คูลดาวน์ %d ตา",
		marbleTh, rar.thName, marbleLv, effCd)
	_popDescLbl.Text = descText

	_skillPopover.Position = UDim2.new(0, 256, 0, math.clamp(anchorY, 64, 360))
	_skillPopover.Visible = true
end

function MatchHUDController.Init(screenGui: ScreenGui)
	if _initialized then return end
	_initialized = true
	_uiScale = screenGui:FindFirstChild("ResponsiveScale") :: UIScale?

	local root = Instance.new("Frame")
	root.Name = "MatchHUDRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.ZIndex = 14
	root.Parent = screenGui
	_root = root

	-- =========================================================================
	-- 1. TOP-CENTER 3-COMPARTMENT TURN & TIMER BAR (Current | 02 | Next)
	-- =========================================================================
	local topBar = Instance.new("Frame")
	topBar.Name = "TopTurnBar"
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Position = UDim2.new(0.5, 0, 0, 2)
	topBar.Size = UDim2.fromOffset(408, 92)
	topBar.BackgroundTransparency = 1
	topBar.Parent = root
	_topTurnBar = topBar

	-- Main 3-slot dark bar (sits below the floating hearts row!)
	local barBox = Instance.new("Frame")
	barBox.Name = "BarBox"
	barBox.Position = UDim2.fromOffset(0, 22)
	barBox.Size = UDim2.fromOffset(408, 66)
	barBox.BackgroundColor3 = DARK_CARD
	barBox.BackgroundTransparency = 0.04
	barBox.Parent = topBar
	UIKit.StyleToyPanel(barBox, DARK_CARD, 5, 2.4, T.SurfaceLip)

	-- Vertical dividers separating [Current | Timer | Next]
	for _, divX in { 148, 260 } do
		local div = Instance.new("Frame")
		div.Position = UDim2.fromOffset(divX, 8)
		div.Size = UDim2.fromOffset(2, 50)
		div.BackgroundColor3 = GOLD
		div.BackgroundTransparency = 0.55
		div.BorderSizePixel = 0
		div.Parent = barBox
	end

	-- LEFT COMPARTMENT: Current Shooter (Hearts above + Avatar + Name)
	local curHearts = Instance.new("TextLabel")
	curHearts.Position = UDim2.fromOffset(0, 0)
	curHearts.Size = UDim2.fromOffset(148, 22)
	curHearts.BackgroundTransparency = 1
	curHearts.Font = Enum.Font.GothamBlack
	curHearts.TextSize = 16
	curHearts.TextColor3 = HEART_RED
	curHearts.TextStrokeColor3 = Color3.new(0, 0, 0)
	curHearts.TextStrokeTransparency = 0.15
	curHearts.Text = "♥♥♥"
	curHearts.Parent = topBar
	_curHeartsLbl = curHearts

	local curAvatarWrap = Instance.new("Frame")
	curAvatarWrap.Position = UDim2.fromOffset(12, 9)
	curAvatarWrap.Size = UDim2.fromOffset(46, 46)
	curAvatarWrap.BackgroundColor3 = Color3.fromRGB(48, 42, 36)
	curAvatarWrap.Parent = barBox
	makeCorner(curAvatarWrap, 23)
	makeStroke(curAvatarWrap, GOLD, 2.2, 0.05)

	local curImg = Instance.new("ImageLabel")
	curImg.Size = UDim2.fromScale(1, 1)
	curImg.BackgroundTransparency = 1
	curImg.Parent = curAvatarWrap
	makeCorner(curImg, 23)
	_curAvatarImg = curImg

	local curBot = Instance.new("Frame")
	curBot.AnchorPoint = Vector2.new(0.5, 0.5)
	curBot.Position = UDim2.fromScale(0.5, 0.5)
	curBot.Size = UDim2.fromOffset(32, 32)
	curBot.BackgroundColor3 = Color3.fromRGB(56, 174, 255)
	curBot.Visible = false
	curBot.Parent = curAvatarWrap
	makeCorner(curBot, 16)
	local curBotTxt = Instance.new("TextLabel")
	curBotTxt.Size = UDim2.fromScale(1, 1)
	curBotTxt.BackgroundTransparency = 1
	curBotTxt.Font = Enum.Font.GothamBlack
	curBotTxt.TextSize = 14
	curBotTxt.TextColor3 = Color3.new(1, 1, 1)
	curBotTxt.Text = "BOT"
	curBotTxt.Parent = curBot
	_curBotIcon = curBot

	local curTag = Instance.new("TextLabel")
	curTag.Position = UDim2.fromOffset(64, 11)
	curTag.Size = UDim2.fromOffset(80, 15)
	curTag.BackgroundTransparency = 1
	curTag.Font = Enum.Font.GothamBold
	curTag.TextSize = 10
	curTag.TextXAlignment = Enum.TextXAlignment.Left
	curTag.TextColor3 = GOLD
	curTag.Text = "กำลังดีด"
	curTag.Parent = barBox

	local curName = Instance.new("TextLabel")
	curName.Position = UDim2.fromOffset(64, 26)
	curName.Size = UDim2.fromOffset(80, 26)
	curName.BackgroundTransparency = 1
	curName.Font = Enum.Font.GothamBlack
	curName.TextSize = 14
	curName.TextXAlignment = Enum.TextXAlignment.Left
	curName.TextTruncate = Enum.TextTruncate.AtEnd
	curName.TextColor3 = CREAM
	curName.Text = "-"
	curName.Parent = barBox
	_curNameLbl = curName

	-- MIDDLE COMPARTMENT: Countdown Timer ("02")
	local timerNum = Instance.new("TextLabel")
	timerNum.Position = UDim2.fromOffset(150, 6)
	timerNum.Size = UDim2.fromOffset(108, 38)
	timerNum.BackgroundTransparency = 1
	timerNum.Font = Enum.Font.GothamBlack
	timerNum.TextSize = 34
	timerNum.TextColor3 = Color3.new(1, 1, 1)
	timerNum.TextStrokeColor3 = Color3.new(0, 0, 0)
	timerNum.TextStrokeTransparency = 0.25
	timerNum.Text = "15"
	timerNum.Parent = barBox
	_timerNumLbl = timerNum

	local timerSub = Instance.new("TextLabel")
	timerSub.Position = UDim2.fromOffset(150, 44)
	timerSub.Size = UDim2.fromOffset(108, 16)
	timerSub.BackgroundTransparency = 1
	timerSub.Font = Enum.Font.GothamBold
	timerSub.TextSize = 10
	timerSub.TextColor3 = Color3.fromRGB(224, 214, 192)
	timerSub.Text = "เวลาที่เหลือ"
	timerSub.Parent = barBox
	_timerSubLbl = timerSub

	-- RIGHT COMPARTMENT: Next Up in Queue (Hearts above + Avatar + Next)
	local nextHearts = Instance.new("TextLabel")
	nextHearts.Position = UDim2.fromOffset(260, 0)
	nextHearts.Size = UDim2.fromOffset(148, 22)
	nextHearts.BackgroundTransparency = 1
	nextHearts.Font = Enum.Font.GothamBlack
	nextHearts.TextSize = 16
	nextHearts.TextColor3 = HEART_RED
	nextHearts.TextStrokeColor3 = Color3.new(0, 0, 0)
	nextHearts.TextStrokeTransparency = 0.15
	nextHearts.Text = "♥♥♥"
	nextHearts.Parent = topBar
	_nextHeartsLbl = nextHearts

	local nextAvatarWrap = Instance.new("Frame")
	nextAvatarWrap.Position = UDim2.fromOffset(270, 9)
	nextAvatarWrap.Size = UDim2.fromOffset(46, 46)
	nextAvatarWrap.BackgroundColor3 = Color3.fromRGB(48, 42, 36)
	nextAvatarWrap.Parent = barBox
	makeCorner(nextAvatarWrap, 23)
	makeStroke(nextAvatarWrap, Color3.fromRGB(160, 188, 224), 2.0, 0.2)

	local nextImg = Instance.new("ImageLabel")
	nextImg.Size = UDim2.fromScale(1, 1)
	nextImg.BackgroundTransparency = 1
	nextImg.Parent = nextAvatarWrap
	makeCorner(nextImg, 23)
	_nextAvatarImg = nextImg

	local nextBot = Instance.new("Frame")
	nextBot.AnchorPoint = Vector2.new(0.5, 0.5)
	nextBot.Position = UDim2.fromScale(0.5, 0.5)
	nextBot.Size = UDim2.fromOffset(32, 32)
	nextBot.BackgroundColor3 = Color3.fromRGB(72, 206, 128)
	nextBot.Visible = false
	nextBot.Parent = nextAvatarWrap
	makeCorner(nextBot, 16)
	local nextBotTxt = Instance.new("TextLabel")
	nextBotTxt.Size = UDim2.fromScale(1, 1)
	nextBotTxt.BackgroundTransparency = 1
	nextBotTxt.Font = Enum.Font.GothamBlack
	nextBotTxt.TextSize = 14
	nextBotTxt.TextColor3 = Color3.new(1, 1, 1)
	nextBotTxt.Text = "BOT"
	nextBotTxt.Parent = nextBot
	_nextBotIcon = nextBot

	local nextTag = Instance.new("TextLabel")
	nextTag.Position = UDim2.fromOffset(322, 11)
	nextTag.Size = UDim2.fromOffset(78, 15)
	nextTag.BackgroundTransparency = 1
	nextTag.Font = Enum.Font.GothamBlack
	nextTag.TextSize = 10
	nextTag.TextXAlignment = Enum.TextXAlignment.Left
	nextTag.TextColor3 = Color3.fromRGB(142, 218, 255)
	nextTag.Text = "NEXT • ถัดไป"
	nextTag.Parent = barBox

	local nextName = Instance.new("TextLabel")
	nextName.Position = UDim2.fromOffset(322, 26)
	nextName.Size = UDim2.fromOffset(78, 26)
	nextName.BackgroundTransparency = 1
	nextName.Font = Enum.Font.GothamBold
	nextName.TextSize = 13
	nextName.TextXAlignment = Enum.TextXAlignment.Left
	nextName.TextTruncate = Enum.TextTruncate.AtEnd
	nextName.TextColor3 = CREAM
	nextName.Text = "-"
	nextName.Parent = barBox
	_nextNameLbl = nextName

	-- =========================================================================
	-- 2. LEFT-SIDE PLAYER ROSTER ([Marble Pic (click for skill)] | [Hearts + Name] | [Parry CD])
	-- =========================================================================
	local leftRoster = Instance.new("Frame")
	leftRoster.Name = "LeftPlayerRoster"
	leftRoster.Position = UDim2.new(0, 14, 0, 64)
	leftRoster.Size = UDim2.fromOffset(234, 380)
	leftRoster.BackgroundTransparency = 1
	leftRoster.Parent = root
	_leftRoster = leftRoster

	local rosterLayout = Instance.new("UIListLayout")
	rosterLayout.FillDirection = Enum.FillDirection.Vertical
	rosterLayout.Padding = UDim.new(0, 8)
	rosterLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rosterLayout.Parent = leftRoster

	for i = 1, 6 do
		local row = Instance.new("Frame")
		row.Name = "RosterRow_" .. i
		row.LayoutOrder = i
		row.Size = UDim2.fromOffset(234, 54)
		row.BackgroundColor3 = DARK_CARD
		row.BackgroundTransparency = 0.06
		row.Visible = false
		row.Parent = leftRoster
		UIKit.StyleToyPanel(row, DARK_CARD, 4, 1.8, T.SurfaceLip)
		local rowStroke = row:FindFirstChildOfClass("UIStroke") :: UIStroke

		-- Clickable Marble Pic Circle (left)
		local mBtn = Instance.new("TextButton")
		mBtn.Name = "MarblePicBtn"
		mBtn.AnchorPoint = Vector2.new(0, 0.5)
		mBtn.Position = UDim2.new(0, 6, 0.5, 0)
		mBtn.Size = UDim2.fromOffset(42, 42)
		mBtn.BackgroundColor3 = Color3.fromRGB(48, 44, 40)
		mBtn.Text = ""
		mBtn.AutoButtonColor = false
		mBtn.Parent = row
		makeCorner(mBtn, 21)
		local mStroke = makeStroke(mBtn, GOLD, 2.0, 0.15)

		local mScale = Instance.new("UIScale")
		mScale.Scale = 1
		mScale.Parent = mBtn
		mBtn.MouseEnter:Connect(function()
			TweenService:Create(mScale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.12 }):Play()
		end)
		mBtn.MouseLeave:Connect(function()
			TweenService:Create(mScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		end)

		local mCore = Instance.new("Frame")
		mCore.AnchorPoint = Vector2.new(0.5, 0.5)
		mCore.Position = UDim2.fromScale(0.5, 0.5)
		mCore.Size = UDim2.fromOffset(32, 32)
		mCore.BackgroundColor3 = Color3.fromRGB(245, 48, 56)
		mCore.BorderSizePixel = 0
		mCore.Parent = mBtn
		makeCorner(mCore, 16)

		local mBand = Instance.new("Frame")
		mBand.AnchorPoint = Vector2.new(0.5, 0.5)
		mBand.Position = UDim2.fromScale(0.5, 0.5)
		mBand.Size = UDim2.fromOffset(26, 9)
		mBand.Rotation = -28
		mBand.BackgroundColor3 = Color3.fromRGB(255, 245, 232)
		mBand.BackgroundTransparency = 0.15
		mBand.BorderSizePixel = 0
		mBand.Parent = mCore
		makeCorner(mBand, 5)

		local mShine = Instance.new("Frame")
		mShine.Position = UDim2.fromOffset(6, 5)
		mShine.Size = UDim2.fromOffset(9, 9)
		mShine.BackgroundColor3 = Color3.new(1, 1, 1)
		mShine.BackgroundTransparency = 0.25
		mShine.BorderSizePixel = 0
		mShine.Parent = mCore
		makeCorner(mShine, 5)

		-- Info hint tiny "?" badge so players know they can click to read skill!
		local qBadge = Instance.new("TextLabel")
		qBadge.AnchorPoint = Vector2.new(1, 1)
		qBadge.Position = UDim2.new(1, 2, 1, 2)
		qBadge.Size = UDim2.fromOffset(14, 14)
		qBadge.BackgroundColor3 = Color3.fromRGB(36, 46, 62)
		qBadge.Font = Enum.Font.GothamBlack
		qBadge.TextSize = 9
		qBadge.TextColor3 = GOLD
		qBadge.Text = "?"
		qBadge.Parent = mBtn
		makeCorner(qBadge, 7)
		makeStroke(qBadge, GOLD, 1.2, 0.1)

		-- Center: Hearts (top) + Name (bottom)
		local hLbl = Instance.new("TextLabel")
		hLbl.Position = UDim2.fromOffset(55, 4)
		hLbl.Size = UDim2.fromOffset(124, 20)
		hLbl.BackgroundTransparency = 1
		hLbl.Font = Enum.Font.GothamBlack
		hLbl.TextSize = 14
		hLbl.TextXAlignment = Enum.TextXAlignment.Left
		hLbl.TextColor3 = HEART_RED
		hLbl.Text = "♥♥♥"
		hLbl.Parent = row

		local nLbl = Instance.new("TextLabel")
		nLbl.Position = UDim2.fromOffset(55, 25)
		nLbl.Size = UDim2.fromOffset(124, 22)
		nLbl.BackgroundTransparency = 1
		nLbl.Font = Enum.Font.GothamBold
		nLbl.TextSize = 13
		nLbl.TextXAlignment = Enum.TextXAlignment.Left
		nLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nLbl.TextColor3 = CREAM
		nLbl.Text = "Player"
		nLbl.Parent = row

		-- Right: Parry Cooldown / Ready Circle (2-turn system!)
		local pCircle = Instance.new("Frame")
		pCircle.Name = "ParryStatusCircle"
		pCircle.AnchorPoint = Vector2.new(1, 0.5)
		pCircle.Position = UDim2.new(1, -6, 0.5, 0)
		pCircle.Size = UDim2.fromOffset(42, 42)
		pCircle.BackgroundColor3 = Color3.fromRGB(22, 42, 56)
		pCircle.Parent = row
		makeCorner(pCircle, 21)
		local pStroke = makeStroke(pCircle, CYAN_READY, 2.2, 0.05)

		local pTop = Instance.new("TextLabel")
		pTop.Position = UDim2.fromOffset(0, 4)
		pTop.Size = UDim2.new(1, 0, 0, 18)
		pTop.BackgroundTransparency = 1
		pTop.Font = Enum.Font.GothamBlack
		pTop.TextSize = 14
		pTop.TextColor3 = Color3.new(1, 1, 1)
		pTop.Text = "SHD"
		pTop.Parent = pCircle

		local pBot = Instance.new("TextLabel")
		pBot.Position = UDim2.fromOffset(0, 22)
		pBot.Size = UDim2.new(1, 0, 0, 15)
		pBot.BackgroundTransparency = 1
		pBot.Font = Enum.Font.GothamBlack
		pBot.TextSize = 10
		pBot.TextColor3 = CYAN_READY
		pBot.Text = "พร้อม"
		pBot.Parent = pCircle

		local rObj: RosterRow = {
			frame = row,
			stroke = rowStroke,
			marbleBtn = mBtn,
			marbleCore = mCore,
			marbleBand = mBand,
			marbleStroke = mStroke,
			heartsLbl = hLbl,
			nameLbl = nLbl,
			parryCircle = pCircle,
			parryStroke = pStroke,
			parryTopLbl = pTop,
			parryBotLbl = pBot,
			entryRef = nil,
		}
		mBtn.Activated:Connect(function()
			if rObj.entryRef then
				showSkillPopover(rObj.entryRef, 112 + (i - 1) * 62)
			end
		end)
		_rosterRows[i] = rObj
	end

	-- Skill Info Popover Card (opens when clicking any marble pic in the Left Roster!)
	local pop = Instance.new("Frame")
	pop.Name = "MarbleSkillPopover"
	pop.Position = UDim2.new(0, 256, 0, 112)
	pop.Size = UDim2.fromOffset(276, 122)
	pop.BackgroundColor3 = T.SurfaceCream
	pop.BackgroundTransparency = 0.02
	pop.Visible = false
	pop.ZIndex = 30
	pop.Parent = root
	UIKit.StyleToyPanel(pop, T.SurfaceCream, 5, 2.4, T.SurfaceLip)
	_skillPopover = pop

	local popMarble = Instance.new("Frame")
	popMarble.Position = UDim2.fromOffset(12, 12)
	popMarble.Size = UDim2.fromOffset(38, 38)
	popMarble.BackgroundColor3 = Color3.fromRGB(245, 48, 56)
	popMarble.ZIndex = 31
	popMarble.Parent = pop
	makeCorner(popMarble, 19)
	makeStroke(popMarble, Color3.new(1, 1, 1), 1.8, 0.2)
	_popMarbleBg = popMarble

	local popBand = Instance.new("Frame")
	popBand.AnchorPoint = Vector2.new(0.5, 0.5)
	popBand.Position = UDim2.fromScale(0.5, 0.5)
	popBand.Size = UDim2.fromOffset(30, 10)
	popBand.Rotation = -25
	popBand.BackgroundColor3 = Color3.new(1, 1, 1)
	popBand.BackgroundTransparency = 0.15
	popBand.BorderSizePixel = 0
	popBand.ZIndex = 32
	popBand.Parent = popMarble
	makeCorner(popBand, 5)
	_popMarbleBand = popBand

	local popTitle = Instance.new("TextLabel")
	popTitle.Position = UDim2.fromOffset(58, 10)
	popTitle.Size = UDim2.fromOffset(180, 22)
	popTitle.BackgroundTransparency = 1
	popTitle.Font = Enum.Font.GothamBlack
	popTitle.TextSize = 15
	popTitle.TextXAlignment = Enum.TextXAlignment.Left
	popTitle.TextColor3 = GOLD
	popTitle.Text = "คริมสันไดรฟ์"
	popTitle.ZIndex = 31
	popTitle.Parent = pop
	_popSkillName = popTitle

	local popMeta = Instance.new("TextLabel")
	popMeta.Position = UDim2.fromOffset(58, 32)
	popMeta.Size = UDim2.fromOffset(206, 16)
	popMeta.BackgroundTransparency = 1
	popMeta.Font = Enum.Font.GothamBold
	popMeta.TextSize = 10
	popMeta.TextXAlignment = Enum.TextXAlignment.Left
	popMeta.TextColor3 = Color3.fromRGB(218, 208, 190)
	popMeta.Text = "เนตรแมวทับทิม • Lv.1"
	popMeta.ZIndex = 31
	popMeta.Parent = pop
	_popMetaLbl = popMeta

	local popClose = Instance.new("TextButton")
	popClose.AnchorPoint = Vector2.new(1, 0)
	popClose.Position = UDim2.new(1, -8, 0, 8)
	popClose.Size = UDim2.fromOffset(24, 24)
	popClose.BackgroundColor3 = Color3.fromRGB(64, 48, 42)
	popClose.Font = Enum.Font.GothamBlack
	popClose.TextSize = 12
	popClose.TextColor3 = CREAM
	popClose.Text = "X"
	popClose.ZIndex = 32
	popClose.Parent = pop
	UIKit.StyleToyButton(popClose, T.HeaderRed, T.HeaderRedLip, 4, 2)
	popClose.Activated:Connect(function()
		pop.Visible = false
		_openPopoverKey = nil
	end)

	local popDesc = Instance.new("TextLabel")
	popDesc.Position = UDim2.fromOffset(12, 56)
	popDesc.Size = UDim2.new(1, -24, 1, -64)
	popDesc.BackgroundTransparency = 1
	popDesc.Font = Enum.Font.GothamMedium
	popDesc.TextSize = 12
	popDesc.LineHeight = 1.18
	popDesc.TextXAlignment = Enum.TextXAlignment.Left
	popDesc.TextYAlignment = Enum.TextYAlignment.Top
	popDesc.TextWrapped = true
	popDesc.TextColor3 = CREAM
	popDesc.Text = ""
	popDesc.ZIndex = 31
	popDesc.Parent = pop
	_popDescLbl = popDesc

	-- =========================================================================
	-- 3. CENTER-LEFT CURVED POWER ARC `(` HUGGING THE LEFT SIDE OF THE MARBLE!
	-- =========================================================================
	local arcHolder = Instance.new("Frame")
	arcHolder.Name = "CurvedPowerArc"
	arcHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	arcHolder.Position = UDim2.new(0.5, 0, 0.56, 0)
	arcHolder.Size = UDim2.fromOffset(220, 220)
	arcHolder.BackgroundTransparency = 1
	arcHolder.Visible = false
	arcHolder.ZIndex = 15
	arcHolder.Parent = root
	_arcHolder = arcHolder

	table.clear(_arcTrackSegs)
	table.clear(_arcFillSegs)
	for i = 1, ARC_SEGMENTS do
		local frac = (i - 1) / (ARC_SEGMENTS - 1) -- 0 = bottom (136°), 1 = top (224°)
		local deg = ARC_START_DEG + frac * (ARC_END_DEG - ARC_START_DEG)
		local rad = math.rad(deg)
		-- Screen coords: +X right, +Y down. cos(180)=-1 (left), sin(136)=+0.69 (bottom), sin(224)=-0.69 (top)!
		local ox = math.cos(rad) * ARC_RADIUS
		local oy = math.sin(rad) * ARC_RADIUS
		-- Tangent angle perpendicular to radius
		local rotDeg = deg - 180

		local trackSeg = Instance.new("Frame")
		trackSeg.Name = "ArcTrack_" .. i
		trackSeg.AnchorPoint = Vector2.new(0.5, 0.5)
		trackSeg.Position = UDim2.new(0.5, math.round(ox), 0.5, math.round(oy))
		trackSeg.Size = UDim2.fromOffset(18, 12)
		trackSeg.Rotation = rotDeg
		trackSeg.BackgroundColor3 = Color3.fromRGB(232, 238, 248)
		trackSeg.BackgroundTransparency = 0.12
		trackSeg.BorderSizePixel = 0
		trackSeg.ZIndex = 15
		trackSeg.Parent = arcHolder
		makeCorner(trackSeg, 6)
		makeStroke(trackSeg, Color3.fromRGB(40, 48, 64), 1.5, 0.35)
		_arcTrackSegs[i] = trackSeg

		local fillSeg = Instance.new("Frame")
		fillSeg.Name = "ArcFill_" .. i
		fillSeg.AnchorPoint = Vector2.new(0.5, 0.5)
		fillSeg.Position = UDim2.new(0.5, math.round(ox), 0.5, math.round(oy))
		fillSeg.Size = UDim2.fromOffset(12, 10)
		fillSeg.Rotation = rotDeg
		fillSeg.BackgroundColor3 = Color3.fromRGB(56, 214, 245)
		fillSeg.BorderSizePixel = 0
		fillSeg.ZIndex = 17
		fillSeg.Parent = arcHolder
		makeCorner(fillSeg, 5)
		_arcFillSegs[i] = fillSeg
	end

	local bolt = Instance.new("TextLabel")
	bolt.Name = "ArcBolt"
	bolt.AnchorPoint = Vector2.new(0.5, 0.5)
	local bRad = math.rad(ARC_START_DEG - 10)
	bolt.Position = UDim2.new(0.5, math.round(math.cos(bRad) * ARC_RADIUS), 0.5, math.round(math.sin(bRad) * ARC_RADIUS))
	bolt.Size = UDim2.fromOffset(22, 22)
	bolt.BackgroundTransparency = 1
	bolt.Font = Enum.Font.GothamBlack
	bolt.TextSize = 16
	bolt.TextColor3 = GOLD
	bolt.TextStrokeColor3 = Color3.new(0, 0, 0)
	bolt.TextStrokeTransparency = 0.2
	bolt.Text = "⚡"
	bolt.ZIndex = 19
	bolt.Parent = arcHolder
	_arcBoltLbl = bolt

	-- =========================================================================
	-- 4. PANGYA 2-STEP HORIZONTAL ACCURACY BAR + RELEASE GRADE POPUP
	-- =========================================================================
	local pCfg = ArenaConfig.PangyaBar
	local sweetSpot = (pCfg and pCfg.SweetSpot) or 0.50
	local pHalf = (pCfg and pCfg.PerfectThreshold) or 0.085
	local gHalf = (pCfg and pCfg.GoodThreshold) or 0.22

	local pHolder = Instance.new("Frame")
	pHolder.Name = "PangyaBarHolder"
	pHolder.AnchorPoint = Vector2.new(0.5, 1)
	pHolder.Position = UDim2.new(0.5, 0, 1, -62)
	pHolder.Size = UDim2.fromOffset(PANGYA_BAR_W, PANGYA_BAR_H)
	pHolder.BackgroundColor3 = DARK_CARD
	pHolder.BackgroundTransparency = 0.03
	pHolder.Visible = false
	pHolder.ZIndex = 20
	pHolder.Parent = root
	UIKit.StyleToyPanel(pHolder, DARK_CARD, 5, 2.4, T.SurfaceLip)
	_pangyaBarStroke = pHolder:FindFirstChildOfClass("UIStroke")
	_pangyaHolder = pHolder

	local pTitle = Instance.new("TextLabel")
	pTitle.Name = "PangyaTitle"
	pTitle.Position = UDim2.fromOffset(15, 5)
	pTitle.Size = UDim2.fromOffset(230, 18)
	pTitle.BackgroundTransparency = 1
	pTitle.Font = Enum.Font.GothamBlack
	pTitle.TextSize = 12
	pTitle.TextXAlignment = Enum.TextXAlignment.Left
	pTitle.TextColor3 = GOLD
	pTitle.Text = "ความแม่น • กด [Space] หยุดเข็ม"
	pTitle.ZIndex = 22
	pTitle.Parent = pHolder
	_pangyaTitleLbl = pTitle

	local pPower = Instance.new("TextLabel")
	pPower.Name = "PangyaPowerLabel"
	pPower.AnchorPoint = Vector2.new(1, 0)
	pPower.Position = UDim2.new(1, -15, 0, 5)
	pPower.Size = UDim2.fromOffset(115, 18)
	pPower.BackgroundTransparency = 1
	pPower.Font = Enum.Font.GothamBlack
	pPower.TextSize = 12
	pPower.TextXAlignment = Enum.TextXAlignment.Right
	pPower.TextColor3 = Color3.fromRGB(220, 236, 255)
	pPower.Text = "แรง 50%"
	pPower.ZIndex = 22
	pPower.Parent = pHolder
	_pangyaPowerLbl = pPower

	-- Track background (SLIP coral red outer zones)
	local pTrack = Instance.new("Frame")
	pTrack.Name = "PangyaTrack"
	pTrack.AnchorPoint = Vector2.new(0.5, 0)
	pTrack.Position = UDim2.new(0.5, 0, 0, 29)
	pTrack.Size = UDim2.fromOffset(PANGYA_TRACK_W, PANGYA_TRACK_H)
	pTrack.BackgroundColor3 = FOCUS_SLIP_COLOR
	pTrack.BorderSizePixel = 0
	pTrack.ClipsDescendants = false
	pTrack.ZIndex = 21
	pTrack.Parent = pHolder
	makeCorner(pTrack, 4)
	makeStroke(pTrack, Color3.fromRGB(10, 13, 18), 2, 0)

	-- GOOD zone (cyan sky) centered at SweetSpot
	local goodZone = Instance.new("Frame")
	goodZone.Name = "GoodZone"
	goodZone.AnchorPoint = Vector2.new(0.5, 0.5)
	goodZone.Position = UDim2.fromScale(sweetSpot, 0.5)
	goodZone.Size = UDim2.new(math.clamp(gHalf * 2, 0.1, 0.9), 0, 1, 0)
	goodZone.BackgroundColor3 = FOCUS_GOOD_COLOR
	goodZone.BorderSizePixel = 0
	goodZone.ZIndex = 22
	goodZone.Parent = pTrack
	_pangyaZoneGood = goodZone

	-- PERFECT zone (bright emerald) centered at SweetSpot
	local perfZone = Instance.new("Frame")
	perfZone.Name = "PerfectZone"
	perfZone.AnchorPoint = Vector2.new(0.5, 0.5)
	perfZone.Position = UDim2.fromScale(sweetSpot, 0.5)
	perfZone.Size = UDim2.new(math.clamp(pHalf * 2, 0.04, 0.5), 0, 1, 0)
	perfZone.BackgroundColor3 = FOCUS_PERFECT_COLOR
	perfZone.BorderSizePixel = 0
	perfZone.ZIndex = 23
	perfZone.Parent = pTrack
	_pangyaZonePerfect = perfZone

	-- Crisp center golden tick line
	local centerTick = Instance.new("Frame")
	centerTick.Name = "CenterTick"
	centerTick.AnchorPoint = Vector2.new(0.5, 0.5)
	centerTick.Position = UDim2.fromScale(sweetSpot, 0.5)
	centerTick.Size = UDim2.new(0, 3, 1, 6)
	centerTick.BackgroundColor3 = FOCUS_PERFECT_GOLD
	centerTick.BorderSizePixel = 0
	centerTick.ZIndex = 24
	centerTick.Parent = pTrack
	makeStroke(centerTick, Color3.fromRGB(16, 18, 24), 1, 0.2)

	-- Moving vertical needle
	local needle = Instance.new("Frame")
	needle.Name = "AccuracyNeedle"
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Position = UDim2.fromScale(0, 0.5)
	needle.Size = UDim2.fromOffset(7, PANGYA_TRACK_H + 8)
	needle.BackgroundColor3 = Color3.new(1, 1, 1)
	needle.BorderSizePixel = 0
	needle.ZIndex = 26
	needle.Parent = pTrack
	makeCorner(needle, 3)
	_pangyaNeedleStroke = makeStroke(needle, Color3.fromRGB(10, 12, 18), 2, 0)
	_pangyaNeedle = needle

	-- Subtle Left / Right edge indicators below track
	local leftTag = Instance.new("TextLabel")
	leftTag.Position = UDim2.fromOffset(15, 58)
	leftTag.Size = UDim2.fromOffset(60, 14)
	leftTag.BackgroundTransparency = 1
	leftTag.Font = Enum.Font.GothamBold
	leftTag.TextSize = 10
	leftTag.TextXAlignment = Enum.TextXAlignment.Left
	leftTag.TextColor3 = Color3.fromRGB(255, 168, 158)
	leftTag.Text = "← เบี้ยวซ้าย"
	leftTag.ZIndex = 22
	leftTag.Parent = pHolder

	local centerTag = Instance.new("TextLabel")
	centerTag.AnchorPoint = Vector2.new(0.5, 0)
	centerTag.Position = UDim2.new(0.5, 0, 0, 58)
	centerTag.Size = UDim2.fromOffset(90, 14)
	centerTag.BackgroundTransparency = 1
	centerTag.Font = Enum.Font.GothamBlack
	centerTag.TextSize = 10
	centerTag.TextColor3 = FOCUS_PERFECT_COLOR
	centerTag.Text = "PERFECT"
	centerTag.ZIndex = 22
	centerTag.Parent = pHolder

	local rightTag = Instance.new("TextLabel")
	rightTag.AnchorPoint = Vector2.new(1, 0)
	rightTag.Position = UDim2.new(1, -15, 0, 58)
	rightTag.Size = UDim2.fromOffset(60, 14)
	rightTag.BackgroundTransparency = 1
	rightTag.Font = Enum.Font.GothamBold
	rightTag.TextSize = 10
	rightTag.TextXAlignment = Enum.TextXAlignment.Right
	rightTag.TextColor3 = Color3.fromRGB(255, 168, 158)
	rightTag.Text = "เบี้ยวขวา →"
	rightTag.ZIndex = 22
	rightTag.Parent = pHolder

	local gradePopup = Instance.new("TextLabel")
	gradePopup.Name = "FlickGradePopup"
	gradePopup.AnchorPoint = Vector2.new(0.5, 0.5)
	gradePopup.Position = UDim2.new(0.5, 0, 0.44, 0)
	gradePopup.Size = UDim2.fromOffset(190, 40)
	gradePopup.BackgroundTransparency = 1
	gradePopup.Font = Enum.Font.GothamBlack
	gradePopup.TextSize = 24
	gradePopup.TextColor3 = FOCUS_PERFECT_GOLD
	gradePopup.TextStrokeColor3 = Color3.fromRGB(16, 16, 22)
	gradePopup.TextStrokeTransparency = 0.08
	gradePopup.TextTransparency = 1
	gradePopup.Visible = false
	gradePopup.ZIndex = 28
	gradePopup.Text = ""
	gradePopup.Parent = root
	_gradePopupLbl = gradePopup
end

function MatchHUDController.UpdateState(state: any, myKey: string, visible: boolean)
	if not _root then return end
	_root.Visible = visible
	if not visible then
		if _skillPopover then _skillPopover.Visible = false end
		if _pangyaHolder then _pangyaHolder.Visible = false end
		_openPopoverKey = nil
		return
	end

	local board = state.scoreboard or {}
	local byKey: { [string]: any } = {}
	for _, e in board do
		byKey[e.key] = e
	end

	-- 1. Update Top-Center 3-Compartment Bar (Current Shooter | Timer | Next Up)
	local curEntry = byKey[state.turnKey or ""] or board[1]
	local nextEntry = byKey[state.nextTurnKey or ""]
	if not nextEntry and #board >= 2 then
		for _, e in board do
			if e ~= curEntry and not e.eliminated then
				nextEntry = e
				break
			end
		end
	end

	if _curHeartsLbl and _curAvatarImg and _curBotIcon and _curNameLbl then
		local hTxt, hCol = formatHeartsText(curEntry)
		_curHeartsLbl.Text = hTxt
		_curHeartsLbl.TextColor3 = hCol
		applyAvatarToSlot(_curAvatarImg, _curBotIcon, curEntry)
		_curNameLbl.Text = (curEntry and tostring(curEntry.name)) or "-"
	end

	if _timerNumLbl and _timerSubLbl then
		local tSec = math.max(0, math.ceil(tonumber(state.timeLeft) or 0))
		_timerNumLbl.Text = string.format("%02d", tSec)
		_timerNumLbl.TextColor3 = (tSec <= 5 and tSec > 0) and Color3.fromRGB(255, 102, 86) or Color3.new(1, 1, 1)
		if state.phase == "LagPhase" then
			_timerSubLbl.Text = "โยนจัดลำดับ"
		elseif state.phase == "WaitLagStop" or state.phase == "WaitMarblesStop" then
			_timerSubLbl.Text = "รอลูกแก้วหยุด"
		else
			_timerSubLbl.Text = "เวลาที่เหลือ"
		end
	end

	if _nextHeartsLbl and _nextAvatarImg and _nextBotIcon and _nextNameLbl then
		local hTxt, hCol = formatHeartsText(nextEntry)
		_nextHeartsLbl.Text = hTxt
		_nextHeartsLbl.TextColor3 = hCol
		applyAvatarToSlot(_nextAvatarImg, _nextBotIcon, nextEntry)
		_nextNameLbl.Text = (nextEntry and tostring(nextEntry.name)) or "-"
	end

	-- 2. Update Left Player Roster ([Marble Pic] | [Hearts + Name] | [Parry Turns/Ready])
	local parryTurnsMap = state.parryCooldownTurns or state.parryCooldownLeft or {}
	local parryActMap = state.parryActiveLeft or {}

	for i = 1, 6 do
		local row = _rosterRows[i]
		local entry = board[i]
		if not entry then
			row.frame.Visible = false
			row.entryRef = nil
		else
			row.frame.Visible = true
			row.entryRef = entry

			local isTurn = (entry.key == state.turnKey and (state.phase == "PlayerTurn" or state.phase == "WaitMarblesStop"))
			local isMe = (entry.key == myKey)
			row.frame.BackgroundColor3 = isTurn and Color3.fromRGB(54, 42, 26) or (isMe and Color3.fromRGB(36, 32, 28) or DARK_CARD)
			row.frame.BackgroundTransparency = entry.eliminated and 0.55 or (isTurn and 0.08 or 0.22)
			row.stroke.Color = isTurn and GOLD or (isMe and Color3.fromRGB(142, 212, 255) or Color3.fromRGB(160, 148, 128))
			row.stroke.Thickness = isTurn and 2.5 or 1.6
			row.stroke.Transparency = isTurn and 0.0 or 0.45

			-- Marble pic colors
			local colArr = entry.color or { 0.9, 0.3, 0.3 }
			local secArr = entry.secondaryColor or { 1, 0.95, 0.85 }
			local colA = Color3.new(colArr[1], colArr[2], colArr[3])
			local colB = Color3.new(secArr[1], secArr[2], secArr[3])
			row.marbleCore.BackgroundColor3 = colA
			row.marbleBand.BackgroundColor3 = colB
			row.marbleStroke.Color = isTurn and GOLD or colA:Lerp(Color3.new(1, 1, 1), 0.3)

			-- Hearts & Name
			local hTxt, hCol = formatHeartsText(entry)
			row.heartsLbl.Text = hTxt
			row.heartsLbl.TextColor3 = hCol
			row.nameLbl.Text = tostring(entry.name) .. (isMe and " (คุณ)" or "")
			row.nameLbl.TextColor3 = entry.eliminated and Color3.fromRGB(150, 142, 136) or (isTurn and GOLD or CREAM)

			-- Parry Cooldown / Ready Circle (2-turn system!)
			local pTurns = tonumber(entry.parryCooldownTurns) or tonumber(parryTurnsMap[entry.key]) or 0
			local pAct = (entry.parryActive == true) or ((tonumber(parryActMap[entry.key]) or 0) > 0.05)
			if entry.eliminated then
				row.parryCircle.BackgroundColor3 = Color3.fromRGB(40, 36, 36)
				row.parryStroke.Color = Color3.fromRGB(100, 92, 92)
				row.parryTopLbl.Text = "X"
				row.parryBotLbl.Text = ""
			elseif pAct then
				row.parryCircle.BackgroundColor3 = Color3.fromRGB(168, 118, 18)
				row.parryStroke.Color = Color3.fromRGB(255, 232, 98)
				row.parryTopLbl.Text = "!"
				row.parryBotLbl.Text = "ปัด!"
				row.parryBotLbl.TextColor3 = Color3.fromRGB(255, 245, 160)
			elseif pTurns > 0 then
				row.parryCircle.BackgroundColor3 = Color3.fromRGB(44, 40, 38)
				row.parryStroke.Color = AMBER_CD
				row.parryTopLbl.Text = tostring(math.ceil(pTurns))
				row.parryBotLbl.Text = "ตา"
				row.parryBotLbl.TextColor3 = AMBER_CD
			else
				row.parryCircle.BackgroundColor3 = Color3.fromRGB(18, 52, 68)
				row.parryStroke.Color = CYAN_READY
				row.parryTopLbl.Text = "OK"
				row.parryBotLbl.Text = "พร้อม"
				row.parryBotLbl.TextColor3 = CYAN_READY
			end
		end
	end
end

-- Update Curved Power Arc `(` right beside the player's marble every RenderStepped!
function MatchHUDController.UpdateCurvedPower(
	visible: boolean,
	chargePower: number,
	c0: Color3,
	c1: Color3,
	marbleWorldPos: Vector3?,
	camera: Camera?,
	dt: number
)
	if not _arcHolder then return end
	_arcHolder.Visible = visible
	if not visible then return end

	-- Project marble onto screen so the curved `(` arc hugs the left side of the marble!
	if camera and marbleWorldPos then
		local s = getHudScale()
		local vp = camera.ViewportSize / s
		local screenPt, onScreen = camera:WorldToViewportPoint(marbleWorldPos)
		local targetPt: Vector2
		if onScreen and screenPt.Z > 0 then
			targetPt = Vector2.new(
				math.clamp(screenPt.X / s, 295, math.max(300, vp.X - 180)),
				math.clamp(screenPt.Y / s, 175, math.max(180, vp.Y - 130))
			)
		else
			targetPt = Vector2.new(vp.X * 0.5, vp.Y * 0.58)
		end
		_arcCurrentCenter = _arcCurrentCenter:Lerp(targetPt, math.clamp(dt * 14, 0, 1))
		_arcHolder.Position = UDim2.fromOffset(math.round(_arcCurrentCenter.X), math.round(_arcCurrentCenter.Y))
	end

	-- Fill segments smoothly from bottom (1) to top (ARC_SEGMENTS) using the exact original power gradient colors!
	local clamped = math.clamp(chargePower, 0.08, 1.0)
	local exactFilled = clamped * ARC_SEGMENTS
	for i = 1, ARC_SEGMENTS do
		local seg = _arcFillSegs[i]
		local tColor = (i - 1) / math.max(1, ARC_SEGMENTS - 1)
		seg.BackgroundColor3 = c1:Lerp(c0, tColor)
		if i <= math.floor(exactFilled) then
			seg.Visible = true
			seg.BackgroundTransparency = 0.02
		elseif i == math.floor(exactFilled) + 1 then
			local rem = exactFilled - math.floor(exactFilled)
			seg.Visible = rem > 0.08
			seg.BackgroundTransparency = math.clamp(1 - rem, 0.05, 0.9)
		else
			seg.Visible = false
		end
	end
end

local function projectMarbleScreenPos(worldPos: Vector3?, camera: Camera?): Vector2
	if camera then
		local s = getHudScale()
		local vp = camera.ViewportSize / s
		if worldPos then
			local pt, onScreen = camera:WorldToViewportPoint(worldPos)
			if onScreen and pt.Z > 0 then
				return Vector2.new(
					math.clamp(pt.X / s, 120, math.max(125, vp.X - 120)),
					math.clamp(pt.Y / s, 120, math.max(125, vp.Y - 110))
				)
			end
		end
		return Vector2.new(vp.X * 0.5, vp.Y * 0.56)
	end
	return Vector2.new(640, 360)
end

-- Update Pangya-style horizontal accuracy bar during Step 2
function MatchHUDController.UpdatePangyaBar(
	visible: boolean,
	needlePos: number,
	lockedPower: number,
	grade: string
)
	if not _pangyaHolder or not _pangyaNeedle or not _pangyaPowerLbl or not _pangyaNeedleStroke then
		return
	end
	_pangyaHolder.Visible = visible
	if not visible then return end

	local clampedPos = math.clamp(needlePos, 0, 1)
	_pangyaNeedle.Position = UDim2.fromScale(clampedPos, 0.5)
	_pangyaPowerLbl.Text = string.format("แรง %d%%", math.round(math.clamp(lockedPower, 0, 1) * 100))

	if grade == "Perfect" then
		_pangyaNeedle.BackgroundColor3 = FOCUS_PERFECT_GOLD
		_pangyaNeedleStroke.Color = Color3.fromRGB(20, 64, 34)
		if _pangyaBarStroke then _pangyaBarStroke.Color = FOCUS_PERFECT_COLOR end
	elseif grade == "Good" then
		_pangyaNeedle.BackgroundColor3 = Color3.fromRGB(232, 250, 255)
		_pangyaNeedleStroke.Color = Color3.fromRGB(16, 48, 72)
		if _pangyaBarStroke then _pangyaBarStroke.Color = FOCUS_GOOD_COLOR end
	else
		_pangyaNeedle.BackgroundColor3 = Color3.new(1, 1, 1)
		_pangyaNeedleStroke.Color = Color3.fromRGB(10, 12, 18)
		if _pangyaBarStroke then _pangyaBarStroke.Color = GOLD end
	end
end

-- Show floating flick accuracy grade popup (PERFECT! / GOOD / SLIP!)
function MatchHUDController.ShowFlickGrade(grade: string, marbleWorldPos: Vector3?, camera: Camera?)
	if not _gradePopupLbl then return end
	_gradePopupToken += 1
	local myToken = _gradePopupToken

	local screenPt = projectMarbleScreenPos(marbleWorldPos, camera)
	local startY = math.max(96, screenPt.Y - 46)
	local lbl = _gradePopupLbl
	lbl.Position = UDim2.fromOffset(math.round(screenPt.X), math.round(startY))
	lbl.Visible = true
	lbl.TextTransparency = 0
	lbl.TextStrokeTransparency = 0.1

	if grade == "Perfect" then
		lbl.Text = "PERFECT!"
		lbl.TextColor3 = FOCUS_PERFECT_GOLD
		lbl.TextSize = 28
	elseif grade == "Good" then
		lbl.Text = "GOOD"
		lbl.TextColor3 = FOCUS_GOOD_COLOR
		lbl.TextSize = 22
	else
		lbl.Text = "SLIP!"
		lbl.TextColor3 = FOCUS_SLIP_COLOR
		lbl.TextSize = 24
	end

	local tween = TweenService:Create(
		lbl,
		TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Position = UDim2.fromOffset(math.round(screenPt.X), math.round(startY - 38)),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}
	)
	tween:Play()
	task.delay(0.88, function()
		if _gradePopupToken == myToken and _gradePopupLbl then
			_gradePopupLbl.Visible = false
		end
	end)
end

return MatchHUDController
