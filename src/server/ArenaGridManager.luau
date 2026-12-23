local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArenaConfig"))
local MapManager = require(script.Parent:WaitForChild("MapManager"))

local ArenaGridManager = {}

local function getActiveMap(): Instance
	local map = MapManager.GetActiveMap()
	if map then return map end
	return Workspace:WaitForChild("ActiveMap")
end

local function getParkedFolder(): Instance
	local activeParked = ServerStorage:FindFirstChild("ActiveMapParkedTiles")
	if activeParked then return activeParked end
	local prefabs = ServerStorage:FindFirstChild("MapPrefabs")
	if prefabs and prefabs:FindFirstChild("ParkedTiles") then
		return prefabs.ParkedTiles
	end
	local created = Instance.new("Folder")
	created.Name = "ActiveMapParkedTiles"
	created.Parent = ServerStorage
	return created
end

function ArenaGridManager.SwapHoleTo(row: number, col: number): Model
	assert(row >= 2 and row <= 4 and col >= 2 and col <= 4, "Hole must stay inside Inner 3x3 Grid (rows 2..4, cols 2..4)")
	local map = getActiveMap()
	local grid = map:WaitForChild("Arena_Grid")
	local parked = getParkedFolder()
	local activeHole = grid:WaitForChild("Active_HoleTile")

	local prevRow = activeHole:GetAttribute("ActiveRow")
	local prevCol = activeHole:GetAttribute("ActiveCol")
	if prevRow == row and prevCol == col then
		return activeHole
	end

	-- Restore previous flat tile
	if prevRow and prevCol then
		local prevName = string.format("Tile_R%dC%d", prevRow, prevCol)
		local prevTile = parked:FindFirstChild(prevName)
		if prevTile then
			prevTile:PivotTo(CFrame.new(ArenaConfig.GridCoords[prevCol], ArenaConfig.TileY, ArenaConfig.GridCoords[prevRow]))
			prevTile.Parent = grid
		end
	end

	-- Park new target flat tile and move Active_HoleTile into place
	local targetName = string.format("Tile_R%dC%d", row, col)
	local targetTile = grid:FindFirstChild(targetName)
	if targetTile then
		targetTile.Parent = parked
	end

	local targetPos = Vector3.new(ArenaConfig.GridCoords[col], ArenaConfig.TileY, ArenaConfig.GridCoords[row])
	activeHole:SetAttribute("ActiveRow", row)
	activeHole:SetAttribute("ActiveCol", col)
	activeHole:PivotTo(CFrame.new(targetPos))
	return activeHole
end

function ArenaGridManager.GetHoleCenter(): Vector3
	local map = MapManager.GetActiveMap()
	if not map then return Vector3.zero end
	local grid = map:FindFirstChild("Arena_Grid")
	local activeHole = grid and grid:FindFirstChild("Active_HoleTile")
	if not activeHole then return Vector3.zero end
	local p = activeHole:GetPivot().Position
	return Vector3.new(p.X, 0, p.Z)
end

return ArenaGridManager
