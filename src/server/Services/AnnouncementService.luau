--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

type BroadcastCategory = Types.BroadcastCategory
type SystemBroadcastPayload = Types.SystemBroadcastPayload

local CATEGORY_COLORS: { [BroadcastCategory]: string } = table.freeze({
	MythicCatch = "#F59E0B",
	GlobalWeather = "#38BDF8",
	ServerBoost = "#22C55E",
	System = "#A855F7",
})

local AnnouncementService = {}

function AnnouncementService.Init(): ()
	-- Sem dependências síncronas
end

function AnnouncementService.Start(): ()
	-- Serviço orientado sob demanda por outros Services
end

function AnnouncementService.Broadcast(
	message: string,
	category: BroadcastCategory,
	colorHex: string?
): ()
	local payload: SystemBroadcastPayload = {
		Message = message,
		Category = category,
		ColorHex = colorHex or CATEGORY_COLORS[category] or "#FFFFFF",
	}
	Remotes.Get("SystemBroadcast"):FireAllClients(payload)
end

function AnnouncementService.BroadcastMythicCatch(
	player: Player,
	relicName: string,
	mutationName: string?,
	weightKg: number
): ()
	local tag = if mutationName then `{mutationName} · ` else ""
	local formattedWeight = string.format("%.1fkg", weightKg)
	local msg = `[ABYSSAL] {player.DisplayName} extraiu {relicName} ({tag}{formattedWeight})!`
	AnnouncementService.Broadcast(msg, "MythicCatch")
end

function AnnouncementService.BroadcastGlobalEvent(player: Player, eventName: string): ()
	local msg = `[EVENTO GLOBAL] {player.DisplayName} ativou {eventName} para o servidor inteiro!`
	AnnouncementService.Broadcast(msg, "GlobalWeather")
end

function AnnouncementService.BroadcastServerBoost(player: Player, boostName: string): ()
	local msg = `[BOOST GLOBAL] {player.DisplayName} patrocinou {boostName} para todos no servidor!`
	AnnouncementService.Broadcast(msg, "ServerBoost")
end

return AnnouncementService
