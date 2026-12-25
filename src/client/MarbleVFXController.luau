local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SkillModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkillModels"))

local MarbleVFXController = {}

local vfxFolder: Folder? = nil
local shakeTime = 0
local shakeDuration = 0
local shakeIntensity = 0
local rng = Random.new()

type ActiveRigTrack = {
	skillId: string,
	rig: SkillModels.SkillRig,
}

local armedRigsByKey: { [string]: ActiveRigTrack } = {}
local shieldRigsByKey: { [string]: SkillModels.SkillRig } = {}

local function getVfxFolder(): Folder
	if vfxFolder and vfxFolder.Parent then
		return vfxFolder
	end
	local f = Workspace:FindFirstChild("ClientMarbleVFX")
	if not f then
		f = Instance.new("Folder")
		f.Name = "ClientMarbleVFX"
		f.Parent = Workspace
	end
	vfxFolder = f :: Folder
	return vfxFolder
end

local function rgbToColor(arr: any, fallback: Color3): Color3
	if typeof(arr) == "Color3" then
		return arr
	end
	if type(arr) == "table" and type(arr[1]) == "number" and type(arr[2]) == "number" and type(arr[3]) == "number" then
		return Color3.new(arr[1], arr[2], arr[3])
	end
	return fallback
end

local function arrToVec3(arr: any, fallback: Vector3): Vector3
	if typeof(arr) == "Vector3" then
		return arr
	end
	if type(arr) == "table" and type(arr[1]) == "number" and type(arr[2]) == "number" and type(arr[3]) == "number" then
		return Vector3.new(arr[1], arr[2], arr[3])
	end
	return fallback
end

local function startShake(intensity: number, duration: number)
	shakeIntensity = math.max(shakeIntensity, intensity)
	shakeDuration = math.max(shakeDuration, duration)
	shakeTime = shakeDuration
end

function MarbleVFXController.GetCameraShakeOffset(dt: number): Vector3
	if shakeTime <= 0 then
		shakeIntensity = 0
		shakeDuration = 0
		return Vector3.zero
	end
	shakeTime = math.max(0, shakeTime - dt)
	local falloff = (shakeDuration > 0) and (shakeTime / shakeDuration) or 0
	local mag = shakeIntensity * falloff
	return Vector3.new(
		rng:NextNumber(-mag, mag),
		rng:NextNumber(-mag, mag),
		rng:NextNumber(-mag * 0.5, mag * 0.5)
	)
end

local function spawnShockwave(pos: Vector3, color: Color3, startSize: number, endSize: number, duration: number, orientCF: CFrame?)
	local folder = getVfxFolder()
	local ring = Instance.new("Part")
	ring.Name = "ShockwaveRing"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.22
	ring.Size = Vector3.new(0.09, startSize, startSize)
	if orientCF then
		ring.CFrame = orientCF
	else
		ring.CFrame = CFrame.new(pos.X, math.max(0.08, pos.Y), pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	end
	ring.Parent = folder

	local tw = TweenService:Create(
		ring,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.04, endSize, endSize),
			Transparency = 1,
		}
	)
	tw:Play()
	tw.Completed:Connect(function()
		if ring.Parent then ring:Destroy() end
	end)
end

local function spawnGlintBurst(pos: Vector3, colorA: Color3, colorB: Color3, count: number)
	local folder = getVfxFolder()
	local host = Instance.new("Part")
	host.Name = "SparkleHost"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.Position = pos
	host.Parent = folder

	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(colorA, colorB)
	pe.LightEmission = 0.85
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.6, 0.16),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new(0.05, 1)
	pe.Lifetime = NumberRange.new(0.22, 0.42)
	pe.Speed = NumberRange.new(8, 22)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Acceleration = Vector3.new(0, -35, 0)
	pe.Rate = 0
	pe.Parent = host

	pe:Emit(count)
	task.delay(0.6, function()
		if host.Parent then host:Destroy() end
	end)
end

type ShardData = {
	part: BasePart,
	pos: Vector3,
	vel: Vector3,
	rot: CFrame,
	rotVel: Vector3,
	baseTrans: number,
}

