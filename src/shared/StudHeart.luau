--!strict
-- Classic Roblox Stud Heart 3D Model (derived 1:1 from Sculta assets/StudHeart.sculta)
-- Local origin = geometric center (0, 0, 0), front faces -Z, +Y = up, +X = right.

local StudHeart = {}

local ACTIVE_RED = Color3.fromRGB(250, 46, 70)
local ACTIVE_SHINE = Color3.fromRGB(255, 208, 218)
local LOST_GREY = Color3.fromRGB(82, 76, 78)
local LOST_SHINE = Color3.fromRGB(128, 120, 122)

local U = 0.16
local D = 0.22
local SR = 0.048
local SH = 0.034
local CENTER_Z = 3.0 * U

local ROW_BARS = {
	{ 0, 0, 0 },
	{ -1, 1, 1 },
	{ -2, 2, 2 },
	{ -3, 3, 3 },
	{ -3, 3, 4 },
	{ -2, -1, 5 },
	{ 1, 2, 5 },
}

local TOP_STUD_CELLS = {
	{ -2, 5 }, { -1, 5 }, { 1, 5 }, { 2, 5 },
	{ -3, 4 }, { 0, 4 }, { 3, 4 },
}

local FRONT_STUD_CELLS = {
	{ -2, 5 }, { -1, 5 }, { 1, 5 }, { 2, 5 },
	{ -3, 4 }, { -1, 4 }, { 0, 4 }, { 1, 4 }, { 2, 4 }, { 3, 4 },
	{ -3, 3 }, { -2, 3 }, { -1, 3 }, { 0, 3 }, { 1, 3 }, { 2, 3 }, { 3, 3 },
	{ -2, 2 }, { -1, 2 }, { 0, 2 }, { 1, 2 }, { 2, 2 },
	{ -1, 1 }, { 0, 1 }, { 1, 1 },
	{ 0, 0 },
}

export type HeartRig = {
	model: Model,
	bodyParts: { { part: BasePart, localCF: CFrame } },
	shinePart: BasePart,
	shineLocalCF: CFrame,
	active: boolean,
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

function StudHeart.Create(parent: Instance?, scale: number?, detailStuds: boolean?): HeartRig
	local s = scale or 1.0
	local model = Instance.new("Model")
	model.Name = "StudHeart"

	local bodyParts: { { part: BasePart, localCF: CFrame } } = {}

	for idx, bar in ROW_BARS do
		local ix0, ix1, iz = bar[1], bar[2], bar[3]
		local sx = (ix1 - ix0 + 1) * U * s
		local sy = U * s
		local sz = D * s
		local lx = ((ix0 + ix1) * 0.5) * U * s
		local ly = ((iz + 0.5) * U - CENTER_Z) * s
		local part = makePart(model, "HeartBar_" .. idx, Vector3.new(sx, sy, sz), ACTIVE_RED, false, true)
		table.insert(bodyParts, { part = part, localCF = CFrame.new(lx, ly, 0) })
	end

	for idx, cell in TOP_STUD_CELLS do
		local ix, iz = cell[1], cell[2]
		local lx = ix * U * s
		local ly = ((iz + 1) * U - CENTER_Z + (SH * 0.5 - 0.005)) * s
		local cf = CFrame.new(lx, ly, 0) * CFrame.Angles(0, 0, math.rad(90))
		local part = makePart(model, "TopStud_" .. idx, Vector3.new(SH * s, SR * 2 * s, SR * 2 * s), ACTIVE_RED, true, false)
		table.insert(bodyParts, { part = part, localCF = cf })
	end

	if detailStuds then
		for idx, cell in FRONT_STUD_CELLS do
			local ix, iz = cell[1], cell[2]
			local lx = ix * U * s
			local ly = ((iz + 0.5) * U - CENTER_Z) * s
			local lz = -(D * 0.5 + SH * 0.5 - 0.005) * s
			local cf = CFrame.new(lx, ly, lz) * CFrame.Angles(0, math.rad(90), 0)
			local part = makePart(model, "FrontStud_" .. idx, Vector3.new(SH * s, SR * 2 * s, SR * 2 * s), ACTIVE_RED, true, false)
			table.insert(bodyParts, { part = part, localCF = cf })
		end
	end

	local shineCF = CFrame.new(-2 * U * s, (4.5 * U - CENTER_Z) * s, -(D * 0.5 + SH * 0.5 + 0.002) * s)
		* CFrame.Angles(0, math.rad(90), 0)
	local shinePart = makePart(model, "HeartShine", Vector3.new(SH * s, SR * 2 * s, SR * 2 * s), ACTIVE_SHINE, true, false)

	local rig: HeartRig = {
		model = model,
		bodyParts = bodyParts,
		shinePart = shinePart,
		shineLocalCF = shineCF,
		active = true,
	}

	StudHeart.SetPivot(rig, CFrame.new())
	if parent then
		model.Parent = parent
	end
	return rig
end

function StudHeart.SetPivot(rig: HeartRig, rootCF: CFrame)
	for _, entry in rig.bodyParts do
		entry.part.CFrame = rootCF * entry.localCF
	end
	rig.shinePart.CFrame = rootCF * rig.shineLocalCF
end

function StudHeart.SetState(rig: HeartRig, visible: boolean, active: boolean, flashAlpha: number?)
	rig.active = active
	local f = flashAlpha or 0
	local bodyCol: Color3
	local shineCol: Color3
	local trans: number
	if active then
		bodyCol = ACTIVE_RED:Lerp(Color3.new(1, 1, 1), f * 0.85)
		shineCol = ACTIVE_SHINE:Lerp(Color3.new(1, 1, 1), f)
		trans = 0
	else
		bodyCol = LOST_GREY:Lerp(Color3.fromRGB(255, 110, 110), f * 0.65)
		shineCol = LOST_SHINE
		trans = 0.68
	end

	local finalTrans = visible and trans or 1
	for _, entry in rig.bodyParts do
		entry.part.Color = bodyCol
		entry.part.Transparency = finalTrans
	end
	rig.shinePart.Color = shineCol
	rig.shinePart.Transparency = visible and (active and 0 or 0.78) or 1
end

return StudHeart