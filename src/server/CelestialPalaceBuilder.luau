--!strict
-- CelestialPalaceBuilder (4x GRAND EDITION): 224x184 Floating Thai Celestial Palace on Clouds (~186 studs tall!)
-- Features: 14-step Grand Staircase w/ Mid-Landing, Walkable 5-Door Royal Throne Hall,
-- Walkable Twin Interior Stairs -> Open 2nd-Floor Viewing Balcony, Giant Sacred Marble Altar,
-- 4 Interactive Royal Seats, 7 Soaring Spires, 2-Layer Stud Clouds, 4 Floating Sky Islets.
-- Crisp Sculpted Block Contrast Palette + 0 Overlaps & 0 Z-Fighting!

local CelestialPalaceBuilder = {}

local PEARL_WHITE = Color3.fromRGB(196, 192, 206)
local MARBLE_SOFT = Color3.fromRGB(168, 162, 184)
local CLOUD_WHITE = Color3.fromRGB(230, 234, 244)
local CLOUD_TINT = Color3.fromRGB(178, 172, 206)
local THAI_GOLD = Color3.fromRGB(196, 142, 32)
local GOLD_DEEP = Color3.fromRGB(166, 112, 18)
local ROOF_SKY = Color3.fromRGB(34, 134, 212)
local ROOF_SKY_LIGHT = Color3.fromRGB(64, 168, 232)
local ROOF_AMETHYST = Color3.fromRGB(118, 76, 206)
local LOTUS_ROSE = Color3.fromRGB(224, 126, 168)
local CARPET_RED = Color3.fromRGB(168, 34, 52)
local CRYSTAL_CYAN = Color3.fromRGB(72, 206, 255)
local CRYSTAL_VIOLET = Color3.fromRGB(174, 114, 255)
local PORTAL_GLOW = Color3.fromRGB(255, 196, 64)
local PORTAL_FRAME = Color3.fromRGB(68, 44, 26)
local SPIRE_ORB = Color3.fromRGB(230, 194, 255)

local function makeStudPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	canCollide: boolean?,
	material: Enum.Material?,
	allSidesStuds: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Plastic
	if p.Material == Enum.Material.Plastic then
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Inlet
		if allSidesStuds then
			p.FrontSurface = Enum.SurfaceType.Studs
			p.BackSurface = Enum.SurfaceType.Studs
			p.LeftSurface = Enum.SurfaceType.Studs
			p.RightSurface = Enum.SurfaceType.Studs
		else
			p.FrontSurface = Enum.SurfaceType.Smooth
			p.BackSurface = Enum.SurfaceType.Smooth
			p.LeftSurface = Enum.SurfaceType.Smooth
			p.RightSurface = Enum.SurfaceType.Smooth
		end
	else
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
	end
	p.Anchored = true
	p.CanCollide = (canCollide ~= false)
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = (p.Material ~= Enum.Material.Neon)
	p.Parent = parent
	return p
end

local function addBox(
	parent: Instance,
	origin: Vector3,
	name: string,
	sx: number,
	sy: number,
	sz: number,
	x: number,
	yb: number,
	z: number,
	col: Color3,
	canCollide: boolean?,
	mat: Enum.Material?,
	allSides: boolean?
): Part
	return makeStudPart(
		parent,
		name,
		Vector3.new(sx, sy, sz),
		CFrame.new(origin.X + x, origin.Y + yb + sy * 0.5, origin.Z + z),
		col,
		canCollide,
		mat,
		allSides
	)
end

local function addFlushRim(
	parent: Instance,
	origin: Vector3,
	namePrefix: string,
	innerW: number,
	innerD: number,
	thick: number,
	h: number,
	cx: number,
	yb: number,
	cz: number,
	col: Color3,
	canCollide: boolean?
)
	local outerW = innerW + thick * 2
	addBox(parent, origin, namePrefix .. "_N", outerW, h, thick, cx, yb, cz - (innerD + thick) * 0.5, col, canCollide, Enum.Material.Plastic, true)
	addBox(parent, origin, namePrefix .. "_S", outerW, h, thick, cx, yb, cz + (innerD + thick) * 0.5, col, canCollide, Enum.Material.Plastic, true)
	addBox(parent, origin, namePrefix .. "_W", thick, h, innerD, cx - (innerW + thick) * 0.5, yb, cz, col, canCollide, Enum.Material.Plastic, true)
	addBox(parent, origin, namePrefix .. "_E", thick, h, innerD, cx + (innerW + thick) * 0.5, yb, cz, col, canCollide, Enum.Material.Plastic, true)
end

local function addFlushLotusLayer(
	parent: Instance,
	origin: Vector3,
	prefix: string,
	coreW: number,
	petalSpan: number,
	petalOut: number,
	yb: number,
	h: number,
	cz: number,
	col: Color3
)
	addBox(parent, origin, prefix .. "_Center", coreW, h, coreW, 0, yb, cz, col, false, Enum.Material.Plastic, false)
	addBox(parent, origin, prefix .. "_N", petalSpan, h, petalOut, 0, yb, cz - (coreW + petalOut) * 0.5, col, false, Enum.Material.Plastic, false)
	addBox(parent, origin, prefix .. "_S", petalSpan, h, petalOut, 0, yb, cz + (coreW + petalOut) * 0.5, col, false, Enum.Material.Plastic, false)
	addBox(parent, origin, prefix .. "_W", petalOut, h, petalSpan, -(coreW + petalOut) * 0.5, yb, cz, col, false, Enum.Material.Plastic, false)
	addBox(parent, origin, prefix .. "_E", petalOut, h, petalSpan, (coreW + petalOut) * 0.5, yb, cz, col, false, Enum.Material.Plastic, false)
end

local function buildThaiSpire(parent: Instance, origin: Vector3, cx: number, yb: number, cz: number, w: number, hScale: number, hasCrystal: boolean?)
	local curY = yb
	local steps = {
		{ wf = 1.00, h = 3.2 },
		{ wf = 0.78, h = 3.8 },
		{ wf = 0.58, h = 4.2 },
		{ wf = 0.42, h = 4.6 },
		{ wf = 0.28, h = 5.2 },
		{ wf = 0.16, h = 6.6 },
		{ wf = 0.09, h = 5.6 },
	}
	for i, st in ipairs(steps) do
		local bw = math.max(1.0, w * st.wf)
		local bh = st.h * hScale
		local col = (i % 2 == 1) and THAI_GOLD or GOLD_DEEP
		addBox(parent, origin, "SpireTier_" .. i, bw, bh, bw, cx, curY, cz, col, false, Enum.Material.Plastic, true)
		curY += bh
	end
	if hasCrystal then
		local orbSz = math.max(2.2, w * 0.22)
		addBox(parent, origin, "SpireCrystal", orbSz, orbSz * 1.45, orbSz, cx, curY + 0.05, cz, SPIRE_ORB, false, Enum.Material.Neon, false)
	end
end

