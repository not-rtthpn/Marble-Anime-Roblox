--!strict
-- CelestialPalaceBuilder: Blocky + Classic Roblox Studs Floating Thai Celestial Palace on Clouds
-- Mirrors the approved Sculta design (sky_palace_iso.png): Ivory Marble + Celestial Gold + Sky Blue + Royal Amethyst + Studded Blocky Clouds!

local CelestialPalaceBuilder = {}

-- Celestial Palace Stud Palette (matching Sculta preview & both Thai palace references!)
local PEARL_WHITE = Color3.fromRGB(236, 232, 242)
local MARBLE_SOFT = Color3.fromRGB(212, 208, 224)
local CLOUD_WHITE = Color3.fromRGB(252, 253, 255)
local CLOUD_TINT = Color3.fromRGB(232, 222, 246)
local THAI_GOLD = Color3.fromRGB(234, 176, 36)
local GOLD_DEEP = Color3.fromRGB(196, 138, 22)
local ROOF_SKY = Color3.fromRGB(60, 174, 244)
local ROOF_SKY_LIGHT = Color3.fromRGB(96, 198, 252)
local ROOF_AMETHYST = Color3.fromRGB(154, 108, 240)
local LOTUS_ROSE = Color3.fromRGB(246, 162, 196)
local CRYSTAL_CYAN = Color3.fromRGB(72, 206, 255)
local CRYSTAL_VIOLET = Color3.fromRGB(174, 114, 255)
local PORTAL_GLOW = Color3.fromRGB(255, 196, 64)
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
	p.CastShadow = (material ~= Enum.Material.Neon)
	p.Parent = parent
	return p
end

-- Place a blocky stud box relative to `origin` by bottom Y (yb)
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

-- Blocky Thai Tiered Spire (ยอดปราสาททรงไทย)
local function buildThaiSpire(parent: Instance, origin: Vector3, cx: number, yb: number, cz: number, w: number, hScale: number, hasCrystal: boolean?)
	local curY = yb
	local steps = {
		{ wf = 1.00, h = 2.0 },
		{ wf = 0.78, h = 2.4 },
		{ wf = 0.58, h = 2.6 },
		{ wf = 0.42, h = 2.8 },
		{ wf = 0.28, h = 3.2 },
		{ wf = 0.16, h = 4.2 },
		{ wf = 0.09, h = 3.6 },
	}
	for i, st in ipairs(steps) do
		local bw = math.max(0.65, w * st.wf)
		local bh = st.h * hScale
		local col = (i % 2 == 1) and THAI_GOLD or GOLD_DEEP
		addBox(parent, origin, "SpireTier_" .. i, bw, bh, bw, cx, curY, cz, col, false, Enum.Material.Plastic, true)
		curY += bh
	end
	if hasCrystal then
		local orbSz = math.max(1.4, w * 0.24)
		addBox(parent, origin, "SpireCrystal", orbSz, orbSz * 1.45, orbSz, cx, curY + 0.1, cz, SPIRE_ORB, false, Enum.Material.Neon, false)
	end
end