local function launchShards(
	origin: Vector3,
	count: number,
	primary: Color3,
	secondary: Color3,
	shell: Color3,
	speedMin: number,
	speedMax: number,
	upMin: number,
	upMax: number,
	sizeScale: number,
	lifetime: number,
	studdedBlocks: boolean?
)
	local folder = getVfxFolder()
	local shards: { ShardData } = {}
	local floorY = 0.08
	local gravity = 68

	for i = 1, count do
		local isShell = (not studdedBlocks) and (i % 2 == 0)
		local isCore = (not isShell) and (i % 3 == 0)
		local part: BasePart
		if studdedBlocks or (i % 3 == 0) then
			part = Instance.new("Part")
		else
			part = Instance.new("WedgePart")
		end
		part.Name = studdedBlocks and ("StudShard_" .. i) or ("MarbleShard_" .. i)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false

		local baseTrans = 0
		if studdedBlocks then
			part.Material = (i % 3 == 0) and Enum.Material.Neon or Enum.Material.Plastic
			part.Color = (i % 3 == 0) and secondary or primary
			part.TopSurface = Enum.SurfaceType.Studs
			part.BottomSurface = Enum.SurfaceType.Inlet
		elseif isShell then
			part.Material = Enum.Material.Glass
			part.Color = shell
			part.Reflectance = 0.35
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			baseTrans = 0.25
		elseif isCore then
			part.Material = Enum.Material.Neon
			part.Color = secondary
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			baseTrans = 0.05
		else
			part.Material = Enum.Material.SmoothPlastic
			part.Color = primary
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			baseTrans = 0.0
		end
		part.Transparency = baseTrans

		local sx = rng:NextNumber(0.18, 0.34) * sizeScale
		local sy = rng:NextNumber(0.14, 0.26) * sizeScale
		local sz = rng:NextNumber(0.20, 0.38) * sizeScale
		part.Size = Vector3.new(sx, sy, sz)

		local angle = ((i - 1) / count) * math.pi * 2 + rng:NextNumber(-0.28, 0.28)
		local hSpeed = rng:NextNumber(speedMin, speedMax)
		local vSpeed = rng:NextNumber(upMin, upMax)
		local startOffset = Vector3.new(math.cos(angle) * 0.22, rng:NextNumber(-0.08, 0.24), math.sin(angle) * 0.22)
		local startPos = origin + startOffset
		local rot = CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))

		part.CFrame = CFrame.new(startPos) * rot
		part.Parent = folder

		table.insert(shards, {
			part = part,
			pos = startPos,
			vel = Vector3.new(math.cos(angle) * hSpeed, vSpeed, math.sin(angle) * hSpeed),
			rot = rot,
			rotVel = Vector3.new(rng:NextNumber(-14, 14), rng:NextNumber(-14, 14), rng:NextNumber(-14, 14)),
			baseTrans = baseTrans,
		})
	end

	local elapsed = 0
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		local tNorm = math.clamp(elapsed / lifetime, 0, 1)
		local fade = (tNorm > 0.55) and ((tNorm - 0.55) / 0.45) or 0

		for _, s in shards do
			if not s.part.Parent then continue end
			s.vel = Vector3.new(s.vel.X, s.vel.Y - gravity * dt, s.vel.Z)
			s.pos += s.vel * dt
			if s.pos.Y < floorY then
				s.pos = Vector3.new(s.pos.X, floorY, s.pos.Z)
				if s.vel.Y < -1.5 then
					s.vel = Vector3.new(s.vel.X * 0.62, -s.vel.Y * 0.42, s.vel.Z * 0.62)
					s.rotVel = s.rotVel * 0.72
				else
					s.vel = Vector3.new(s.vel.X * 0.80, 0, s.vel.Z * 0.80)
					s.rotVel = s.rotVel * 0.80
				end
			end
			s.rot = s.rot * CFrame.Angles(s.rotVel.X * dt, s.rotVel.Y * dt, s.rotVel.Z * dt)
			s.part.CFrame = CFrame.new(s.pos) * s.rot
			s.part.Transparency = s.baseTrans + (1 - s.baseTrans) * fade
		end

		if elapsed >= lifetime then
			if conn then conn:Disconnect() end
			for _, s in shards do
				if s.part.Parent then s.part:Destroy() end
			end
		end
	end)
end

local function spawnTemporarySkillModel(skillId: string, rootCF: CFrame, scale: number, duration: number, dirSign: number?, dropToFloor: boolean?)
	local folder = getVfxFolder()
	local rig = SkillModels.Create(skillId, folder, scale, false)
	local startCF = dropToFloor and (rootCF + Vector3.new(0, 0.55, 0)) or rootCF
	SkillModels.SetPivot(rig, startCF, 0, dirSign or 1)

	local elapsed = 0
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		local tNorm = math.clamp(elapsed / duration, 0, 1)
		local curCF = rootCF
		if dropToFloor then
			local slam = math.clamp(elapsed / 0.10, 0, 1)
			curCF = startCF:Lerp(rootCF, slam)
		end
		SkillModels.SetPivot(rig, curCF, elapsed * 1.8, dirSign or 1)
		if tNorm > 0.55 then
			SkillModels.SetTransparency(rig, (tNorm - 0.55) / 0.45)
		end
		if elapsed >= duration then
			if conn then conn:Disconnect() end
			SkillModels.Destroy(rig)
		end
	end)
end

function MarbleVFXController.PlayDamage(pos: Vector3, colorPayload: any)
	local col = rgbToColor(colorPayload, Color3.fromRGB(255, 80, 70))
	spawnShockwave(pos, Color3.fromRGB(255, 110, 95), 0.7, 2.8, 0.20)
	spawnGlintBurst(pos, Color3.new(1, 1, 1), col, 7)
	launchShards(pos, 5, col, Color3.new(1, 1, 1), Color3.fromRGB(225, 240, 250), 6, 12, 5, 10, 0.68, 0.55, false)
	startShake(0.18, 0.14)
end

function MarbleVFXController.PlayShatter(pos: Vector3, palettePayload: any)
	local primary = Color3.fromRGB(245, 68, 72)
	local secondary = Color3.fromRGB(255, 245, 230)
	local shell = Color3.fromRGB(220, 244, 248)
	if type(palettePayload) == "table" then
		primary = rgbToColor(palettePayload[1], primary)
		secondary = rgbToColor(palettePayload[2], secondary)
		shell = rgbToColor(palettePayload[3], shell)
	end

	local folder = getVfxFolder()
	local flash = Instance.new("Part")
	flash.Name = "ShatterFlash"
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.CanTouch = false
	flash.CastShadow = false
	flash.Shape = Enum.PartType.Ball
	flash.Material = Enum.Material.Neon
	flash.Color = Color3.new(1, 1, 1)
	flash.Transparency = 0.05
	flash.Size = Vector3.new(0.9, 0.9, 0.9)
	flash.Position = pos
	flash.Parent = folder
	local flashTw = TweenService:Create(
		flash,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(2.7, 2.7, 2.7), Transparency = 1 }
	)
	flashTw:Play()
	flashTw.Completed:Connect(function()
		if flash.Parent then flash:Destroy() end
	end)

	spawnShockwave(pos, primary:Lerp(Color3.new(1, 1, 1), 0.35), 1.0, 5.2, 0.28)
	spawnGlintBurst(pos, Color3.new(1, 1, 1), primary, 18)
	launchShards(pos, 16, primary, secondary, shell, 10, 22, 9, 17, 1.0, 1.10, false)
	startShake(0.42, 0.24)
end

