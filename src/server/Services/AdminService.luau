--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local DataService = require(script.Parent.DataService)
local AnnouncementService = require(script.Parent.AnnouncementService)

-- Preencher apenas com os UserIds numéricos dos donos do projeto
local ADMIN_USER_IDS: { [number]: boolean } = table.freeze({
	-- [123456789] = true,
})

local AdminService = {}

function AdminService.IsAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	return ADMIN_USER_IDS[player.UserId] == true
end

function AdminService.Init(): ()
	-- Sem dependências síncronas
end

function AdminService.Start(): ()
	Remotes.Get("AdminCommand").OnServerEvent
		:Connect(function(player: Player, action: unknown, payload: unknown)
			if not AdminService.IsAdmin(player) then
				return
			end
			if not RateLimiter.Check(player, "AdminCommand", 0.5) then
				return
			end
			if type(action) ~= "string" then
				return
			end

			if action == "ResetSelf" then
				-- Bloqueado automaticamente fora do Roblox Studio dentro do DataService
				DataService.ResetProfileForDev(player)
			elseif action == "GrantCreatorKit" then
				-- Permite conceder VIP para micro-criadores sem custo financeiro
				local targetUserId = if type(payload) == "number" then payload else player.UserId
				local targetPlayer = Players:GetPlayerByUserId(targetUserId)
				if targetPlayer then
					DataService.GrantGiftedPass(targetPlayer, "VIP")
					AnnouncementService.Broadcast(
						`[CRIADOR] {targetPlayer.DisplayName} entrou no servidor!`,
						"System"
					)
				end
			elseif action == "TestBroadcast" then
				AnnouncementService.BroadcastMythicCatch(player, "Coroa Abissal", "Cósmica", 142.5)
			end
		end)
end

return AdminService
