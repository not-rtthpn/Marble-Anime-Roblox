local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local MapRegistry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapRegistry"))

local MapManager = {}
MapManager._activeMapId = MapRegistry.GetDefaultId()

function MapManager.GetActiveMap(): Instance?
	return Workspace:FindFirstChild("ActiveMap") or Workspace:FindFirstChild("Map_ThaiMarble_MVP")
end

function MapManager.GetActiveMapId(): string
	return MapManager._activeMapId
end

function MapManager.GetActiveMapInfo()
	return MapRegistry.GetById(MapManager._activeMapId) or MapRegistry.Maps[1]
end

function MapManager.ApplyLighting(preset: MapRegistry.LightingPreset?)
	if not preset then return end
	Lighting.ClockTime = preset.ClockTime
	Lighting.Brightness = preset.Brightness
	Lighting.GeographicLatitude = preset.GeographicLatitude
	Lighting.OutdoorAmbient = preset.OutdoorAmbient
	Lighting.Ambient = preset.Ambient
	Lighting.ColorShift_Top = preset.ColorShift_Top

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo.Density = preset.AtmosphereDensity
		atmo.Color = preset.AtmosphereColor
		atmo.Decay = preset.AtmosphereDecay
	end

	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if sunRays then
		sunRays.Intensity = preset.SunRaysIntensity
	end
end

local function applyCollisionGroups(mapModel: Instance)
	local grid = mapModel:FindFirstChild("Arena_Grid")
	if grid then
		for _, desc in grid:GetDescendants() do
			if desc:IsA("BasePart") and desc.CanCollide and desc.Name ~= "Hole_Zone" then
				desc.CollisionGroup = "Arena"
			end
		end
	end
	local parked = mapModel:FindFirstChild("ParkedTiles")
	if parked then
		for _, desc in parked:GetDescendants() do
			if desc:IsA("BasePart") and desc.CanCollide then
				desc.CollisionGroup = "Arena"
			end
		end
	end
	local cover = mapModel:FindFirstChild("Arena_TerrainAndCover")
	if cover then
		for _, desc in cover:GetDescendants() do
			if desc:IsA("BasePart") and desc.CanCollide then
				desc.CollisionGroup = "Arena"
			end
		end
	end
	local bounds = mapModel:FindFirstChild("Arena_Boundaries")
	local catchers = bounds and bounds:FindFirstChild("Physics_Catchers")
	if catchers then
		for _, desc in catchers:GetDescendants() do
			if desc:IsA("BasePart") then
				desc.CollisionGroup = "MarbleBarrier"
				desc.CastShadow = false
			end
		end
	end
end

local function optimizeShadows(mapModel: Instance)
	-- Disable shadows on Outer_Diorama, boundaries, and small decorative cover props to cut GPU shadow pass cost
	for _, folderName in { "Outer_Diorama", "Arena_Boundaries" } do
		local f = mapModel:FindFirstChild(folderName)
		if f then
			for _, desc in f:GetDescendants() do
				if desc:IsA("BasePart") then
					desc.CastShadow = false
				end
			end
		end
	end
	local grid = mapModel:FindFirstChild("Arena_Grid")
	if grid then
		for _, desc in grid:GetDescendants() do
			if desc:IsA("BasePart") then
				desc.CastShadow = false
			end
		end
	end
	local cover = mapModel:FindFirstChild("Arena_TerrainAndCover")
	if cover then
		for _, desc in cover:GetDescendants() do
			if desc:IsA("BasePart") then
				local s = desc.Size
				if math.max(s.X, s.Y, s.Z) < 3.0 then
					desc.CastShadow = false
				end
			end
		end
	end
end

function MapManager.LoadMap(mapId: string)
	local info = MapRegistry.GetById(mapId) or MapRegistry.Maps[1]
	local mapsFolder = ServerStorage:FindFirstChild("Maps")
	if not mapsFolder then
		warn("[MapManager] ServerStorage.Maps not found; falling back to existing Workspace map.")
		MapManager._activeMapId = info.id
		MapManager.ApplyLighting(info.lighting)
		return MapManager.GetActiveMap(), info
	end

	local template = mapsFolder:FindFirstChild(info.id)
	if not template then
		template = mapsFolder:FindFirstChild("ThaiTempleYard") or mapsFolder:FindFirstChild("ClassicTempleMVP")
	end
	if not template then
		warn("[MapManager] No map template found for id: " .. tostring(mapId))
		return MapManager.GetActiveMap(), info
	end

	local oldActive = Workspace:FindFirstChild("ActiveMap")
	if oldActive then oldActive:Destroy() end
	local oldLegacy = Workspace:FindFirstChild("Map_ThaiMarble_MVP")
	if oldLegacy then oldLegacy:Destroy() end

	local cloned = template:Clone()
	cloned.Name = "ActiveMap"

	local runtime = cloned:FindFirstChild("Gameplay_Runtime")
	if not runtime then
		runtime = Instance.new("Folder")
		runtime.Name = "Gameplay_Runtime"
		runtime.Parent = cloned
	end
	local activeMarbles = runtime:FindFirstChild("ActiveMarbles")
	if not activeMarbles then
		activeMarbles = Instance.new("Folder")
		activeMarbles.Name = "ActiveMarbles"
		activeMarbles.Parent = runtime
	else
		activeMarbles:ClearAllChildren()
	end

	-- Move per-map ParkedTiles into ServerStorage.ActiveMapParkedTiles so parked tiles never render/collide in Workspace!
	local oldParked = ServerStorage:FindFirstChild("ActiveMapParkedTiles")
	if oldParked then oldParked:Destroy() end
	local parked = cloned:FindFirstChild("ParkedTiles")
	if not parked then
		parked = Instance.new("Folder")
		parked.Name = "ParkedTiles"
	end
	parked.Name = "ActiveMapParkedTiles"
	parked.Parent = ServerStorage

	applyCollisionGroups(cloned)
	optimizeShadows(cloned)
	for _, desc in parked:GetDescendants() do
		if desc:IsA("BasePart") and desc.CanCollide then
			desc.CollisionGroup = "Arena"
		end
	end
	cloned.Parent = Workspace

	MapManager._activeMapId = info.id
	MapManager.ApplyLighting(info.lighting)
	return cloned, info
end

return MapManager
