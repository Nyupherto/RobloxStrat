--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ExplorationConfig = require(ReplicatedStorage.Shared.Config.ExplorationConfig)
local AnnouncementService = require(script.Parent.AnnouncementService)

type AreaEventState = Types.AreaEventState

local AreaEventService = {}

local activeEvents: { AreaEventState } = {}
local rng = Random.new()

local function broadcastActiveEvents(): ()
	Remotes.Get("AreaEventUpdate"):FireAllClients(activeEvents)
end

local function spawnTemplate(template: ExplorationConfig.AreaEventTemplate): AreaEventState
	local positions = template.SpawnPositions
	local pos = positions[rng:NextInteger(1, #positions)]
	return {
		EventId = template.Id,
		ZoneId = template.ZoneId,
		Name = template.Name,
		Position = pos,
		Radius = template.Radius,
		LuckMultiplier = template.LuckMultiplier,
		BoostedMutationId = template.BoostedMutationId,
		ColorHex = template.ColorHex,
		EndsAt = os.time() + template.DurationSeconds,
	}
end

local function refreshEventsPool(): ()
	local now = os.time()
	local changed = false

	for i = #activeEvents, 1, -1 do
		if activeEvents[i].EndsAt <= now then
			table.remove(activeEvents, i)
			changed = true
		end
	end

	-- Garante sempre 1 evento nas regiões iniciais (1..2) e 1 nas avançadas (3..5)
	local hasEarly = false
	local hasAdvanced = false
	for _, ev in ipairs(activeEvents) do
		if ev.ZoneId == "Shallows" or ev.ZoneId == "CoralReef" then
			hasEarly = true
		else
			hasAdvanced = true
		end
	end

	local templates = ExplorationConfig.AreaEvents
	if not hasEarly then
		local pick = templates[rng:NextInteger(1, 2)]
		local spawned = spawnTemplate(pick)
		table.insert(activeEvents, spawned)
		changed = true
		AnnouncementService.Broadcast(
			`[EVENTO DE ÁREA] {spawned.Name} surgiu em {spawned.ZoneId == "Shallows" and "Porto de Solis" or "Lagoon de Coral"}!`,
			"GlobalWeather",
			spawned.ColorHex
		)
	end

	if not hasAdvanced and #templates >= 3 then
		local pick = templates[rng:NextInteger(3, #templates)]
		local spawned = spawnTemplate(pick)
		table.insert(activeEvents, spawned)
		changed = true
	end

	if changed then
		broadcastActiveEvents()
	end
end

function AreaEventService.GetHotspotBonusAt(
	zoneId: string,
	waterPoint: Vector3
): (number, string?, string?)
	local now = os.time()
	local flatTarget = Vector3.new(waterPoint.X, 0, waterPoint.Z)
	for _, ev in ipairs(activeEvents) do
		if ev.ZoneId == zoneId and ev.EndsAt > now then
			local flatEv = Vector3.new(ev.Position.X, 0, ev.Position.Z)
			if (flatTarget - flatEv).Magnitude <= ev.Radius then
				return ev.LuckMultiplier, ev.BoostedMutationId, ev.Name
			end
		end
	end
	return 1.0, nil, nil
end

function AreaEventService.Init(): ()
	-- Sem dependências síncronas
end

function AreaEventService.Start(): ()
	refreshEventsPool()

	Players.PlayerAdded:Connect(function(player: Player)
		task.delay(1.0, function()
			if player.Parent == Players then
				Remotes.Get("AreaEventUpdate"):FireClient(player, activeEvents)
			end
		end)
	end)

	task.spawn(function()
		while true do
			task.wait(5)
			refreshEventsPool()
		end
	end)
end

return AreaEventService
