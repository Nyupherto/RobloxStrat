--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local WeatherConfig = require(ReplicatedStorage.Shared.Config.WeatherConfig)
local AnnouncementService = require(script.Parent.AnnouncementService)

type WeatherState = Types.WeatherState

local WeatherService = {}

local currentState: WeatherState = {
	WeatherId = "Clear",
	StartedAt = os.time(),
	EndsAt = os.time() + 900,
	SummonedByUserId = nil,
}

local summonedQueue: { { WeatherId: string, Summoner: Player } } = {}
local activeSummonedEndsAt = 0

local function computeNaturalWeather(): WeatherState
	local serverNow = workspace:GetServerTimeNow()
	local interval = WeatherConfig.NaturalIntervalSeconds
	local bucket = math.floor(serverNow / interval)
	local cycle = WeatherConfig.NaturalCycle
	local def = cycle[(bucket % #cycle) + 1]
	local startedAt = bucket * interval
	local endsAt = startedAt + def.DurationSeconds

	-- Se já passou a duração do evento dentro da janela de 45m, retorna Mar Calmo
	if serverNow > endsAt then
		local clearDef = WeatherConfig.ById.Clear
		return {
			WeatherId = clearDef.Id,
			StartedAt = endsAt,
			EndsAt = (bucket + 1) * interval,
			SummonedByUserId = nil,
		}
	end

	return {
		WeatherId = def.Id,
		StartedAt = startedAt,
		EndsAt = endsAt,
		SummonedByUserId = nil,
	}
end

local function broadcastWeather(): ()
	Remotes.Get("WeatherUpdate"):FireAllClients(currentState)
end

function WeatherService.Init(): ()
	currentState = computeNaturalWeather()
end

function WeatherService.Start(): ()
	Players.PlayerAdded:Connect(function(player: Player)
		Remotes.Get("WeatherUpdate"):FireClient(player, currentState)
	end)

	task.spawn(function()
		while true do
			task.wait(2)
			local now = os.time()

			-- Processa fila de climas invocados (prioridade sobre o ciclo natural)
			if now >= activeSummonedEndsAt then
				if #summonedQueue > 0 then
					local nextItem = table.remove(summonedQueue, 1)
					if nextItem then
						local def = WeatherConfig.ById[nextItem.WeatherId]
						if def then
							activeSummonedEndsAt = now + def.DurationSeconds
							currentState = {
								WeatherId = def.Id,
								StartedAt = now,
								EndsAt = activeSummonedEndsAt,
								SummonedByUserId = nextItem.Summoner.UserId,
							}
							broadcastWeather()
							AnnouncementService.BroadcastGlobalEvent(nextItem.Summoner, def.Name)
						end
					end
				else
					local natural = computeNaturalWeather()
					if
						natural.WeatherId ~= currentState.WeatherId
						or currentState.SummonedByUserId ~= nil
					then
						currentState = natural
						broadcastWeather()
						if natural.WeatherId ~= "Clear" then
							local def = WeatherConfig.ById[natural.WeatherId]
							if def then
								AnnouncementService.Broadcast(
									`[CLIMA] {def.Name} começou em todo o arquipélago!`,
									"GlobalWeather"
								)
							end
						end
					end
				end
			end
		end
	end)
end

function WeatherService.GetCurrentState(): WeatherState
	return currentState
end

function WeatherService.GetCurrentDef(): WeatherConfig.WeatherDef
	return WeatherConfig.ById[currentState.WeatherId] or WeatherConfig.ById.Clear
end

function WeatherService.SummonWeather(player: Player, weatherId: string): boolean
	local def = WeatherConfig.ById[weatherId]
	if not def then
		return false
	end

	table.insert(summonedQueue, {
		WeatherId = weatherId,
		Summoner = player,
	})
	return true
end

return WeatherService