-- Sync persistent 3D Stud skill rigs (armed aura & Golden Aegis shields) on active marbles
function MarbleVFXController.SyncMarbleSkills(
	activeFolder: Instance?,
	showVisuals: boolean,
	nowClock: number,
	localKey: string?,
	localAimDir: Vector3?
)
	local folder = getVfxFolder()
	local seenArmed: { [string]: boolean } = {}
	local seenShield: { [string]: boolean } = {}

	if showVisuals and activeFolder then
		for _, m in activeFolder:GetChildren() do
			if not m:IsA("BasePart") then continue end
			local key = tostring(m:GetAttribute("OwnerKey") or "")
			if key == "" then continue end

			local armedSkill = tostring(m:GetAttribute("ArmedSkill") or "")
			local curveSign = tonumber(m:GetAttribute("CurveSign")) or 1
			local shieldActive = (m:GetAttribute("ShieldActive") == true)

			if armedSkill ~= "" then
				seenArmed[key] = true
				local tr = armedRigsByKey[key]
				if not tr or tr.skillId ~= armedSkill or not tr.rig.model.Parent then
					if tr then SkillModels.Destroy(tr.rig) end
					tr = {
						skillId = armedSkill,
						rig = SkillModels.Create(armedSkill, folder, 0.72, false),
					}
					armedRigsByKey[key] = tr
				end

				local fwd: Vector3
				if localKey and key == localKey and localAimDir and localAimDir.Magnitude > 0.05 then
					fwd = Vector3.new(localAimDir.X, 0, localAimDir.Z)
					fwd = (fwd.Magnitude > 0.01) and fwd.Unit or Vector3.new(0, 0, -1)
				else
					local vel = m.AssemblyLinearVelocity
					local flatVel = Vector3.new(vel.X, 0, vel.Z)
					if flatVel.Magnitude > 1.2 then
						fwd = flatVel.Unit
					else
						local lv = m.CFrame.LookVector
						local fl = Vector3.new(lv.X, 0, lv.Z)
						fwd = (fl.Magnitude > 0.01) and fl.Unit or Vector3.new(0, 0, -1)
					end
				end

				local rootCF: CFrame
				if armedSkill == "JadeBrake" then
					rootCF = CFrame.new(m.Position.X, math.max(0.05, m.Position.Y - 0.36), m.Position.Z)
				else
					rootCF = CFrame.lookAt(m.Position, m.Position + fwd)
				end
				SkillModels.SetPivot(tr.rig, rootCF, nowClock, curveSign)
			end

			if shieldActive then
				seenShield[key] = true
				local sRig = shieldRigsByKey[key]
				if not sRig or not sRig.model.Parent then
					sRig = SkillModels.Create("GoldenAegis", folder, 0.76, false)
					shieldRigsByKey[key] = sRig
				end
				SkillModels.SetPivot(sRig, CFrame.new(m.Position), nowClock, 1)
			end
		end
	end

	for k, tr in armedRigsByKey do
		if not seenArmed[k] then
			SkillModels.Destroy(tr.rig)
			armedRigsByKey[k] = nil
		end
	end
	for k, sRig in shieldRigsByKey do
		if not seenShield[k] then
			SkillModels.Destroy(sRig)
			shieldRigsByKey[k] = nil
		end
	end
end

