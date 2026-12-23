--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MapManager = require(script.Parent:WaitForChild("MapManager"))

local PortalService = {}

type PortalEntry = {
	name: string,
	model: Model,
	pos: Vector3,
	exitDir: Vector3,
	color: { number },
}

local PORTAL_TRIGGER_RADIUS = 3.15
local WARP_COOLDOWN = 1.05
local EXIT_OFFSET = 3.6

PortalService._initialized = false
PortalService._enabled = false
PortalService._portals = {} :: { PortalEntry }
PortalService._marbleCooldowns = {} :: { [BasePart]: number }
PortalService._rng = Random.new()

function PortalService.Clear()
	PortalService._enabled = false
	table.clear(PortalService._portals)
	table.clear(PortalService._marbleCooldowns)
end

function PortalService.OnMapLoaded(mapModel: Instance?, mapInfo: any?)
	PortalService.Clear()
	if not mapModel or not mapInfo or mapInfo.hazard ~= "CornerPortals" then
		return
	end
	local folder = mapModel:FindFirstChild("CornerPortals")
	if not folder then return end

	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			local core = child.PrimaryPart or child:FindFirstChild("PortalCore")
			if core and core:IsA("BasePart") then
				local p = core.Position
				local lv = core.CFrame.LookVector
				local flatDir = Vector3.new(lv.X, 0, lv.Z)
				if flatDir.Magnitude < 0.01 then
					flatDir = Vector3.new(-p.X, 0, -p.Z)
				end
				flatDir = flatDir.Unit
				local r = tonumber(child:GetAttribute("PortalGlowR")) or 0.35
				local g = tonumber(child:GetAttribute("PortalGlowG")) or 0.85
				local b = tonumber(child:GetAttribute("PortalGlowB")) or 1.0
				table.insert(PortalService._portals, {
					name = child.Name,
					model = child,
					pos = Vector3.new(p.X, 0, p.Z),
					exitDir = flatDir,
					color = { r, g, b },
				})
			end
		end
	end

	PortalService._enabled = (#PortalService._portals >= 2)
end

local function warpMarble(marble: BasePart, fromIdx: number)
	local portals = PortalService._portals
	local fromPortal = portals[fromIdx]
	local others = {}
	for idx = 1, #portals do
		if idx ~= fromIdx then
			table.insert(others, portals[idx])
		end
	end
	if #others == 0 then return end

	local dest = others[PortalService._rng:NextInteger(1, #others)]

	local inVel = marble.AssemblyLinearVelocity
	local inSpeed = Vector2.new(inVel.X, inVel.Z).Magnitude
	local outSpeed = math.clamp(math.max(inSpeed * 1.05, 22), 22, 95)

	-- Slight natural spread (±12 deg) around exit portal inward diagonal
	local spreadRad = math.rad(PortalService._rng:NextNumber(-12, 12))
	local outDir = (CFrame.Angles(0, spreadRad, 0):VectorToWorldSpace(dest.exitDir)).Unit

	local entryPos = marble.Position
	local exitPos = Vector3.new(
		dest.pos.X + outDir.X * EXIT_OFFSET,
		0.55,
		dest.pos.Z + outDir.Z * EXIT_OFFSET
	)

	local trail = marble:FindFirstChildOfClass("Trail")
	if trail then
		trail.Enabled = false
		trail:Clear()
	end

	marble.CFrame = CFrame.new(exitPos)
	marble.AssemblyLinearVelocity = Vector3.new(outDir.X * outSpeed, 2.0, outDir.Z * outSpeed)
	marble.AssemblyAngularVelocity = Vector3.zero

	if trail then
		task.defer(function()
			if trail and trail.Parent then
				trail:Clear()
				trail.Enabled = true
			end
		end)
	end

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local vfx = remotes:FindFirstChild("MarbleVFX")
		if vfx and vfx:IsA("RemoteEvent") then
			vfx:FireAllClients("Portal", entryPos, fromPortal.color)
			vfx:FireAllClients("Portal", exitPos, dest.color)
		end
		local sfx = remotes:FindFirstChild("MarbleSFX")
		if sfx and sfx:IsA("RemoteEvent") then
			sfx:FireAllClients("Hole", exitPos)
		end
	end
end

function PortalService.Init()
	if PortalService._initialized then return end
	PortalService._initialized = true

	RunService.Heartbeat:Connect(function()
		if not PortalService._enabled or #PortalService._portals < 2 then return end
		local activeMap = MapManager.GetActiveMap()
		local container = activeMap
			and activeMap:FindFirstChild("Gameplay_Runtime")
			and activeMap.Gameplay_Runtime:FindFirstChild("ActiveMarbles")
		if not container then return end

		local now = os.clock()
		for _, m in container:GetChildren() do
			if not m:IsA("BasePart") or m.Anchored then continue end
			local lastWarp = PortalService._marbleCooldowns[m] or 0
			if now - lastWarp < WARP_COOLDOWN then continue end

			local pos = m.Position
			if pos.Y > 4.0 then continue end
			local speed = m.AssemblyLinearVelocity.Magnitude
			if speed < 0.8 then continue end

			for idx, portal in PortalService._portals do
				local distXZ = (Vector2.new(pos.X, pos.Z) - Vector2.new(portal.pos.X, portal.pos.Z)).Magnitude
				if distXZ <= PORTAL_TRIGGER_RADIUS then
					PortalService._marbleCooldowns[m] = now
					warpMarble(m, idx)
					break
				end
			end
		end
	end)
end

return PortalService
