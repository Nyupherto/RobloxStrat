--!strict

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

type PolicyFlags = Types.PolicyFlags

local DEFAULT_RESTRICTIVE_FLAGS: PolicyFlags = table.freeze({
	ArePaidRandomItemsRestricted = true,
	IsPaidItemTradingAllowed = false,
	AllowedExternalLinks = table.freeze({}),
})

local PolicyComplianceService = {}
local playerFlags: { [Player]: PolicyFlags } = {}

function PolicyComplianceService.Init(): ()
	-- Sem dependências síncronas no Init
end

function PolicyComplianceService.Start(): ()
	Players.PlayerRemoving:Connect(function(player: Player)
		playerFlags[player] = nil
	end)
end

function PolicyComplianceService.LoadForPlayer(player: Player): PolicyFlags
	local cached = playerFlags[player]
	if cached then
		return cached
	end

	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)

	if not ok or type(info) ~= "table" then
		warn(`[PolicyComplianceService] Fallback restritivo aplicado para {player.UserId}`)
		playerFlags[player] = DEFAULT_RESTRICTIVE_FLAGS
		return DEFAULT_RESTRICTIVE_FLAGS
	end

	local allowedLinks: { [string]: boolean } = {}
	if type(info.AllowedExternalLinkReferences) == "table" then
		for _, linkName in ipairs(info.AllowedExternalLinkReferences) do
			if type(linkName) == "string" then
				allowedLinks[linkName] = true
			end
		end
	end

	local flags: PolicyFlags = table.freeze({
		ArePaidRandomItemsRestricted = info.ArePaidRandomItemsRestricted == true,
		IsPaidItemTradingAllowed = info.IsPaidItemTradingAllowed == true,
		AllowedExternalLinks = table.freeze(allowedLinks),
	})

	playerFlags[player] = flags
	return flags
end

function PolicyComplianceService.GetFlags(player: Player): PolicyFlags
	return playerFlags[player] or DEFAULT_RESTRICTIVE_FLAGS
end

function PolicyComplianceService.CanBuyPaidRandom(player: Player): boolean
	return not PolicyComplianceService.GetFlags(player).ArePaidRandomItemsRestricted
end

function PolicyComplianceService.CanTradePaidItems(player: Player): boolean
	return PolicyComplianceService.GetFlags(player).IsPaidItemTradingAllowed
end

function PolicyComplianceService.CanShowExternalLink(player: Player, linkName: string): boolean
	return PolicyComplianceService.GetFlags(player).AllowedExternalLinks[linkName] == true
end

return PolicyComplianceService
