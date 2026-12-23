--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local ExplorationConfig = require(ReplicatedStorage.Shared.Config.ExplorationConfig)

local DataService = require(script.Parent.DataService)
local AnnouncementService = require(script.Parent.AnnouncementService)
local TelemetryService = require(script.Parent.TelemetryService)

local ExplorationService = {}

function ExplorationService.GetPermanentLuckBonus(player: Player): number
	return DataService.CountSecrets(player) * ExplorationConfig.LuckBonusPerSecret
end

function ExplorationService.TryUnlockZone(player: Player, zoneId: string): boolean
	local data = DataService.GetData(player)
	local zone = ZonesConfig.ById[zoneId]
	if not data or not zone then
		return false
	end
	if data.Progression.UnlockedZones[zone.Id] then
		return true
	end

	-- Exige desbloquear o bioma anterior na ordem (progressão real de mundo!)
	for _, prev in ipairs(ZonesConfig.List) do
		if prev.Order == zone.Order - 1 and not data.Progression.UnlockedZones[prev.Id] then
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.9 })
			Remotes.Get("SalvageResult"):FireClient(player, {
				Success = false,
				Reason = `🔒 Desbloqueie primeiro: {prev.Name}!`,
			})
			return false
		end
	end

	if zone.RequiredLevel > 1 and (data.Progression.Level or 1) < zone.RequiredLevel then
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.9 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Status = "Error",
			Message = `🔒 {zone.Name} exige Nível {zone.RequiredLevel} (você está no Nv.{data.Progression.Level or 1}).`,
		})
		return false
	end

	if zone.RequiredSecrets > 0 then
		local found = DataService.CountSecrets(player)
		if found < zone.RequiredSecrets then
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.9 })
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Error",
				Message = `🧭 {zone.Name} exige {zone.RequiredSecrets} Segredos (você tem {found}/{ExplorationConfig.TotalSecrets}).`,
			})
			return false
		end
	end

	if zone.UnlockCost > 0 then
		if
			not DataService.SpendCurrency(player, "Coins", zone.UnlockCost, "UnlockZone", zone.Id)
		then
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.9 })
			Remotes.Get("SalvageResult"):FireClient(player, {
				Status = "Error",
				Message = `💰 Moedas insuficientes! Custo do portão: {zone.UnlockCost} moedas.`,
			})
			return false
		end
	end

	data.Progression.UnlockedZones[zone.Id] = true
	DataService.SetTutorialStep(player, 6)
	DataService.SyncSection(player, "Progression")
	Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.2 })
	Remotes.Get("GateCutscene"):FireClient(player, zone.Id)
	Remotes.Get("SalvageResult"):FireClient(player, {
		Status = "Success",
		Message = `🔓 Portão aberto: {zone.Name}! Boa navegação!`,
	})

	if zone.RequiredSecrets > 0 then
		AnnouncementService.Broadcast(
			`[SANTUÁRIO] {player.DisplayName} rompeu o Selo das 8 Runas e entrou no Santuário Astral!`,
			"MythicCatch"
		)
	end
	TelemetryService.LogCustom(player, "BiomeUnlocked", 1, { ZoneId = zone.Id })
	return true
end

