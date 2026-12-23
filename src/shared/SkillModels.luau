--!strict
-- Classic Roblox Stud 3D Skill Models (derived 1:1 from Sculta assets/skills/StudSkill_*.sculta)
-- Local frame matches CFrame.lookAt: -Z = forward, +Y = up, +X = right.

local SkillModels = {}

export type PartEntry = {
	part: BasePart,
	localCF: CFrame,
	group: string,
	baseColor: Color3,
	baseTrans: number,
}

export type SkillRig = {
	skillId: string,
	model: Model,
	entries: { PartEntry },
}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	isCylinder: boolean,
	studded: boolean,
	transparency: number?
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = isCylinder and Enum.PartType.Cylinder or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	if studded and material == Enum.Material.Plastic then
		p.TopSurface = Enum.SurfaceType.Studs
		p.FrontSurface = Enum.SurfaceType.Studs
		p.BackSurface = Enum.SurfaceType.Studs
		p.LeftSurface = Enum.SurfaceType.Studs
		p.RightSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Inlet
	else
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function addEntry(
	entries: { PartEntry },
	part: BasePart,
	localCF: CFrame,
	group: string
)
	table.insert(entries, {
		part = part,
		localCF = localCF,
		group = group,
		baseColor = part.Color,
		baseTrans = part.Transparency,
	})
end

-- Helper: vertical (+Y) classic stud cylinder centered at (x, yTop + sh/2 - 0.006, z)
local function addStudY(
	model: Model,
	entries: { PartEntry },
	name: string,
	x: number,
	yTop: number,
	z: number,
	sr: number,
	sh: number,
	scale: number,
	color: Color3,
	material: Enum.Material,
	group: string,
	parentFrame: CFrame?
)
	local part = makePart(
		model,
		name,
		Vector3.new(sh * scale, sr * 2 * scale, sr * 2 * scale),
		color,
		material,
		true,
		false
	)
	local localCF = CFrame.new(x * scale, (yTop + sh * 0.5 - 0.006) * scale, z * scale)
		* CFrame.Angles(0, 0, math.rad(90))
	if parentFrame then
		localCF = parentFrame * localCF
	end
	addEntry(entries, part, localCF, group)
end

-- Helper: horizontal (+X) classic stud cylinder
local function addStudX(
	model: Model,
	entries: { PartEntry },
	name: string,
	xFront: number,
	y: number,
	z: number,
	sr: number,
	sh: number,
	scale: number,
	color: Color3,
	material: Enum.Material,
	group: string,
	parentFrame: CFrame?
)
	local part = makePart(
		model,
		name,
		Vector3.new(sh * scale, sr * 2 * scale, sr * 2 * scale),
		color,
		material,
		true,
		false
	)
	local localCF = CFrame.new((xFront + sh * 0.5 - 0.006) * scale, y * scale, z * scale)
	if parentFrame then
		localCF = parentFrame * localCF
	end
	addEntry(entries, part, localCF, group)
end

-- Helper: segmented hollow polygon ring in XZ plane (around Y axis), transformed by ringFrame
local function addPolygonRingXZ(
	model: Model,
	entries: { PartEntry },
	prefix: string,
	ro: number,
	ri: number,
	height: number,
	segs: number,
	scale: number,
	color: Color3,
	material: Enum.Material,
	studded: boolean,
	group: string,
	ringFrame: CFrame?
)
	local rMid = (ro + ri) * 0.5
	local radial = (ro - ri)
	local chord = 2 * ro * math.tan(math.pi / segs) * 0.96
	local frame = ringFrame or CFrame.new()
	for i = 1, segs do
		local ang = ((i - 0.5) / segs) * math.pi * 2
		local segCF = frame
			* CFrame.Angles(0, ang, 0)
			* CFrame.new(rMid * scale, 0, 0)
		local p = makePart(
			model,
			prefix .. "_Seg" .. i,
			Vector3.new(radial * scale, height * scale, chord * scale),
			color,
			material,
			false,
			studded
		)
		addEntry(entries, p, segCF, group)
	end
end

