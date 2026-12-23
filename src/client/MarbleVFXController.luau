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
					-- Cylinder local X is axis -> align local X along dir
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

	elseif skillId == "TidalCurve" then
		local sign = tonumber(payload.curveSign) or 1
		local ownerKey = tostring(payload.ownerKey or "")
		spawnTemporarySkillModel("TidalCurve", CFrame.new(pos), 0.85, 0.36, sign, false)
		spawnShockwave(pos, Color3.fromRGB(24, 198, 255), 0.8, 4.0, 0.25)
		spawnGlintBurst(pos, Color3.new(1, 1, 1), Color3.fromRGB(16, 168, 255), 12)

		-- Follow marble for 0.85s spawning classic Stud seafoam droplets along the curved wake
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
		-- Slam 3D Stud Jade Anchor seal onto floor + contracting emerald lock ring
		local floorCF = CFrame.new(pos.X, 0.03, pos.Z)
		spawnTemporarySkillModel("JadeBrake", floorCF, 0.96, 0.72, 1, true)
		spawnShockwave(Vector3.new(pos.X, 0.08, pos.Z), Color3.fromRGB(80, 255, 156), 4.4, 1.0, 0.22)
		spawnGlintBurst(pos, Color3.fromRGB(190, 255, 220), Color3.fromRGB(24, 212, 98), 14)
		launchShards(pos, 6, Color3.fromRGB(32, 212, 106), Color3.fromRGB(175, 255, 215), Color3.new(1, 1, 1), 3, 7, 5, 9, 0.65, 0.50, true)
		startShake(0.22, 0.15)

	elseif skillId == "VoidVortex" then
		-- Spinning 3D Stud Void Core + 3 imploding dark-violet rings + gravity tether beams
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

return MarbleVFXController