-- One-shot Anime Skill VFX dispatcher
function MarbleVFXController.PlaySkillVFX(pos: Vector3, payload: any)
	if type(payload) ~= "table" then return end
	local skillId = tostring(payload.skillId or "")
	local action = tostring(payload.action or "Activate")
	local folder = getVfxFolder()

	if skillId == "CrimsonDrive" then
		if action == "Launch" then
			local dir = arrToVec3(payload.dir, Vector3.new(0, 0, -1))
			if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, -1) else dir = dir.Unit end
			local lookCF = CFrame.lookAt(pos, pos + dir)

			-- Thruster afterimage burst
			spawnTemporarySkillModel("CrimsonDrive", lookCF, 0.86, 0.34, 1, false)

			-- 3 Staggered Sonic Boom rings perpendicular to flight direction + laser beam
			for i = 0, 2 do
				task.delay(i * 0.05, function()
					local ringPos = pos + dir * (0.8 + i * 1.6)
					local ringCF = CFrame.lookAt(ringPos, ringPos + dir) * CFrame.Angles(0, math.rad(90), 0)
					local col = (i == 0) and Color3.new(1, 1, 1) or Color3.fromRGB(255, 68, 56)
					spawnShockwave(ringPos, col, 0.9, 3.8 + i * 0.5, 0.24, ringCF)
				end)
			end

			local beam = Instance.new("Part")
			beam.Name = "CrimsonLaserTrail"
			beam.Anchored = true
			beam.CanCollide = false
			beam.CanQuery = false
			beam.CanTouch = false
			beam.CastShadow = false
			beam.Material = Enum.Material.Neon
			beam.Color = Color3.fromRGB(255, 62, 58)
			beam.Transparency = 0.15
			beam.Size = Vector3.new(0.42, 0.42, 11.0)
			beam.CFrame = CFrame.lookAt(pos + dir * 5.5, pos + dir * 11.0)
			beam.Parent = folder
			local tw = TweenService:Create(
				beam,
				TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.06, 0.06, 14.0), Transparency = 1 }
			)
			tw:Play()
			tw.Completed:Connect(function()
				if beam.Parent then beam:Destroy() end
			end)

			spawnGlintBurst(pos, Color3.new(1, 1, 1), Color3.fromRGB(255, 72, 48), 14)
			startShake(0.30, 0.18)
		elseif action == "Impact" then
			spawnShockwave(pos, Color3.fromRGB(255, 72, 48), 1.0, 5.6, 0.26)
			spawnGlintBurst(pos, Color3.fromRGB(255, 228, 120), Color3.fromRGB(255, 52, 48), 16)
			launchShards(pos, 8, Color3.fromRGB(245, 48, 56), Color3.fromRGB(255, 185, 60), Color3.new(1, 1, 1), 9, 18, 6, 12, 0.78, 0.60, true)
			startShake(0.36, 0.20)
		end

	elseif skillId == "ThunderFlash" then
		if action == "Launch" then
			local dir = arrToVec3(payload.dir, Vector3.new(0, 0, -1))
			if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, -1) else dir = dir.Unit end
			local lookCF = CFrame.lookAt(pos, pos + dir)

			-- Stud thunder sheath afterimage burst
			spawnTemporarySkillModel("ThunderFlash", lookCF, 0.90, 0.36, 1, false)

			-- 3 Staggered Cyan/Gold shock rings
			for i = 0, 2 do
				task.delay(i * 0.04, function()
					local ringPos = pos + dir * (0.7 + i * 1.7)
					local ringCF = CFrame.lookAt(ringPos, ringPos + dir) * CFrame.Angles(0, math.rad(90), 0)
					local col = (i % 2 == 0) and Color3.fromRGB(255, 232, 72) or Color3.fromRGB(64, 224, 255)
					spawnShockwave(ringPos, col, 0.85, 4.0 + i * 0.55, 0.22, ringCF)
				end)
			end

			-- Zigzag neon lightning streak forward
			local right = dir:Cross(Vector3.new(0, 1, 0))
			if right.Magnitude < 0.01 then right = Vector3.new(1, 0, 0) else right = right.Unit end
			local segCount = 5
			local totalLen = 12.0
			local prevPt = pos
			for s = 1, segCount do
				local frac = s / segCount
				local jitter = (s < segCount) and right * ((s % 2 == 0 and 1 or -1) * rng:NextNumber(0.35, 0.85)) or Vector3.zero
				local nextPt = pos + dir * (totalLen * frac) + jitter
				local delta = nextPt - prevPt
				local bolt = Instance.new("Part")
				bolt.Name = "ThunderLaunchBolt"
				bolt.Anchored = true
				bolt.CanCollide = false
				bolt.CanQuery = false
				bolt.CanTouch = false
				bolt.CastShadow = false
				bolt.Material = Enum.Material.Neon
				bolt.Color = (s % 2 == 0) and Color3.fromRGB(64, 228, 255) or Color3.fromRGB(255, 232, 68)
				bolt.Transparency = 0.08
				bolt.Size = Vector3.new(0.24, 0.24, delta.Magnitude + 0.12)
				bolt.CFrame = CFrame.lookAt(prevPt + delta * 0.5, nextPt)
				bolt.Parent = folder
				local tw = TweenService:Create(
					bolt,
					TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Size = Vector3.new(0.05, 0.05, delta.Magnitude + 0.2), Transparency = 1 }
				)
				tw:Play()
				tw.Completed:Connect(function()
					if bolt.Parent then bolt:Destroy() end
				end)
				prevPt = nextPt
			end

			spawnGlintBurst(pos, Color3.fromRGB(255, 240, 110), Color3.fromRGB(64, 228, 255), 16)
			startShake(0.34, 0.18)
		elseif action == "Impact" then
			spawnShockwave(pos, Color3.fromRGB(255, 228, 64), 1.0, 5.8, 0.26)
			spawnShockwave(pos + Vector3.new(0, 0.12, 0), Color3.fromRGB(62, 222, 255), 0.7, 4.4, 0.22)
			spawnGlintBurst(pos, Color3.fromRGB(255, 248, 160), Color3.fromRGB(62, 222, 255), 18)
			launchShards(pos, 9, Color3.fromRGB(255, 214, 38), Color3.fromRGB(62, 222, 255), Color3.fromRGB(28, 64, 178), 10, 19, 6, 13, 0.80, 0.62, true)
			startShake(0.38, 0.22)
		elseif action == "Chain" then
			local fromPos = arrToVec3(payload.fromPos, pos)
			local toPos = arrToVec3(payload.toPos, pos + Vector3.new(0, 0, -4))
			local delta = toPos - fromPos
			local dist = delta.Magnitude
			if dist > 0.25 then
				local fwd = delta.Unit
				local right = fwd:Cross(Vector3.new(0, 1, 0))
				if right.Magnitude < 0.01 then right = Vector3.new(1, 0, 0) else right = right.Unit end
				local segs = math.clamp(math.floor(dist / 2.2), 3, 8)
				local prev = fromPos
				for s = 1, segs do
					local frac = s / segs
					local zig = (s < segs) and right * ((s % 2 == 0 and 1 or -1) * rng:NextNumber(0.45, 0.95)) or Vector3.zero
					local nxt = fromPos + delta * frac + zig
					local d = nxt - prev
					local bolt = Instance.new("Part")
					bolt.Name = "ThunderChainBolt"
					bolt.Anchored = true
					bolt.CanCollide = false
					bolt.CanQuery = false
					bolt.CanTouch = false
					bolt.CastShadow = false
					bolt.Material = Enum.Material.Neon
					bolt.Color = (s % 2 == 0) and Color3.fromRGB(255, 238, 92) or Color3.fromRGB(72, 232, 255)
					bolt.Transparency = 0.05
					bolt.Size = Vector3.new(0.28, 0.28, d.Magnitude + 0.14)
					bolt.CFrame = CFrame.lookAt(prev + d * 0.5, nxt)
					bolt.Parent = folder
					local tw = TweenService:Create(
						bolt,
						TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ Size = Vector3.new(0.05, 0.05, d.Magnitude + 0.18), Transparency = 1 }
					)
					tw:Play()
					tw.Completed:Connect(function()
						if bolt.Parent then bolt:Destroy() end
					end)
					prev = nxt
				end
				spawnShockwave(toPos, Color3.fromRGB(255, 230, 72), 0.7, 3.6, 0.22)
				spawnGlintBurst(toPos, Color3.fromRGB(255, 248, 160), Color3.fromRGB(64, 224, 255), 10)
			end
		end

	elseif skillId == "TidalCurve" then
		local sign = tonumber(payload.curveSign) or 1
		local ownerKey = tostring(payload.ownerKey or "")
		spawnTemporarySkillModel("TidalCurve", CFrame.new(pos), 0.85, 0.36, sign, false)
		spawnShockwave(pos, Color3.fromRGB(24, 198, 255), 0.8, 4.0, 0.25)
		spawnGlintBurst(pos, Color3.new(1, 1, 1), Color3.fromRGB(16, 168, 255), 12)

		if ownerKey ~= "" then
			local elapsed = 0
			local emitAcc = 0
			local conn: RBXScriptConnection? = nil
			conn = RunService.RenderStepped:Connect(function(dt: number)
				elapsed += dt
				emitAcc += dt
				local map = Workspace:FindFirstChild("ActiveMap") or Workspace:FindFirstChild("Map_ThaiMarble_MVP")
				local active = map and map:FindFirstChild("Gameplay_Runtime") and map.Gameplay_Runtime:FindFirstChild("ActiveMarbles")
				local targetM = active and active:FindFirstChild("Marble_" .. ownerKey)
				if targetM and targetM:IsA("BasePart") and emitAcc >= 0.045 then
					emitAcc = 0
					local drop = Instance.new("Part")
					drop.Name = "TidalFoamStud"
					drop.Anchored = true
					drop.CanCollide = false
					drop.CanQuery = false
					drop.CanTouch = false
					drop.CastShadow = false
					drop.Material = (rng:NextNumber() < 0.4) and Enum.Material.Neon or Enum.Material.Plastic
					drop.Color = (rng:NextNumber() < 0.45) and Color3.fromRGB(235, 252, 255) or Color3.fromRGB(18, 164, 248)
					drop.TopSurface = Enum.SurfaceType.Studs
					drop.BottomSurface = Enum.SurfaceType.Inlet
					drop.Size = Vector3.new(0.22, 0.16, 0.22)
					local jitter = Vector3.new(rng:NextNumber(-0.26, 0.26), rng:NextNumber(-0.08, 0.18), rng:NextNumber(-0.26, 0.26))
					drop.CFrame = CFrame.new(targetM.Position + jitter) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
					drop.Parent = folder
					local tw = TweenService:Create(
						drop,
						TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{
							Position = drop.Position + Vector3.new(0, 0.35, 0),
							Size = Vector3.new(0.08, 0.06, 0.08),
							Transparency = 1,
						}
					)
					tw:Play()
					tw.Completed:Connect(function()
						if drop.Parent then drop:Destroy() end
					end)
				end
				if elapsed >= 0.88 or not targetM then
					if conn then conn:Disconnect() end
				end
			end)
		end

	elseif skillId == "GoldenAegis" then
		if action == "Activate" then
			spawnShockwave(pos, Color3.fromRGB(255, 212, 64), 0.8, 4.2, 0.26)
			spawnGlintBurst(pos, Color3.fromRGB(255, 250, 220), Color3.fromRGB(250, 188, 36), 14)
		elseif action == "Break" then
			spawnShockwave(pos, Color3.fromRGB(255, 222, 78), 1.1, 6.0, 0.28)
			spawnGlintBurst(pos, Color3.new(1, 1, 1), Color3.fromRGB(255, 198, 42), 18)
			launchShards(
				pos,
				12,
				Color3.fromRGB(250, 194, 42),
				Color3.fromRGB(255, 248, 220),
				Color3.new(1, 1, 1),
				8,
				18,
				7,
				14,
				0.92,
				0.82,
				true
			)
			startShake(0.34, 0.20)
		end

	elseif skillId == "JadeBrake" then
		local floorCF = CFrame.new(pos.X, 0.03, pos.Z)
		spawnTemporarySkillModel("JadeBrake", floorCF, 0.96, 0.72, 1, true)
		spawnShockwave(Vector3.new(pos.X, 0.08, pos.Z), Color3.fromRGB(80, 255, 156), 4.4, 1.0, 0.22)
		spawnGlintBurst(pos, Color3.fromRGB(190, 255, 220), Color3.fromRGB(24, 212, 98), 14)
		launchShards(pos, 6, Color3.fromRGB(32, 212, 106), Color3.fromRGB(175, 255, 215), Color3.new(1, 1, 1), 3, 7, 5, 9, 0.65, 0.50, true)
		startShake(0.22, 0.15)

	elseif skillId == "VoidVortex" then
		spawnTemporarySkillModel("VoidVortex", CFrame.new(pos.X, math.max(0.55, pos.Y), pos.Z), 1.05, 0.75, 1, false)
		for i = 0, 2 do
			task.delay(i * 0.06, function()
				local col = (i == 1) and Color3.fromRGB(250, 198, 56) or Color3.fromRGB(186, 88, 255)
				spawnShockwave(Vector3.new(pos.X, 0.10 + i * 0.06, pos.Z), col, 11.5 - i * 1.5, 0.9, 0.28)
			end)
		end

		local targets = (type(payload.targets) == "table") and payload.targets or {}
		for _, tArr in targets do
			local tPos = arrToVec3(tArr, pos)
			local delta = tPos - pos
			local dist = delta.Magnitude
			if dist > 0.25 then
				local tether = Instance.new("Part")
				tether.Name = "VoidTetherBeam"
				tether.Anchored = true
				tether.CanCollide = false
				tether.CanQuery = false
				tether.CanTouch = false
				tether.CastShadow = false
				tether.Material = Enum.Material.Neon
				tether.Color = Color3.fromRGB(192, 96, 255)
				tether.Transparency = 0.18
				tether.Size = Vector3.new(0.22, 0.22, dist)
				tether.CFrame = CFrame.lookAt(pos + delta * 0.5, tPos)
				tether.Parent = folder
				local tw = TweenService:Create(
					tether,
					TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{
						Size = Vector3.new(0.05, 0.05, math.max(0.4, dist * 0.25)),
						CFrame = CFrame.lookAt(pos + delta * 0.15, tPos),
						Transparency = 1,
					}
				)
				tw:Play()
				tw.Completed:Connect(function()
					if tether.Parent then tether:Destroy() end
				end)
			end
		end

		spawnGlintBurst(pos, Color3.fromRGB(250, 208, 90), Color3.fromRGB(178, 86, 255), 16)
		startShake(0.28, 0.22)

	elseif skillId == "ClapSwap" then
		local fromPos = arrToVec3(payload.fromPos, pos)
		local toPos = arrToVec3(payload.toPos, pos)
		spawnTemporarySkillModel("ClapSwap", CFrame.new(fromPos), 0.95, 0.55, 1, false)
		spawnTemporarySkillModel("ClapSwap", CFrame.new(toPos), 0.95, 0.55, 1, false)
		spawnShockwave(fromPos, Color3.fromRGB(189, 66, 255), 0.8, 5.2, 0.28)
		spawnShockwave(toPos, Color3.fromRGB(232, 148, 255), 0.8, 5.2, 0.28)
		spawnGlintBurst(fromPos, Color3.new(1, 1, 1), Color3.fromRGB(189, 66, 255), 18)
		spawnGlintBurst(toPos, Color3.fromRGB(240, 180, 255), Color3.fromRGB(120, 40, 220), 18)
		startShake(0.32, 0.20)

	elseif skillId == "SolarNova" then
		spawnTemporarySkillModel("SolarNova", CFrame.new(pos), 1.05, 0.72, 1, false)
		spawnShockwave(pos, Color3.fromRGB(52, 214, 255), 1.2, 12.0, 0.34)
		spawnShockwave(pos + Vector3.new(0, 0.14, 0), Color3.fromRGB(255, 214, 30), 0.8, 9.0, 0.30)
		spawnGlintBurst(pos, Color3.fromRGB(255, 248, 175), Color3.fromRGB(52, 214, 255), 24)
		launchShards(pos, 10, Color3.fromRGB(255, 214, 30), Color3.fromRGB(52, 214, 255), Color3.new(1, 1, 1), 10, 22, 7, 15, 0.88, 0.72, true)
		startShake(0.42, 0.26)

	elseif skillId == "ShadowSplit" then
		spawnTemporarySkillModel("ShadowSplit", CFrame.new(pos), 0.90, 0.42, 1, false)
		spawnShockwave(pos, Color3.fromRGB(250, 122, 26), 0.9, 4.6, 0.24)
		spawnGlintBurst(pos, Color3.fromRGB(61, 224, 255), Color3.fromRGB(250, 122, 26), 14)

	elseif skillId == "RubberRicochet" then
		spawnShockwave(pos, Color3.fromRGB(255, 118, 144), 0.7, 3.8, 0.22)
		spawnShockwave(pos + Vector3.new(0, 0.1, 0), Color3.fromRGB(245, 248, 255), 0.5, 2.8, 0.18)
		spawnGlintBurst(pos, Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 118, 144), 10)
		startShake(0.18, 0.12)

	elseif skillId == "AeroGyro" then
		spawnTemporarySkillModel("AeroGyro", CFrame.new(pos), 0.82, 0.38, 1, false)
		spawnShockwave(pos, Color3.fromRGB(46, 240, 210), 0.8, 4.2, 0.24)
		spawnGlintBurst(pos, Color3.fromRGB(36, 220, 255), Color3.fromRGB(56, 246, 184), 12)

	elseif skillId == "ChronoFreeze" then
		spawnTemporarySkillModel("ChronoFreeze", CFrame.new(pos), 1.15, 0.95, 1, false)
		for i = 0, 2 do
			task.delay(i * 0.08, function()
				local col = (i == 1) and Color3.fromRGB(245, 199, 46) or Color3.fromRGB(41, 240, 133)
				spawnShockwave(Vector3.new(pos.X, 0.12 + i * 0.08, pos.Z), col, 1.4, 18.0 - i * 3.0, 0.42)
			end)
		end
		spawnGlintBurst(pos, Color3.fromRGB(245, 199, 46), Color3.fromRGB(41, 240, 133), 24)
		startShake(0.36, 0.28)

	elseif skillId == "CrescentWave" then
		local dir = arrToVec3(payload.dir, Vector3.new(0, 0, -1))
		if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, -1) else dir = dir.Unit end
		local lookCF = CFrame.lookAt(pos, pos + dir)
		spawnTemporarySkillModel("CrescentWave", lookCF, 1.0, 0.50, 1, false)
		local wave = Instance.new("Part")
		wave.Name = "CrescentWaveBlade"
		wave.Anchored = true
		wave.CanCollide = false
		wave.CanQuery = false
		wave.CanTouch = false
		wave.CastShadow = false
		wave.Material = Enum.Material.Neon
		wave.Color = Color3.fromRGB(41, 209, 255)
		wave.Transparency = 0.12
		wave.Size = Vector3.new(3.6, 2.4, 0.45)
		wave.CFrame = lookCF * CFrame.new(0, 0.8, -1.0)
		wave.Parent = folder
		local tw = TweenService:Create(
			wave,
			TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				CFrame = lookCF * CFrame.new(0, 0.8, -12.0),
				Size = Vector3.new(5.2, 2.8, 0.22),
				Transparency = 1,
			}
		)
		tw:Play()
		tw.Completed:Connect(function()
			if wave.Parent then wave:Destroy() end
		end)
		spawnGlintBurst(pos, Color3.new(1, 1, 1), Color3.fromRGB(41, 209, 255), 18)
		startShake(0.34, 0.22)
	end