-- Blocky Thai Pointed Gable Arch (ซุ้มจั่วทองแบบวัดท่าซุง)
local function buildThaiGableGold(parent: Instance, origin: Vector3, cx: number, yb: number, cz: number, w: number, depth: number)
	local tiers = {
		{ wf = 1.00, h = 1.25 },
		{ wf = 0.80, h = 1.45 },
		{ wf = 0.60, h = 1.45 },
		{ wf = 0.40, h = 1.45 },
		{ wf = 0.22, h = 1.50 },
		{ wf = 0.09, h = 2.60 },
	}
	local curY = yb
	for i, t in ipairs(tiers) do
		local bw = math.max(0.8, w * t.wf)
		addBox(parent, origin, "Gable_" .. i, bw, t.h, depth, cx, curY, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
		curY += t.h
	end
	-- Swept-up blocky Chofa wing tips on both eaves
	addBox(parent, origin, "ChofaL", 1.15, 2.3, depth, cx - w * 0.48, yb + 0.8, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "ChofaR", 1.15, 2.3, depth, cx + w * 0.48, yb + 0.8, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
end

-- Multi-Tiered Blocky Stepped Thai Roof (หลังคาลดหลั่นฟ้า-ม่วง-ทอง)
local function buildSteppedRoof(parent: Instance, origin: Vector3, cx: number, yb: number, cz: number, wx: number, wz: number, tiers: number, stepH: number, col: Color3)
	for i = 0, tiers - 1 do
		local fX = 1.0 - i * 0.14
		local fZ = 1.0 - i * 0.12
		local shade = (i % 2 == 0) and col or col:Lerp(ROOF_SKY_LIGHT, 0.22)
		addBox(parent, origin, "RoofTier_" .. i, wx * fX, stepH, wz * fZ, cx, yb + i * stepH, cz, shade, false, Enum.Material.Plastic, false)
	end
end

-- Thai Lotus-Bud Perimeter Pillar (เสาเม็ดทรงมัณฑ์ / กลีบบัวทอง)
local function buildCornerPillar(parent: Instance, origin: Vector3, cx: number, yb: number, cz: number)
	addBox(parent, origin, "PillarBase", 3.2, 0.8, 3.2, cx, yb, cz, THAI_GOLD, true, Enum.Material.Plastic, true)
	addBox(parent, origin, "PillarShaft", 2.4, 5.2, 2.4, cx, yb + 0.8, cz, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(parent, origin, "PillarCap", 3.0, 0.9, 3.0, cx, yb + 6.0, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "PillarBud1", 1.8, 1.8, 1.8, cx, yb + 6.9, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "PillarBud2", 0.9, 2.0, 0.9, cx, yb + 8.7, cz, PORTAL_GLOW, false, Enum.Material.Neon, false)
end

-- Flanking Thai Celestial Pavilion (ศาลาปราสาทรอง)
local function buildWingPavilion(parent: Instance, origin: Vector3, cx: number, yb: number, cz: number, spanX: number, spanZ: number, colH: number, isGrand: boolean)
	-- 4 corners columns
	local ox, oz = spanX * 0.42, spanZ * 0.42
	local colW = isGrand and 2.0 or 1.4
	for _, sx in { -ox, ox } do
		for _, sz in { -oz, oz } do
			addBox(parent, origin, "PavColBase", colW + 0.8, 0.9, colW + 0.8, cx + sx, yb, cz + sz, THAI_GOLD, true, Enum.Material.Plastic, true)
			addBox(parent, origin, "PavCol", colW, colH, colW, cx + sx, yb + 0.9, cz + sz, PEARL_WHITE, true, Enum.Material.Plastic, true)
			addBox(parent, origin, "PavColCap", colW + 0.7, 0.7, colW + 0.7, cx + sx, yb + 0.9 + colH, cz + sz, THAI_GOLD, false, Enum.Material.Plastic, true)
		end
	end
	local roofY = yb + colH + 1.6
	-- Golden cornice beam
	addBox(parent, origin, "PavBeam", spanX + 1.4, 1.4, spanZ + 1.4, cx, roofY - 0.6, cz, PEARL_WHITE, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "PavGoldRim", spanX + 2.4, 0.7, spanZ + 2.4, cx, roofY + 0.6, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
	-- Stepped sky-blue & amethyst roof
	local tiers = isGrand and 4 or 3
	local stepH = isGrand and 1.75 or 1.45
	buildSteppedRoof(parent, origin, cx, roofY + 1.3, cz, spanX + 3.6, spanZ + 3.6, tiers, stepH, ROOF_SKY)
	local topRoofY = roofY + 1.3 + tiers * stepH
	if isGrand then
		addBox(parent, origin, "PavAmethystBand", spanX * 0.56, 1.2, spanZ * 0.56, cx, topRoofY, cz, ROOF_AMETHYST, false, Enum.Material.Plastic, false)
		topRoofY += 1.2
	end
	-- Front golden gable facing South (+Z)
	buildThaiGableGold(parent, origin, cx, roofY + 0.6, cz + spanZ * 0.5 + 0.4, spanX * 0.54, 1.6)
	-- Golden Thai Spire
	buildThaiSpire(parent, origin, cx, topRoofY, cz, isGrand and 7.2 or 4.8, isGrand and 0.92 or 0.68, isGrand)
end

-- Floating Celestial Mini-Shrine Sky Islet (เกาะศาลาน้อยลอยฟ้าบนท้องฟ้า!)
local function buildFloatingSkyIslet(parent: Instance, origin: Vector3, cx: number, cy: number, cz: number)
	addBox(parent, origin, "IsletDeck", 11.0, 2.6, 11.0, cx, cy, cz, PEARL_WHITE, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "IsletGoldRim", 11.8, 0.9, 11.8, cx, cy + 2.2, cz, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "IsletUnder1", 7.8, 3.0, 7.8, cx, cy - 3.0, cz, MARBLE_SOFT, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "IsletUnder2", 4.6, 3.4, 4.6, cx, cy - 6.4, cz, CRYSTAL_VIOLET, false, Enum.Material.Neon, false)
	addBox(parent, origin, "IsletUnder3", 2.0, 3.4, 2.0, cx, cy - 9.8, cz, CRYSTAL_CYAN, false, Enum.Material.Neon, false)
	-- Mini temple shrine on top
	addBox(parent, origin, "IsletShrine", 6.8, 5.2, 6.8, cx, cy + 2.6, cz, PEARL_WHITE, false, Enum.Material.Plastic, true)
	addBox(parent, origin, "IsletRoof", 8.2, 1.6, 8.2, cx, cy + 7.8, cz, ROOF_SKY, false, Enum.Material.Plastic, false)
	buildThaiSpire(parent, origin, cx, cy + 9.4, cz, 5.6, 0.65, true)
end

function CelestialPalaceBuilder.Build(structFolder: Folder, origin: Vector3)
	-- =========================================================================
	-- 1. MAIN FLOATING ISLAND DECK & ORNATE CRYSTAL UNDERSIDE
	-- Main Plaza: X[-56..56], Z[-58..34], Y_top = 0.0 (Classic Roblox Studs!)
	-- =========================================================================
	addBox(structFolder, origin, "MainPlazaDeck", 112, 3.2, 92, 0, -3.2, -12, PEARL_WHITE, true, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "MainPlazaGoldRim", 114.4, 1.4, 94.4, 0, -1.6, -12, THAI_GOLD, false, Enum.Material.Plastic, true)

	-- Stepped floating underside terraces (never z-fighting top deck!)
	addBox(structFolder, origin, "IslandUnder1", 92, 5.0, 74, 0, -8.2, -12, MARBLE_SOFT, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "IslandUnder1Gold", 94, 1.2, 76, 0, -6.2, -12, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "IslandUnder2", 68, 6.0, 54, 0, -14.2, -12, PEARL_WHITE, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "IslandUnder2Gold", 70, 1.2, 56, 0, -12.0, -12, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "IslandUnder3", 42, 7.0, 34, 0, -21.2, -12, MARBLE_SOFT, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "IslandUnder4", 20, 8.0, 18, 0, -29.2, -12, PEARL_WHITE, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "IslandBottomFinial", 6.0, 8.0, 6.0, 0, -37.2, -12, THAI_GOLD, false, Enum.Material.Plastic, true)

	-- Glowing Cyan & Amethyst Blocky Crystal Stalactites beneath the floating palace!
	for _, cp in {
		{ -34, -22, 14, 12, CRYSTAL_CYAN },
		{ 34, -22, 14, 12, CRYSTAL_CYAN },
		{ -34, -22, -38, 12, CRYSTAL_CYAN },
		{ 34, -22, -38, 12, CRYSTAL_CYAN },
		{ 0, -24, 18, 11, CRYSTAL_VIOLET },
		{ -42, -18, -12, 10, CRYSTAL_VIOLET },
		{ 42, -18, -12, 10, CRYSTAL_VIOLET },
		{ -18, -28, -24, 11, CRYSTAL_CYAN },
		{ 18, -28, -24, 11, CRYSTAL_CYAN },
		{ -18, -28, 2, 11, CRYSTAL_VIOLET },
		{ 18, -28, 2, 11, CRYSTAL_VIOLET },
	} do
		addBox(structFolder, origin, "CrystalSpike", 4.6, cp[4], 4.6, cp[1], cp[2], cp[3], cp[5], false, Enum.Material.Neon, false)
	end

	-- =========================================================================
	-- 2. ROYAL LOTUS MEDALLION COURTYARD (Center Spawn Plaza at X=0, Z=+17)
	-- =========================================================================
	-- Concentric stepped blocky lotus rings (very thin so avatars walk smoothly!)
	local lz = 17.0
	addBox(structFolder, origin, "LotusOuterGoldA", 25.0, 0.08, 25.0, 0, 0.0, lz, THAI_GOLD, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LotusOuterGoldB", 18.0, 0.08, 28.5, 0, 0.0, lz, THAI_GOLD, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LotusOuterGoldC", 28.5, 0.08, 18.0, 0, 0.0, lz, THAI_GOLD, false, Enum.Material.Plastic, false)

	addBox(structFolder, origin, "LotusSkyA", 21.6, 0.12, 21.6, 0, 0.0, lz, ROOF_SKY_LIGHT, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LotusSkyB", 14.8, 0.12, 24.8, 0, 0.0, lz, ROOF_SKY_LIGHT, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LotusSkyC", 24.8, 0.12, 14.8, 0, 0.0, lz, ROOF_SKY_LIGHT, false, Enum.Material.Plastic, false)

	addBox(structFolder, origin, "LotusRoseA", 15.0, 0.16, 15.0, 0, 0.0, lz, LOTUS_ROSE, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LotusRoseB", 10.2, 0.16, 17.8, 0, 0.0, lz, LOTUS_ROSE, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LotusRoseC", 17.8, 0.16, 10.2, 0, 0.0, lz, LOTUS_ROSE, false, Enum.Material.Plastic, false)

	addBox(structFolder, origin, "LotusCoreGold", 7.6, 0.20, 7.6, 0, 0.0, lz, THAI_GOLD, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "LotusCoreSky", 5.2, 0.24, 5.2, 0, 0.0, lz, ROOF_SKY, false, Enum.Material.Plastic, false)

	-- Ceremonial Golden Stud Carpet from Lotus Courtyard up toward Grand Stairs & Wing Pavilions
	addBox(structFolder, origin, "RunnerCenter", 12.0, 0.06, 20.0, 0, 0.0, -5.0, THAI_GOLD, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "RunnerCenterIn", 9.6, 0.09, 19.6, 0, 0.0, -5.0, MARBLE_SOFT, false, Enum.Material.Plastic, false)

	-- Subtle Marble Tile Trim Lines across Plaza (Classic Stud grid feel!)
	for gx = -44, 44, 16 do
		addBox(structFolder, origin, "PlazaGridX", 0.35, 0.03, 88, gx, 0.0, -12, MARBLE_SOFT, false, Enum.Material.Plastic, false)
	end
	for gz = -48, 28, 16 do
		addBox(structFolder, origin, "PlazaGridZ", 108, 0.03, 0.35, 0, 0.0, gz, MARBLE_SOFT, false, Enum.Material.Plastic, false)
	end

	-- Low Golden-Trimmed Perimeter Curbs & Ornate Lotus-Bud Corner Pillars
	-- North, West, East full curbs; South curb has a 14-stud opening at X[-7..7] for the South Practice Cloud Bridge!
	addBox(structFolder, origin, "CurbN", 112, 1.5, 2.0, 0, 0.0, -58.0, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CurbNGold", 112.4, 0.45, 2.3, 0, 1.5, -58.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CurbW", 2.0, 1.5, 92.0, -56.0, 0.0, -12.0, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CurbWGold", 2.3, 0.45, 92.4, -56.0, 1.5, -12.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CurbE", 2.0, 1.5, 92.0, 56.0, 0.0, -12.0, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CurbEGold", 2.3, 0.45, 92.4, 56.0, 1.5, -12.0, THAI_GOLD, false, Enum.Material.Plastic, true)

	addBox(structFolder, origin, "CurbSL", 49.0, 1.5, 2.0, -31.5, 0.0, 34.0, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CurbSLGold", 49.4, 0.45, 2.3, -31.5, 1.5, 34.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CurbSR", 49.0, 1.5, 2.0, 31.5, 0.0, 34.0, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CurbSRGold", 49.4, 0.45, 2.3, 31.5, 1.5, 34.0, THAI_GOLD, false, Enum.Material.Plastic, true)

	for _, pp in {
		{ -55.5, 33.5 }, { 55.5, 33.5 },
		{ -55.5, -57.5 }, { 55.5, -57.5 },
		{ -24.0, 33.5 }, { 24.0, 33.5 },
		{ -8.5, 33.5 }, { 8.5, 33.5 },
		{ -55.5, 8.0 }, { 55.5, 8.0 },
		{ -55.5, -28.0 }, { 55.5, -28.0 },
	} do
		buildCornerPillar(structFolder, origin, pp[1], 0.0, pp[2])
	end

	-- =========================================================================
	-- 3. GRAND ROYAL WHITE MARBLE STAIRCASE & UPPER PALACE TERRACE
	-- Terrace spans X[-36..36], Z[-56..-24], Y_top = 7.0!
	-- =========================================================================
	addBox(structFolder, origin, "PalaceTerrace", 72, 7.0, 32, 0, 0.0, -40, PEARL_WHITE, true, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "PalaceTerraceGoldRim", 73.6, 1.2, 33.6, 0, 5.4, -40, THAI_GOLD, false, Enum.Material.Plastic, true)

	-- 7 wide white marble steps ascending from Z = -14.0 to Z = -24.0 (Y = 0 -> 7.0)
	for s = 1, 7 do
		local stepH = s * 1.0
		local stepZ = -13.5 - (s - 1) * 1.5
		addBox(structFolder, origin, "RoyalStep_" .. s, 26.0, stepH, 1.7, 0, 0.0, stepZ, PEARL_WHITE, true, Enum.Material.Plastic, false)
	end

	-- Golden Stepped Naga Balustrades flanking the Grand Stairs (X = ±14.2)
	for _, side in { -1, 1 } do
		local bx = side * 14.2
		for s = 1, 6 do
			addBox(structFolder, origin, "NagaRail_" .. s, 2.2, 2.2 + s * 1.05, 2.2, bx, 0.0, -13.2 - (s - 1) * 1.9, THAI_GOLD, true, Enum.Material.Plastic, true)
		end
		-- Naga head crest at stair entrance
		addBox(structFolder, origin, "NagaHeadBase", 3.0, 4.2, 3.2, bx, 0.0, -11.2, THAI_GOLD, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "NagaHeadCrest", 1.8, 2.4, 1.8, bx, 4.2, -10.8, PORTAL_GLOW, false, Enum.Material.Neon, false)
	end

	-- =========================================================================
	-- 4. GRAND CENTRAL THAI CELESTIAL PALACE HALL (ปราสาทประธาน)
	-- Centered at X = 0, Z = -43, rising from Y = 7.0 up to Y = 88!
	-- =========================================================================
	local pY = 7.0
	local pZ = -43.0

	-- Lower Palace Hall & Second Story Recessed Gallery
	addBox(structFolder, origin, "PalaceHallLower", 56, 17.0, 22, 0, pY, pZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PalaceHallUpper", 44, 11.5, 18, 0, pY + 17.0, pZ, PEARL_WHITE, true, Enum.Material.Plastic, true)
	-- Projecting Central Grand Porch (มุขหน้า)
	addBox(structFolder, origin, "PalacePorch", 19, 17.5, 8.5, 0, pY, pZ + 12.8, PEARL_WHITE, true, Enum.Material.Plastic, true)

	-- Slender White & Gold Colonnade Pillars across the Palace Facade
	for _, px in { -26.5, -17.5, -9.2, 9.2, 17.5, 26.5 } do
		local pzCol = (math.abs(px) < 12) and (pZ + 16.5) or (pZ + 11.2)
		addBox(structFolder, origin, "FacadeColBase", 2.8, 1.0, 2.8, px, pY, pzCol, THAI_GOLD, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "FacadeCol", 2.1, 15.0, 2.1, px, pY + 1.0, pzCol, PEARL_WHITE, true, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "FacadeColCap", 2.8, 1.0, 2.8, px, pY + 16.0, pzCol, THAI_GOLD, false, Enum.Material.Plastic, true)
	end

	-- 5 Glowing Golden Sanctuary Doorway Portals (inspired by Image 2!)
	addBox(structFolder, origin, "MainPortalFrame", 10.6, 13.0, 1.5, 0, pY, pZ + 16.5, Color3.fromRGB(68, 44, 26), false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "MainSanctuaryPortal", 8.2, 11.4, 1.2, 0, pY + 0.2, pZ + 16.9, PORTAL_GLOW, false, Enum.Material.Neon, false)
	for _, dx in { -22.0, -13.4, 13.4, 22.0 } do
		addBox(structFolder, origin, "SidePortalFrame", 6.4, 10.6, 1.5, dx, pY, pZ + 11.0, Color3.fromRGB(68, 44, 26), false, Enum.Material.Plastic, true)
		addBox(structFolder, origin, "SidePortalGlow", 4.6, 9.2, 1.2, dx, pY + 0.2, pZ + 11.4, PORTAL_GLOW, false, Enum.Material.Neon, false)
	end

	-- Upper Gallery Glowing Windows
	for _, wx in { -16.0, -8.0, 0.0, 8.0, 16.0 } do
		addBox(structFolder, origin, "GalleryWindow", 2.8, 4.6, 1.0, wx, pY + 19.8, pZ + 9.1, PORTAL_GLOW, false, Enum.Material.Neon, false)
		addBox(structFolder, origin, "GalleryWinTrim", 3.6, 0.7, 1.4, wx, pY + 24.4, pZ + 9.2, THAI_GOLD, false, Enum.Material.Plastic, true)
	end

	-- Multi-Tiered Iridescent Sky-Blue & Royal Amethyst Stepped Blocky Roofs (Image 1!)
	buildSteppedRoof(structFolder, origin, 0, pY + 16.8, pZ, 62, 27, 3, 2.0, ROOF_SKY)
	buildSteppedRoof(structFolder, origin, 0, pY + 17.5, pZ + 12.8, 23, 11.5, 4, 2.0, ROOF_SKY)
	buildSteppedRoof(structFolder, origin, 0, pY + 28.4, pZ, 49, 23, 4, 2.2, ROOF_SKY)
	buildSteppedRoof(structFolder, origin, 0, pY + 37.2, pZ, 30, 18, 3, 2.1, ROOF_SKY)
	buildSteppedRoof(structFolder, origin, 0, pY + 43.5, pZ, 20, 15, 3, 2.0, ROOF_AMETHYST)

	-- Amethyst accent trim bands between roof tiers
	addBox(structFolder, origin, "RoofBand1", 52, 1.1, 24, 0, pY + 22.8, pZ, ROOF_AMETHYST, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "RoofBand2", 36, 1.1, 19.5, 0, pY + 36.2, pZ, ROOF_AMETHYST, false, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "PorchBand", 20.5, 1.0, 9.6, 0, pY + 24.5, pZ + 12.8, ROOF_AMETHYST, false, Enum.Material.Plastic, false)

	-- Iconic Golden Pointed Gable Rows (Image 2 facade + Image 1 chofa!)
	buildThaiGableGold(structFolder, origin, 0, pY + 12.0, pZ + 17.2, 13.6, 2.2)
	for _, gx in { -22.0, -13.4, 13.4, 22.0 } do
		buildThaiGableGold(structFolder, origin, gx, pY + 10.0, pZ + 11.6, 8.6, 2.0)
	end
	-- Upper Roofline Golden Gables Row
	buildThaiGableGold(structFolder, origin, 0, pY + 27.2, pZ + 10.2, 14.8, 2.2)
	for _, gx in { -13.0, 13.0 } do
		buildThaiGableGold(structFolder, origin, gx, pY + 26.8, pZ + 9.8, 9.2, 2.0)
	end
	for _, gx in { -22.5, 22.5 } do
		buildThaiGableGold(structFolder, origin, gx, pY + 21.5, pZ + 9.4, 8.4, 2.0)
	end

	-- Sweeping Golden Roof Ridges & Chofa Finials on left/right ends
	addBox(structFolder, origin, "RoofRidgeLow", 64.5, 1.6, 2.0, 0, pY + 16.5, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "ChofaEndL1", 2.2, 5.2, 2.2, -31.8, pY + 17.5, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "ChofaEndR1", 2.2, 5.2, 2.2, 31.8, pY + 17.5, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)

	addBox(structFolder, origin, "RoofRidgeHigh", 51.5, 1.6, 2.0, 0, pY + 28.2, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "ChofaEndL2", 2.0, 5.0, 2.0, -25.2, pY + 29.2, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "ChofaEndR2", 2.0, 5.0, 2.0, 25.2, pY + 29.2, pZ, THAI_GOLD, false, Enum.Material.Plastic, true)

	-- Towering Central Golden Prasat Spire + 4 Symmetrical Rooftop Spires (Image 1 + Image 2!)
	buildThaiSpire(structFolder, origin, 0, pY + 49.5, pZ, 12.6, 1.35, true)
	buildThaiSpire(structFolder, origin, -18.5, pY + 37.2, pZ, 6.8, 0.95, true)
	buildThaiSpire(structFolder, origin, 18.5, pY + 37.2, pZ, 6.8, 0.95, true)
	buildThaiSpire(structFolder, origin, -26.5, pY + 23.0, pZ, 5.6, 0.80, true)
	buildThaiSpire(structFolder, origin, 26.5, pY + 23.0, pZ, 5.6, 0.80, true)

	-- Warm Sanctuary Glow Light illuminating the palace stairs & lotus courtyard
	local palaceGlowAnchor = addBox(structFolder, origin, "PalaceLightAnchor", 1, 1, 1, 0, pY + 10, pZ + 18, PORTAL_GLOW, false, Enum.Material.SmoothPlastic, false)
	palaceGlowAnchor.Transparency = 1
	local pLight = Instance.new("PointLight")
	pLight.Color = Color3.fromRGB(255, 224, 152)
	pLight.Brightness = 1.6
	pLight.Range = 54
	pLight.Shadows = false
	pLight.Parent = palaceGlowAnchor

	-- =========================================================================
	-- 5. FLANKING THAI CELESTIAL PAVILIONS (4 Pavilions framing the Courtyard!)
	-- • East Wing Pavilion (X = +44, Z = +6): Houses the Hero Gacha Shrine!
	-- • West Wing Pavilion (X = -44, Z = +6): Frames the 5 Marble Showcase Pedestals!
	-- • 2 Front Gateway Turrets (X = ±35, Z = -18): Framing the Grand Stairs like Image 1!
	-- =========================================================================
	buildWingPavilion(structFolder, origin, 44.0, 0.0, 6.0, 16.0, 18.0, 15.0, true)
	buildWingPavilion(structFolder, origin, -44.0, 0.0, 6.0, 14.0, 18.0, 13.0, true)
	buildWingPavilion(structFolder, origin, -35.0, 0.0, -18.0, 10.5, 10.5, 9.5, false)
	buildWingPavilion(structFolder, origin, 35.0, 0.0, -18.0, 10.5, 10.5, 9.5, false)

	-- =========================================================================
	-- 6. FLUFFY BLOCKY STUD CLOUDS CRADLING THE PALACE + FLOATING SKY ISLETS
	-- =========================================================================
	local cloudClusters = {
		-- Front-left & Front-right cloud pillows
		{ -62, -10.5, 36, 30, 8.5, 24 },
		{ -60, -2.5, 34, 21, 5.5, 17 },
		{ 62, -10.5, 36, 30, 8.5, 24 },
		{ 60, -2.5, 34, 21, 5.5, 17 },
		-- Side cloud banks (West & East)
		{ -72, -11.0, -6, 26, 9.5, 34 },
		{ -74, -2.0, -4, 18, 6.0, 22 },
		{ 72, -11.0, -6, 26, 9.5, 34 },
		{ 74, -2.0, -4, 18, 6.0, 22 },
		-- Back cloud banks framing the Grand Palace
		{ -52, -9.5, -62, 34, 10.0, 24 },
		{ -56, -0.5, -65, 22, 7.0, 16 },
		{ 52, -9.5, -62, 34, 10.0, 24 },
		{ 56, -0.5, -65, 22, 7.0, 16 },
		{ 0, -10.0, -70, 46, 11.0, 24 },
		{ 0, -0.2, -74, 30, 7.0, 16 },
		-- Front-South floating puffs flanking the Cloud Bridge
		{ -30, -11.5, 48, 28, 7.5, 18 },
		{ 30, -11.5, 48, 28, 7.5, 18 },
	}
	for i, c in ipairs(cloudClusters) do
		local cx, cy, cz, sx, sy, sz = c[1], c[2], c[3], c[4], c[5], c[6]
		addBox(structFolder, origin, "CloudWhite_" .. i, sx, sy, sz, cx, cy, cz, CLOUD_WHITE, false, Enum.Material.Plastic, false)
		-- Soft lavender-tinted lower cloud belly
		addBox(structFolder, origin, "CloudBelly_" .. i, sx + 3.0, 5.0, sz + 3.0, cx, cy - 4.8, cz, CLOUD_TINT, false, Enum.Material.Plastic, false)
	end

	-- 2 Floating Celestial Mini-Shrine Sky Islets hovering high left & right (Image 1!)
	buildFloatingSkyIslet(structFolder, origin, -62, 42, -48)
	buildFloatingSkyIslet(structFolder, origin, 64, 48, -44)

	-- =========================================================================
	-- 7. SOUTH CLOUD BRIDGE & FLOATING SIDE PRACTICE CLOUD ISLET (Z = +34..+74)
	-- Keeps the main Celestial Palace Plaza 100% open while keeping PracticeTable accessible!
	-- =========================================================================
	addBox(structFolder, origin, "CloudBridgeDeck", 14.0, 2.2, 16.0, 0, -2.2, 41.0, PEARL_WHITE, true, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "CloudBridgeGoldL", 1.1, 1.4, 16.0, -6.8, 0.0, 41.0, THAI_GOLD, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CloudBridgeGoldR", 1.1, 1.4, 16.0, 6.8, 0.0, 41.0, THAI_GOLD, true, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "CloudBridgeRunner", 8.0, 0.08, 16.0, 0, 0.0, 41.0, ROOF_SKY_LIGHT, false, Enum.Material.Plastic, false)

	-- Practice Floating Cloud Islet (X[-22..22], Z[48..76], Y_top = 0.0)
	addBox(structFolder, origin, "PracticeIsletDeck", 44.0, 3.0, 28.0, 0, -3.0, 62.0, CLOUD_WHITE, true, Enum.Material.Plastic, false)
	addBox(structFolder, origin, "PracticeIsletGold", 45.6, 1.2, 29.6, 0, -1.6, 62.0, THAI_GOLD, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PracticeIsletUnder", 34.0, 5.5, 20.0, 0, -8.5, 62.0, CLOUD_TINT, false, Enum.Material.Plastic, true)
	addBox(structFolder, origin, "PracticeIsletSpike", 6.0, 6.0, 6.0, 0, -14.5, 62.0, CRYSTAL_CYAN, false, Enum.Material.Neon, false)
	for _, cp in { { -21.0, 49.0 }, { 21.0, 49.0 }, { -21.0, 75.0 }, { 21.0, 75.0 } } do
		buildCornerPillar(structFolder, origin, cp[1], 0.0, cp[2])
	end
end

return CelestialPalaceBuilder
