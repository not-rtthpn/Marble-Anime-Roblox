--!strict
-- Classic Roblox Stud Two-Handed Thai Marble Flick Rig (derived 1:1 from Sculta CAD assembly)
-- Ground origin = (marble.X, 0, marble.Z) facing horizontal aim direction (-Z = forward, +X = right, +Y = up).
-- Hovering marble center sits at local (0, hoverY, 0) where default hoverY = 2.10, marble radius = 0.50.

local StudFlickHands = {}

local SKIN_BASE = Color3.fromRGB(214, 152, 108)
local SKIN_LIGHT = Color3.fromRGB(224, 164, 120)
local SKIN_DARK = Color3.fromRGB(198, 138, 96)
local NAIL_COLOR = Color3.fromRGB(242, 214, 198)
local CUFF_NAVY = Color3.fromRGB(38, 44, 78)

export type HandRig = {
	model: Model,
	leftParts: { { part: Part, localCF: CFrame } },
	rightParts: { { part: Part, localCF: CFrame } },
	trimParts: { Part },
	indexProx: Part,
	indexDist: Part,
	indexNail: Part,
}

local function makeStudPart(parent: Instance, name: string, size: Vector3, color: Color3, studsOnTop: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Studs
	if studsOnTop then
		p.FrontSurface = Enum.SurfaceType.Studs
		p.BackSurface = Enum.SurfaceType.Studs
		p.LeftSurface = Enum.SurfaceType.Studs
		p.RightSurface = Enum.SurfaceType.Studs
	end
	p.BottomSurface = Enum.SurfaceType.Inlet
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.Parent = parent
	return p
end

function StudFlickHands.Create(parent: Instance?, accentColor: Color3?): HandRig
	local model = Instance.new("Model")
	model.Name = "StudFlickHands"

	local trimCol = accentColor or Color3.fromRGB(245, 48, 56)
	local leftParts: { { part: Part, localCF: CFrame } } = {}
	local rightParts: { { part: Part, localCF: CFrame } } = {}
	local trimParts: { Part } = {}

	local function addLeft(name: string, size: Vector3, color: Color3, studs: boolean, cf: CFrame): Part
		local p = makeStudPart(model, name, size, color, studs)
		table.insert(leftParts, { part = p, localCF = cf })
		return p
	end

	local function addRight(name: string, size: Vector3, color: Color3, studs: boolean, cf: CFrame): Part
		local p = makeStudPart(model, name, size, color, studs)
		table.insert(rightParts, { part = p, localCF = cf })
		return p
	end

	-- 1. LEFT HAND (Planted on ground Y = 0: Hollow O-Ring + Vertical Left Thumb Pillar + Sloped Navy Cuff)
	addLeft("LeftORing_Bottom", Vector3.new(1.18, 0.20, 1.04), SKIN_DARK, false, CFrame.new(-0.36, 0.10, 0.22))
	addLeft("LeftORing_Top", Vector3.new(1.18, 0.22, 1.04), SKIN_BASE, true, CFrame.new(-0.36, 0.77, 0.22))
	addLeft("LeftORing_Outer", Vector3.new(0.26, 0.46, 1.04), SKIN_DARK, false, CFrame.new(-0.82, 0.43, 0.22))
	addLeft("LeftORing_Inner", Vector3.new(0.38, 0.46, 1.04), SKIN_BASE, false, CFrame.new(0.04, 0.43, 0.22))

	-- Straight vertical Left Thumb Pillar supporting marble bottom (top at Y = 1.58, 0.02 clearance under Y = 1.60)
	addLeft("LeftThumb_Lower", Vector3.new(0.44, 0.48, 0.44), SKIN_BASE, false, CFrame.new(-0.04, 1.02, 0.06))
	addLeft("LeftThumb_Upper", Vector3.new(0.40, 0.34, 0.40), SKIN_LIGHT, true, CFrame.new(-0.02, 1.41, 0.04))
	addLeft("LeftThumb_Nail", Vector3.new(0.26, 0.20, 0.06), NAIL_COLOR, false, CFrame.new(-0.02, 1.42, 0.23))

	-- Left Wrist & Navy Hoodie Cuff
	local lwCF = CFrame.new(-1.04, 0.35, 1.02) * CFrame.Angles(0, math.rad(-32), 0)
	addLeft("LeftWrist", Vector3.new(0.84, 0.62, 0.90), SKIN_BASE, true, lwCF)
	local lcCF = CFrame.new(-1.48, 0.39, 1.70) * CFrame.Angles(math.rad(-4), math.rad(-32), 0)
	addLeft("LeftCuff", Vector3.new(1.04, 0.76, 0.92), CUFF_NAVY, true, lcCF)
	local lTrim = addLeft("LeftCuff_Trim", Vector3.new(0.98, 0.70, 0.14), trimCol, false, lcCF * CFrame.new(0, 0, -0.44))
	table.insert(trimParts, lTrim)

	-- 2. RIGHT HAND (Offsets relative to marble pocket pivot (0, 2.10, 0) so hand tilts naturally with aimPitch)
	-- Back of hand / Metacarpals
	local rpCF = CFrame.new(0.64, -0.27, 1.16)
		* CFrame.Angles(0, math.rad(16), 0)
		* CFrame.Angles(math.rad(14), 0, math.rad(6))
	addRight("RightPalm", Vector3.new(1.24, 0.54, 1.16), SKIN_BASE, true, rpCF)

	-- 3 Curled Fist Fingers (Middle, Ring, Pinky) visible side-by-side from front
	local rfRot = CFrame.Angles(0, math.rad(14), 0) * CFrame.Angles(math.rad(-10), 0, 0)
	addRight("RightFinger_Mid", Vector3.new(0.35, 0.66, 0.44), SKIN_DARK, false, CFrame.new(0.44, -0.44, 0.66) * rfRot)
	addRight("RightFinger_Ring", Vector3.new(0.34, 0.63, 0.44), SKIN_DARK, false, CFrame.new(0.80, -0.48, 0.74) * rfRot)
	addRight("RightFinger_Pinky", Vector3.new(0.32, 0.56, 0.42), SKIN_DARK, false, CFrame.new(1.14, -0.53, 0.82) * rfRot)

	-- Right Thumb bracing against vertical left thumb & lower-left rear of marble
	local rtCF = CFrame.new(-0.26, -0.40, 0.90)
		* CFrame.Angles(0, math.rad(-26), 0)
		* CFrame.Angles(math.rad(8), 0, math.rad(-8))
	addRight("RightThumb", Vector3.new(0.38, 0.36, 0.74), SKIN_LIGHT, true, rtCF)
	addRight("RightThumb_Nail", Vector3.new(0.24, 0.06, 0.22), NAIL_COLOR, false, rtCF * CFrame.new(0, 0.17, -0.20))

	-- Right Wrist & Navy Hoodie Cuff sloping downward toward viewer so camera sees marble & knuckles clearly
	local rwCF = CFrame.new(0.90, -0.53, 1.90)
		* CFrame.Angles(0, math.rad(18), 0)
		* CFrame.Angles(math.rad(18), 0, math.rad(4))
	addRight("RightWrist", Vector3.new(0.92, 0.58, 0.94), SKIN_BASE, true, rwCF)

	local rcCF = CFrame.new(1.16, -0.76, 2.64)
		* CFrame.Angles(0, math.rad(18), 0)
		* CFrame.Angles(math.rad(18), 0, math.rad(4))
	addRight("RightCuff", Vector3.new(1.10, 0.78, 0.96), CUFF_NAVY, true, rcCF)
	local rTrim = addRight("RightCuff_Trim", Vector3.new(1.04, 0.72, 0.14), trimCol, false, rcCF * CFrame.new(0, 0, -0.46))
	table.insert(trimParts, rTrim)

	-- 3. ARTICULATED RIGHT INDEX FINGER (Coils on charge, snaps straight out on flick!)
	local indexProx = makeStudPart(model, "RightIndex_Proximal", Vector3.new(0.36, 0.34, 0.56), SKIN_LIGHT, true)
	local indexDist = makeStudPart(model, "RightIndex_Distal", Vector3.new(0.34, 0.32, 0.54), SKIN_LIGHT, false)
	local indexNail = makeStudPart(model, "RightIndex_Nail", Vector3.new(0.24, 0.06, 0.22), NAIL_COLOR, false)

	local rig: HandRig = {
		model = model,
		leftParts = leftParts,
		rightParts = rightParts,
		trimParts = trimParts,
		indexProx = indexProx,
		indexDist = indexDist,
		indexNail = indexNail,
	}

	-- Default pose at origin so Studio Edit prefab looks ready immediately
	StudFlickHands.Pose(rig, Vector3.new(0, 2.1, 0), Vector3.new(0, 0, -1), math.rad(8), 0, 0, trimCol)

	if parent then
		model.Parent = parent
	end
	return rig
end

function StudFlickHands.SetVisible(rig: HandRig, visible: boolean)
	local targetParent = visible and rig.model or nil
	-- Use transparency toggle so parent hierarchy stays intact without instance churn
	local trans = visible and 0 or 1
	for _, item in rig.leftParts do
		item.part.Transparency = trans
	end
	for _, item in rig.rightParts do
		item.part.Transparency = trans
	end
	rig.indexProx.Transparency = trans
	rig.indexDist.Transparency = trans
	rig.indexNail.Transparency = trans
	local _ = targetParent
end

function StudFlickHands.Pose(
	rig: HandRig,
	marblePos: Vector3,
	flatDir: Vector3,
	pitchRad: number,
	chargeAlpha: number,
	snapAlpha: number,
	accentColor: Color3?
)
	local safeFlat = Vector3.new(flatDir.X, 0, flatDir.Z)
	if safeFlat.Magnitude < 0.001 then
		safeFlat = Vector3.new(0, 0, -1)
	else
		safeFlat = safeFlat.Unit
	end

	if accentColor then
		for _, tp in rig.trimParts do
			tp.Color = accentColor
		end
	end

	-- Compute actual terrain surface height under the hovering marble (default hover center = groundY + 2.10)
	local groundY = math.clamp(marblePos.Y - 2.10, -0.55, 2.2)
	local groundOrigin = Vector3.new(marblePos.X, groundY, marblePos.Z)
	local baseCF = CFrame.lookAt(groundOrigin, groundOrigin + safeFlat)

	-- Bottom Left Hand stays planted firmly on the dirt floor (including on mounds or inside dips)
	for _, item in rig.leftParts do
		item.part.CFrame = baseCF * item.localCF
	end

	-- Top Right Hand pivots smoothly around the hovering marble pocket with aimPitch
	local pocketCF = baseCF * CFrame.new(0, marblePos.Y - groundY, 0) * CFrame.Angles(pitchRad * 0.42, 0, 0)
	for _, item in rig.rightParts do
		item.part.CFrame = pocketCF * item.localCF
	end

	-- Articulated Right Index Finger:
	-- Cocked (snap=0): proximal reaches behind marble, distal curls down (-78 deg) cradling marble back (Z >= +0.56).
	-- Charging (charge=0..1): pulls back +0.12 Z and coils tighter.
	-- Flick Snap (snap=0..1): swings up to +38 deg and straightens distal joint to 0 deg (Photo 1 straight flick!).
	local charge = math.clamp(chargeAlpha, 0, 1) * (1 - math.clamp(snapAlpha, 0, 1))
	local snap = math.clamp(snapAlpha, 0, 1)

	local knucklePos = Vector3.new(0.14, -0.10, 1.22 + charge * 0.12 - snap * 0.18)
	local proxPitch = math.rad(14 - charge * 14 + snap * 26) -- +14 deg cocked -> 0 coiled -> +40 deg straight flick
	local proxYaw = math.rad(6 - snap * 4)
	local knuckleCF = pocketCF * CFrame.new(knucklePos) * CFrame.Angles(proxPitch, proxYaw, 0)

	local proxLen = 0.56
	rig.indexProx.CFrame = knuckleCF * CFrame.new(0, 0, -proxLen * 0.5)

	local jointCF = knuckleCF * CFrame.new(0, 0, -proxLen + 0.06)
	local distBend = math.rad(-82 - charge * 14) * (1 - snap) -- curled down behind marble -> straight 0 deg on snap!
	local distLen = 0.54
	local distCF = jointCF * CFrame.Angles(distBend, 0, 0) * CFrame.new(0, 0, -distLen * 0.5)
	rig.indexDist.CFrame = distCF
	rig.indexNail.CFrame = distCF * CFrame.new(0, 0.15, -0.12)
end

return StudFlickHands