end

function MarbleVFXController.PlayPortal(pos: Vector3, colorPayload: any)
	local col = rgbToColor(colorPayload, Color3.fromRGB(88, 218, 255))
	spawnShockwave(pos, col, 0.6, 3.8, 0.26)
	spawnGlintBurst(pos, Color3.new(1, 1, 1), col, 12)
end

function MarbleVFXController.PlayParryReady(pos: Vector3, colorPayload: any)
	local col = rgbToColor(colorPayload, Color3.fromRGB(82, 232, 255))
	spawnShockwave(pos, col, 0.8, 3.2, 0.22)
	spawnGlintBurst(pos, Color3.new(1, 1, 1), col, 8)
end

function MarbleVFXController.PlayParryResult(pos: Vector3, success: boolean)
	if success then
		spawnShockwave(pos, Color3.fromRGB(255, 236, 98), 0.9, 4.8, 0.26)
		spawnGlintBurst(pos, Color3.new(1, 1, 1), Color3.fromRGB(82, 232, 255), 16)
		startShake(0.28, 0.18)
	else
		spawnShockwave(pos, Color3.fromRGB(255, 88, 78), 2.6, 0.7, 0.20)
	end
end

function MarbleVFXController.PlayFeint(pos: Vector3)
	spawnShockwave(pos, Color3.fromRGB(196, 128, 255), 0.5, 2.4, 0.18)
	spawnGlintBurst(pos, Color3.new(1, 1, 1), Color3.fromRGB(168, 96, 255), 6)