local function buildThaiGableGold(parent: Instance, origin: Vector3, cx: number, yb: number, cz: number, w: number, depth: number)
	local tiers = {
		{ wf = 1.00, h = 1.8 },
		{ wf = 0.78, h = 2.1 },
		{ wf = 0.56, h = 2.1 },
		{ wf = 0.36, h = 2.1 },
		{ wf = 0.20, h = 2.2 },
		{ wf = 0.09, h = 3.5 },
	}
	local curY = yb
	for i, t in ipairs(tiers) do
		local bw = math.max(1.1, w * t.wf)
		addBox(parent, origin, "Gable_" .. i, bw, t.h, depth, cx, curY, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
		curY += t.h
	end
	local tipW = math.min(1.6, w * 0.10)
	local tipOffset = w * 0.5 - tipW * 0.5
	addBox(parent, origin, "ChofaL", tipW, 2.8, depth, cx - tipOffset, yb + 1.8, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "ChofaR", tipW, 2.8, depth, cx + tipOffset, yb + 1.8, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
end

local function buildSteppedRoof(parent: Instance, origin: Vector3, cx: number, yb: number, cz: number, wx: number, wz: number, tiers: number, stepH: number, col: Color3): number
	for i = 0, tiers - 1 do
		local fX = 1.0 - i * 0.14
		local fZ = 1.0 - i * 0.12
		local shade = (i % 2 == 0) and col or col:Lerp(ROOF_SKY_LIGHT, 0.22)
		addBox(parent, origin, "RoofTier_" .. i, wx * fX, stepH, wz * fZ, cx, yb + i * stepH, cz, shade, false, Enum.Material.Plastic, false)
	end
	return yb + tiers * stepH
end

local function buildCornerPillar(parent: Instance, origin: Vector3, cx: number, yb: number, cz: number)
	addBox(parent, origin, "PillarBase", 4.6, 1.2, 4.6, cx, yb, cz, THAI_GOLD, true, Enum.Material.Plastic, true)
	addBox(parent, origin, "PillarShaft", 3.4, 7.6, 3.4, cx, yb + 1.2, cz, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(parent, origin, "PillarCap", 4.4, 1.2, 4.4, cx, yb + 8.8, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "PillarBud1", 2.6, 2.6, 2.6, cx, yb + 10.0, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "PillarBud2", 1.3, 2.8, 1.3, cx, yb + 12.6, cz, PORTAL_GLOW, false, Enum.Material.Neon, false)
end

local function buildWingPavilion(parent: Instance, origin: Vector3, cx: number, yb: number, cz: number, spanX: number, spanZ: number, colH: number, isGrand: boolean)
	local ox, oz = spanX * 0.42, spanZ * 0.42
	local colW = isGrand and 3.0 or 2.2
	for _, sx in { -ox, ox } do
		for _, sz in { -oz, oz } do
			addBox(parent, origin, "PavColBase", colW + 1.2, 1.2, colW + 1.2, cx + sx, yb, cz + sz, THAI_GOLD, true, Enum.Material.Plastic, true)
			addBox(parent, origin, "PavCol", colW, colH, colW, cx + sx, yb + 1.2, cz + sz, PEARL_WHITE, true, Enum.Material.Plastic, true)
			addBox(parent, origin, "PavColCap", colW + 1.0, 1.0, colW + 1.0, cx + sx, yb + 1.2 + colH, cz + sz, THAI_GOLD, false, Enum.Material.Plastic, true)
		end
	end
	local beamY = yb + 2.2 + colH
	addBox(parent, origin, "PavBeam", spanX + 2.2, 1.8, spanZ + 2.2, cx, beamY, cz, PEARL_WHITE, false, Enum.Material.Plastic, true)
	local rimY = beamY + 1.8
	addBox(parent, origin, "PavGoldRim", spanX + 3.6, 1.0, spanZ + 3.6, cx, rimY, cz, THAI_GOLD, false, Enum.Material.Plastic, true)

	local roofStartY = rimY + 1.0
	local tiers = isGrand and 4 or 3
	local stepH = isGrand and 2.8 or 2.2
	local topRoofY = buildSteppedRoof(parent, origin, cx, roofStartY, cz, spanX + 5.0, spanZ + 5.0, tiers, stepH, ROOF_SKY)
	if isGrand then
		addBox(parent, origin, "PavAmethystBand", spanX * 0.56, 1.8, spanZ * 0.56, cx, topRoofY, cz, ROOF_AMETHYST, false, Enum.Material.Plastic, false)
		topRoofY += 1.8
	end
	local gableZ = cz + (spanZ + 5.0) * 0.5 + 1.2
	buildThaiGableGold(parent, origin, cx, roofStartY, gableZ, spanX * 0.50, 2.0)
	buildThaiSpire(parent, origin, cx, topRoofY, cz, isGrand and 11.5 or 7.6, isGrand and 0.92 or 0.68, isGrand)
end

local function buildFloatingSkyIslet(parent: Instance, origin: Vector3, cx: number, cy: number, cz: number, s: number)
	addBox(parent, origin, "IsletDeck", 18 * s, 3.8 * s, 18 * s, cx, cy, cz, PEARL_WHITE, false, Enum.Material.Plastic, true)
	addFlushRim(parent, origin, "IsletGoldRim", 18 * s, 18 * s, 1.0 * s, 1.6 * s, cx, cy + 1.8 * s, cz, THAI_GOLD, false)
	addBox(parent, origin, "IsletUnder1", 12.6 * s, 4.8 * s, 12.6 * s, cx, cy - 4.8 * s, cz, MARBLE_SOFT, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "IsletUnder2", 7.4 * s, 5.4 * s, 7.4 * s, cx, cy - 10.2 * s, cz, CRYSTAL_VIOLET, false, Enum.Material.Neon, false)
	addBox(parent, origin, "IsletUnder3", 3.2 * s, 5.2 * s, 3.2 * s, cx, cy - 15.4 * s, cz, CRYSTAL_CYAN, false, Enum.Material.Neon, false)
	addBox(parent, origin, "IsletShrine", 11 * s, 8.4 * s, 11 * s, cx, cy + 3.8 * s, cz, PEARL_WHITE, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "IsletRoof", 13.4 * s, 2.6 * s, 13.4 * s, cx, cy + 12.2 * s, cz, ROOF_SKY, false, Enum.Material.Plastic, false)
	buildThaiSpire(parent, origin, cx, cy + 14.8 * s, cz, 9.0 * s, 0.65 * s, true)
end

function CelestialPalaceBuilder.Build(structFolder: Folder, origin: Vector3)
	-- =========================================================================
	-- 1. 4x AREA FLOATING ISLAND DECK (224 x 184 studs! X[-112..112], Z[-116..68], Y[-4.5..0.0])
	-- =========================================================================
	addBox(structFolder, origin, "MainPlazaDeck", 224, 4.5, 184, 0, -4.5, -24, PEARL_WHITE, true, Enum.Material.Plastic, false)
	-- Flush outer gold skirt below Y = -0.5 (South gap X[-11..11] for Cloud Bridge!)
	addBox(structFolder, origin, "DeckGoldRim_N", 228.0, 2.6, 2.0, 0, -3.5, -117.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "DeckGoldRim_W", 2.0, 2.6, 184.0, -113.0, -3.5, -24.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "DeckGoldRim_E", 2.0, 2.6, 184.0, 113.0, -3.5, -24.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "DeckGoldRim_SL", 103.0, 2.6, 2.0, -62.5, -3.5, 69.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "DeckGoldRim_SR", 103.0, 2.6, 2.0, 62.5, -3.5, 69.0, THAI_GOLD, false, Enum.Material.Plastic, true)

	-- Stepped floating underside terraces (stacked flush below Y = -4.5!)
	addBox(structFolder, origin, "IslandUnder1", 184, 8.0, 148, 0, -12.5, -24, MARBLE_SOFT, false, Enum.Material.Plastic, true)
	addFlushRim(structFolder, origin, "Under1Gold", 184, 148, 1.8, 2.0, 0, -9.5, -24, THAI_GOLD, false)
	addBox(structFolder, origin, "IslandUnder2", 136, 10.0, 108, 0, -22.5, -24, PEARL_WHITE, false, Enum.Material.Plastic, true)
	addFlushRim(structFolder, origin, "Under2Gold", 136, 108, 1.8, 2.0, 0, -19.0, -24, THAI_GOLD, false)
	addBox(structFolder, origin, "IslandUnder3", 88, 11.5, 68, 0, -34.0, -24, MARBLE_SOFT, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "IslandUnder4", 44, 12.5, 36, 0, -46.5, -24, PEARL_WHITE, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "IslandBottomFinial", 12.0, 13.0, 12.0, 0, -59.5, -24, THAI_GOLD, false, Enum.Material.Plastic, true)

	-- Crystal stalactites hanging cleanly BELOW the terrace undersides
	for _, cp in {
		{ -76, -33.0, 34, 18, CRYSTAL_CYAN },
		{ 76, -33.0, 34, 18, CRYSTAL_CYAN },
		{ -76, -33.0, -82, 18, CRYSTAL_CYAN },
		{ 76, -33.0, -82, 18, CRYSTAL_CYAN },
		{ 0, -40.5, 36, 17, CRYSTAL_VIOLET },
		{ -86, -31.5, -24, 16, CRYSTAL_VIOLET },
		{ 86, -31.5, -24, 16, CRYSTAL_VIOLET },
		{ -36, -51.0, -48, 17, CRYSTAL_CYAN },
		{ 36, -51.0, -48, 17, CRYSTAL_CYAN },
		{ -36, -51.0, 4, 17, CRYSTAL_VIOLET },
		{ 36, -51.0, 4, 17, CRYSTAL_VIOLET },
	} do
		addBox(structFolder, origin, "CrystalSpike", 7.6, cp[4], 7.6, cp[1], cp[2], cp[3], cp[5], false, Enum.Material.Neon, false)
	end

	-- =========================================================================
	-- 2. GRAND 2-RING ROYAL LOTUS MEDALLION COURTYARD (56 studs wide! Z = +30.0)
	-- =========================================================================
	local lz = 30.0
	addFlushLotusLayer(structFolder, origin, "LotusGold", 46.0, 32.0, 4.4, 0.00, 0.05, lz, THAI_GOLD)
	addFlushLotusLayer(structFolder, origin, "LotusSky", 39.0, 27.0, 3.8, 0.05, 0.05, lz, ROOF_SKY_LIGHT)
	addFlushLotusLayer(structFolder, origin, "LotusRose", 28.0, 19.0, 3.2, 0.10, 0.05, lz, LOTUS_ROSE)
	addFlushLotusLayer(structFolder, origin, "LotusInGold", 16.0, 10.5, 2.0, 0.15, 0.05, lz, THAI_GOLD)
	addBox(structFolder, origin, "LotusCoreSky", 10.5, 0.05, 10.5, 0, 0.20, lz, ROOF_SKY, false, Enum.Material.Plastic, false)

	-- Ceremonial Carpet cleanly between the 2-6 Queue Pad (Z_min = -13.5) and Grand Stairs (Z = -24.0)
	addBox(structFolder, origin, "StairWelcomeGold", 24.0, 0.04, 6.0, 0, 0.00, -20.0, THAI_GOLD, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "StairWelcomeIn", 20.0, 0.04, 4.8, 0, 0.04, -20.0, MARBLE_SOFT, false, Enum.Material.Plastic, false)

	-- =========================================================================
	-- 3. FLUSH PERIMETER CURBS & LOTUS-BUD PILLARS (Split cleanly between pillars — 0 overlaps!)
	-- =========================================================================
	local pillarCoords = {
		{ -109.7, 65.7 }, { 109.7, 65.7 },
		{ -109.7, -113.7 }, { 109.7, -113.7 },
		{ -52.0, 65.7 }, { 52.0, 65.7 },
		{ -13.3, 65.7 }, { 13.3, 65.7 },
		{ -109.7, 14.0 }, { 109.7, 14.0 },
		{ -109.7, -50.0 }, { 109.7, -50.0 },
		{ -52.0, -113.7 }, { 52.0, -113.7 },
	}
	for _, pp in ipairs(pillarCoords) do
		buildCornerPillar(structFolder, origin, pp[1], 0.0, pp[2])
	end

	local function addCurbX(name: string, x1: number, x2: number, z: number)
		local len = math.abs(x2 - x1) - 4.6
		if len <= 0.5 then return end
		local cx = (x1 + x2) * 0.5
		addBox(structFolder, origin, name, len, 2.0, 2.6, cx, 0.0, z, PEARL_WHITE, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, name .. "_Gold", len, 0.55, 2.9, cx, 2.0, z, THAI_GOLD, false, Enum.Material.Plastic, true)
	end
	local function addCurbZ(name: string, z1: number, z2: number, x: number)
		local len = math.abs(z2 - z1) - 4.6
		if len <= 0.5 then return end
		local cz = (z1 + z2) * 0.5
		addBox(structFolder, origin, name, 2.6, 2.0, len, x, 0.0, cz, PEARL_WHITE, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, name .. "_Gold", 2.9, 0.55, len, x, 2.0, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
	end

	addCurbX("CurbN1", -109.7, -52.0, -113.7)
	addCurbX("CurbN2", -52.0, 52.0, -113.7)
	addCurbX("CurbN3", 52.0, 109.7, -113.7)
	addCurbX("CurbS1", -109.7, -52.0, 65.7)
	addCurbX("CurbS2", -52.0, -13.3, 65.7)
	addCurbX("CurbS3", 13.3, 52.0, 65.7)
	addCurbX("CurbS4", 52.0, 109.7, 65.7)
	addCurbZ("CurbW1", -113.7, -50.0, -109.7)
	addCurbZ("CurbW2", -50.0, 14.0, -109.7)
	addCurbZ("CurbW3", 14.0, 65.7, -109.7)
	addCurbZ("CurbE1", -113.7, -50.0, 109.7)
	addCurbZ("CurbE2", -50.0, 14.0, 109.7)
	addCurbZ("CurbE3", 14.0, 65.7, 109.7)

	-- =========================================================================
	-- 4. GRAND ROYAL 14-STEP STAIRCASE w/ MID-LANDING & UPPER PALACE TERRACE
	-- Terrace spans X[-74..74], Z[-110..-48], Y[0..14.0]
	-- =========================================================================
	addBox(structFolder, origin, "PalaceTerrace", 148, 14.0, 62, 0, 0.0, -79.0, PEARL_WHITE, true, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "TerraceRim_W", 1.5, 2.0, 62.0, -74.75, 11.2, -79.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "TerraceRim_E", 1.5, 2.0, 62.0, 74.75, 11.2, -79.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "TerraceRim_FL", 44.5, 2.0, 1.5, -51.75, 11.2, -47.25, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "TerraceRim_FR", 44.5, 2.0, 1.5, 51.75, 11.2, -47.25, THAI_GOLD, false, Enum.Material.Plastic, true)

	-- Lower 7 steps (Z = -24.0 -> -34.5, Y = 0 -> 7.0, 1.0 rise x 1.5 run)
	for s = 1, 7 do
		local stepH = s * 1.0
		local stepZ = -24.75 - (s - 1) * 1.5
		addBox(structFolder, origin, "RoyalStepL_" .. s, 50.0, stepH, 1.5, 0, 0.0, stepZ, (s % 2 == 1) and PEARL_WHITE or MARBLE_SOFT, true, Enum.Material.Plastic, false)
	end
	-- Grand Mid-Landing (Z = -34.5 -> -38.5, Y = 0..7.0)
	addBox(structFolder, origin, "StairMidLanding", 52.0, 7.0, 4.0, 0, 0.0, -36.5, PEARL_WHITE, true, Enum.Material.Plastic, false)
	-- Upper 7 steps (Z = -38.5 -> -48.0, Y = 7.0 -> 14.0, 1.0 rise x 1.35 run)
	for s = 1, 7 do
		local stepH = 7.0 + s * 1.0
		local stepZ = -39.175 - (s - 1) * 1.35
		addBox(structFolder, origin, "RoyalStepU_" .. s, 50.0, stepH, 1.35, 0, 0.0, stepZ, (s % 2 == 1) and MARBLE_SOFT or PEARL_WHITE, true, Enum.Material.Plastic, false)
	end

	-- Twin Giant Golden Naga Balustrades flanking the 14-step staircase (X = ±27.8)
	for _, side in { -1, 1 } do
		local bx = side * 27.8
		addBox(structFolder, origin, "NagaHeadBase", 4.4, 6.2, 4.2, bx, 0.0, -21.9, THAI_GOLD, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "NagaHeadCrest", 2.4, 3.4, 2.4, bx, 6.2, -21.9, PORTAL_GLOW, false, Enum.Material.Neon, false)
		for s = 1, 8 do
			addBox(structFolder, origin, "NagaRail_" .. s, 3.4, 3.6 + s * 1.55, 3.0, bx, 0.0, -25.5 - (s - 1) * 3.0, THAI_GOLD, true, Enum.Material.Plastic, true)
		end
	end

	-- =========================================================================
	-- 5. MONUMENTAL 3-STORY WALKABLE GRAND CELESTIAL PALACE (~186 studs tall!)
	-- Centered at X = 0, Z = -84.0, Base Y = 14.0
	-- =========================================================================
	local pY = 14.0
	local pZ = -84.0
	local wallT = 3.0
	local hallH = 30.0
	local doorH = 14.0
	local mainDoorH = 20.0
	local hallBackZ = pZ - 24.0 -- -108.0
	local hallFrontZ = pZ + 24.0 -- -60.0
	local porchFrontZ = pZ + 36.0 -- -48.0

	-- Outer Throne Hall Walls (Back Z[-108..-105], West X[-58..-55], East X[55..58])
	addBox(structFolder, origin, "PalaceWallBack", 116.0, hallH, wallT, 0, pY, hallBackZ + wallT * 0.5, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PalaceWallW", wallT, hallH, 42.0, -58.0 + wallT * 0.5, pY, pZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PalaceWallE", wallT, hallH, 42.0, 58.0 - wallT * 0.5, pY, pZ, PEARL_WHITE, true, Enum.Material.Plastic, true)

	-- Ceiling / 2nd-Floor Slab (Y = pY + 28.0 .. pY + 30.0) with 2 clean openings for the Twin Interior Stairwells (X = ±45, Z = -94..-76)!
	-- Center Ceiling (X[-38..+38], Z[-105..-63])
	addBox(structFolder, origin, "PalaceCeilingCenter", 76.0, 2.0, 42.0, 0, pY + 28.0, pZ, MARBLE_SOFT, true, Enum.Material.Plastic, false)
	-- West/East Front & Back Ceiling strips flanking the stairwells (Z[-105..-94] and Z[-76..-63])
	for _, side in { -1, 1 } do
		local sx = side * 46.5
		addBox(structFolder, origin, "PalaceCeilingRear", 17.0, 2.0, 11.0, sx, pY + 28.0, -99.5, MARBLE_SOFT, true, Enum.Material.Plastic, false)
		addBox(structFolder, origin, "PalaceCeilingFront", 17.0, 2.0, 13.0, sx, pY + 28.0, -69.5, MARBLE_SOFT, true, Enum.Material.Plastic, false)
		-- Outer strip outside stairwell (X = ±52.5..55.0)
		addBox(structFolder, origin, "PalaceCeilingOuter", 5.0, 2.0, 18.0, side * 52.5, pY + 28.0, -85.0, MARBLE_SOFT, true, Enum.Material.Plastic, false)
	end

	-- Front Hall Wall (Z[-63..-60]) with 5 HUGE OPEN WALKABLE ARCHWAYS!
	-- Openings: [-48.5..-39.5] (9w), [-31.0..-22.0] (9w), [-15.0..+15.0] (30w center porch passage), [22.0..31.0] (9w), [39.5..48.5] (9w)
	local frontZ = hallFrontZ - wallT * 0.5
	addBox(structFolder, origin, "FrontWall_WL", 9.5, hallH, wallT, -53.25, pY, frontZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "FrontWall_WM", 8.5, hallH, wallT, -35.25, pY, frontZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "FrontWall_WI", 7.0, hallH, wallT, -18.50, pY, frontZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "FrontWall_EI", 7.0, hallH, wallT, 18.50, pY, frontZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "FrontWall_EM", 8.5, hallH, wallT, 35.25, pY, frontZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "FrontWall_ER", 9.5, hallH, wallT, 53.25, pY, frontZ, PEARL_WHITE, true, Enum.Material.Plastic, true)

	for _, dx in { -44.0, -26.5, 26.5, 44.0 } do
		addBox(structFolder, origin, "SideDoorLintel", 9.0, hallH - doorH, wallT, dx, pY + doorH, frontZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "SideFrameL", 0.8, doorH, 0.8, dx - 4.9, pY, hallFrontZ + 0.4, PORTAL_FRAME, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "SideFrameR", 0.8, doorH, 0.8, dx + 4.9, pY, hallFrontZ + 0.4, PORTAL_FRAME, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "SideFrameT", 10.6, 1.1, 0.8, dx, pY + doorH, hallFrontZ + 0.4, THAI_GOLD, false, Enum.Material.Plastic, true)
	end
	addBox(structFolder, origin, "CenterPassLintel", 30.0, hallH - mainDoorH, wallT, 0, pY + mainDoorH, frontZ, PEARL_WHITE, true, Enum.Material.Plastic, true)

	-- Hollow Walkable Grand Porch (X[-18..+18], Z[-60..-48]) with HUGE 18x20 Open Grand Entrance!
	addBox(structFolder, origin, "PorchWallW", wallT, hallH, 9.0, -18.0 + wallT * 0.5, pY, hallFrontZ + 4.5, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PorchWallE", wallT, hallH, 9.0, 18.0 - wallT * 0.5, pY, hallFrontZ + 4.5, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PorchCeiling", 30.0, 2.0, 9.0, 0, pY + 28.0, hallFrontZ + 4.5, MARBLE_SOFT, true, Enum.Material.Plastic, false)
	local pfZ = porchFrontZ - wallT * 0.5
	addBox(structFolder, origin, "PorchFrontL", 9.0, hallH, wallT, -13.5, pY, pfZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PorchFrontR", 9.0, hallH, wallT, 13.5, pY, pfZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PorchFrontLintel", 18.0, hallH - mainDoorH, wallT, 0, pY + mainDoorH, pfZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "MainFrameL", 1.4, mainDoorH, 1.0, -9.7, pY, porchFrontZ + 0.5, PORTAL_FRAME, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "MainFrameR", 1.4, mainDoorH, 1.0, 9.7, pY, porchFrontZ + 0.5, PORTAL_FRAME, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "MainFrameT", 20.8, 1.5, 1.0, 0, pY + mainDoorH, porchFrontZ + 0.5, THAI_GOLD, false, Enum.Material.Plastic, true)

	-- =========================================================================
	-- GRAND THRONE HALL INTERIOR (พรมแดงทอง, เสาโถง 10 ต้น, บุษบกแก้วสวรรค์ยักษ์,
	-- ที่นั่ง 4 ชุด, โคมระย้ายักษ์, และบันไดคู่ขึ้นระเบียงชมวิวชั้น 2!)
	-- =========================================================================
	addBox(structFolder, origin, "ThroneCarpetGold", 14.0, 0.05, 42.0, 0, pY, -68.0, THAI_GOLD, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "ThroneCarpetRed", 10.6, 0.05, 40.0, 0, pY + 0.05, -68.0, CARPET_RED, false, Enum.Material.Plastic, false)

	-- 10 Ivory & Gold Interior Colonnade Pillars (5 per side at X = ±24)
	for _, ix in { -24.0, 24.0 } do
		for _, iz in { -68.0, -76.0, -84.0, -92.0, -100.0 } do
			addBox(structFolder, origin, "InColBase", 3.6, 1.2, 3.6, ix, pY, iz, THAI_GOLD, true, Enum.Material.Plastic, true)
			addBox(structFolder, origin, "InColShaft", 2.6, 25.6, 2.6, ix, pY + 1.2, iz, PEARL_WHITE, true, Enum.Material.Plastic, true)
			addBox(structFolder, origin, "InColCap", 3.6, 1.2, 3.6, ix, pY + 26.8, iz, THAI_GOLD, false, Enum.Material.Plastic, true)
		end
	end

	-- Walkable Twin Interior Staircases climbing cleanly up to the 2nd-Floor Gallery & Front Viewing Balcony!
	-- Situated at X = ±44.0 (width 10.0), climbing South -> North from Z = -76 to Z = -94, Y = pY..pY+30!
	for _, side in { -1, 1 } do
		local sx = side * 44.0
		-- 20 crisp walkable steps (rise 1.5, run 0.90 -> smooth climb into the 2nd floor!)
		-- Wait: keep rise <= 1.25 for effortless non-jump walking -> 24 steps of 1.25 rise x 0.75 run = 30.0 rise x 18.0 run!
		for s = 1, 24 do
			local sy = s * 1.25
			local sz = -76.375 - (s - 1) * 0.75
			addBox(structFolder, origin, "InStair_" .. s, 10.0, 1.25, 0.75, sx, pY + sy - 1.25, sz, (s % 2 == 1) and PEARL_WHITE or MARBLE_SOFT, true, Enum.Material.Plastic, false)
		end
		-- Golden stair side guard wall
		addBox(structFolder, origin, "InStairRail", 0.8, 3.2, 18.0, side * 38.6, pY + 28.0, -85.0, THAI_GOLD, true, Enum.Material.Plastic, true)
	end

	-- Stained-Glass Celestial Light Panels on Interior Walls
	for _, iz in { -72.0, -84.0, -96.0 } do
		addBox(structFolder, origin, "WallPanelW", 0.4, 15.0, 5.2, -54.8, pY + 6.0, iz, ROOF_SKY_LIGHT, false, Enum.Material.Neon, false)
		addBox(structFolder, origin, "WallPanelE", 0.4, 15.0, 5.2, 54.8, pY + 6.0, iz, ROOF_SKY_LIGHT, false, Enum.Material.Neon, false)
	end
	for _, bx in { -18.0, 0.0, 18.0 } do
		local bw = (bx == 0) and 10.0 or 6.0
		local bCol = (bx == 0) and THAI_GOLD or ROOF_AMETHYST
		addBox(structFolder, origin, "BackMuralFrame", bw + 1.2, 18.0, 0.4, bx, pY + 5.0, -104.8, PORTAL_FRAME, false, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "BackMuralGlow", bw, 16.8, 0.3, bx, pY + 5.6, -104.45, bCol, false, Enum.Material.Neon, false)
	end

	-- 3-Tier Golden Celestial Dais & GIANT Sacred Celestial Marble (7.2 studs!)
	local daisZ = -96.0
	addBox(structFolder, origin, "DaisStep1", 22.0, 1.2, 11.0, 0, pY, daisZ, MARBLE_SOFT, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "DaisStep2", 17.6, 1.2, 8.6, 0, pY + 1.2, daisZ, THAI_GOLD, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "DaisAltar", 7.6, 3.2, 7.6, 0, pY + 2.4, daisZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "DaisAltarTop", 8.4, 0.7, 8.4, 0, pY + 5.6, daisZ, THAI_GOLD, true, Enum.Material.Plastic, true)

	local relicOrb = Instance.new("Part")
	relicOrb.Name = "SacredCelestialMarble"
	relicOrb.Shape = Enum.PartType.Ball
	relicOrb.Size = Vector3.new(7.2, 7.2, 7.2)
	relicOrb.CFrame = CFrame.new(origin.X, origin.Y + pY + 11.4, origin.Z + daisZ)
	relicOrb.Color = CRYSTAL_CYAN
	relicOrb.Material = Enum.Material.Glass
	relicOrb.Transparency = 0.25
	relicOrb.Reflectance = 0.35
	relicOrb.Anchored = true
	relicOrb.CanCollide = false
	relicOrb.CanQuery = false
	relicOrb.Parent = structFolder

	local relicCore = Instance.new("Part")
	relicCore.Name = "SacredMarbleCore"
	relicCore.Shape = Enum.PartType.Ball
	relicCore.Size = Vector3.new(3.6, 3.6, 3.6)
	relicCore.CFrame = relicOrb.CFrame
	relicCore.Color = PORTAL_GLOW
	relicCore.Material = Enum.Material.Neon
	relicCore.Anchored = true
	relicCore.CanCollide = false
	relicCore.CanQuery = false
	relicCore.Parent = structFolder

	for _, lx in { -7.0, 7.0 } do
		addBox(structFolder, origin, "AltarPillar", 1.8, 6.4, 1.8, lx, pY + 2.4, daisZ, THAI_GOLD, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "AltarOrb", 2.0, 2.0, 2.0, lx, pY + 8.8, daisZ, PORTAL_GLOW, false, Enum.Material.Neon, false)
	end

	-- 4 Interactive Royal Lounge Seats (2 West Wing + 2 East Wing)
	for _, side in { -1, 1 } do
		for _, sz in { -69.0, -99.0 } do
			local sx = side * 34.0
			addBox(structFolder, origin, "RoyalBenchBase", 6.4, 1.2, 3.0, sx, pY, sz, THAI_GOLD, true, Enum.Material.Plastic, true)
			addBox(structFolder, origin, "RoyalBenchBack", 6.4, 2.8, 0.7, sx, pY + 1.2, sz - 1.15, CARPET_RED, true, Enum.Material.Plastic, true)
			local seat = Instance.new("Seat")
			seat.Name = string.format("RoyalSeat_%s_%d", (side < 0) and "W" or "E", math.abs(sz))
			seat.Size = Vector3.new(5.6, 0.5, 2.0)
			seat.CFrame = CFrame.new(origin.X + sx, origin.Y + pY + 1.45, origin.Z + sz + 0.3)
			seat.Color = Color3.fromRGB(192, 44, 66)
			seat.Material = Enum.Material.Plastic
			seat.TopSurface = Enum.SurfaceType.Studs
			seat.Anchored = true
			seat.CanCollide = true
			seat.Parent = structFolder
		end
	end

	-- Giant Hanging Golden Celestial Chandelier
	addBox(structFolder, origin, "ChandelierStem", 1.4, 4.2, 1.4, 0, pY + 23.8, -82.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "ChandelierRing", 11.0, 1.4, 11.0, 0, pY + 22.4, -82.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	local chCrystal = addBox(structFolder, origin, "ChandelierCrystal", 3.8, 2.4, 3.8, 0, pY + 20.0, -82.0, PORTAL_GLOW, false, Enum.Material.Neon, false)
	local hallLight = Instance.new("PointLight")
	hallLight.Name = "ThroneHallLight"
	hallLight.Color = Color3.fromRGB(255, 224, 158)
	hallLight.Brightness = 0.65
	hallLight.Range = 36
	hallLight.Shadows = false
	hallLight.Parent = chCrystal

	-- Slender White & Gold Colonnade Pillars standing cleanly IN FRONT of walls
	for _, px in { -53.0, -35.2, -19.2, 19.2, 35.2, 53.0 } do
		local pzCol = (math.abs(px) < 22) and (porchFrontZ + 3.0) or (hallFrontZ + 3.0)
		addBox(structFolder, origin, "FacadeColBase", 4.2, 1.5, 4.2, px, pY, pzCol, THAI_GOLD, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "FacadeCol", 3.2, 27.0, 3.2, px, pY + 1.5, pzCol, PEARL_WHITE, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "FacadeColCap", 4.2, 1.5, 4.2, px, pY + 28.5, pzCol, THAI_GOLD, false, Enum.Material.Plastic, true)
	end

	-- =========================================================================
	-- 6. WALKABLE 2ND-FLOOR GALLERY & OPEN FRONT VIEWING BALCONY (Y = pY + 30.0 = 44.0!)
	-- =========================================================================
	local floor2Y = pY + 30.0 -- 44.0
	-- Open Front Viewing Balcony Deck cleanly atop Porch (X[-22..+22], Z[-62..-45], Y[44..45.2])
	addBox(structFolder, origin, "BalconyDeck", 44.0, 1.2, 17.0, 0, floor2Y, -53.5, PEARL_WHITE, true, Enum.Material.Plastic, false)
	-- Golden Balcony Railings (front, left, right)
	addBox(structFolder, origin, "BalconyRail_F", 44.0, 3.2, 1.2, 0, floor2Y + 1.2, -45.6, THAI_GOLD, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "BalconyRail_L", 1.2, 3.2, 15.8, -21.4, floor2Y + 1.2, -54.1, THAI_GOLD, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "BalconyRail_R", 1.2, 3.2, 15.8, 21.4, floor2Y + 1.2, -54.1, THAI_GOLD, true, Enum.Material.Plastic, true)

	-- Lower Eave Roof wings flanking the 2nd-floor hall (cleanly outboard of X[-46..+46] / Z[-108..-62] -> ZERO overlap!)
	addBox(structFolder, origin, "LowerEave_W", 12.0, 3.4, 46.0, -56.0, floor2Y, -85.0, ROOF_SKY, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LowerEave_E", 12.0, 3.4, 46.0, 56.0, floor2Y, -85.0, ROOF_SKY, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LowerEave_N", 124.0, 3.4, 6.0, 0, floor2Y, -111.0, ROOF_SKY, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LowerEave_FL", 28.0, 3.4, 5.0, -36.0, floor2Y, -59.5, ROOF_SKY, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LowerEave_FR", 28.0, 3.4, 5.0, 36.0, floor2Y, -59.5, ROOF_SKY, false, Enum.Material.Plastic, false)

	-- Hollow Walkable 2nd-Story Gallery Hall (X[-46..+46], Z[-104..-62], Y[44..66]) with Wide Open Balcony Doorway!
	local hall2H = 22.0
	addBox(structFolder, origin, "Hall2Back", 92.0, hall2H, 2.5, 0, floor2Y, -102.75, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "Hall2W", 2.5, hall2H, 37.0, -44.75, floor2Y, -83.0, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "Hall2E", 2.5, hall2H, 37.0, 44.75, floor2Y, -83.0, PEARL_WHITE, true, Enum.Material.Plastic, true)
	-- Front 2nd-floor wall (Z[-64.5..-62.0]) with wide 16-stud open balcony portal!
	addBox(structFolder, origin, "Hall2FrontL", 38.0, hall2H, 2.5, -27.0, floor2Y, -63.25, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "Hall2FrontR", 38.0, hall2H, 2.5, 27.0, floor2Y, -63.25, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "Hall2FrontLintel", 16.0, hall2H - 13.0, 2.5, 0, floor2Y + 13.0, -63.25, PEARL_WHITE, true, Enum.Material.Plastic, true)
	-- Glowing 2nd-floor gallery windows
	for _, wx in { -37.0, -27.0, 27.0, 37.0 } do
		addBox(structFolder, origin, "Gal2WinFrame", 5.8, 9.2, 0.6, wx, floor2Y + 4.0, -61.7, PORTAL_FRAME, false, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "Gal2WinGlow", 4.4, 7.8, 0.35, wx, floor2Y + 4.7, -61.225, PORTAL_GLOW, false, Enum.Material.Neon, false)
	end

	-- =========================================================================
	-- 7. UPPER 2ND & 3RD TIER ROOFS, CROWN CHAMBER, GOLDEN GABLES & 7 SOARING SPIRES!
	-- =========================================================================
	local roof2BaseY = floor2Y + hall2H -- 66.0
	local roof2TopY = buildSteppedRoof(structFolder, origin, 0, roof2BaseY, pZ, 104, 48, 4, 3.4, ROOF_SKY)
	addBox(structFolder, origin, "RoofBand2", 74, 2.0, 36, 0, roof2TopY, pZ, ROOF_AMETHYST, false, Enum.Material.Plastic, false)

	-- 3rd-Story Royal Crown Chamber (Y = 81.6 .. 97.6)
	local tier3Y = roof2TopY + 2.0
	addBox(structFolder, origin, "PalaceTier3", 60, 16.0, 30, 0, tier3Y, pZ, PEARL_WHITE, false, Enum.Material.Plastic, true)
	for _, wx in { -16.0, 0.0, 16.0 } do
		addBox(structFolder, origin, "Tier3WinFrame", 5.2, 8.2, 0.6, wx, tier3Y + 3.5, pZ + 15.3, PORTAL_FRAME, false, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "Tier3WinGlow", 3.8, 6.8, 0.35, wx, tier3Y + 4.2, pZ + 15.775, PORTAL_GLOW, false, Enum.Material.Neon, false)
	end

	local roof3TopY = buildSteppedRoof(structFolder, origin, 0, tier3Y + 16.0, pZ, 68, 36, 3, 3.4, ROOF_SKY)
	local roof4TopY = buildSteppedRoof(structFolder, origin, 0, roof3TopY, pZ, 44, 28, 3, 3.2, ROOF_AMETHYST)

	-- Golden Pointed Thai Gables Rows (cleanly IN FRONT of roofs -> ZERO overlap!)
	buildThaiGableGold(structFolder, origin, 0, floor2Y + 4.4, -44.2, 22.0, 2.0)
	for _, gx in { -44.0, -28.0, 28.0, 44.0 } do
		buildThaiGableGold(structFolder, origin, gx, floor2Y, -56.0, 11.8, 1.8)
	end
	buildThaiGableGold(structFolder, origin, 0, roof2BaseY, -58.6, 24.0, 2.2)
	for _, gx in { -30.0, 30.0 } do
		buildThaiGableGold(structFolder, origin, gx, roof2BaseY, -58.6, 14.4, 2.0)
	end
	buildThaiGableGold(structFolder, origin, 0, tier3Y + 16.0, -64.6, 18.0, 2.0)

	-- Sweeping Golden Chofa Finials
	addBox(structFolder, origin, "ChofaL1", 3.6, 8.6, 3.6, -64.2, floor2Y, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "ChofaR1", 3.6, 8.6, 3.6, 64.2, floor2Y, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "ChofaL2", 3.2, 8.0, 3.2, -54.2, roof2BaseY, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "ChofaR2", 3.2, 8.0, 3.2, 54.2, roof2BaseY, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "ChofaL3", 2.8, 7.2, 2.8, -36.2, tier3Y + 16.0, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "ChofaR3", 2.8, 7.2, 2.8, 36.2, tier3Y + 16.0, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)

	-- 7 SOARING GOLDEN PRASAT SPIRES (Central Spire reaches Y ≈ 186 studs!)
	buildThaiSpire(structFolder, origin, 0, roof4TopY, pZ, 24.0, 1.55, true)
	buildThaiSpire(structFolder, origin, -30.0, roof3TopY, pZ, 10.6, 0.96, true)
	buildThaiSpire(structFolder, origin, 30.0, roof3TopY, pZ, 10.6, 0.96, true)
	buildThaiSpire(structFolder, origin, -45.0, roof2TopY, pZ, 9.6, 0.88, true)
	buildThaiSpire(structFolder, origin, 45.0, roof2TopY, pZ, 9.6, 0.88, true)
	buildThaiSpire(structFolder, origin, -58.5, floor2Y + 3.4, pZ, 7.6, 0.72, true)
	buildThaiSpire(structFolder, origin, 58.5, floor2Y + 3.4, pZ, 7.6, 0.72, true)

	-- =========================================================================
	-- 8. GRAND WING PAVILIONS & FRONT ROYAL GATEWAY TURRETS
	-- • West Wing (X = -86, Z = +8): Grand Marble Showcase Gallery
	-- • East Wing (X = +86, Z = +8): Grand Hero Gacha Shrine Pavilion
	-- • 2 Front Turrets (X = ±74, Z = -36): Framing the 14-Step Grand Stairs!
	-- =========================================================================
	buildWingPavilion(structFolder, origin, -86.0, 0.0, 8.0, 26.0, 44.0, 20.0, true)
	buildWingPavilion(structFolder, origin, 86.0, 0.0, 8.0, 28.0, 30.0, 22.0, true)
	buildWingPavilion(structFolder, origin, -74.0, 0.0, -36.0, 18.0, 18.0, 16.0, false)
	buildWingPavilion(structFolder, origin, 74.0, 0.0, -36.0, 18.0, 18.0, 16.0, false)

	-- =========================================================================
	-- 9. TWO-LAYER SEA OF FLUFFY BLOCKY STUD CLOUDS + 4 FLOATING SKY ISLETS
	-- =========================================================================
	local cloudClusters = {
		-- Inner ring clouds (well clear of X[-114..114], Z[-118..70]!)
		{ -148, -18.0, 68, 48, 12.0, 38 },
		{ -148, -6.0, 68, 30, 6.5, 24 },
		{ 148, -18.0, 68, 48, 12.0, 38 },
		{ 148, -6.0, 68, 30, 6.5, 24 },
		{ -152, -19.0, -24, 46, 13.0, 68 },
		{ -152, -6.0, -24, 28, 6.5, 42 },
		{ 152, -19.0, -24, 46, 13.0, 68 },
		{ 152, -6.0, -24, 28, 6.5, 42 },
		{ -104, -18.5, -148, 56, 13.5, 38 },
		{ -104, -5.0, -148, 36, 7.0, 24 },
		{ 104, -18.5, -148, 56, 13.5, 38 },
		{ 104, -5.0, -148, 36, 7.0, 24 },
		{ 0, -19.0, -154, 84, 14.0, 38 },
		{ 0, -5.0, -154, 52, 7.5, 24 },
		{ -76, -18.5, 106, 44, 11.5, 32 },
		{ 76, -18.5, 106, 44, 11.5, 32 },
		-- Outer horizon dramatic cloud layer!
		{ -206, -28.0, 22, 42, 10.0, 34 },
		{ 206, -28.0, 22, 42, 10.0, 34 },
		{ -172, -26.0, -112, 46, 10.5, 34 },
		{ 172, -26.0, -112, 46, 10.5, 34 },
	}
	for i, c in ipairs(cloudClusters) do
		local cx, cy, cz, sx, sy, sz = c[1], c[2], c[3], c[4], c[5], c[6]
		addBox(structFolder, origin, "CloudWhite_" .. i, sx, sy, sz, cx, cy, cz, CLOUD_WHITE, false, Enum.Material.Plastic, false)
		if i % 2 == 1 or i >= 15 then
			addBox(structFolder, origin, "CloudBelly_" .. i, sx + 4.0, 7.0, sz + 4.0, cx, cy - 7.0, cz, CLOUD_TINT, false, Enum.Material.Plastic, false)
		end
	end

	-- 4 Floating Celestial Mini-Shrine Sky Islets hovering around all 4 quadrants!
	buildFloatingSkyIslet(structFolder, origin, -134, 86, -92, 1.15)
	buildFloatingSkyIslet(structFolder, origin, 134, 94, -88, 1.15)
	buildFloatingSkyIslet(structFolder, origin, -126, 64, 46, 0.90)
	buildFloatingSkyIslet(structFolder, origin, 126, 68, 48, 0.90)

	-- =========================================================================
	-- 10. SOUTH CLOUD BRIDGE & PRACTICE SKY ISLET (100% FLUSH!)
	-- Bridge: X[-11..11], Z[68..94] | Practice Islet: X[-32..32], Z[94..138]
	-- =========================================================================
	addBox(structFolder, origin, "CloudBridgeDeck", 22.0, 3.2, 26.0, 0, -3.2, 81.0, PEARL_WHITE, true, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "CloudBridgeGoldL", 1.6, 2.0, 26.0, -10.2, 0.0, 81.0, THAI_GOLD, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CloudBridgeGoldR", 1.6, 2.0, 26.0, 10.2, 0.0, 81.0, THAI_GOLD, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CloudBridgeRunner", 12.0, 0.05, 26.0, 0, 0.0, 81.0, ROOF_SKY_LIGHT, false, Enum.Material.Plastic, false)

	addBox(structFolder, origin, "PracticeIsletDeck", 64.0, 4.0, 44.0, 0, -4.0, 116.0, CLOUD_WHITE, true, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "PracGold_S", 67.2, 2.2, 1.6, 0, -3.2, 138.8, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PracGold_W", 1.6, 2.2, 44.0, -32.8, -3.2, 116.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PracGold_E", 1.6, 2.2, 44.0, 32.8, -3.2, 116.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PracGold_NL", 22.6, 2.2, 1.6, -22.3, -3.2, 93.2, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PracGold_NR", 22.6, 2.2, 1.6, 22.3, -3.2, 93.2, THAI_GOLD, false, Enum.Material.Plastic, true)

	addBox(structFolder, origin, "PracticeIsletUnder", 48.0, 8.0, 32.0, 0, -12.0, 116.0, CLOUD_TINT, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PracticeIsletSpike", 9.0, 9.0, 9.0, 0, -21.0, 116.0, CRYSTAL_CYAN, false, Enum.Material.Neon, false)
	for _, cp in { { -29.7, 96.3 }, { 29.7, 96.3 }, { -29.7, 135.7 }, { 29.7, 135.7 } } do
		buildCornerPillar(structFolder, origin, cp[1], 0.0, cp[2])
	end

	-- =========================================================================
	-- 11. HEAVENLY PARADISE GARDENS, TREES, BUSHES, LOTUS POOLS & WARM LIGHTS!
	-- (Blocky + Classic Studs, ZERO overlaps, 0 FPS lag!)
	-- =========================================================================
	local TRUNK_PEARL = Color3.fromRGB(220, 194, 158)
	local LEAF_SAKURA = Color3.fromRGB(246, 152, 198)
	local LEAF_PEACH = Color3.fromRGB(252, 196, 128)
	local LEAF_MINT = Color3.fromRGB(98, 206, 158)
	local BUSH_JADE = Color3.fromRGB(68, 174, 114)
	local BUSH_LIGHT = Color3.fromRGB(98, 202, 138)
	local WATER_HEAVEN = Color3.fromRGB(72, 212, 242)

	-- Helper: Blocky Stud Celestial Blossom Tree (ต้นไม้สวรรค์ทรง Blocky + กลีบดอกไม้ลอยเบาๆ!)
	local function buildCelestialTree(cx: number, yb: number, cz: number, leafCol: Color3, scale: number)
		-- Golden planter rim + lush grass pad
		addBox(structFolder, origin, "TreePlanterGold", 7.6 * scale, 1.1, 7.6 * scale, cx, yb, cz, THAI_GOLD, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "TreeSoilGrass", 6.4 * scale, 0.3, 6.4 * scale, cx, yb + 1.1, cz, BUSH_JADE, false, Enum.Material.Plastic, false)
		-- Pearl-gold blocky trunk
		local trunkH = 9.5 * scale
		addBox(structFolder, origin, "TreeTrunk", 2.2 * scale, trunkH, 2.2 * scale, cx, yb + 1.4, cz, TRUNK_PEARL, true, Enum.Material.Plastic, true)
		-- Stepped 3-tier blocky blossom canopy (non-overlapping stacked layers!)
		local cY = yb + 1.4 + trunkH
		local c1 = addBox(structFolder, origin, "TreeCanopy1", 11.0 * scale, 3.2 * scale, 11.0 * scale, cx, cY, cz, leafCol, false, Enum.Material.Plastic, false)
		addBox(structFolder, origin, "TreeCanopy2", 8.2 * scale, 2.8 * scale, 8.2 * scale, cx, cY + 3.2 * scale, cz, leafCol:Lerp(Color3.new(1, 1, 1), 0.16), false, Enum.Material.Plastic, false)
		addBox(structFolder, origin, "TreeCanopy3", 4.8 * scale, 2.0 * scale, 4.8 * scale, cx, cY + 6.0 * scale, cz, leafCol:Lerp(Color3.new(1, 1, 1), 0.30), false, Enum.Material.Plastic, false)
		-- Tiny glowing blossom lantern fruit hanging cleanly under outer canopy corners
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "BlossomPetals"
		pe.Color = ColorSequence.new(leafCol:Lerp(Color3.new(1, 1, 1), 0.25), PORTAL_GLOW)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0.0) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1.0) })
		pe.Lifetime = NumberRange.new(2.2, 3.6)
		pe.Speed = NumberRange.new(0.4, 1.2)
		pe.Acceleration = Vector3.new(0.4, -1.2, 0.2)
		pe.Rate = 3
		pe.LightEmission = 0.5
		pe.Parent = c1
	end

	-- Helper: Blocky Stud Paradise Flower Bush in Golden Planter (พุ่มไม้ + ดอกไม้ทิพย์!)
	local function buildFlowerBush(cx: number, yb: number, cz: number, w: number, d: number, flowerCol: Color3)
		addBox(structFolder, origin, "BushPlanter", w, 0.9, d, cx, yb, cz, THAI_GOLD, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "BushBase", w - 0.8, 2.0, d - 0.8, cx, yb + 0.9, cz, BUSH_JADE, true, Enum.Material.Plastic, false)
		addBox(structFolder, origin, "BushTop", w - 2.2, 1.2, d - 2.2, cx, yb + 2.9, cz, BUSH_LIGHT, false, Enum.Material.Plastic, false)
		-- 3 colorful blocky heavenly flowers atop the bush
		local span = math.max(1.2, (w - 3.6) * 0.42)
		for _, fx in { -span, 0, span } do
			addBox(structFolder, origin, "HeavenFlower", 0.9, 0.7, 0.9, cx + fx, yb + 4.1, cz, flowerCol, false, Enum.Material.Neon, false)
		end
	end

	-- Helper: Heavenly Golden Lantern Post with Warm PointLight (เสาโคมไฟสวรรค์!)
	local function buildHeavenLantern(cx: number, yb: number, cz: number, lightRange: number?, lightBright: number?)
		addBox(structFolder, origin, "LanternBase", 2.4, 0.8, 2.4, cx, yb, cz, THAI_GOLD, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "LanternPost", 1.1, 8.2, 1.1, cx, yb + 0.8, cz, PEARL_WHITE, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "LanternCollar", 2.2, 0.5, 2.2, cx, yb + 9.0, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
		local lamp = addBox(structFolder, origin, "LanternGlow", 1.6, 2.2, 1.6, cx, yb + 9.5, cz, PORTAL_GLOW, false, Enum.Material.Neon, false)
		addBox(structFolder, origin, "LanternRoof", 2.6, 0.8, 2.6, cx, yb + 11.7, cz, ROOF_SKY, false, Enum.Material.Plastic, false)
		addBox(structFolder, origin, "LanternTip", 0.9, 1.2, 0.9, cx, yb + 12.5, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 232, 178)
		pl.Brightness = math.min(0.32, (lightBright or 0.30) * 0.22)
		pl.Range = math.min(14, (lightRange or 14) * 0.30)
		pl.Shadows = false
		pl.Parent = lamp
	end

	-- Helper: Twin Heavenly Lotus Reflecting Pool (สระบัวทิพย์สวรรค์!)
	local function buildLotusPool(cx: number, yb: number, cz: number)
		-- Flush outer golden marble basin walls (18 x 12 outer, 15.6 x 9.6 water!)
		addFlushRim(structFolder, origin, "PoolRim", 15.6, 9.6, 1.2, 1.2, cx, yb, cz, THAI_GOLD, true)
		addBox(structFolder, origin, "PoolBed", 15.6, 0.3, 9.6, cx, yb, cz, Color3.fromRGB(36, 128, 168), false, Enum.Material.Plastic, false)
		local water = addBox(structFolder, origin, "PoolWater", 15.6, 0.65, 9.6, cx, yb + 0.3, cz, WATER_HEAVEN, false, Enum.Material.Glass, false)
		water.Transparency = 0.30
		water.Reflectance = 0.25
		-- Floating Jade Lily Pads + Glowing Pink Lotus Blossoms (stacked cleanly ON TOP of PoolWater at yb + 0.95!)
		for _, lp in { { -4.4, -2.0 }, { 4.4, 2.0 }, { -3.8, 2.4 }, { 4.2, -2.2 } } do
			addBox(structFolder, origin, "LilyPad", 2.4, 0.16, 2.4, cx + lp[1], yb + 0.95, cz + lp[2], BUSH_LIGHT, false, Enum.Material.Plastic, false)
			addBox(structFolder, origin, "PoolLotus", 1.1, 0.65, 1.1, cx + lp[1], yb + 1.11, cz + lp[2], LEAF_SAKURA, false, Enum.Material.Neon, false)
		end
		-- Center Miniature Golden Celestial Fountain Spire
		addBox(structFolder, origin, "FountainBase", 3.2, 1.4, 3.2, cx, yb + 0.95, cz, PEARL_WHITE, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "FountainBowl", 4.4, 0.6, 4.4, cx, yb + 2.35, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
		local spout = addBox(structFolder, origin, "FountainOrb", 1.6, 1.6, 1.6, cx, yb + 2.95, cz, CRYSTAL_CYAN, false, Enum.Material.Neon, false)
		local mist = Instance.new("ParticleEmitter")
		mist.Color = ColorSequence.new(Color3.fromRGB(205, 246, 255), Color3.new(1, 1, 1))
		mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0.65) })
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1.0) })
		mist.Lifetime = NumberRange.new(1.0, 1.6)
		mist.Speed = NumberRange.new(3.2, 4.8)
		mist.EmissionDirection = Enum.NormalId.Top
		mist.SpreadAngle = Vector2.new(28, 28)
		mist.Acceleration = Vector3.new(0, -6.5, 0)
		mist.Rate = 6
		mist.LightEmission = 0.6
		mist.Parent = spout
	end

	-- 11A. Place 10 Majestic Celestial Blossom Trees around the 4x Heavenly Plaza & Terrace!
	buildCelestialTree(-94.0, 0.0, 48.0, LEAF_SAKURA, 1.15)
	buildCelestialTree(94.0, 0.0, 48.0, LEAF_SAKURA, 1.15)
	buildCelestialTree(-54.0, 0.0, 44.0, LEAF_SAKURA, 1.05)
	buildCelestialTree(54.0, 0.0, 44.0, LEAF_SAKURA, 1.05)
	buildCelestialTree(-94.0, 0.0, -56.0, LEAF_PEACH, 1.20)
	buildCelestialTree(94.0, 0.0, -56.0, LEAF_PEACH, 1.20)
	buildCelestialTree(-94.0, 0.0, -94.0, LEAF_SAKURA, 1.25)
	buildCelestialTree(94.0, 0.0, -94.0, LEAF_SAKURA, 1.25)
	buildCelestialTree(-66.5, 14.0, -54.0, LEAF_MINT, 0.90)
	buildCelestialTree(66.5, 14.0, -54.0, LEAF_MINT, 0.90)
	buildCelestialTree(-22.0, 0.0, 128.0, LEAF_SAKURA, 0.85)
	buildCelestialTree(22.0, 0.0, 128.0, LEAF_PEACH, 0.85)

	-- 11B. Place Twin Heavenly Lotus Reflecting Pools flanking the Grand 14-Step Staircase!
	buildLotusPool(-46.0, 0.0, -28.0)
	buildLotusPool(46.0, 0.0, -28.0)

	-- 11C. Place Lush Flower Bushes framing the Courtyard, Stairs, Wings & Cloud Bridge!
	buildFlowerBush(-66.0, 0.0, 56.0, 14.0, 4.4, LEAF_SAKURA)
	buildFlowerBush(66.0, 0.0, 56.0, 14.0, 4.4, LEAF_SAKURA)
	buildFlowerBush(-24.0, 0.0, 58.0, 10.0, 4.2, PORTAL_GLOW)
	buildFlowerBush(24.0, 0.0, 58.0, 10.0, 4.2, PORTAL_GLOW)
	buildFlowerBush(-98.0, 0.0, -28.0, 5.0, 12.0, CRYSTAL_CYAN)
	buildFlowerBush(98.0, 0.0, -28.0, 5.0, 12.0, CRYSTAL_CYAN)
	buildFlowerBush(-34.0, 0.0, -14.0, 8.0, 4.0, LEAF_PEACH)
	buildFlowerBush(34.0, 0.0, -14.0, 8.0, 4.0, LEAF_PEACH)
	buildFlowerBush(-62.0, 14.0, -72.0, 5.0, 10.0, LEAF_SAKURA)
	buildFlowerBush(62.0, 14.0, -72.0, 5.0, 10.0, LEAF_SAKURA)
	buildFlowerBush(-22.0, 0.0, 102.0, 9.0, 4.0, CRYSTAL_CYAN)
	buildFlowerBush(22.0, 0.0, 102.0, 9.0, 4.0, CRYSTAL_CYAN)

	-- 11D. Place Warm Heavenly Lantern Posts illuminating the ENTIRE 4x Plaza, Stairs, Wings & Bridge!
	buildHeavenLantern(-31.5, 0.0, 26.0, 48, 1.55)
	buildHeavenLantern(31.5, 0.0, 26.0, 48, 1.55)
	buildHeavenLantern(-28.0, 0.0, -14.0, 48, 1.55)
	buildHeavenLantern(28.0, 0.0, -14.0, 48, 1.55)
	buildHeavenLantern(-66.0, 0.0, 18.0, 48, 1.50)
	buildHeavenLantern(66.0, 0.0, 18.0, 48, 1.50)
	buildHeavenLantern(-66.0, 0.0, -14.0, 48, 1.50)
	buildHeavenLantern(66.0, 0.0, -14.0, 48, 1.50)
	buildHeavenLantern(-14.0, 0.0, 62.0, 44, 1.45)
	buildHeavenLantern(14.0, 0.0, 62.0, 44, 1.45)
	buildHeavenLantern(-14.0, 0.0, 98.0, 44, 1.45)
	buildHeavenLantern(14.0, 0.0, 98.0, 44, 1.45)
	-- Upper Palace Terrace Lanterns
	buildHeavenLantern(-32.0, 14.0, -52.0, 50, 1.60)
	buildHeavenLantern(32.0, 14.0, -52.0, 50, 1.60)

	-- 11E. Extra Warm Interior Lights inside Throne Hall Wings & 2nd-Floor Viewing Gallery (ZERO dark corners!)
	local interiorLightPoints = {
		{ -32.0, pY + 18.0, -84.0, 52, 1.75 },
		{ 32.0, pY + 18.0, -84.0, 52, 1.75 },
		{ 0.0, pY + 14.0, -96.0, 44, 1.85 },
		{ 0.0, pY + 14.0, -55.0, 44, 1.65 },
		{ 0.0, floor2Y + 14.0, -82.0, 56, 1.80 },
		{ -28.0, floor2Y + 14.0, -82.0, 48, 1.60 },
		{ 28.0, floor2Y + 14.0, -82.0, 48, 1.60 },
		{ 0.0, floor2Y + 10.0, -52.0, 42, 1.50 },
	}
	for i, lp in ipairs(interiorLightPoints) do
		local anchor = addBox(structFolder, origin, "HeavenLight_" .. i, 0.8, 0.8, 0.8, lp[1], lp[2], lp[3], PORTAL_GLOW, false, Enum.Material.SmoothPlastic, false)
		anchor.Transparency = 1
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 234, 186)
		pl.Range = math.min(30, lp[4] * 0.60)
		pl.Brightness = lp[5] * 0.35
		pl.Shadows = false
		pl.Parent = anchor
	end

	-- Gentle Golden Heaven Sparkles drifting lazily over the Grand Lotus Plaza
	local heavenDust = addBox(structFolder, origin, "HeavenDustEmitter", 80.0, 1.0, 80.0, 0, 18.0, 12.0, PORTAL_GLOW, false, Enum.Material.SmoothPlastic, false)
	heavenDust.Transparency = 1
	local dustPE = Instance.new("ParticleEmitter")
	dustPE.Color = ColorSequence.new(Color3.fromRGB(255, 240, 180), Color3.fromRGB(210, 244, 255))
	dustPE.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.0), NumberSequenceKeypoint.new(0.5, 0.22), NumberSequenceKeypoint.new(1, 0.0) })
	dustPE.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.0), NumberSequenceKeypoint.new(0.4, 0.25), NumberSequenceKeypoint.new(1, 1.0) })
	dustPE.Lifetime = NumberRange.new(3.0, 5.0)
	dustPE.Speed = NumberRange.new(0.5, 1.4)
	dustPE.EmissionDirection = Enum.NormalId.Top
	dustPE.SpreadAngle = Vector2.new(180, 180)
	dustPE.Rate = 8
	dustPE.LightEmission = 0.9
	dustPE.Parent = heavenDust
end

return CelestialPalaceBuilder
