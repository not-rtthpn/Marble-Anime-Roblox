--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MapManager = require(script.Parent:WaitForChild("MapManager"))

local SchoolBallService = {}

type BallState = "Inactive" | "Waiting" | "Warning" | "Rolling"

local BALL_RADIUS = 1.55
local HIT_RADIUS = 2.75
local WARNING_DURATION = 1.8

SchoolBallService._initialized = false
SchoolBallService._enabled = false
SchoolBallService._state = "Inactive" :: BallState
SchoolBallService._model = nil :: Model?
SchoolBallService._ballParts = {} :: { { part: BasePart, localCF: CFrame } }
SchoolBallService._warnStrip = nil :: BasePart?
SchoolBallService._warnGui = nil :: BillboardGui?
SchoolBallService._warnLabel = nil :: TextLabel?
SchoolBallService._timer = 0
SchoolBallService._waitTarget = 12
SchoolBallService._pos = Vector3.new(40, 1.55, 0)
SchoolBallService._dir = Vector3.new(-1, 0, 0)
SchoolBallService._speed = 25
SchoolBallService._rollClock = 0
SchoolBallService._spinRot = CFrame.new()
SchoolBallService._hitCooldowns = {} :: { [BasePart]: number }
SchoolBallService._rng = Random.new()

local function makeBallPart(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.Parent = parent
	return p
end

local function buildBallRig(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "SchoolPlasticBall"

	local parts: { { part: BasePart, localCF: CFrame } } = {}
	local d = BALL_RADIUS * 2

	-- Classic colorful Thai childhood striped plastic soccer ball!
	local core = makeBallPart(model, "BallCore", Enum.PartType.Ball, Vector3.new(d, d, d), Color3.fromRGB(246, 246, 244), Enum.Material.SmoothPlastic)
	table.insert(parts, { part = core, localCF = CFrame.new() })

	local bandRed = makeBallPart(model, "BandRed", Enum.PartType.Cylinder, Vector3.new(0.46, d * 1.01, d * 1.01), Color3.fromRGB(235, 52, 48), Enum.Material.SmoothPlastic)
	table.insert(parts, { part = bandRed, localCF = CFrame.Angles(0, 0, 0) })

	local bandBlue = makeBallPart(model, "BandBlue", Enum.PartType.Cylinder, Vector3.new(0.46, d * 1.01, d * 1.01), Color3.fromRGB(36, 138, 242), Enum.Material.SmoothPlastic)
	table.insert(parts, { part = bandBlue, localCF = CFrame.Angles(0, math.rad(90), 0) })

	local bandYellow = makeBallPart(model, "BandYellow", Enum.PartType.Cylinder, Vector3.new(0.42, d * 1.01, d * 1.01), Color3.fromRGB(252, 208, 44), Enum.Material.SmoothPlastic)
	table.insert(parts, { part = bandYellow, localCF = CFrame.Angles(0, 0, math.rad(90)) })

	-- Warning ground strip at entry edge
	local strip = makeBallPart(model, "BallWarnStrip", Enum.PartType.Block, Vector3.new(2.2, 0.08, 5.2), Color3.fromRGB(255, 204, 42), Enum.Material.Neon)
	strip.CastShadow = false
	strip.Transparency = 1

	local bb = Instance.new("BillboardGui")
	bb.Name = "BallWarnGui"
	bb.Adornee = strip
	bb.Size = UDim2.fromOffset(170, 42)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.0, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 130
	bb.Enabled = false
	bb.Parent = strip

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextSize = 20
	lbl.TextColor3 = Color3.fromRGB(255, 224, 68)
	lbl.TextStrokeColor3 = Color3.fromRGB(142, 24, 18)
	lbl.TextStrokeTransparency = 0
	lbl.Text = "⚽ ระวังบอล!!"
	lbl.Parent = bb

	model.PrimaryPart = core
	model.Parent = parent

	SchoolBallService._model = model
	SchoolBallService._ballParts = parts
	SchoolBallService._warnStrip = strip
	SchoolBallService._warnGui = bb
	SchoolBallService._warnLabel = lbl
end

local function setBallVisible(visible: boolean)
	local tr = visible and 0 or 1
	for _, entry in SchoolBallService._ballParts do
		entry.part.Transparency = tr
	end
end

local function updateBallPose(pos: Vector3, rotCF: CFrame)
	local rootCF = CFrame.new(pos) * rotCF
	for _, entry in SchoolBallService._ballParts do
		entry.part.CFrame = rootCF * entry.localCF
	end
end

function SchoolBallService.DestroyRig()
	if SchoolBallService._model and SchoolBallService._model.Parent then
		SchoolBallService._model:Destroy()
	end
	SchoolBallService._model = nil
	table.clear(SchoolBallService._ballParts)
	SchoolBallService._warnStrip = nil
	SchoolBallService._warnGui = nil
	SchoolBallService._warnLabel = nil
	SchoolBallService._enabled = false
	SchoolBallService._state = "Inactive"
	table.clear(SchoolBallService._hitCooldowns)
end

function SchoolBallService.OnMapLoaded(mapModel: Instance?, mapInfo: any?)
	SchoolBallService.DestroyRig()
	if not mapModel or not mapInfo or mapInfo.hazard ~= "SchoolBall" then
		return
	end
	local runtime = mapModel:FindFirstChild("Gameplay_Runtime")
	if not runtime then
		runtime = Instance.new("Folder")
		runtime.Name = "Gameplay_Runtime"
		runtime.Parent = mapModel
	end
	buildBallRig(runtime)
	setBallVisible(false)
	SchoolBallService._enabled = true
	SchoolBallService._state = "Waiting"
	SchoolBallService._timer = 0
	SchoolBallService._waitTarget = 10 -- First ball kicks in fairly soon so players experience it!
end

function SchoolBallService.TriggerKickNow()
	if not SchoolBallService._enabled or SchoolBallService._state ~= "Waiting" then return end
	SchoolBallService._timer = SchoolBallService._waitTarget
end

function SchoolBallService.Init()
	if SchoolBallService._initialized then return end
	SchoolBallService._initialized = true

	RunService.Heartbeat:Connect(function(dt: number)
		if not SchoolBallService._enabled then return end
		if not SchoolBallService._model or not SchoolBallService._model.Parent then
			SchoolBallService._enabled = false
			SchoolBallService._state = "Inactive"
			return
		end

		SchoolBallService._timer += dt
		local st = SchoolBallService._state

		if st == "Waiting" then
			setBallVisible(false)
			if SchoolBallService._warnStrip then SchoolBallService._warnStrip.Transparency = 1 end
			if SchoolBallService._warnGui then SchoolBallService._warnGui.Enabled = false end

			if SchoolBallService._timer >= SchoolBallService._waitTarget then
				-- Pick a random recess kick lane (usually from East soccer goal or West playground)
				local fromEast = (SchoolBallService._rng:NextNumber() < 0.65)
				local startX = fromEast and 35.5 or -35.5
				local laneZ = SchoolBallService._rng:NextNumber(-17, 17)
				local aimZ = math.clamp(laneZ + SchoolBallService._rng:NextNumber(-8, 8), -20, 20)
				local startPos = Vector3.new(startX, BALL_RADIUS, laneZ)
				local endPos = Vector3.new(-startX, BALL_RADIUS, aimZ)
				local dir = (endPos - startPos).Unit

				SchoolBallService._pos = startPos
				SchoolBallService._dir = dir
				SchoolBallService._speed = SchoolBallService._rng:NextNumber(22, 28)
				SchoolBallService._rollClock = 0
				SchoolBallService._spinRot = CFrame.new()
				SchoolBallService._state = "Warning"
				SchoolBallService._timer = 0

				if SchoolBallService._warnStrip then
					local edgeX = fromEast and 29.4 or -29.4
					SchoolBallService._warnStrip.CFrame = CFrame.new(edgeX, 0.08, laneZ)
					SchoolBallService._warnStrip.Transparency = 0.2
				end
				if SchoolBallService._warnGui then
					SchoolBallService._warnGui.Enabled = true
				end
			end
		elseif st == "Warning" then
			if SchoolBallService._warnStrip then
				local pulse = 0.15 + math.abs(math.sin(SchoolBallService._timer * 10)) * 0.55
				SchoolBallService._warnStrip.Transparency = pulse
			end
			if SchoolBallService._timer >= WARNING_DURATION then
				if SchoolBallService._warnStrip then SchoolBallService._warnStrip.Transparency = 1 end
				if SchoolBallService._warnGui then SchoolBallService._warnGui.Enabled = false end
				SchoolBallService._state = "Rolling"
				SchoolBallService._timer = 0
				setBallVisible(true)
				local remotes = ReplicatedStorage:FindFirstChild("Remotes")
				local sfx = remotes and remotes:FindFirstChild("MarbleSFX")
				if sfx and sfx:IsA("RemoteEvent") then
					sfx:FireAllClients("Flick", SchoolBallService._pos)
				end
			end
		elseif st == "Rolling" then
			SchoolBallService._rollClock += dt
			local step = SchoolBallService._dir * (SchoolBallService._speed * dt)
			SchoolBallService._pos += Vector3.new(step.X, 0, step.Z)

			-- Playful decaying bounce arc as plastic ball bounds across the schoolyard!
			local decay = math.exp(-0.55 * SchoolBallService._rollClock)
			local bounceY = math.abs(math.sin(SchoolBallService._rollClock * 7.2)) * 2.2 * decay
			local curPos = Vector3.new(SchoolBallService._pos.X, BALL_RADIUS + bounceY, SchoolBallService._pos.Z)

			-- Spin around axis perpendicular to travel direction
			local spinAxis = Vector3.yAxis:Cross(SchoolBallService._dir)
			if spinAxis.Magnitude > 0.01 then
				local ang = (SchoolBallService._speed * dt) / BALL_RADIUS
				SchoolBallService._spinRot = CFrame.fromAxisAngle(spinAxis.Unit, ang) * SchoolBallService._spinRot
			end
			updateBallPose(curPos, SchoolBallService._spinRot)

			-- Scatter any non-anchored marbles in its path!
			local activeMap = MapManager.GetActiveMap()
			local container = activeMap
				and activeMap:FindFirstChild("Gameplay_Runtime")
				and activeMap.Gameplay_Runtime:FindFirstChild("ActiveMarbles")
			if container then
				local now = os.clock()
				for _, m in container:GetChildren() do
					if not m:IsA("BasePart") or m.Anchored then continue end
					local lastHit = SchoolBallService._hitCooldowns[m] or 0
					if now - lastHit < 0.75 then continue end

					local mp = m.Position
					local distXZ = (Vector2.new(mp.X, mp.Z) - Vector2.new(curPos.X, curPos.Z)).Magnitude
					if distXZ <= HIT_RADIUS and mp.Y <= (curPos.Y + BALL_RADIUS + 0.8) then
						SchoolBallService._hitCooldowns[m] = now
						local away = Vector3.new(mp.X - curPos.X, 0, mp.Z - curPos.Z)
						local pushDir = (away.Magnitude > 0.05) and (away.Unit * 0.65 + SchoolBallService._dir * 0.65).Unit or SchoolBallService._dir
						local pushSpd = SchoolBallService._rng:NextNumber(22, 32)
						m.AssemblyLinearVelocity = Vector3.new(pushDir.X * pushSpd, 4.8, pushDir.Z * pushSpd)

						local remotes = ReplicatedStorage:FindFirstChild("Remotes")
						if remotes then
							local sfx = remotes:FindFirstChild("MarbleSFX")
							if sfx and sfx:IsA("RemoteEvent") then
								sfx:FireAllClients("Clink", mp, 30)
							end
							local vfx = remotes:FindFirstChild("MarbleVFX")
							if vfx and vfx:IsA("RemoteEvent") then
								vfx:FireAllClients("Damage", mp, { 0.95, 0.78, 0.45 })
							end
						end
					end
				end
			end

			-- Exit cleanly once past opposite curb
			if math.abs(SchoolBallService._pos.X) > 37.5 or math.abs(SchoolBallService._pos.Z) > 37.5 or SchoolBallService._rollClock > 5.5 then
				setBallVisible(false)
				SchoolBallService._state = "Waiting"
				SchoolBallService._timer = 0
				SchoolBallService._waitTarget = SchoolBallService._rng:NextNumber(18, 25)
			end
		end
	end)
end

return SchoolBallService
