--!strict
-- Classic Roblox Stud 3D Exclamation Mark (!) for Hunter ("อี") overhead indicator
-- Derived 1:1 from Sculta sculpt (Sculta Z-up -> Roblox Y-up, front faces -Z, +X = right).

local StudExclamation = {}

local HUNTER_RED = Color3.fromRGB(245, 51, 41)
local HUNTER_GOLD = Color3.fromRGB(255, 209, 61)
local SHINE_CREAM = Color3.fromRGB(255, 242, 209)

local U = 0.16
local D = 0.24
local RIM_D = 0.16
local SR = 0.048
local SH = 0.036
local CY = 3.75 * U

export type ExclamationRig = {
	model: Model,
	redParts: { { part: BasePart, localCF: CFrame } },
	goldParts: { { part: BasePart, localCF: CFrame } },
	shineParts: { { part: BasePart, localCF: CFrame } },
}

local function makePart(parent: Instance, name: string, size: Vector3, color: Color3, isCylinder: boolean, studded: boolean): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = isCylinder and Enum.PartType.Cylinder or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Plastic
	if studded then
		p.TopSurface = Enum.SurfaceType.Studs
		p.FrontSurface = Enum.SurfaceType.Studs
		p.BackSurface = Enum.SurfaceType.Studs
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

function StudExclamation.Create(parent: Instance?, scale: number?): ExclamationRig
	local s = scale or 1.0
	local model = Instance.new("Model")
	model.Name = "StudExclamation"

	local redParts: { { part: BasePart, localCF: CFrame } } = {}
	local goldParts: { { part: BasePart, localCF: CFrame } } = {}
	local shineParts: { { part: BasePart, localCF: CFrame } } = {}

	local function addRed(name: string, size: Vector3, cf: CFrame, isCyl: boolean, studded: boolean)
		local p = makePart(model, name, size * s, HUNTER_RED, isCyl, studded)
		local pos = cf.Position * s
		local rot = cf - cf.Position
		table.insert(redParts, { part = p, localCF = CFrame.new(pos) * rot })
	end

	local function addGold(name: string, size: Vector3, cf: CFrame, isCyl: boolean, studded: boolean)
		local p = makePart(model, name, size * s, HUNTER_GOLD, isCyl, studded)
		local pos = cf.Position * s
		local rot = cf - cf.Position
		table.insert(goldParts, { part = p, localCF = CFrame.new(pos) * rot })
	end

	local function addShine(name: string, size: Vector3, cf: CFrame)
		local p = makePart(model, name, size * s, SHINE_CREAM, true, false)
		local pos = cf.Position * s
		local rot = cf - cf.Position
		table.insert(shineParts, { part = p, localCF = CFrame.new(pos) * rot })
	end

	-- 1. Bottom Dot (Red Core + Centered Golden Rim + 2 Golden Top Studs + Front Specular Shine)
	addRed("DotCore", Vector3.new(2.0 * U, 1.8 * U, D), CFrame.new(0, 0.9 * U - CY, 0), false, true)
	addGold("DotRim", Vector3.new(2.34 * U, 2.08 * U, RIM_D), CFrame.new(0, 0.9 * U - CY, 0), false, false)

	for idx, xMul in { -0.5, 0.5 } do
		addGold(
			"DotStud_" .. idx,
			Vector3.new(SH, SR * 2, SR * 2),
			CFrame.new(xMul * U, 1.94 * U - CY + SH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			true,
			false
		)
	end
	addShine(
		"DotShine",
		Vector3.new(SH, SR * 2, SR * 2),
		CFrame.new(-0.48 * U, 1.25 * U - CY, -(D * 0.5 + SH * 0.5)) * CFrame.Angles(0, math.rad(90), 0)
	)

	-- 2. Tapered Stem (4 stacked Classic Stud rows + Centered Golden Rim)
	local stemRows = {
		{ rw = 1.65, rh = 1.20, gw = 1.98, gh = 1.44, cy = 3.25 },
		{ rw = 2.05, rh = 1.20, gw = 2.38, gh = 1.18, cy = 4.45 },
		{ rw = 2.45, rh = 1.20, gw = 2.78, gh = 1.18, cy = 5.65 },
		{ rw = 2.85, rh = 1.25, gw = 3.18, gh = 1.50, cy = 6.875 },
	}
	for idx, r in stemRows do
		addRed("StemR_" .. idx, Vector3.new(r.rw * U, r.rh * U, D), CFrame.new(0, r.cy * U - CY, 0), false, true)
		addGold("RimR_" .. idx, Vector3.new(r.gw * U, r.gh * U, RIM_D), CFrame.new(0, r.cy * U - CY, 0), false, false)
	end

	-- 3 Proud Golden Crown Top Studs
	for idx, xMul in { -0.95, 0, 0.95 } do
		addGold(
			"TopStud_" .. idx,
			Vector3.new(SH, SR * 2, SR * 2),
			CFrame.new(xMul * U, 7.625 * U - CY + SH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			true,
			false
		)
	end

	-- 2 Glossy Front Highlight Studs
	addShine(
		"ShineTop",
		Vector3.new(SH, SR * 2, SR * 2),
		CFrame.new(-0.82 * U, 6.85 * U - CY, -(D * 0.5 + SH * 0.5)) * CFrame.Angles(0, math.rad(90), 0)
	)
	addShine(
		"ShineMid",
		Vector3.new(SH, SR * 2, SR * 2),
		CFrame.new(-0.64 * U, 5.65 * U - CY, -(D * 0.5 + SH * 0.5)) * CFrame.Angles(0, math.rad(90), 0)
	)

	local rig: ExclamationRig = {
		model = model,
		redParts = redParts,
		goldParts = goldParts,
		shineParts = shineParts,
	}

	StudExclamation.SetPivot(rig, CFrame.new())
	if parent then
		model.Parent = parent
	end
	return rig
end

function StudExclamation.SetPivot(rig: ExclamationRig, rootCF: CFrame)
	for _, entry in rig.redParts do
		entry.part.CFrame = rootCF * entry.localCF
	end
	for _, entry in rig.goldParts do
		entry.part.CFrame = rootCF * entry.localCF
	end
	for _, entry in rig.shineParts do
		entry.part.CFrame = rootCF * entry.localCF
	end
end

function StudExclamation.SetVisible(rig: ExclamationRig, visible: boolean, pulseAlpha: number?)
	local trans = visible and 0 or 1
	local p = math.clamp(pulseAlpha or 0, 0, 1)
	local redCol = HUNTER_RED:Lerp(Color3.fromRGB(255, 118, 56), p * 0.45)
	local goldCol = HUNTER_GOLD:Lerp(Color3.fromRGB(255, 248, 178), p * 0.5)

	for _, entry in rig.redParts do
		entry.part.Transparency = trans
		entry.part.Color = redCol
	end
	for _, entry in rig.goldParts do
		entry.part.Transparency = trans
		entry.part.Color = goldCol
	end
	for _, entry in rig.shineParts do
		entry.part.Transparency = trans
	end
end

return StudExclamation