end

-- Directional 3D sonic ring + kinetic spark spray when a marble is flicked!
function MarbleVFXController.PlayFlickLaunch(pos: Vector3, payload: any)
	local dir = Vector3.new(0, 0, -1)
	local speed = 35
	local colA = Color3.fromRGB(255, 212, 82)
	local colB = Color3.fromRGB(255, 255, 255)
	local isHunter = false
	if type(payload) == "table" then
		dir = arrToVec3(payload.dir, dir)
		if dir.Magnitude > 0.01 then dir = dir.Unit else dir = Vector3.new(0, 0, -1) end
		speed = tonumber(payload.speed) or 35
		colA = rgbToColor(payload.primary, colA)
		colB = rgbToColor(payload.secondary, colB)
		isHunter = payload.isHunter == true
	end
	if isHunter then
		colA = Color3.fromRGB(255, 72, 42)
		colB = Color3.fromRGB(255, 224, 90)
	end

	local powerAlpha = math.clamp((speed - 12) / 72, 0.15, 1.0)
	local folder = getVfxFolder()

	-- Directional launch sonic ring perpendicular to flick velocity
	local ring = Instance.new("Part")
	ring.Name = "FlickSonicRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.14, 0.7, 0.7)
	ring.Material = Enum.Material.Neon
	ring.Color = colA
	ring.Transparency = 0.12
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CastShadow = false
	local lookCF = CFrame.lookAt(pos + dir * 0.25, pos + dir * 2.0) * CFrame.Angles(0, math.rad(90), 0)
	ring.CFrame = lookCF
	ring.Parent = folder

	local endDiam = 2.0 + powerAlpha * 2.8
	local tw = TweenService:Create(ring, TweenInfo.new(0.24 + powerAlpha * 0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.04, endDiam, endDiam),
		CFrame = CFrame.lookAt(pos - dir * (0.4 + powerAlpha * 0.6), pos + dir * 2.0) * CFrame.Angles(0, math.rad(90), 0),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if ring.Parent then ring:Destroy() end
	end)

	-- High-power / Hunter second golden outer shockwave + subtle camera kick
	if powerAlpha >= 0.55 or isHunter then
		spawnShockwave(pos + Vector3.new(0, -0.35, 0), colB, 0.6, 2.8 + powerAlpha * 2.2, 0.26)
		startShake(0.12 + powerAlpha * 0.12, 0.14)
	end

	-- Backward kinetic launch sparks
	local sparkAnchor = Instance.new("Part")
	sparkAnchor.Size = Vector3.new(0.2, 0.2, 0.2)
	sparkAnchor.Transparency = 1
	sparkAnchor.Anchored = true
	sparkAnchor.CanCollide = false
	sparkAnchor.CanQuery = false
	sparkAnchor.CFrame = CFrame.lookAt(pos, pos - dir)
	sparkAnchor.Parent = folder

	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(colB, colA)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22 + powerAlpha * 0.14),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Lifetime = NumberRange.new(0.18, 0.36)
	pe.Speed = NumberRange.new(7 + powerAlpha * 14, 14 + powerAlpha * 22)
	pe.SpreadAngle = Vector2.new(34, 24)
	pe.Drag = 4.5
	pe.EmissionDirection = Enum.NormalId.Front
	pe.Rate = 0
	pe.Parent = sparkAnchor
	pe:Emit(math.floor(8 + powerAlpha * 14))

	task.delay(0.55, function()
		if sparkAnchor.Parent then sparkAnchor:Destroy() end
	end)
