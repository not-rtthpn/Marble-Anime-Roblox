local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end
for _, remoteName in { "RequestFlick", "UpdateAimPose", "GameStateUpdate", "MarbleSFX", "MarbleVFX", "VoteMap", "RequestStudioSolo", "RequestParry", "RequestFeint", "ActivateSkill", "GachaAction" } do
	if not remotes:FindFirstChild(remoteName) then
		local r = Instance.new("RemoteEvent")
		r.Name = remoteName
		r.Parent = remotes
	end
end

local MarblePhysicsService = require(script.Parent:WaitForChild("MarblePhysicsService"))
local TempleDogService = require(script.Parent:WaitForChild("TempleDogService"))
local PortalService = require(script.Parent:WaitForChild("PortalService"))
local SchoolBallService = require(script.Parent:WaitForChild("SchoolBallService"))
local LobbyTowerService = require(script.Parent:WaitForChild("LobbyTowerService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local LeaderboardService = require(script.Parent:WaitForChild("LeaderboardService"))
local GachaService = require(script.Parent:WaitForChild("GachaService"))
local RoundManager = require(script.Parent:WaitForChild("RoundManager"))

Players.CharacterAutoLoads = false
for _, plr in Players:GetPlayers() do
	if plr.Character then
		plr.Character:Destroy()
	end
end

PlayerDataService.Init()
LeaderboardService.Init(LobbyTowerService.UpdateGlobalLeaderboard)
MarblePhysicsService.Init()
TempleDogService.Init()
PortalService.Init()
SchoolBallService.Init()
LobbyTowerService.Init()
LobbyTowerService.SetOpenGachaCallback(function(plr: Player)
	GachaService.OpenGachaOnClient(plr)
end)
GachaService.Init(function(plr: Player, styleIdx: number)
	RoundManager.ApplyOwnedStyle(plr, styleIdx)
end)
task.spawn(RoundManager.Start)
