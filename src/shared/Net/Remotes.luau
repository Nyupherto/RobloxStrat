--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

export type RemoteName =
	"StateSnapshot"
	| "StateDelta"
	| "SalvageCast"
	| "SalvageComplete"
	| "SalvageResult"
	| "HoldRelicRequest"
	| "ShopAction"
	| "GalleryAction"
	| "GallerySync"
	| "WeatherUpdate"
	| "MonetizationAction"
	| "RetentionAction"
	| "ExplorationAction"
	| "AreaEventUpdate"
	| "BoatAction"
	| "SkillTreeAction"
	| "GateCutscene"
	| "ForageAction"
	| "TradeAction"
	| "TradeUpdate"
	| "SystemBroadcast"
	| "FeedbackCue"
	| "AdminCommand"

local REMOTE_NAMES: { RemoteName } = {
	"StateSnapshot",
	"StateDelta",
	"SalvageCast",
	"SalvageComplete",
	"SalvageResult",
	"HoldRelicRequest",
	"ShopAction",
	"GalleryAction",
	"GallerySync",
	"WeatherUpdate",
	"MonetizationAction",
	"RetentionAction",
	"ExplorationAction",
	"AreaEventUpdate",
	"BoatAction",
	"SkillTreeAction",
	"GateCutscene",
	"ForageAction",
	"TradeAction",
	"TradeUpdate",
	"SystemBroadcast",
	"FeedbackCue",
	"AdminCommand",
}

local Remotes = {}
local cachedEvents: { [string]: RemoteEvent } = {}
local initialized = false

function Remotes.Init(): ()
	if initialized then
		return
	end
	initialized = true

	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not folder then
			local created = Instance.new("Folder")
			created.Name = FOLDER_NAME
			created.Parent = ReplicatedStorage
			folder = created
		end

		for _, name in ipairs(REMOTE_NAMES) do
			local existing = (folder :: Folder):FindFirstChild(name)
			if existing and existing:IsA("RemoteEvent") then
				cachedEvents[name] = existing
			else
				local event = Instance.new("RemoteEvent")
				event.Name = name
				event.Parent = folder
				cachedEvents[name] = event
			end
		end
	else
		local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
		for _, name in ipairs(REMOTE_NAMES) do
			cachedEvents[name] = folder:WaitForChild(name) :: RemoteEvent
		end
	end
end

function Remotes.Get(name: RemoteName): RemoteEvent
	if not initialized then
		Remotes.Init()
	end
	local event = cachedEvents[name]
	assert(event ~= nil, `RemoteEvent "{name}" não encontrado`)
	return event
end

return Remotes