-- 1. CatsEye_Ruby -> CrimsonDrive (StudSkill_CrimsonThruster)
local function buildCrimsonDrive(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local crimson = Color3.fromRGB(240, 42, 56)
	local white = Color3.fromRGB(250, 240, 235)
	local flame = Color3.fromRGB(255, 118, 38)
	local sr, sh = 0.055, 0.044

	for sideIdx, sign in { -1, 1 } do
		local tag = (sideIdx == 1) and "L" or "R"
		-- Sculta (x, y_fwd, z_up) -> Roblox (x, z_up, -y_fwd)
		local tiers = {
			{ sz = Vector3.new(0.24, 0.28, 0.56), pos = Vector3.new(sign * 0.72, 0.00, 0.10), yTop = 0.14, studsZ = { 0.24, -0.04 } },
			{ sz = Vector3.new(0.26, 0.22, 0.52), pos = Vector3.new(sign * 0.94, 0.06, 0.28), yTop = 0.17, studsZ = { 0.41, 0.15 } },
			{ sz = Vector3.new(0.24, 0.18, 0.44), pos = Vector3.new(sign * 1.14, 0.12, 0.46), yTop = 0.21, studsZ = { 0.57, 0.35 } },
		}
		for tIdx, t in tiers do
			local p = makePart(model, "Wing_" .. tag .. tIdx, t.sz * s, crimson, Enum.Material.Plastic, false, true)
			addEntry(entries, p, CFrame.new(t.pos * s), "wings")
			if detail then
				for k, szPos in t.studsZ do
					addStudY(model, entries, string.format("WingStud_%s%d_%d", tag, tIdx, k), t.pos.X, t.yTop, szPos, sr, sh, s, crimson, Enum.Material.Plastic, "wings")
				end
			end
		end

		-- Exhaust flame nozzles behind wing base (+Z)
		local f1 = makePart(model, "FlameCore_" .. tag, Vector3.new(0.22 * s, 0.156 * s, 0.156 * s), flame, Enum.Material.Neon, true, false)
		addEntry(entries, f1, CFrame.new(sign * 0.72 * s, 0, 0.498 * s) * CFrame.Angles(0, math.rad(90), 0), "flames")
		local f2 = makePart(model, "FlameTip_" .. tag, Vector3.new(0.14 * s, 0.10 * s, 0.10 * s), Color3.fromRGB(255, 220, 90), Enum.Material.Neon, true, false)
		addEntry(entries, f2, CFrame.new(sign * 0.72 * s, 0, 0.66 * s) * CFrame.Angles(0, math.rad(90), 0), "flames")
	end

	-- Sonic ring in front (-Z = -0.34), ring plane XY (rotate XZ ring +90 deg around X)
	local ringFrame = CFrame.new(0, 0, -0.34 * s) * CFrame.Angles(math.rad(90), 0, 0)
	addPolygonRingXZ(model, entries, "SonicRing", 0.68, 0.54, 0.14, detail and 12 or 8, s, white, Enum.Material.Plastic, true, "ring", ringFrame)
	if detail then
		for i = 0, 7 do
			local ang = math.rad(i * 45)
			local stPart = makePart(model, "RingStud_" .. i, Vector3.new(0.06 * s, 0.10 * s, 0.10 * s), white, Enum.Material.Plastic, true, false)
			local cf = CFrame.new(0, 0, -0.34 * s)
				* CFrame.Angles(0, 0, ang)
				* CFrame.new(0.69 * s, 0, 0)
			addEntry(entries, stPart, cf, "ring")
		end
	end
end

-- 2. CatsEye_Ocean -> TidalCurve (StudSkill_TidalFin)
local function buildTidalCurve(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local cyan = Color3.fromRGB(12, 184, 250)
	local ocean = Color3.fromRGB(20, 108, 235)
	local foam = Color3.fromRGB(235, 252, 255)
	local sr, sh = 0.052, 0.042

	addPolygonRingXZ(model, entries, "TidalRing", 0.66, 0.54, 0.14, detail and 12 or 8, s, cyan, Enum.Material.Plastic, true, "spin", CFrame.new())
	if detail then
		for i = 0, 5 do
			local ang = math.rad(i * 60 + 30)
			addStudY(model, entries, "CollarStud_" .. i, 0.60 * math.cos(ang), 0.07, -0.60 * math.sin(ang), sr, sh, s, cyan, Enum.Material.Plastic, "spin")
		end
	end

	for fIdx = 0, 2 do
		local rotCF = CFrame.Angles(0, math.rad(fIdx * 120), 0)
		local steps = {
			{ sz = Vector3.new(0.24, 0.18, 0.28), pos = Vector3.new(0.79, 0.02,  0.00), yTop = 0.11 },
			{ sz = Vector3.new(0.24, 0.22, 0.30), pos = Vector3.new(0.95, 0.10, -0.18), yTop = 0.21 },
			{ sz = Vector3.new(0.22, 0.24, 0.28), pos = Vector3.new(1.08, 0.20, -0.36), yTop = 0.32 },
		}
		for sIdx, st in steps do
			local p = makePart(model, string.format("WaveFin_%d_%d", fIdx, sIdx), st.sz * s, ocean, Enum.Material.Plastic, false, true)
			addEntry(entries, p, rotCF * CFrame.new(st.pos * s), "spin")
			if detail then
				addStudY(model, entries, string.format("FinStud_%d_%d", fIdx, sIdx), st.pos.X, st.yTop, st.pos.Z, sr, sh, s, ocean, Enum.Material.Plastic, "spin", rotCF)
			end
		end

		local foamPart = makePart(model, "FoamCrest_" .. fIdx, Vector3.new(0.20, 0.18, 0.16) * s, foam, Enum.Material.Neon, false, false, 0.08)
		addEntry(entries, foamPart, rotCF * CFrame.new(Vector3.new(1.06, 0.24, -0.586) * s), "spin")
		if detail then
			addStudY(model, entries, "FoamStud_" .. fIdx, 1.06, 0.33, -0.586, sr, sh, s, foam, Enum.Material.Plastic, "spin", rotCF)
		end
	end
end

-- 3. Milky_Clambroth -> GoldenAegis (StudSkill_GoldenAegis)
local function buildGoldenAegis(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local gold = Color3.fromRGB(250, 194, 42)
	local haloGold = Color3.fromRGB(255, 218, 68)
	local ivory = Color3.fromRGB(255, 248, 224)
	local sr, sh = 0.045, 0.042

	for i = 0, 3 do
		local rotCF = CFrame.Angles(0, math.rad(i * 90), 0)
		local pTall = makePart(model, "ShieldTall_" .. i, Vector3.new(0.14, 0.64, 0.36) * s, gold, Enum.Material.Plastic, false, true)
		addEntry(entries, pTall, rotCF * CFrame.new(0.78 * s, 0, 0), "shields")
		local pWide = makePart(model, "ShieldWide_" .. i, Vector3.new(0.14, 0.40, 0.56) * s, gold, Enum.Material.Plastic, false, true)
		addEntry(entries, pWide, rotCF * CFrame.new(0.78 * s, 0.04 * s, 0), "shields")

		local embV = makePart(model, "EmblemV_" .. i, Vector3.new(0.05, 0.24, 0.08) * s, ivory, Enum.Material.Neon, false, false)
		addEntry(entries, embV, rotCF * CFrame.new(0.881 * s, 0.03 * s, 0), "shields")
		local embH = makePart(model, "EmblemH_" .. i, Vector3.new(0.05, 0.08, 0.22) * s, ivory, Enum.Material.Neon, false, false)
		addEntry(entries, embH, rotCF * CFrame.new(0.881 * s, 0.05 * s, 0), "shields")

		if detail then
			addStudY(model, entries, "ShTopA_" .. i, 0.78, 0.32, -0.09, sr, sh, s, gold, Enum.Material.Plastic, "shields", rotCF)
			addStudY(model, entries, "ShTopB_" .. i, 0.78, 0.32,  0.09, sr, sh, s, gold, Enum.Material.Plastic, "shields", rotCF)
			addStudX(model, entries, "ShFrA_" .. i, 0.85,  0.15, -0.19, sr, sh, s, gold, Enum.Material.Plastic, "shields", rotCF)
			addStudX(model, entries, "ShFrB_" .. i, 0.85,  0.15,  0.19, sr, sh, s, gold, Enum.Material.Plastic, "shields", rotCF)
			addStudX(model, entries, "ShFrC_" .. i, 0.85, -0.07, -0.19, sr, sh, s, gold, Enum.Material.Plastic, "shields", rotCF)
			addStudX(model, entries, "ShFrD_" .. i, 0.85, -0.07,  0.19, sr, sh, s, gold, Enum.Material.Plastic, "shields", rotCF)
			addStudX(model, entries, "EmbStud_" .. i, 0.906, 0.05, 0, 0.04, 0.04, s, ivory, Enum.Material.Neon, "shields", rotCF)
		end
	end

	local haloFrame = CFrame.new(0, 0.56 * s, 0)
	addPolygonRingXZ(model, entries, "AegisHalo", 0.46, 0.34, 0.12, detail and 10 or 8, s, haloGold, Enum.Material.Plastic, true, "halo", haloFrame)
	if detail then
		for i = 0, 3 do
			local ang = i * math.pi * 0.5
			addStudY(model, entries, "HaloStud_" .. i, 0.40 * math.cos(ang), 0.62, -0.40 * math.sin(ang), sr, sh, s, haloGold, Enum.Material.Plastic, "halo")
		end
	end
end

-- 4. Emerald_Swirl -> JadeBrake (StudSkill_JadeAnchor)
local function buildJadeBrake(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local darkJade = Color3.fromRGB(16, 138, 76)
	local emerald = Color3.fromRGB(32, 212, 106)
	local mint = Color3.fromRGB(165, 255, 212)
	local sr, sh = 0.048, 0.042

	local ringFrame = CFrame.new(0, 0.06 * s, 0)
	addPolygonRingXZ(model, entries, "LockRing", 0.92, 0.78, 0.12, detail and 12 or 8, s, darkJade, Enum.Material.Plastic, true, "ring", ringFrame)
	if detail then
		for i = 0, 3 do
			local ang = math.rad(i * 90 + 45)
			addStudY(model, entries, "LockStud_" .. i, 0.85 * math.cos(ang), 0.12, -0.85 * math.sin(ang), sr, sh, s, darkJade, Enum.Material.Plastic, "ring")
		end
	end

	for i = 0, 3 do
		local rotCF = CFrame.Angles(0, math.rad(i * 90), 0)
		local pOuter = makePart(model, "ClampOuter_" .. i, Vector3.new(0.24, 0.34, 0.26) * s, emerald, Enum.Material.Plastic, false, true)
		addEntry(entries, pOuter, rotCF * CFrame.new(1.09 * s, 0.17 * s, 0), "clamps")
		local pBridge = makePart(model, "ClampBridge_" .. i, Vector3.new(0.50, 0.18, 0.22) * s, emerald, Enum.Material.Plastic, false, true)
		addEntry(entries, pBridge, rotCF * CFrame.new(0.86 * s, 0.25 * s, 0), "clamps")
		local pInner = makePart(model, "ClampInner_" .. i, Vector3.new(0.16, 0.28, 0.20) * s, emerald, Enum.Material.Plastic, false, true)
		addEntry(entries, pInner, rotCF * CFrame.new(0.63 * s, 0.16 * s, 0), "clamps")

		local gemV = makePart(model, "JadeGem_" .. i, Vector3.new(0.06, 0.22, 0.14) * s, mint, Enum.Material.Neon, false, false)
		addEntry(entries, gemV, rotCF * CFrame.new(1.25 * s, 0.18 * s, 0), "clamps")

		if detail then
			addStudY(model, entries, "ClampStudA_" .. i, 1.09, 0.34, 0, sr, sh, s, emerald, Enum.Material.Plastic, "clamps", rotCF)
			addStudY(model, entries, "ClampStudB_" .. i, 0.82, 0.34, 0, sr, sh, s, emerald, Enum.Material.Plastic, "clamps", rotCF)
			addStudX(model, entries, "GemStud_" .. i, 1.28, 0.18, 0, 0.042, 0.04, s, mint, Enum.Material.Neon, "clamps", rotCF)
		end
	end
end

-- 5. Indian_Lutz -> VoidVortex (StudSkill_VoidCore)
local function buildVoidVortex(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local obsidian = Color3.fromRGB(36, 28, 52)
	local gold = Color3.fromRGB(250, 198, 56)
	local violet = Color3.fromRGB(186, 88, 255)
	local sr, sh = 0.046, 0.040

	local outerTilt = CFrame.Angles(math.rad(22), 0, 0)
	addPolygonRingXZ(model, entries, "VoidOuter", 1.04, 0.88, 0.14, detail and 12 or 8, s, obsidian, Enum.Material.Plastic, true, "outer", outerTilt)
	if detail then
		for i = 0, 7 do
			local ang = i * math.pi * 0.25
			addStudY(model, entries, "OuterStud_" .. i, 0.96 * math.cos(ang), 0.07, -0.96 * math.sin(ang), sr, sh, s, obsidian, Enum.Material.Plastic, "outer", outerTilt)
		end
	end

	local innerTilt = CFrame.Angles(math.rad(-28), 0, math.rad(32))
	addPolygonRingXZ(model, entries, "VoidInner", 0.76, 0.64, 0.12, detail and 10 or 8, s, gold, Enum.Material.Plastic, true, "inner", innerTilt)
	if detail then
		for i = 0, 5 do
			local ang = i * math.pi / 3
			addStudY(model, entries, "InnerStud_" .. i, 0.70 * math.cos(ang), 0.06, -0.70 * math.sin(ang), sr, sh, s, gold, Enum.Material.Plastic, "inner", innerTilt)
		end
	end

	for i = 0, 3 do
		local rotCF = CFrame.Angles(0, math.rad(i * 90), 0)
		local yOff = ((i % 2 == 0) and 0.14 or -0.14)
		local cube = makePart(model, "VoidNode_" .. i, Vector3.new(0.22, 0.22, 0.22) * s, violet, Enum.Material.Neon, false, false, 0.05)
		addEntry(entries, cube, rotCF * CFrame.new(1.24 * s, yOff * s, 0), "nodes")
		if detail then
			addStudY(model, entries, "NodeTopStud_" .. i, 1.24, yOff + 0.11, 0, sr, sh, s, violet, Enum.Material.Plastic, "nodes", rotCF)
			addStudX(model, entries, "NodeOutStud_" .. i, 1.35, yOff, 0, sr, sh, s, violet, Enum.Material.Plastic, "nodes", rotCF)
		end
	end
end

local BUILDERS: { [string]: (Model, { PartEntry }, number, boolean) -> () } = {
	CrimsonDrive = buildCrimsonDrive,
	TidalCurve = buildTidalCurve,
	GoldenAegis = buildGoldenAegis,
	JadeBrake = buildJadeBrake,
	VoidVortex = buildVoidVortex,
}

function SkillModels.Create(skillId: string, parent: Instance?, scale: number?, detail: boolean?): SkillRig
	local s = scale or 1.0
	local useDetail = (detail == true)
	local model = Instance.new("Model")
	model.Name = "StudSkill_" .. tostring(skillId)

	local entries: { PartEntry } = {}
	local builder = BUILDERS[skillId] or buildCrimsonDrive
	builder(model, entries, s, useDetail)

	local rig: SkillRig = {
		skillId = skillId,
		model = model,
		entries = entries,
	}
	SkillModels.SetPivot(rig, CFrame.new(), 0, 1)
	if parent then
		model.Parent = parent
	end
	return rig
end

function SkillModels.SetPivot(rig: SkillRig, rootCF: CFrame, animTime: number?, dirSign: number?)
	local t = animTime or 0
	local sign = dirSign or 1
	local id = rig.skillId

	for _, e in rig.entries do
		if not e.part.Parent then continue end
		local groupCF = rootCF
		if t ~= 0 then
			if id == "CrimsonDrive" then
				if e.group == "ring" then
					groupCF = rootCF * CFrame.Angles(0, 0, t * 4.2)
				elseif e.group == "flames" then
					local pulse = 1 + math.sin(t * 22) * 0.06
					groupCF = rootCF * CFrame.new(0, 0, (pulse - 1) * 0.4)
				end
			elseif id == "TidalCurve" then
				if e.group == "spin" then
					groupCF = rootCF * CFrame.Angles(0, -sign * t * 4.0, 0)
				end
			elseif id == "GoldenAegis" then
				if e.group == "shields" then
					groupCF = rootCF * CFrame.Angles(0, t * 1.4, 0)
				elseif e.group == "halo" then
					groupCF = rootCF * CFrame.new(0, math.sin(t * 3.0) * 0.05, 0) * CFrame.Angles(0, -t * 2.2, 0)
				end
			elseif id == "JadeBrake" then
				if e.group == "ring" then
					groupCF = rootCF * CFrame.Angles(0, t * 1.8, 0)
				elseif e.group == "clamps" then
					groupCF = rootCF * CFrame.new(0, math.abs(math.sin(t * 3.2)) * 0.04, 0)
				end
			elseif id == "VoidVortex" then
				if e.group == "outer" then
					groupCF = rootCF * CFrame.Angles(0, t * 2.6, 0)
				elseif e.group == "inner" then
					groupCF = rootCF * CFrame.Angles(t * 2.0, -t * 3.4, 0)
				elseif e.group == "nodes" then
					groupCF = rootCF * CFrame.Angles(0, -t * 2.0, 0)
				end
			end
		end
		e.part.CFrame = groupCF * e.localCF
	end
end

function SkillModels.SetTransparency(rig: SkillRig, alpha: number)
	local a = math.clamp(alpha, 0, 1)
	for _, e in rig.entries do
		if e.part.Parent then
			e.part.Transparency = e.baseTrans + (1 - e.baseTrans) * a
		end
	end
end

function SkillModels.Destroy(rig: SkillRig?)
	if rig and rig.model and rig.model.Parent then
		rig.model:Destroy()
	end
end

return SkillModels