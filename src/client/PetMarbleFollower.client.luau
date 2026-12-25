--!strict
-- PetMarbleFollower: Renders up to 3 floating Pet Marbles beside every player's avatar in the Lobby
-- Showcases each marble's real 3D Glass visual + animated SkillModels VFX rig + glowing Trail + sparkles!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local GachaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GachaConfig"))
local SkillModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkillModels"))

local localPlayer = Players.LocalPlayer

local MAX_PETS = 3
local PET_SCALE = 1.12

-- Formation offsets in HumanoidRootPart local space (+X right, +Y up, +Z behind)
local FORMATIONS: { [number]: { Vector3 } } = {
	[1] = {
		Vector3.new(4.0, 1.85, 0.55),
	},
	[2] = {
		Vector3.new(-4.15, 1.85, 0.55),
		Vector3.new(4.15, 1.85, 0.55),
	},
	[3] = {
		Vector3.new(-4.35, 1.80, 0.55),
		Vector3.new(4.35, 1.80, 0.55),
		Vector3.new(0.0, 4.15, 1.95),
	},
}

type PetEntry = {
	styleIdx: number,
	model: Model,
	anchorPart: BasePart,
	marbleParts: { { part: BasePart, localCF: CFrame } },
	skillRig: any,
	curPos: Vector3,
	curLook: Vector3,
	phase: number,
}

type PlayerPetState = {
	player: Player,
	attrSig: string,
	pets: { PetEntry },
	conns: { RBXScriptConnection },
}

local petFolder = Workspace:FindFirstChild("ClientPetMarbles") :: Folder?
if not petFolder then
	local f = Instance.new("Folder")
	f.Name = "ClientPetMarbles"
	f.Parent = Workspace
	petFolder = f
end

local _states: { [Player]: PlayerPetState } = {}

local function parsePetAttribute(plr: Player): ({ number }, string)
	local raw = plr:GetAttribute("PetMarbles")
	if type(raw) == "string" then
		local out: { number } = {}
		local seen: { [number]: boolean } = {}
		if raw ~= "" then
			for _, tok in ipairs(string.split(raw, ",")) do
				if #out >= MAX_PETS then break end
				local idx = tonumber(tok)
				if idx then
					idx = math.floor(idx)
					if idx >= 1 and idx <= #ArenaConfig.MarbleStyles and not seen[idx] then
						seen[idx] = true
						table.insert(out, idx)
					end
				end
			end
		end
		return out, raw
	end
	-- Fallback before PetMarbles attribute replicates: show EquippedStyle
	local eq = plr:GetAttribute("EquippedStyle")
	if type(eq) == "number" then
		local idx = math.clamp(math.floor(eq), 1, #ArenaConfig.MarbleStyles)
		return { idx }, "eq:" .. tostring(idx)
	end
	return { 1 }, "default:1"
end

local function buildPetMarbleParts(parent: Instance, style: any): (BasePart, { { part: BasePart, localCF: CFrame } })
	local parts: { { part: BasePart, localCF: CFrame } } = {}
	local scale = PET_SCALE

	local function addP(name: string, shape: Enum.PartType, sz: Vector3, lcf: CFrame, mat: Enum.Material, col: Color3, trans: number, refl: number?): Part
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

	local shell = addP("GlassShell", Enum.PartType.Ball, Vector3.new(1, 1, 1), CFrame.new(), Enum.Material.Glass, style.shellColor or Color3.new(1, 1, 1), 0.50, 0.35)
	if style.kind == "CatsEye" then
		for i = 0, 2 do
			local ang = math.rad(i * 60)
			local col = (i % 2 == 0) and style.primary or style.secondary
			local vane = addP("Vane_" .. i, Enum.PartType.Block, Vector3.new(0.84, 0.20, 0.56), CFrame.Angles(math.rad(20), ang, math.rad(12)), Enum.Material.SmoothPlastic, col, 0)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = vane
		end
		addP("Core", Enum.PartType.Ball, Vector3.new(0.32, 0.32, 0.32), CFrame.new(), Enum.Material.Neon, style.accent or style.primary, 0.12)
	elseif style.kind == "Clambroth" then
		addP("Base", Enum.PartType.Ball, Vector3.new(0.84, 0.84, 0.84), CFrame.new(), Enum.Material.SmoothPlastic, style.primary, 0)
		addP("BandA", Enum.PartType.Cylinder, Vector3.new(0.11, 0.87, 0.87), CFrame.new(), Enum.Material.SmoothPlastic, style.secondary, 0)
		addP("BandB", Enum.PartType.Cylinder, Vector3.new(0.11, 0.87, 0.87), CFrame.Angles(0, 0, math.rad(90)), Enum.Material.SmoothPlastic, style.accent or style.secondary, 0)
		addP("BandC", Enum.PartType.Cylinder, Vector3.new(0.11, 0.87, 0.87), CFrame.Angles(0, math.rad(90), 0), Enum.Material.SmoothPlastic, style.secondary, 0)
	elseif style.kind == "Lutz" then
		addP("Base", Enum.PartType.Ball, Vector3.new(0.84, 0.84, 0.84), CFrame.new(), Enum.Material.SmoothPlastic, style.primary, 0)
		addP("GoldA", Enum.PartType.Cylinder, Vector3.new(0.12, 0.87, 0.87), CFrame.new(), Enum.Material.Metal, style.secondary, 0, 0.25)
		addP("GoldB", Enum.PartType.Cylinder, Vector3.new(0.12, 0.87, 0.87), CFrame.Angles(0, math.rad(90), 0), Enum.Material.Metal, style.secondary, 0, 0.25)
		addP("Core", Enum.PartType.Ball, Vector3.new(0.88, 0.88, 0.88), CFrame.new(), Enum.Material.Neon, style.accent or style.primary, 0.68)
	else
		addP("Base", Enum.PartType.Ball, Vector3.new(0.82, 0.82, 0.82), CFrame.new(), Enum.Material.SmoothPlastic, style.primary, 0)
		addP("Core", Enum.PartType.Ball, Vector3.new(0.45, 0.45, 0.45), CFrame.new(), Enum.Material.Neon, style.accent or style.secondary or style.primary, 0.20)
	end

	return shell, parts
end

local function addPetAuraVFX(anchor: BasePart, primaryCol: Color3, accentCol: Color3, rarity: string)
	-- Soft signature glow light
	local light = Instance.new("PointLight")
	light.Color = accentCol
	light.Brightness = (rarity == "Legendary") and 1.8 or ((rarity == "Epic") and 1.4 or 1.0)
	light.Range = (rarity == "Legendary") and 10 or 7
	light.Shadows = false
	light.Parent = anchor

	-- Ribbon Trail streaming behind the Pet Marble when the player runs!
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.34, 0)
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.34, 0)
	a1.Parent = anchor

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, accentCol:Lerp(Color3.new(1, 1, 1), 0.35)),
		ColorSequenceKeypoint.new(0.55, primaryCol),
		ColorSequenceKeypoint.new(1, primaryCol),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.6, 0.68),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	trail.Lifetime = 0.42
	trail.MinLength = 0.08
	trail.LightEmission = 0.85
	trail.FaceCamera = true
	trail.Parent = anchor

	-- Sparkling aura motes rising softly around the Pet Marble (denser for Epic/Legendary!)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(accentCol:Lerp(Color3.new(1, 1, 1), 0.3), primaryCol)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.5, 0.22),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	emitter.Lifetime = NumberRange.new(0.45, 0.85)
	emitter.Speed = NumberRange.new(0.6, 1.8)
	emitter.SpreadAngle = Vector2.new(180, 180)
	local baseRate = (rarity == "Legendary") and 16 or ((rarity == "Epic") and 11 or 7)
	emitter:SetAttribute("BaseRate", baseRate)
	emitter.Rate = (localPlayer:GetAttribute("LowSpecGraphics") == true) and math.max(2, math.floor(baseRate * 0.35)) or baseRate
	emitter.LightEmission = 0.9
	emitter.Drag = 2.0
	emitter.Parent = anchor
