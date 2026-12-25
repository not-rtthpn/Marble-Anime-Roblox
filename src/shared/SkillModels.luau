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
	if material == Enum.Material.Plastic then
		p.TopSurface = Enum.SurfaceType.Studs
		if studded then
			p.FrontSurface = Enum.SurfaceType.Studs
			p.BackSurface = Enum.SurfaceType.Studs
			p.LeftSurface = Enum.SurfaceType.Studs
			p.RightSurface = Enum.SurfaceType.Studs
		end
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

-- Helper: horizontal (Z-axis) classic stud cylinder (dir = +1 for +Z back, -1 for -Z front)
local function addStudZ(
	model: Model,
	entries: { PartEntry },
	name: string,
	dir: number,
	x: number,
	y: number,
	zFace: number,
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
	local localCF = CFrame.new(x * scale, y * scale, (zFace + dir * (sh * 0.5 - 0.006)) * scale)
		* CFrame.Angles(0, math.rad(90), 0)
	if parentFrame then
		localCF = parentFrame * localCF
	end
	addEntry(entries, part, localCF, group)
end

-- Helper: Sculta-coordinate box (x, y_fwd, z_up) -> Roblox (x, z_up, -y_fwd)
local function addSBox(
	model: Model,
	entries: { PartEntry },
	name: string,
	sx: number,
	syFwd: number,
	szUp: number,
	px: number,
	pyFwd: number,
	pzUp: number,
	scale: number,
	color: Color3,
	material: Enum.Material,
	group: string,
	parentFrame: CFrame?,
	extraRot: CFrame?
)
	local studded = (material == Enum.Material.Plastic)
	local p = makePart(model, name, Vector3.new(sx, szUp, syFwd) * scale, color, material, false, studded)
	local localCF = CFrame.new(px * scale, pzUp * scale, -pyFwd * scale)
	if extraRot then
		localCF = localCF * extraRot
	end
	if parentFrame then
		localCF = parentFrame * localCF
	end
	addEntry(entries, p, localCF, group)
end

-- Helper: Sculta-coordinate cylinder (axis = "x" | "y_fwd" | "z_up")
local function addSCyl(
	model: Model,
	entries: { PartEntry },
	name: string,
	r: number,
	h: number,
	axis: string,
	px: number,
	pyFwd: number,
	pzUp: number,
	scale: number,
	color: Color3,
	material: Enum.Material,
	group: string,
	parentFrame: CFrame?
)
	local p = makePart(model, name, Vector3.new(h, r * 2, r * 2) * scale, color, material, true, false)
	local localCF = CFrame.new(px * scale, pzUp * scale, -pyFwd * scale)
	if axis == "z_up" then
		localCF = localCF * CFrame.Angles(0, 0, math.rad(90))
	elseif axis == "y_fwd" then
		localCF = localCF * CFrame.Angles(0, math.rad(90), 0)
	end
	if parentFrame then
		localCF = parentFrame * localCF
	end
	addEntry(entries, p, localCF, group)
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

-- 6. Storm_Cobalt -> ThunderFlash (StudSkill_ThunderBolt)
-- Coordinate map from Sculta (x, y_fwd, z_up) -> Roblox (x, z_up, -y_fwd)
local function buildThunderFlash(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local cobalt = Color3.fromRGB(30, 66, 143)
	local tsubaGold = Color3.fromRGB(245, 194, 41)
	local steel = Color3.fromRGB(209, 232, 255)
	local sparkCyan = Color3.fromRGB(56, 224, 255)
	local thunderGold = Color3.fromRGB(255, 210, 26)
	local shockWhite = Color3.fromRGB(219, 247, 255)
	local sr, sh = 0.050, 0.042

	-- Front electric shock-dash ring (XY plane at Z = -0.36)
	local ringFrame = CFrame.new(0, 0, -0.36 * s) * CFrame.Angles(math.rad(90), 0, 0)
	addPolygonRingXZ(model, entries, "ShockRing", 0.66, 0.54, 0.12, detail and 12 or 8, s, shockWhite, Enum.Material.Neon, false, "ring", ringFrame)
	if detail then
		for _, deg in { 45, 90, 135, 225, 315 } do
			local ang = math.rad(deg)
			local stPart = makePart(model, "ShockStud_" .. deg, Vector3.new(0.056 * s, 0.096 * s, 0.096 * s), sparkCyan, Enum.Material.Plastic, true, false)
			local cf = CFrame.new(0, 0, -0.36 * s) * CFrame.Angles(0, 0, ang) * CFrame.new(0.67 * s, 0, 0)
			addEntry(entries, stPart, cf, "ring")
		end
	end

	-- Top dorsal cobalt saddle + stepped golden thunder crest
	local mount = makePart(model, "CrestMount", Vector3.new(0.22, 0.14, 0.22) * s, cobalt, Enum.Material.Plastic, false, true)
	addEntry(entries, mount, CFrame.new(0, 0.74 * s, -0.36 * s), "crest")
	if detail then
		addStudY(model, entries, "CrestMountStud", 0, 0.81, -0.36, sr, sh, s, cobalt, Enum.Material.Plastic, "crest")
	end

	local crestSteps = {
		{ sz = Vector3.new(0.16, 0.16, 0.38), pos = Vector3.new(0, 0.76, -0.05), yTop = 0.84, studsZ = { -0.14, 0.04 } },
		{ sz = Vector3.new(0.14, 0.16, 0.38), pos = Vector3.new(0, 0.85,  0.22), yTop = 0.93, studsZ = { 0.26 } },
		{ sz = Vector3.new(0.11, 0.14, 0.32), pos = Vector3.new(0, 0.93,  0.48), yTop = 1.00, studsZ = { 0.50 } },
	}
	for idx, cs in crestSteps do
		local p = makePart(model, "ThunderCrest_" .. idx, cs.sz * s, thunderGold, Enum.Material.Plastic, false, true)
		addEntry(entries, p, CFrame.new(cs.pos * s), "crest")
		if detail then
			for k, szPos in cs.studsZ do
				addStudY(model, entries, string.format("CrestStud_%d_%d", idx, k), 0, cs.yTop, szPos, sr, sh, s, thunderGold, Enum.Material.Plastic, "crest")
			end
		end
	end

	-- Left & Right Cobalt Sheaths, Tsuba, Katana Fang, Cyan Thruster, and Zigzag Thunder Bolt
	for sideIdx, sign in { -1, 1 } do
		local tag = (sideIdx == 1) and "L" or "R"

		local guardBlocks = {
			{ sz = Vector3.new(0.20, 0.26, 0.26), pos = Vector3.new(sign * 0.77,  0.00, -0.32), yTop = 0.13, studsZ = { -0.32 } },
			{ sz = Vector3.new(0.22, 0.22, 0.44), pos = Vector3.new(sign * 0.71, -0.03, -0.02), yTop = 0.08, studsZ = { -0.11, 0.09 } },
			{ sz = Vector3.new(0.20, 0.18, 0.44), pos = Vector3.new(sign * 0.77, -0.07,  0.34), yTop = 0.02, studsZ = { 0.26, 0.45 } },
			{ sz = Vector3.new(0.20, 0.22, 0.20), pos = Vector3.new(sign * 0.85,  0.04, -0.04), yTop = 0.15, studsZ = {} },
		}
		for gIdx, gb in guardBlocks do
			local p = makePart(model, string.format("CobaltGuard_%s%d", tag, gIdx), gb.sz * s, cobalt, Enum.Material.Plastic, false, true)
			addEntry(entries, p, CFrame.new(gb.pos * s), "guards")
			if detail then
				for k, szPos in gb.studsZ do
					addStudY(model, entries, string.format("GuardStud_%s%d_%d", tag, gIdx, k), gb.pos.X, gb.yTop, szPos, sr, sh, s, cobalt, Enum.Material.Plastic, "guards")
				end
			end
		end

		-- Hexagonal-style golden handguard (Tsuba)
		local tsuba = makePart(model, "Tsuba_" .. tag, Vector3.new(0.06 * s, 0.30 * s, 0.30 * s), tsubaGold, Enum.Material.Plastic, true, false)
		addEntry(entries, tsuba, CFrame.new(sign * 0.77 * s, 0, -0.49 * s) * CFrame.Angles(0, math.rad(90), 0), "guards")

		-- Forward unsheathed steel katana fang blades
		local bladeA = makePart(model, "KatanaFangA_" .. tag, Vector3.new(0.10, 0.16, 0.26) * s, steel, Enum.Material.Plastic, false, true)
		addEntry(entries, bladeA, CFrame.new(sign * 0.77 * s, -0.01 * s, -0.66 * s), "guards")
		local bladeB = makePart(model, "KatanaFangB_" .. tag, Vector3.new(0.08, 0.11, 0.22) * s, steel, Enum.Material.Plastic, false, true)
		addEntry(entries, bladeB, CFrame.new(sign * 0.75 * s, -0.025 * s, -0.83 * s), "guards")
		if detail then
			addStudY(model, entries, "FangStudA_" .. tag, sign * 0.77, 0.07, -0.64, sr, sh, s, steel, Enum.Material.Plastic, "guards")
			addStudY(model, entries, "FangStudB_" .. tag, sign * 0.75, 0.03, -0.84, sr, sh, s, steel, Enum.Material.Plastic, "guards")
		end

		-- Rear neon electric cyan spark thrusters
		local jet1 = makePart(model, "SparkJetCore_" .. tag, Vector3.new(0.18 * s, 0.136 * s, 0.136 * s), sparkCyan, Enum.Material.Neon, true, false)
		addEntry(entries, jet1, CFrame.new(sign * 0.77 * s, -0.07 * s, 0.66 * s) * CFrame.Angles(0, math.rad(90), 0), "flames")
		local jet2 = makePart(model, "SparkJetTip_" .. tag, Vector3.new(0.14 * s, 0.084 * s, 0.084 * s), Color3.fromRGB(220, 252, 255), Enum.Material.Neon, true, false)
		addEntry(entries, jet2, CFrame.new(sign * 0.77 * s, -0.07 * s, 0.80 * s) * CFrame.Angles(0, math.rad(90), 0), "flames")

		-- Bold zigzag golden stud lightning bolts (7 steps; lite mode uses 4 main steps)
		local boltSteps = detail and {
			{ sz = Vector3.new(0.16, 0.14, 0.36), pos = Vector3.new(sign * 0.93, 0.23, -0.56), yTop = 0.30, studsZ = { -0.63, -0.46 } },
			{ sz = Vector3.new(0.24, 0.16, 0.28), pos = Vector3.new(sign * 1.05, 0.25, -0.34), yTop = 0.33, studsZ = { -0.34 } },
			{ sz = Vector3.new(0.22, 0.18, 0.28), pos = Vector3.new(sign * 1.19, 0.27, -0.16), yTop = 0.36, studsZ = { -0.17 } },
			{ sz = Vector3.new(0.38, 0.16, 0.20), pos = Vector3.new(sign * 1.03, 0.24, -0.05), yTop = 0.32, studsZ = { -0.05 } },
			{ sz = Vector3.new(0.22, 0.18, 0.32), pos = Vector3.new(sign * 0.96, 0.27,  0.14), yTop = 0.36, studsZ = { 0.15 } },
			{ sz = Vector3.new(0.22, 0.16, 0.36), pos = Vector3.new(sign * 1.11, 0.30,  0.38), yTop = 0.38, studsZ = { 0.38 } },
			{ sz = Vector3.new(0.16, 0.13, 0.34), pos = Vector3.new(sign * 1.24, 0.33,  0.65), yTop = 0.395, studsZ = { 0.67 } },
		} or {
			{ sz = Vector3.new(0.18, 0.15, 0.42), pos = Vector3.new(sign * 0.96, 0.24, -0.52), yTop = 0.315, studsZ = {} },
			{ sz = Vector3.new(0.26, 0.18, 0.36), pos = Vector3.new(sign * 1.14, 0.27, -0.18), yTop = 0.36, studsZ = {} },
			{ sz = Vector3.new(0.26, 0.18, 0.36), pos = Vector3.new(sign * 0.98, 0.27,  0.14), yTop = 0.36, studsZ = {} },
			{ sz = Vector3.new(0.18, 0.14, 0.44), pos = Vector3.new(sign * 1.20, 0.32,  0.54), yTop = 0.39, studsZ = {} },
		}
		for bIdx, bs in boltSteps do
			local mat = (bIdx % 2 == 1) and Enum.Material.Plastic or Enum.Material.Neon
			local p = makePart(model, string.format("ThunderBolt_%s%d", tag, bIdx), bs.sz * s, thunderGold, mat, false, mat == Enum.Material.Plastic)
			addEntry(entries, p, CFrame.new(bs.pos * s), "bolts")
			if detail and mat == Enum.Material.Plastic then
				for k, szPos in bs.studsZ do
					addStudY(model, entries, string.format("BoltStud_%s%d_%d", tag, bIdx, k), bs.pos.X, bs.yTop, szPos, sr, sh, s, thunderGold, Enum.Material.Plastic, "bolts")
				end
			end
		end
	end
end

-- 7. Amethyst_Split -> ClapSwap (StudSkill_TwinRune V2: Twin Clapping Hands + Cursed Flash)
local function buildClapSwap(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local violetDark = Color3.fromRGB(61, 26, 97)
	local navy = Color3.fromRGB(26, 28, 43)
	local ivory = Color3.fromRGB(245, 209, 168)
	local amethyst = Color3.fromRGB(189, 66, 255)
	local blackFlash = Color3.fromRGB(20, 18, 28)
	local sr, sh = 0.050, 0.042

	-- Rear cursed energy yoke
	addSBox(model, entries, "YokeBack", 1.32, 0.14, 0.14, 0, -0.68, -0.25, s, violetDark, Enum.Material.Plastic, "yoke")
	addSBox(model, entries, "YokeArmL", 0.14, 0.56, 0.14, -0.59, -0.35, -0.25, s, violetDark, Enum.Material.Plastic, "yoke")
	addSBox(model, entries, "YokeArmR", 0.14, 0.56, 0.14, 0.59, -0.35, -0.25, s, violetDark, Enum.Material.Plastic, "yoke")
	if detail then
		for _, xp in { -0.36, 0.0, 0.36 } do
			addStudY(model, entries, "YokeStud_" .. tostring(xp), xp, -0.18, 0.68, sr, sh, s, violetDark, Enum.Material.Plastic, "yoke")
		end
	end

	-- Twin Cuffs + Classic-Stud Clapping Hands (Palm + Thumb + 4 Fingers)
	for _, sign in { -1, 1 } do
		local tag = (sign < 0) and "L" or "R"
		local grp = (sign < 0) and "handL" or "handR"
		addSBox(model, entries, "Cuff_" .. tag, 0.24, 0.36, 0.22, sign * 0.78, -0.06, -0.25, s, navy, Enum.Material.Plastic, grp)
		addSBox(model, entries, "Palm_" .. tag, 0.16, 0.42, 0.44, sign * 0.78, 0.08, 0.08, s, ivory, Enum.Material.Plastic, grp)
		addSBox(model, entries, "Thumb_" .. tag, 0.14, 0.14, 0.28, sign * 0.78, -0.04, 0.42, s, ivory, Enum.Material.Plastic, grp)
		local fingers = {
			{ l = 0.34, y = 0.44, z = 0.25 },
			{ l = 0.40, y = 0.47, z = 0.135 },
			{ l = 0.35, y = 0.445, z = 0.02 },
			{ l = 0.28, y = 0.41, z = -0.095 },
		}
		for fIdx, f in fingers do
			addSBox(model, entries, string.format("Finger_%s%d", tag, fIdx), 0.13, f.l, 0.085, sign * 0.76, f.y, f.z, s, ivory, Enum.Material.Plastic, grp)
		end
		if detail then
			addStudY(model, entries, "ThumbStud_" .. tag, sign * 0.78, 0.56, 0.04, sr, sh, s, ivory, Enum.Material.Plastic, grp)
			addStudX(model, entries, "PalmStudA_" .. tag, sign > 0 and 0.86 or -0.90, 0.20, -0.18, sr, sh, s, ivory, Enum.Material.Plastic, grp)
			addStudX(model, entries, "PalmStudB_" .. tag, sign > 0 and 0.86 or -0.90, 0.02, -0.18, sr, sh, s, ivory, Enum.Material.Plastic, grp)
		end
	end

	-- Purple Cursed Clap Starburst + Matte Black Flash Core
	addSBox(model, entries, "ClapBridge", 1.37, 0.08, 0.07, 0, 0.62, 0.135, s, amethyst, Enum.Material.Neon, "burst")
	addSBox(model, entries, "ClapStarV", 0.14, 0.16, 0.82, 0, 0.72, 0.135, s, amethyst, Enum.Material.Neon, "burst")
	addSBox(model, entries, "ClapStarH", 0.92, 0.14, 0.14, 0, 0.72, 0.135, s, amethyst, Enum.Material.Neon, "burst")
	if detail then
		addSBox(model, entries, "ClapDiagA", 0.66, 0.10, 0.12, 0, 0.72, 0.135, s, amethyst, Enum.Material.Neon, "burst", nil, CFrame.Angles(0, 0, math.rad(-45)))
		addSBox(model, entries, "ClapDiagB", 0.66, 0.10, 0.12, 0, 0.72, 0.135, s, amethyst, Enum.Material.Neon, "burst", nil, CFrame.Angles(0, 0, math.rad(45)))
	end
	addSBox(model, entries, "BlackFlashV", 0.12, 0.08, 0.44, 0, 0.84, 0.135, s, blackFlash, Enum.Material.Plastic, "burst")
	addSBox(model, entries, "BlackFlashH", 0.44, 0.08, 0.12, 0, 0.84, 0.135, s, blackFlash, Enum.Material.Plastic, "burst")
	if detail then
		addStudZ(model, entries, "BlackFlashStud", -1, 0, 0.135, -0.88, sr, sh, s, blackFlash, Enum.Material.Plastic, "burst")
	end
end

-- 8. Solar_Nova -> SolarNova (StudSkill_NovaCrown V2: Spiky Golden Super Aura + Giant Spirit Orb)
local function buildSolarNova(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local flameOrange = Color3.fromRGB(255, 112, 20)
	local auraGold = Color3.fromRGB(255, 214, 30)
	local whiteKi = Color3.fromRGB(238, 250, 255)
	local spiritCyan = Color3.fromRGB(51, 214, 255)
	local sr, sh = 0.050, 0.042

	-- Fiery square ground Ki shock frame
	addSBox(model, entries, "KiBaseL", 0.28, 1.72, 0.12, -0.72, 0, -0.30, s, flameOrange, Enum.Material.Plastic, "base")
	addSBox(model, entries, "KiBaseR", 0.28, 1.72, 0.12, 0.72, 0, -0.30, s, flameOrange, Enum.Material.Plastic, "base")
	addSBox(model, entries, "KiBaseF", 1.40, 0.28, 0.12, 0, 0.72, -0.30, s, flameOrange, Enum.Material.Plastic, "base")
	addSBox(model, entries, "KiBaseB", 1.40, 0.28, 0.12, 0, -0.72, -0.30, s, flameOrange, Enum.Material.Plastic, "base")

	-- Six tall jagged golden aura spikes
	for _, sign in { -1, 1 } do
		local tag = (sign < 0) and "L" or "R"
		addSBox(model, entries, "SideSpikeA_" .. tag, 0.18, 0.28, 0.40, sign * 0.76, 0, -0.04, s, auraGold, Enum.Material.Plastic, "spikes")
		addSBox(model, entries, "SideSpikeB_" .. tag, 0.20, 0.22, 0.50, sign * 0.88, -0.04, 0.31, s, auraGold, Enum.Material.Neon, "spikes")
		addSBox(model, entries, "SideSpikeC_" .. tag, 0.14, 0.14, 0.52, sign * 0.79, -0.06, 0.70, s, auraGold, Enum.Material.Neon, "spikes")
		addSBox(model, entries, "FrontSpikeA_" .. tag, 0.18, 0.18, 0.36, sign * 0.44, 0.72, -0.06, s, auraGold, Enum.Material.Plastic, "spikes")
		addSBox(model, entries, "FrontSpikeB_" .. tag, 0.14, 0.16, 0.40, sign * 0.52, 0.80, 0.24, s, auraGold, Enum.Material.Neon, "spikes")
		if detail then
			addSBox(model, entries, "BackSpikeA_" .. tag, 0.20, 0.20, 0.46, sign * 0.42, -0.72, -0.01, s, auraGold, Enum.Material.Plastic, "spikes")
			addSBox(model, entries, "BackSpikeB_" .. tag, 0.16, 0.18, 0.52, sign * 0.52, -0.82, 0.40, s, auraGold, Enum.Material.Neon, "spikes")
			addSBox(model, entries, "BackSpikeC_" .. tag, 0.12, 0.12, 0.36, sign * 0.46, -0.78, 0.76, s, auraGold, Enum.Material.Neon, "spikes")
		end
		-- Upward cyan/white Ki charge streams
		addSBox(model, entries, "KiStreamV_" .. tag, 0.12, 0.14, 0.56, sign * 0.61, 0, 0.30, s, whiteKi, Enum.Material.Neon, "orb")
		addSBox(model, entries, "KiStreamH_" .. tag, 0.43, 0.14, 0.14, sign * 0.395, 0, 0.62, s, whiteKi, Enum.Material.Neon, "orb")
	end

	-- Giant Brick-Built Classic-Stud Spirit Orb hovering overhead
	addSBox(model, entries, "SpiritOrbY", 0.52, 0.52, 0.76, 0, 0, 1.07, s, spiritCyan, Enum.Material.Neon, "orb")
	addSBox(model, entries, "SpiritOrbX", 0.76, 0.52, 0.52, 0, 0, 1.07, s, spiritCyan, Enum.Material.Neon, "orb")
	addSBox(model, entries, "SpiritOrbZ", 0.52, 0.76, 0.52, 0, 0, 1.07, s, spiritCyan, Enum.Material.Neon, "orb")
	if detail then
		addSBox(model, entries, "SpiritOrbCore", 0.64, 0.64, 0.64, 0, 0, 1.07, s, spiritCyan, Enum.Material.Plastic, "orb")
		for _, sx in { -0.12, 0.12 } do
			for _, sz in { -0.12, 0.12 } do
				addStudY(model, entries, string.format("OrbTopStud_%.2f_%.2f", sx, sz), sx, 1.45, sz, sr, sh, s, spiritCyan, Enum.Material.Plastic, "orb")
			end
		end
	end
	addPolygonRingXZ(model, entries, "SpiritHalo", 0.58, 0.49, 0.06, detail and 12 or 8, s, whiteKi, Enum.Material.Neon, false, "halo", CFrame.new(0, 1.07 * s, 0))
end

-- 9. Amber_Fox -> ShadowSplit (StudSkill_SpiralSeal V2: 4-Blade Wind Shuriken + Crossed Twin Kunai)
local function buildShadowSplit(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local iron = Color3.fromRGB(46, 51, 61)
	local windCyan = Color3.fromRGB(61, 224, 255)
	local orange = Color3.fromRGB(250, 122, 26)
	local silver = Color3.fromRGB(209, 219, 235)
	local kunaiSteel = Color3.fromRGB(194, 204, 219)
	local sr, sh = 0.050, 0.042

	-- Central iron hub ring
	addPolygonRingXZ(model, entries, "ShurikenHub", 0.74, 0.58, 0.10, detail and 12 or 8, s, iron, Enum.Material.Plastic, true, "spin", CFrame.new())

	-- Four giant swept pinwheel wind shuriken blades
	for idx, deg in { 45, 135, 225, 315 } do
		local rotCF = CFrame.Angles(0, math.rad(deg), 0)
		addSBox(model, entries, "BladeA_" .. idx, 0.20, 0.24, 0.08, 0.84, 0.02, -0.05, s, windCyan, Enum.Material.Neon, "spin", rotCF)
		addSBox(model, entries, "BladeB_" .. idx, 0.24, 0.22, 0.08, 1.02, 0.14, -0.04, s, windCyan, Enum.Material.Plastic, "spin", rotCF)
		addSBox(model, entries, "BladeC_" .. idx, 0.22, 0.15, 0.07, 1.20, 0.27, -0.03, s, windCyan, Enum.Material.Neon, "spin", rotCF)
		if detail then
			addStudY(model, entries, "BladeStud_" .. idx, 1.02, 0.00, -0.14, sr, sh, s, windCyan, Enum.Material.Plastic, "spin", rotCF)
		end
	end

	-- Front orange headband + silver forehead guard
	addSBox(model, entries, "FrontBandA", 0.28, 0.10, 0.18, 0, 0.79, -0.02, s, orange, Enum.Material.Plastic, "body")
	addSBox(model, entries, "FrontBandB", 0.52, 0.08, 0.18, 0, 0.85, -0.02, s, orange, Enum.Material.Plastic, "body")
	addSBox(model, entries, "FrontGuard", 0.34, 0.05, 0.12, 0, 0.915, -0.02, s, silver, Enum.Material.Plastic, "body")

	-- Rear orange scroll holster + twin crossed classic-stud kunai
	addSBox(model, entries, "ScrollA", 0.24, 0.14, 0.18, 0, -0.81, -0.03, s, orange, Enum.Material.Plastic, "body")
	addSBox(model, entries, "ScrollB", 0.56, 0.10, 0.26, 0, -0.90, 0.08, s, orange, Enum.Material.Plastic, "body")
	for kIdx, kDef in { { tilt = 34, yc = -0.985 }, { tilt = -34, yc = -1.055 } } do
		local kFrame = CFrame.new(0, 0.22 * s, -kDef.yc * s) * CFrame.Angles(0, 0, -math.rad(kDef.tilt))
		addSBox(model, entries, "KunaiHandle_" .. kIdx, 0.08, 0.07, 0.28, 0, 0, -0.23, s, kunaiSteel, Enum.Material.Plastic, "kunai", kFrame)
		addSBox(model, entries, "KunaiBase_" .. kIdx, 0.28, 0.07, 0.16, 0, 0, -0.03, s, kunaiSteel, Enum.Material.Plastic, "kunai", kFrame)
		addSBox(model, entries, "KunaiMid_" .. kIdx, 0.22, 0.07, 0.22, 0, 0, 0.14, s, kunaiSteel, Enum.Material.Plastic, "kunai", kFrame)
		addSBox(model, entries, "KunaiTip_" .. kIdx, 0.12, 0.07, 0.34, 0, 0, 0.40, s, kunaiSteel, Enum.Material.Plastic, "kunai", kFrame)
		if detail then
			addPolygonRingXZ(model, entries, "KunaiRing_" .. kIdx, 0.11, 0.055, 0.07, 8, s, kunaiSteel, Enum.Material.Plastic, false, "kunai", kFrame * CFrame.new(0, -0.45 * s, 0) * CFrame.Angles(math.rad(90), 0, 0))
		end
	end
end

-- 10. Gum_Coral -> RubberRicochet (StudSkill_SpringCoil V2: Classic Stud Straw Hat + Giant Rubber Fist + Steam)
local function buildRubberRicochet(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local straw = Color3.fromRGB(242, 199, 76)
	local ribbon = Color3.fromRGB(224, 36, 41)
	local coralPink = Color3.fromRGB(255, 117, 143)
	local fistCoral = Color3.fromRGB(245, 82, 107)
	local steamWhite = Color3.fromRGB(245, 248, 255)
	local sr, sh = 0.050, 0.042

	-- Iconic Classic-Stud Straw Hat perched above marble
	addSCyl(model, entries, "StrawBrim", 0.90, 0.08, "z_up", 0, -0.04, 0.56, s, straw, Enum.Material.Plastic, "hat")
	addSCyl(model, entries, "StrawRedBand", 0.52, 0.14, "z_up", 0, -0.04, 0.67, s, ribbon, Enum.Material.Plastic, "hat")
	addSCyl(model, entries, "StrawDomeA", 0.50, 0.14, "z_up", 0, -0.04, 0.81, s, straw, Enum.Material.Plastic, "hat")
	addSCyl(model, entries, "StrawDomeB", 0.38, 0.10, "z_up", 0, -0.04, 0.93, s, straw, Enum.Material.Plastic, "hat")
	addSCyl(model, entries, "StrawDomeC", 0.24, 0.06, "z_up", 0, -0.04, 1.01, s, straw, Enum.Material.Plastic, "hat")
	if detail then
		for i = 0, 7 do
			local ang = math.rad(i * 45)
			addStudY(model, entries, "BrimStud_" .. i, 0.75 * math.cos(ang), 0.60, 0.04 - 0.75 * math.sin(ang), sr, sh, s, straw, Enum.Material.Plastic, "hat")
		end
		for _, sx in { -0.075, 0.075 } do
			for _, sz in { -0.035, 0.115 } do
				addStudY(model, entries, string.format("CrownStud_%.2f_%.2f", sx, sz), sx, 1.04, sz, sr, sh, s, straw, Enum.Material.Plastic, "hat")
			end
		end
	end

	-- Stretched pink rubber arms + steam clouds
	for _, sign in { -1, 1 } do
		local tag = (sign < 0) and "L" or "R"
		addSBox(model, entries, "ArmA_" .. tag, 0.16, 0.24, 0.20, sign * 0.68, 0.00, 0.42, s, coralPink, Enum.Material.Plastic, "arms")
		addSBox(model, entries, "ArmB_" .. tag, 0.18, 0.34, 0.22, sign * 0.74, 0.22, 0.24, s, coralPink, Enum.Material.Plastic, "arms")
		addSBox(model, entries, "ArmC_" .. tag, 0.20, 0.36, 0.18, sign * 0.62, 0.50, 0.10, s, coralPink, Enum.Material.Plastic, "arms")
		addSBox(model, entries, "ArmD_" .. tag, 0.36, 0.28, 0.18, sign * 0.46, 0.81, 0.05, s, coralPink, Enum.Material.Plastic, "arms")
		-- Gear-2 steam clouds
		addSBox(model, entries, "SteamA_" .. tag, 0.16, 0.22, 0.18, sign * 0.91, 0.20, 0.24, s, steamWhite, Enum.Material.Plastic, "steam")
		addSBox(model, entries, "SteamB_" .. tag, 0.20, 0.28, 0.22, sign * 1.02, 0.08, 0.36, s, steamWhite, Enum.Material.Plastic, "steam")
		if detail then
			addSBox(model, entries, "SteamC_" .. tag, 0.16, 0.18, 0.18, sign * 1.10, -0.04, 0.50, s, steamWhite, Enum.Material.Plastic, "steam")
		end
	end

	-- Giant clenched rubber fist + sonic shock ring in front
	addSBox(model, entries, "FistBody", 0.56, 0.34, 0.42, 0, 0.95, 0.04, s, fistCoral, Enum.Material.Plastic, "fist")
	addSBox(model, entries, "FistThumb", 0.36, 0.14, 0.13, -0.06, 1.13, -0.16, s, fistCoral, Enum.Material.Plastic, "fist")
	for i, fx in { -0.21, -0.07, 0.07, 0.21 } do
		addSBox(model, entries, "Knuckle_" .. i, 0.12, 0.12, 0.34, fx, 1.16, 0.04, s, fistCoral, Enum.Material.Plastic, "fist")
		if detail then
			addStudZ(model, entries, "KnuckleStud_" .. i, -1, fx, 0.08, -1.22, sr, sh, s, fistCoral, Enum.Material.Plastic, "fist")
		end
	end
	addPolygonRingXZ(model, entries, "PunchRing", 0.34, 0.22, 0.08, detail and 12 or 8, s, steamWhite, Enum.Material.Neon, false, "ring", CFrame.new(0, 0.04 * s, -0.74 * s) * CFrame.Angles(math.rad(90), 0, 0))
end

-- 11. Clear_Quartz -> AeroGyro (StudSkill_GyroLens V2: Jigsaw Puzzle Pieces + Broken Chains + Pentagon + Reticle)
local function buildAeroGyro(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local navyIron = Color3.fromRGB(26, 38, 66)
	local gunmetal = Color3.fromRGB(41, 51, 71)
	local cyan = Color3.fromRGB(36, 220, 255)
	local mint = Color3.fromRGB(56, 250, 184)
	local cobalt = Color3.fromRGB(36, 108, 255)
	local sr, sh = 0.050, 0.042

	-- Rear upright soccer pentagon frame
	local pentFrame = CFrame.new(0, 0.14 * s, 0.76 * s) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, math.rad(18), 0)
	addPolygonRingXZ(model, entries, "EgoPentagon", 0.66, 0.44, 0.12, 5, s, navyIron, Enum.Material.Plastic, true, "frame", pentFrame)

	-- Left & right broken chain arms
	for _, sign in { -1, 1 } do
		local tag = (sign < 0) and "L" or "R"
		addSBox(model, entries, "ChainMount_" .. tag, 0.24, 0.12, 0.12, sign * 0.58, -0.64, 0.26, s, gunmetal, Enum.Material.Plastic, "frame")
		addSBox(model, entries, "ChainLinkA_" .. tag, 0.14, 0.46, 0.28, sign * 0.70, -0.40, 0.20, s, gunmetal, Enum.Material.Plastic, "frame")
		addSBox(model, entries, "ChainLinkB_" .. tag, 0.24, 0.52, 0.14, sign * 0.76, 0.02, 0.10, s, gunmetal, Enum.Material.Plastic, "frame")
		addSBox(model, entries, "ChainLinkC_" .. tag, 0.12, 0.34, 0.12, sign * 0.72, 0.41, 0.04, s, gunmetal, Enum.Material.Plastic, "frame")
	end

	-- Iconic 3D Jigsaw Puzzle Pieces (Left cyan, Right mint, Back-Top cobalt)
	addSBox(model, entries, "PuzzleL", 0.09, 0.46, 0.46, -0.925, 0.04, 0.24, s, cyan, Enum.Material.Neon, "puzzle")
	addSCyl(model, entries, "PuzzleLTabT", 0.095, 0.09, "x", -0.925, 0.04, 0.55, s, cyan, Enum.Material.Neon, "puzzle")
	addSCyl(model, entries, "PuzzleLTabF", 0.095, 0.09, "x", -0.925, 0.35, 0.24, s, cyan, Enum.Material.Neon, "puzzle")

	addSBox(model, entries, "PuzzleR", 0.09, 0.46, 0.46, 0.925, -0.02, 0.28, s, mint, Enum.Material.Neon, "puzzle")
	addSCyl(model, entries, "PuzzleRTabT", 0.095, 0.09, "x", 0.925, -0.02, 0.59, s, mint, Enum.Material.Neon, "puzzle")
	addSCyl(model, entries, "PuzzleRTabB", 0.095, 0.09, "x", 0.925, -0.33, 0.28, s, mint, Enum.Material.Neon, "puzzle")

	addSBox(model, entries, "PuzzleBT", 0.46, 0.09, 0.46, 0.22, -0.865, 0.56, s, cobalt, Enum.Material.Plastic, "puzzle")
	addSCyl(model, entries, "PuzzleBTTabR", 0.095, 0.09, "y_fwd", 0.53, -0.865, 0.56, s, cobalt, Enum.Material.Plastic, "puzzle")
	addSCyl(model, entries, "PuzzleBTTabT", 0.095, 0.09, "y_fwd", 0.22, -0.865, 0.87, s, cobalt, Enum.Material.Plastic, "puzzle")
	if detail then
		addStudX(model, entries, "PuzLStud1", -0.97, 0.36, -0.15, sr, sh, s, cyan, Enum.Material.Plastic, "puzzle")
		addStudX(model, entries, "PuzRStud1", 0.97, 0.40, 0.13, sr, sh, s, mint, Enum.Material.Plastic, "puzzle")
		addStudZ(model, entries, "PuzBTStud1", 1, 0.33, 0.68, 0.91, sr, sh, s, cobalt, Enum.Material.Plastic, "puzzle")
	end

	-- Front Metavision crosshair eye reticle
	addPolygonRingXZ(model, entries, "MetaRing", 0.36, 0.25, 0.08, detail and 12 or 8, s, cyan, Enum.Material.Neon, false, "reticle", CFrame.new(0, 0.04 * s, -0.62 * s) * CFrame.Angles(math.rad(90), 0, 0))
	addSBox(model, entries, "MetaArmL", 0.33, 0.08, 0.08, -0.495, 0.54, 0.04, s, cyan, Enum.Material.Neon, "reticle")
	addSBox(model, entries, "MetaArmR", 0.33, 0.08, 0.08, 0.495, 0.54, 0.04, s, cyan, Enum.Material.Neon, "reticle")
	addSBox(model, entries, "MetaCrossT", 0.06, 0.08, 0.13, 0, 0.62, 0.24, s, cyan, Enum.Material.Neon, "reticle")
	addSBox(model, entries, "MetaCrossB", 0.06, 0.08, 0.13, 0, 0.62, -0.16, s, cyan, Enum.Material.Neon, "reticle")
	addSBox(model, entries, "MetaCrossL", 0.13, 0.08, 0.06, -0.20, 0.62, 0.04, s, cyan, Enum.Material.Neon, "reticle")
	addSBox(model, entries, "MetaCrossR", 0.13, 0.08, 0.06, 0.20, 0.62, 0.04, s, cyan, Enum.Material.Neon, "reticle")
end

-- 12. Solar_Clockwork -> ChronoFreeze (StudSkill_ChronoGear V2: Giant Upright Clock + 6 Frozen Throwing Knives)
local function buildChronoFreeze(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local gold = Color3.fromRGB(245, 199, 46)
	local obsidian = Color3.fromRGB(26, 28, 38)
	local emerald = Color3.fromRGB(41, 240, 133)
	local steel = Color3.fromRGB(214, 227, 245)
	local sr, sh = 0.050, 0.042

	-- Giant upright golden pocket-watch bezel + top crown winder
	local bezelFrame = CFrame.new(0, 0.28 * s, 0.77 * s) * CFrame.Angles(math.rad(90), 0, 0)
	addPolygonRingXZ(model, entries, "ClockBezel", 0.84, 0.68, 0.14, detail and 12 or 8, s, gold, Enum.Material.Plastic, true, "clock", bezelFrame)
	addSBox(model, entries, "WatchStem", 0.18, 0.12, 0.12, 0, -0.77, 1.15, s, gold, Enum.Material.Plastic, "clock")
	addSBox(model, entries, "WatchCrown", 0.34, 0.12, 0.12, 0, -0.77, 1.25, s, gold, Enum.Material.Plastic, "clock")
	addSCyl(model, entries, "ClockDial", 0.68, 0.08, "y_fwd", 0, -0.78, 0.28, s, obsidian, Enum.Material.Plastic, "clock")
	if detail then
		for _, deg in { 0, 30, 60, 90, 120, 150, 180, 210, 240, 270, 300, 330 } do
			local a = math.rad(deg)
			addStudZ(model, entries, "HrStudF_" .. deg, -1, 0.76 * math.cos(a), 0.28 + 0.76 * math.sin(a), 0.70, sr, sh, s, gold, Enum.Material.Plastic, "clock")
			addStudZ(model, entries, "HrStudB_" .. deg, 1, 0.76 * math.cos(a), 0.28 + 0.76 * math.sin(a), 0.84, sr, sh, s, gold, Enum.Material.Plastic, "clock")
		end
	end

	-- Double-sided glowing emerald clock hands
	for _, hDef in { { tag = "F", yc = -0.71, ang = 55 }, { tag = "B", yc = -0.85, ang = -55 } } do
		addSCyl(model, entries, "HandHub_" .. hDef.tag, 0.11, 0.06, "y_fwd", 0, hDef.yc, 0.28, s, emerald, Enum.Material.Neon, "hands")
		addSBox(model, entries, "MinHand_" .. hDef.tag, 0.09, 0.06, 0.54, 0, hDef.yc, 0.55, s, emerald, Enum.Material.Neon, "hands")
		local hrRot = CFrame.Angles(0, 0, -math.rad(hDef.ang))
		addSBox(model, entries, "HrHand_" .. hDef.tag, 0.09, 0.06, 0.36, 0, hDef.yc, 0.28, s, emerald, Enum.Material.Neon, "hands", nil, hrRot * CFrame.new(0, 0.18 * s, 0))
	end

	-- Twin emerald suspension rails + 6 frozen mid-air throwing knives
	for _, sign in { -1, 1 } do
		local tag = (sign < 0) and "L" or "R"
		addSBox(model, entries, "RailMain_" .. tag, 0.10, 0.62, 0.10, sign * 0.76, -0.39, 0.28, s, emerald, Enum.Material.Neon, "clock")
		addSBox(model, entries, "RailPost_" .. tag, 0.10, 0.10, 0.58, sign * 0.76, -0.13, 0.24, s, emerald, Enum.Material.Neon, "clock")
		addSBox(model, entries, "RailOut_" .. tag, 0.28, 0.10, 0.10, sign * 0.85, -0.20, 0.24, s, emerald, Enum.Material.Neon, "clock")

		local knives = {
			{ id = "Top", x = sign * 0.76, y0 = -0.02, z = 0.48 },
			{ id = "Mid", x = sign * 0.94, y0 = -0.15, z = 0.24 },
			{ id = "Bot", x = sign * 0.76, y0 = 0.01, z = 0.00 },
		}
		for _, k in knives do
			local kn = tag .. k.id
			addSBox(model, entries, "KnifeHilt_" .. kn, 0.08, 0.22, 0.09, k.x, k.y0 + 0.11, k.z, s, steel, Enum.Material.Plastic, "knives")
			addSBox(model, entries, "KnifeGuard_" .. kn, 0.18, 0.06, 0.15, k.x, k.y0 + 0.23, k.z, s, steel, Enum.Material.Plastic, "knives")
			addSBox(model, entries, "KnifeBlade_" .. kn, 0.06, 0.24, 0.13, k.x, k.y0 + 0.37, k.z, s, steel, Enum.Material.Plastic, "knives")
			addSBox(model, entries, "KnifeTip_" .. kn, 0.04, 0.30, 0.07, k.x, k.y0 + 0.63, k.z - 0.015, s, steel, Enum.Material.Plastic, "knives")
			if detail then
				addStudY(model, entries, "KnifeStud_" .. kn, k.x, k.z + 0.065, -(k.y0 + 0.36), sr, sh, s, steel, Enum.Material.Plastic, "knives")
			end
		end
	end
end

-- 13. Eclipse_Obsidian -> CrescentWave (StudSkill_MoonBlade V2: Diagonal Cleaver Greatsword + Tall Vertical Crescent Slash)
local function buildCrescentWave(model: Model, entries: { PartEntry }, s: number, detail: boolean)
	local obsidian = Color3.fromRGB(19, 21, 28)
	local steel = Color3.fromRGB(219, 230, 245)
	local clothWhite = Color3.fromRGB(240, 242, 250)
	local harnessDark = Color3.fromRGB(30, 26, 40)
	local cyan = Color3.fromRGB(41, 209, 255)
	local sr, sh = 0.050, 0.042

	-- Oversized diagonal cleaver greatsword on back
	local swCF = CFrame.new(0, 0.24 * s, 0.82 * s) * CFrame.Angles(0, 0, -math.rad(36))
	addSBox(model, entries, "CleaverSpine", 0.20, 0.08, 1.24, 0.08, 0, -0.14, s, obsidian, Enum.Material.Plastic, "sword", swCF)
	addSBox(model, entries, "CleaverEdgeA", 0.18, 0.06, 0.44, -0.11, 0, 0.26, s, steel, Enum.Material.Plastic, "sword", swCF)
	addSBox(model, entries, "CleaverEdgeB", 0.26, 0.06, 0.44, -0.15, 0, -0.14, s, steel, Enum.Material.Plastic, "sword", swCF)
	addSBox(model, entries, "CleaverEdgeC", 0.34, 0.06, 0.42, -0.19, 0, -0.53, s, steel, Enum.Material.Plastic, "sword", swCF)
	addSBox(model, entries, "CleaverEdgeD", 0.20, 0.06, 0.22, -0.12, 0, -0.81, s, steel, Enum.Material.Plastic, "sword", swCF)
	addSBox(model, entries, "CleaverHilt", 0.11, 0.08, 0.46, 0.08, 0, 0.71, s, clothWhite, Enum.Material.Plastic, "sword", swCF)
	addSBox(model, entries, "CleaverRibbonA", 0.24, 0.07, 0.09, 0.18, 0, 0.95, s, clothWhite, Enum.Material.Plastic, "sword", swCF)
	if detail then
		addSBox(model, entries, "CleaverRibbonB", 0.22, 0.07, 0.09, 0.34, 0, 1.01, s, clothWhite, Enum.Material.Plastic, "sword", swCF)
		for _, zp in { -0.40, -0.16, 0.08, 0.32 } do
			addStudZ(model, entries, "SpineStud_" .. tostring(zp), 1, 0.08, zp, 0.04, sr, sh, s, obsidian, Enum.Material.Plastic, "sword", swCF)
		end
	end

	-- Dark side harness linking sword to vertical crescent slash
	addSBox(model, entries, "HarnBack", 1.36, 0.10, 0.12, 0, -0.66, 0.20, s, harnessDark, Enum.Material.Plastic, "harness")
	addSBox(model, entries, "HarnSideL", 0.12, 1.40, 0.12, -0.64, -0.02, -0.24, s, harnessDark, Enum.Material.Plastic, "harness")
	addSBox(model, entries, "HarnSideR", 0.12, 1.40, 0.12, 0.64, -0.02, -0.24, s, harnessDark, Enum.Material.Plastic, "harness")
	addSBox(model, entries, "HarnDropL", 0.12, 0.12, 0.54, -0.64, -0.66, -0.03, s, harnessDark, Enum.Material.Plastic, "harness")
	addSBox(model, entries, "HarnDropR", 0.12, 0.12, 0.54, 0.64, -0.66, -0.03, s, harnessDark, Enum.Material.Plastic, "harness")
	addSBox(model, entries, "HarnFrontL", 0.62, 0.12, 0.12, -0.39, 0.64, -0.24, s, harnessDark, Enum.Material.Plastic, "harness")
	addSBox(model, entries, "HarnFrontR", 0.62, 0.12, 0.12, 0.39, 0.64, -0.24, s, harnessDark, Enum.Material.Plastic, "harness")

	-- Towering vertical obsidian crescent slash + electric cyan front wave edge
	local slashObs = {
		{ sx = 0.16, sy = 0.24, sz = 0.26, y = 0.60, z = -0.31 },
		{ sx = 0.18, sy = 0.26, sz = 0.40, y = 0.75, z = 0.02 },
		{ sx = 0.18, sy = 0.26, sz = 0.48, y = 0.77, z = 0.46 },
		{ sx = 0.16, sy = 0.26, sz = 0.36, y = 0.62, z = 0.86 },
		{ sx = 0.12, sy = 0.24, sz = 0.24, y = 0.44, z = 1.08 },
	}
	for i, b in slashObs do
		addSBox(model, entries, "SlashObs_" .. i, b.sx, b.sy, b.sz, 0, b.y, b.z, s, obsidian, Enum.Material.Plastic, "slash")
	end
	local slashCyan = {
		{ sx = 0.10, sy = 0.18, sz = 0.24, y = 0.81, z = -0.32 },
		{ sx = 0.12, sy = 0.18, sz = 0.40, y = 0.97, z = 0.00 },
		{ sx = 0.12, sy = 0.22, sz = 0.54, y = 1.01, z = 0.45 },
		{ sx = 0.10, sy = 0.18, sz = 0.36, y = 0.84, z = 0.88 },
	}
	for i, b in slashCyan do
		addSBox(model, entries, "SlashCyan_" .. i, b.sx, b.sy, b.sz, 0, b.y, b.z, s, cyan, Enum.Material.Neon, "slash")
	end
	if detail then
		addStudY(model, entries, "SlashTopStud", 0, 1.20, -0.44, sr, sh, s, obsidian, Enum.Material.Plastic, "slash")
		addStudZ(model, entries, "SlashCyanStud1", -1, 0, 0.54, -1.12, sr, sh, s, cyan, Enum.Material.Neon, "slash")
	end
end

local BUILDERS: { [string]: (Model, { PartEntry }, number, boolean) -> () } = {
	CrimsonDrive = buildCrimsonDrive,
	TidalCurve = buildTidalCurve,
	GoldenAegis = buildGoldenAegis,
	JadeBrake = buildJadeBrake,
	VoidVortex = buildVoidVortex,
	ThunderFlash = buildThunderFlash,
	ClapSwap = buildClapSwap,
	SolarNova = buildSolarNova,
	ShadowSplit = buildShadowSplit,
	RubberRicochet = buildRubberRicochet,
	AeroGyro = buildAeroGyro,
	ChronoFreeze = buildChronoFreeze,
	CrescentWave = buildCrescentWave,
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
			elseif id == "ThunderFlash" then
				if e.group == "ring" then
					groupCF = rootCF * CFrame.Angles(0, 0, t * 6.5)
				elseif e.group == "bolts" then
					local jit = math.sin(t * 30) * 0.03
					groupCF = rootCF * CFrame.new(0, jit, 0)
				elseif e.group == "crest" then
					groupCF = rootCF * CFrame.new(0, math.sin(t * 16) * 0.025, 0)
				elseif e.group == "flames" then
					local pulse = 1 + math.sin(t * 28) * 0.08
					groupCF = rootCF * CFrame.new(0, 0, (pulse - 1) * 0.45)
				end
			elseif id == "ClapSwap" then
				local clap = math.sin(t * 4.5) * 0.06
				if e.group == "handL" then
					groupCF = rootCF * CFrame.new(clap, 0, 0)
				elseif e.group == "handR" then
					groupCF = rootCF * CFrame.new(-clap, 0, 0)
				elseif e.group == "burst" then
					groupCF = rootCF * CFrame.new(0, math.sin(t * 12) * 0.03, 0)
				end
			elseif id == "SolarNova" then
				if e.group == "orb" then
					groupCF = rootCF * CFrame.new(0, math.sin(t * 3.8) * 0.06, 0)
				elseif e.group == "halo" then
					groupCF = rootCF * CFrame.new(0, math.sin(t * 3.8) * 0.06, 0) * CFrame.Angles(0, t * 3.5, 0)
				elseif e.group == "spikes" then
					groupCF = rootCF * CFrame.new(0, math.sin(t * 18) * 0.025, 0)
				end
			elseif id == "ShadowSplit" then
				if e.group == "spin" then
					groupCF = rootCF * CFrame.Angles(0, t * 5.2, 0)
				end
			elseif id == "RubberRicochet" then
				if e.group == "fist" or e.group == "ring" then
					groupCF = rootCF * CFrame.new(0, 0, -math.abs(math.sin(t * 5.0)) * 0.14)
				elseif e.group == "steam" then
					groupCF = rootCF * CFrame.new(0, math.sin(t * 7.0) * 0.05, 0)
				end
			elseif id == "AeroGyro" then
				if e.group == "puzzle" then
					groupCF = rootCF * CFrame.new(0, math.sin(t * 3.6) * 0.05, 0)
				elseif e.group == "reticle" then
					groupCF = rootCF * CFrame.Angles(0, 0, math.sin(t * 2.5) * 0.12)
				end
			elseif id == "ChronoFreeze" then
				if e.group == "knives" then
					groupCF = rootCF * CFrame.new(0, math.sin(t * 3.2) * 0.04, 0)
				end
			elseif id == "CrescentWave" then
				if e.group == "slash" then
					groupCF = rootCF * CFrame.new(0, math.sin(t * 4.5) * 0.03, -math.abs(math.sin(t * 3.5)) * 0.08)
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