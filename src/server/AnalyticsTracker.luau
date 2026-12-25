--!strict
-- AnalyticsTracker: Lightweight 5-step onboarding funnel wrapper around AnalyticsService.
-- Deduplicates per-player per-session and wraps calls in pcall so Studio/offline runs never error.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local AnalyticsTracker = {}
local _sent: { [Player]: { [number]: boolean } } = {}

Players.PlayerRemoving:Connect(function(plr)
	_sent[plr] = nil
end)

function AnalyticsTracker.LogStep(player: Player?, stepNum: number, stepName: string)
	if not player or not player.Parent then return end
	if type(stepNum) ~= "number" or stepNum < 1 then return end
	local userId = player.UserId
	if userId <= 0 then return end

	local pMap = _sent[player]
	if not pMap then
		pMap = {}
		_sent[player] = pMap
	end
	if pMap[stepNum] then return end
	pMap[stepNum] = true

	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, math.floor(stepNum), stepName)
	end)
end

function AnalyticsTracker.HasLogged(player: Player, stepNum: number): boolean
	local pMap = _sent[player]
	return pMap ~= nil and pMap[stepNum] == true
end

return AnalyticsTracker