end

-- Client-side speed-scaled rolling VFX rig (sparks + dirt dust + dynamic trail + landing puff + Hunter blaze!)
type RollRig = {
	sparkEmitter: ParticleEmitter,
	dustEmitter: ParticleEmitter,
	glowLight: PointLight,
	prevVy: number,
	wasAirborne: boolean,
	basePrimary: Color3,
	baseSecondary: Color3,
	isHunterVisual: boolean,
}

local _rollRigs: { [BasePart]: RollRig } = {}

local function getOrCreateRollRig(marble: BasePart, overridePrimary: Color3?, overrideSecondary: Color3?): RollRig
	local existing = _rollRigs[marble]
	if existing and existing.sparkEmitter.Parent then
		return existing
	end

	local pc = overridePrimary or marble:GetAttribute("PrimaryColor")
	local sc = overrideSecondary or marble:GetAttribute("SecondaryColor")
	local colA = (typeof(pc) == "Color3") and pc or marble.Color
	local colB = (typeof(sc) == "Color3") and sc or Color3.fromRGB(255, 240, 195)

	local att = marble:FindFirstChild("RollVFXAttach") :: Attachment?
	if not att then
		att = Instance.new("Attachment")
		att.Name = "RollVFXAttach"
		att.Parent = marble
	end

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "RollSparks"
	sparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.35, colA),
		ColorSequenceKeypoint.new(1, colB),
	})
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.20),
		NumberSequenceKeypoint.new(0.5, 0.12),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new(0.05, 1)
	sparks.Lifetime = NumberRange.new(0.18, 0.38)
	sparks.Speed = NumberRange.new(1.2, 4.2)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 3.2
	sparks.Rate = 0
	sparks.Parent = att

	local dust = Instance.new("ParticleEmitter")
	dust.Name = "RollDirtDust"
	dust.Color = ColorSequence.new(Color3.fromRGB(216, 188, 146), Color3.fromRGB(168, 138, 102))
	dust.LightEmission = 0
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24),
		NumberSequenceKeypoint.new(0.5, 0.56),
		NumberSequenceKeypoint.new(1, 0.85),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.52),
		NumberSequenceKeypoint.new(0.6, 0.78),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	dust.Lifetime = NumberRange.new(0.24, 0.45)
	dust.Speed = NumberRange.new(0.8, 2.6)
	dust.SpreadAngle = Vector2.new(180, 45)
	dust.Acceleration = Vector3.new(0, 2.2, 0)
	dust.Drag = 2.5
	dust.Rate = 0
	dust.Parent = att

	local glow = Instance.new("PointLight")
	glow.Name = "RollSpeedLight"
	glow.Color = colA
	glow.Brightness = 0
	glow.Range = 5.5
	glow.Shadows = false
	glow.Parent = marble

	local rig: RollRig = {
		sparkEmitter = sparks,
		dustEmitter = dust,
		glowLight = glow,
		prevVy = 0,
		wasAirborne = false,
		basePrimary = colA,
		baseSecondary = colB,
		isHunterVisual = false,
	}
	_rollRigs[marble] = rig
	return rig
