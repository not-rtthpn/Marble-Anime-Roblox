--!strict
-- LeaderboardService: Global Top-8 Wins & Kills via OrderedDataStore with safe in-server fallback.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

export type Row = {
	userId: number,
	name: string,
	value: number,
}

local LeaderboardService = {}
LeaderboardService._initialized = false
LeaderboardService._winsStore = nil :: OrderedDataStore?
LeaderboardService._killsStore = nil :: OrderedDataStore?
LeaderboardService._apiBlocked = false
LeaderboardService._lastReportedWins = {} :: { [number]: number }
LeaderboardService._lastReportedKills = {} :: { [number]: number }
LeaderboardService._nameCache = {} :: { [number]: string }
LeaderboardService._onUpdate = nil :: (({ Row }, { Row }) -> ())?

local MAX_ROWS = 8
local REFRESH_INTERVAL = 60

local function resolveName(userId: number): string
	if _G and userId <= 0 then
		return "Bot"
	end
	local cached = LeaderboardService._nameCache[userId]
	if cached then return cached end

	local online = Players:GetPlayerByUserId(userId)
	if online then
		local display = online.DisplayName or online.Name
		LeaderboardService._nameCache[userId] = display
		return display
	end

	local ok, fetched = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(fetched) == "string" and fetched ~= "" then
		LeaderboardService._nameCache[userId] = fetched
		return fetched
	end
	local fallback = "Player_" .. tostring(userId)
	LeaderboardService._nameCache[userId] = fallback
	return fallback
end

local function isApiBlocked(err: any): boolean
	local s = tostring(err)
	return string.find(s, "StudioAccessToApisNotAllowed", 1, true) ~= nil
		or string.find(s, "Studio access to APIs is not allowed", 1, true) ~= nil
		or string.find(s, "API access is not enabled", 1, true) ~= nil
		or string.find(s, "403", 1, true) ~= nil
end

local function buildLocalRows(attrName: string): { Row }
	local rows: { Row } = {}
	for _, plr in Players:GetPlayers() do
		local v = tonumber(plr:GetAttribute(attrName)) or 0
		if v > 0 then
			table.insert(rows, {
				userId = plr.UserId,
				name = plr.DisplayName or plr.Name,
				value = math.floor(v),
			})
		end
	end
	table.sort(rows, function(a, b)
		if a.value ~= b.value then return a.value > b.value end
		return a.userId < b.userId
	end)
	while #rows > MAX_ROWS do
		table.remove(rows)
	end
	return rows
end

local function fetchStoreRows(store: OrderedDataStore?, attrFallback: string): { Row }
	if not store or LeaderboardService._apiBlocked then
		return buildLocalRows(attrFallback)
	end
	local ok, pagesOrErr = pcall(function()
		return store:GetSortedAsync(false, MAX_ROWS)
	end)
	if not ok then
		if isApiBlocked(pagesOrErr) then
			LeaderboardService._apiBlocked = true
		else
			warn("[LeaderboardService] GetSortedAsync failed:", pagesOrErr)
		end
		return buildLocalRows(attrFallback)
	end
	local rows: { Row } = {}
	local okPage, page = pcall(function()
		return pagesOrErr:GetCurrentPage()
	end)
	if okPage and type(page) == "table" then
		for _, entry in page do
			local uid = tonumber(entry.key) or 0
			local val = tonumber(entry.value) or 0
			if uid > 0 and val > 0 then
				table.insert(rows, {
					userId = uid,
					name = resolveName(uid),
					value = math.floor(val),
				})
			end
		end
	end
	if #rows == 0 then
		return buildLocalRows(attrFallback)
	end
	return rows
end

function LeaderboardService.ReportStats(player: Player?, wins: number, kills: number)
	if not player or not player.Parent then return end
	local uid = player.UserId
	if uid <= 0 or LeaderboardService._apiBlocked then return end

	local w = math.floor(tonumber(wins) or 0)
	local k = math.floor(tonumber(kills) or 0)
	local ws = LeaderboardService._winsStore
	local ks = LeaderboardService._killsStore

	if ws and w > 0 and LeaderboardService._lastReportedWins[uid] ~= w then
		LeaderboardService._lastReportedWins[uid] = w
		task.spawn(function()
			local ok, err = pcall(function()
				ws:SetAsync(tostring(uid), w)
			end)
			if not ok then
				if isApiBlocked(err) then
					LeaderboardService._apiBlocked = true
				else
					warn("[LeaderboardService] Wins SetAsync failed:", err)
				end
			end
		end)
	end

	if ks and k > 0 and LeaderboardService._lastReportedKills[uid] ~= k then
		LeaderboardService._lastReportedKills[uid] = k
		task.spawn(function()
			local ok, err = pcall(function()
				ks:SetAsync(tostring(uid), k)
			end)
			if not ok then
				if isApiBlocked(err) then
					LeaderboardService._apiBlocked = true
				else
					warn("[LeaderboardService] Kills SetAsync failed:", err)
				end
			end
		end)
	end
end

function LeaderboardService.Refresh()
	local winsRows = fetchStoreRows(LeaderboardService._winsStore, "TotalWins")
	local killsRows = fetchStoreRows(LeaderboardService._killsStore, "TotalKills")
	if LeaderboardService._onUpdate then
		pcall(LeaderboardService._onUpdate, winsRows, killsRows)
	end
end

function LeaderboardService.Init(onUpdate: (({ Row }, { Row }) -> ())?)
	if LeaderboardService._initialized then return end
	LeaderboardService._initialized = true
	LeaderboardService._onUpdate = onUpdate

	local okW, ws = pcall(function()
		return DataStoreService:GetOrderedDataStore("ThaiMarble_LB_Wins_v1")
	end)
	if okW and ws then LeaderboardService._winsStore = ws end

	local okK, ks = pcall(function()
		return DataStoreService:GetOrderedDataStore("ThaiMarble_LB_Kills_v1")
	end)
	if okK and ks then LeaderboardService._killsStore = ks end

	Players.PlayerRemoving:Connect(function(plr)
		LeaderboardService._lastReportedWins[plr.UserId] = nil
		LeaderboardService._lastReportedKills[plr.UserId] = nil
	end)

	task.spawn(function()
		task.wait(2.0)
		LeaderboardService.Refresh()
		while true do
			task.wait(REFRESH_INTERVAL)
			LeaderboardService.Refresh()
		end
	end)
end

return LeaderboardService
