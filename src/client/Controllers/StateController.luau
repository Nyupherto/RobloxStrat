--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

type PlayerProfile = Types.PlayerProfile
type PolicyFlags = Types.PolicyFlags
type ClientStateSnapshot = Types.ClientStateSnapshot

type Listener = (key: string, value: any) -> ()

local StateController = {}

local currentProfile: PlayerProfile? = nil
local currentPolicy: PolicyFlags? = nil
local listeners: { Listener } = {}

local function notify(key: string, value: any): ()
	for _, callback in ipairs(listeners) do
		task.spawn(callback, key, value)
	end
end

function StateController.Init(): ()
	-- Sem dependências síncronas no Init
end

function StateController.Start(): ()
	Remotes.Get("StateSnapshot").OnClientEvent:Connect(function(snapshot: ClientStateSnapshot)
		currentProfile = snapshot.Profile
		currentPolicy = snapshot.Policy
		notify("Snapshot", snapshot)
	end)

	Remotes.Get("StateDelta").OnClientEvent:Connect(function(key: string, value: any)
		if not currentProfile then
			return
		end
		(currentProfile :: any)[key] = value
		notify(key, value)
	end)
end

function StateController.GetProfile(): PlayerProfile?
	return currentProfile
end

function StateController.GetPolicy(): PolicyFlags?
	return currentPolicy
end

function StateController.OnChanged(callback: Listener): () -> ()
	table.insert(listeners, callback)
	return function()
		local index = table.find(listeners, callback)
		if index then
			table.remove(listeners, index)
		end
	end
end

return StateController