end

local function clearPlayerPets(st: PlayerPetState)
	for _, pe in ipairs(st.pets) do
		if pe.model and pe.model.Parent then
			pe.model:Destroy()
		end
	end
	table.clear(st.pets)
end

local function rebuildPlayerPets(st: PlayerPetState)
	clearPlayerPets(st)
	local ids, sig = parsePetAttribute(st.player)
	st.attrSig = sig
	if #ids == 0 then return end

	local char = st.player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local basePos = hrp and hrp.Position or Vector3.new(0, 324, 497)
	local baseLook = hrp and hrp.CFrame.LookVector or Vector3.new(0, 0, -1)

	local form = FORMATIONS[#ids] or FORMATIONS[3]
	local skillsByStyle = ArenaConfig.MarbleSkills or {}

	for slotIdx, styleIdx in ipairs(ids) do
		local style = ArenaConfig.MarbleStyles[styleIdx] or ArenaConfig.MarbleStyles[1]
		local sk = skillsByStyle[style.name] or skillsByStyle.CatsEye_Ruby
		local meta = GachaConfig.GetMarbleMeta(styleIdx)

		local petModel = Instance.new("Model")
		petModel.Name = string.format("Pet_%d_%d_%d", st.player.UserId, slotIdx, styleIdx)
		petModel.Parent = petFolder

		local shell, marbleParts = buildPetMarbleParts(petModel, style)
		local primaryCol = style.primary or Color3.new(1, 1, 1)
		local accentCol = (sk and sk.color) or style.accent or primaryCol
		addPetAuraVFX(shell, primaryCol, accentCol, meta and meta.rarity or "Common")

		local skillRig = nil
		if sk and sk.id then
			local ok, rig = pcall(function()
				return SkillModels.Create(sk.id, petModel, 0.94, false)
			end)
			if ok and rig then
				skillRig = rig
			end
		end

		local off = form[slotIdx] or Vector3.new(2.7, 1.5, 1.4)
		local initPos = hrp and (hrp.CFrame * CFrame.new(off)).Position or (basePos + off)

		table.insert(st.pets, {
			styleIdx = styleIdx,
			model = petModel,
			anchorPart = shell,
			marbleParts = marbleParts,
			skillRig = skillRig,
			curPos = initPos,
			curLook = baseLook,
			phase = (slotIdx - 1) * 2.1 + (st.player.UserId % 7) * 0.4,
		})
	end
end

local function trackPlayer(plr: Player)
	if _states[plr] then return end
	local st: PlayerPetState = {
		player = plr,
		attrSig = "",
		pets = {},
		conns = {},
	}
	_states[plr] = st

	table.insert(st.conns, plr:GetAttributeChangedSignal("PetMarbles"):Connect(function()
		rebuildPlayerPets(st)
	end))
	table.insert(st.conns, plr:GetAttributeChangedSignal("EquippedStyle"):Connect(function()
		if plr:GetAttribute("PetMarbles") == nil then
			rebuildPlayerPets(st)
		end
	end))
	table.insert(st.conns, plr.CharacterAdded:Connect(function()
		task.defer(function()
			if _states[plr] then
				rebuildPlayerPets(st)
			end
		end)
	end))

	rebuildPlayerPets(st)
end

local function untrackPlayer(plr: Player)
	local st = _states[plr]
	if not st then return end
	for _, c in ipairs(st.conns) do
		c:Disconnect()
	end
	clearPlayerPets(st)
	_states[plr] = nil
end

for _, plr in ipairs(Players:GetPlayers()) do
	trackPlayer(plr)
end
Players.PlayerAdded:Connect(trackPlayer)
Players.PlayerRemoving:Connect(untrackPlayer)

-- Smooth Spring-Damped Pet Following + Live 3D Skill VFX Animation
RunService.RenderStepped:Connect(function(dt: number)
	local t = os.clock()
	local alpha = 1 - math.exp(-math.min(dt, 0.1) * 8.0)
	local lookAlpha = 1 - math.exp(-math.min(dt, 0.1) * 7.0)
	local localInPractice = (localPlayer:GetAttribute("PracticeTableActive") == true)

	for plr, st in pairs(_states) do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hidePets = (hrp == nil) or (plr == localPlayer and localInPractice)

		if hidePets then
			for _, pe in ipairs(st.pets) do
				local farCF = CFrame.new(0, -500, 0)
				for _, mp in ipairs(pe.marbleParts) do
					mp.part.CFrame = farCF
				end
				if pe.skillRig then
					SkillModels.SetPivot(pe.skillRig, farCF, t, 0)
				end
			end
			continue
		end

		local hrpCF = (hrp :: BasePart).CFrame
		local targetLook = hrpCF.LookVector
		local count = #st.pets
		local form = FORMATIONS[count] or FORMATIONS[3]

		for slotIdx, pe in ipairs(st.pets) do
			local off = form[slotIdx] or Vector3.new(2.7, 1.4, 1.4)
			local bobY = math.sin(t * 2.7 + pe.phase) * 0.34
			local swayX = math.cos(t * 1.6 + pe.phase) * 0.16
			local goalPos = (hrpCF * CFrame.new(off.X + swayX, off.Y + bobY, off.Z)).Position

			-- Snap cleanly if player just teleported (e.g. Spawn -> Lobby)
			if (goalPos - pe.curPos).Magnitude > 28 then
				pe.curPos = goalPos
				pe.curLook = targetLook
			else
				pe.curPos = pe.curPos:Lerp(goalPos, alpha)
				pe.curLook = pe.curLook:Lerp(targetLook, lookAlpha)
				if pe.curLook.Magnitude < 0.01 then
					pe.curLook = targetLook
				else
					pe.curLook = pe.curLook.Unit
				end
			end

			local baseCF = CFrame.lookAt(pe.curPos, pe.curPos + pe.curLook)
			local spinCF = baseCF * CFrame.Angles(math.sin(t * 1.4 + pe.phase) * 0.25, t * 1.55 + pe.phase, 0)
			for _, mp in ipairs(pe.marbleParts) do
				mp.part.CFrame = spinCF * mp.localCF
			end
			if pe.skillRig then
				SkillModels.SetPivot(pe.skillRig, baseCF, t + pe.phase, 1.0)
			end
		end
	end
end)

localPlayer:GetAttributeChangedSignal("LowSpecGraphics"):Connect(function()
	local isLow = (localPlayer:GetAttribute("LowSpecGraphics") == true)
	if petFolder then
		for _, d in ipairs(petFolder:GetDescendants()) do
			if d:IsA("ParticleEmitter") then
				local base = d:GetAttribute("BaseRate")
				if type(base) == "number" then
					d.Rate = isLow and math.max(2, math.floor(base * 0.35)) or base
				end
			elseif d:IsA("PointLight") then
				d.Enabled = not isLow
			end
		end
	end
end)