local function tryCollectSecret(player: Player, secretId: string): ()
	if not RateLimiter.Check(player, "CollectSecret", 0.35) then
		return
	end

	local data = DataService.GetData(player)
	local secret = ExplorationConfig.SecretsById[secretId]
	if not data or not secret then
		return
	end

	if not data.Catalog.DiscoveredSecrets then
		data.Catalog.DiscoveredSecrets = {}
	end
	if data.Catalog.DiscoveredSecrets[secret.Id] then
		return
	end

	-- Deve ter o bioma daquele segredo desbloqueado e estar fisicamente perto do altar!
	if not data.Progression.UnlockedZones[secret.ZoneId] then
		return
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end
	local targetPos = secret.Position
	local world = workspace:FindFirstChild("AbyssalWorld")
	local secFolder = if world then world:FindFirstChild("ExplorationSecrets") else nil
	local node = if secFolder then secFolder:FindFirstChild(`Secret_{secret.Id}`) else nil
	local plinth = if node then node:FindFirstChild("Plinth") else nil
	if plinth and plinth:IsA("BasePart") then
		targetPos = plinth.Position
	end
	if (root.Position - targetPos).Magnitude > 24 then
		return
	end

	data.Catalog.DiscoveredSecrets[secret.Id] = true
	DataService.SyncSection(player, "Catalog")
	DataService.AddCurrency(player, "Coins", secret.RewardCoins, "ExplorationSecret", secret.Id)
	DataService.AddCurrency(player, "Pearls", 4, "ExplorationSecret", secret.Id)
	DataService.AddSeasonXP(player, secret.RewardXP)

	local totalFound = DataService.CountSecrets(player)
	Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "CatchRare", Intensity = 1.1 })
	Remotes.Get("SalvageResult"):FireClient(player, {
		Status = "Success",
		Message = `✦ Segredo ({totalFound}/{ExplorationConfig.TotalSecrets}): {secret.Name}! (+4⭐ Pérolas · +5% Sorte)`,
	})

	if
		totalFound == ExplorationConfig.SecretsRequiredForAstral
		and not data.Progression.UnlockedZones.AstralSanctuary
	then
		AnnouncementService.Broadcast(
			`[EXPLORAÇÃO] {player.DisplayName} encontrou {totalFound} Segredos! O Portão do Santuário Astral pode ser aberto!`,
			"MythicCatch"
		)
	end
	TelemetryService.LogCustom(player, "SecretDiscovered", totalFound, { SecretId = secret.Id })
end

local function bindWorldPrompts(): ()
	local world = workspace:FindFirstChild("AbyssalWorld")
	if not world then
		return
	end

	local gates = world:FindFirstChild("BiomeGates")
	if gates then
		for _, gatePart in ipairs(gates:GetChildren()) do
			local zoneId = gatePart:GetAttribute("ZoneId")
			local prompt = gatePart:FindFirstChild("GateUnlockPrompt", true)
			if type(zoneId) == "string" and prompt and prompt:IsA("ProximityPrompt") then
				prompt.Triggered:Connect(function(player: Player)
					ExplorationService.TryUnlockZone(player, zoneId)
				end)
			end
		end
	end

	local secrets = world:FindFirstChild("ExplorationSecrets")
	if secrets then
		for _, node in ipairs(secrets:GetChildren()) do
			local secretId = string.gsub(node.Name, "^Secret_", "")
			local plinth = node:FindFirstChild("Plinth")
			local prompt = if plinth then plinth:FindFirstChild("SecretPrompt") else nil
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Triggered:Connect(function(player: Player)
					tryCollectSecret(player, secretId)
				end)
			end
		end
	end
end

-- Barreira Server-Side Anti-Noclip: impede invasão de biomas bloqueados
local function enforceBiomeBoundaries(): ()
	for _, player in ipairs(Players:GetPlayers()) do
		local data = DataService.GetData(player)
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if data and root and root:IsA("BasePart") then
			local currentZone = ZonesConfig.GetZoneAtPosition(root.Position)
			if not data.Progression.UnlockedZones[currentZone.Id] then
				local safeZ = (currentZone.GateZ or -210) + 14
				root.CFrame = CFrame.new(0, 6, safeZ)
				Remotes.Get("SalvageResult"):FireClient(player, {
					Success = false,
					Reason = `🔒 Área bloqueada: {currentZone.Name}! Desbloqueie o portão primeiro.`,
				})
			end
		end
	end
end

function ExplorationService.Init(): ()
	-- Sem dependências síncronas
end

function ExplorationService.Start(): ()
	bindWorldPrompts()

	Remotes.Get("ExplorationAction").OnServerEvent
		:Connect(function(player: Player, action: unknown, targetId: unknown)
			if not RateLimiter.Check(player, "ExplorationAction", 0.3) then
				return
			end
			if action == "UnlockZone" and type(targetId) == "string" then
				ExplorationService.TryUnlockZone(player, targetId)
			elseif action == "CollectSecret" and type(targetId) == "string" then
				tryCollectSecret(player, targetId)
			end
		end)

	task.spawn(function()
		while true do
			task.wait(1.0)
			enforceBiomeBoundaries()
		end
	end)
end

return ExplorationService