end

local function updateSingleRollRig(marble: BasePart, vel: Vector3, isHunter: boolean, onGround: boolean)
	local rig = getOrCreateRollRig(marble)
	local speed = vel.Magnitude
	local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude

	-- Toggle Hunter fiery overdrive vs regular marble style palette
	if rig.isHunterVisual ~= isHunter then
		rig.isHunterVisual = isHunter
		local cA = isHunter and Color3.fromRGB(255, 68, 38) or rig.basePrimary
		local cB = isHunter and Color3.fromRGB(255, 224, 82) or rig.baseSecondary
		rig.sparkEmitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.3, cA),
			ColorSequenceKeypoint.new(1, cB),
		})
		rig.glowLight.Color = cA
		local trail = marble:FindFirstChildOfClass("Trail")
		if trail then
			trail.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.22, cA),
				ColorSequenceKeypoint.new(1, cB),
			})
		end
	end

	-- Landing impact dust puff when dropping onto dirt
	if rig.wasAirborne and onGround and rig.prevVy < -5.5 then
		rig.dustEmitter:Emit(math.clamp(math.floor(math.abs(rig.prevVy) * 0.7), 4, 12))
		spawnShockwave(marble.Position + Vector3.new(0, -0.4, 0), Color3.fromRGB(224, 198, 154), 0.45, 2.0, 0.22)
	end
	rig.wasAirborne = not onGround
	rig.prevVy = vel.Y

	-- Speed-scaled spark rate, dust rate, glow light, and ribbon trail lifetime!
	local speedAlpha = math.clamp((speed - 2.8) / 38.0, 0, 1)
	if speed > 2.8 then
		rig.sparkEmitter.Rate = (isHunter and 24 or 10) + speedAlpha * (isHunter and 48 or 34)
		rig.dustEmitter.Rate = (onGround and horizSpeed > 5.5) and (6 + speedAlpha * 24) or 0
		rig.glowLight.Brightness = (isHunter and 1.1 or 0.35) + speedAlpha * (isHunter and 1.8 or 1.25)
		rig.glowLight.Range = 5.0 + speedAlpha * 5.0
	else
		rig.sparkEmitter.Rate = isHunter and 8 or 0
		rig.dustEmitter.Rate = 0
		rig.glowLight.Brightness = isHunter and 0.75 or 0
	end

	local trail = marble:FindFirstChildOfClass("Trail")
	if trail then
		trail.Enabled = speed > 1.8
		trail.Lifetime = 0.22 + speedAlpha * (isHunter and 0.40 or 0.28)
	end
end

function MarbleVFXController.SyncRollingVFX(activeFolder: Instance?, hunterKey: string?)
	local seen: { [BasePart]: boolean } = {}
	if activeFolder then
		for _, ch in activeFolder:GetChildren() do
			if ch:IsA("BasePart") then
				seen[ch] = true
				local ownerKey = ch:GetAttribute("OwnerKey")
				local isHunter = (hunterKey ~= nil and ownerKey == hunterKey) or (ch:GetAttribute("IsHunter") == true)
				local onGround = ch.Position.Y <= 0.85
				updateSingleRollRig(ch, ch.AssemblyLinearVelocity, isHunter, onGround)
			end
		end
	end
	for marble, rig in _rollRigs do
		if not seen[marble] or not marble.Parent then
			if rig.sparkEmitter.Parent then rig.sparkEmitter:Destroy() end
			if rig.dustEmitter.Parent then rig.dustEmitter:Destroy() end
			if rig.glowLight.Parent then rig.glowLight:Destroy() end
			_rollRigs[marble] = nil
		end
	end
end

function MarbleVFXController.UpdatePracticeMarbleVFX(marble: BasePart, vel: Vector3, isHunter: boolean, onGround: boolean, primary: Color3, secondary: Color3)
	-- Ensure tapered glowing Trail exists on PracticeTable player marble too!
	if not marble:FindFirstChild("MarbleRollTrail") then
		local a0 = Instance.new("Attachment")
		a0.Name = "TrailTop"
		a0.Position = Vector3.new(0, 0.28, 0)
		a0.Parent = marble
		local a1 = Instance.new("Attachment")
		a1.Name = "TrailBottom"
		a1.Position = Vector3.new(0, -0.28, 0)
		a1.Parent = marble
		local tr = Instance.new("Trail")
		tr.Name = "MarbleRollTrail"
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.FaceCamera = true
		tr.MinLength = 0.06
		tr.LightEmission = 0.85
		tr.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.25, primary),
			ColorSequenceKeypoint.new(1, secondary),
		})
		tr.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.5, 0.55),
			NumberSequenceKeypoint.new(1, 0.0),
		})
		tr.Transparency = NumberSequence.new(0.15, 1.0)
		tr.Lifetime = 0.34
		tr.Parent = marble
	end
	getOrCreateRollRig(marble, primary, secondary)
	updateSingleRollRig(marble, vel, isHunter, onGround)
end

return MarbleVFXController