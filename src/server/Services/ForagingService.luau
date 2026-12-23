--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local MutationsConfig = require(ReplicatedStorage.Shared.Config.MutationsConfig)
local WeightedRandom = require(ReplicatedStorage.Shared.Util.WeightedRandom)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)
local DataService = require(script.Parent.DataService)

type RelicInstance = Types.RelicInstance

local ForagingService = {}

local NODE_COOLDOWN_SECONDS = 45
local playerNodeCooldowns: { [Player]: { [string]: number } } = {}

local function rollUnderwaterRelic(zoneId: string): RelicsConfig.RelicDef?
	local pool = RelicsConfig.ByZone[zoneId]
	if not pool or #pool == 0 then
		return nil
	end
	local entries: { { Item: RelicsConfig.RelicDef, Weight: number } } = {}
	for _, relic in ipairs(pool) do
		if not relic.EventOnly then
			-- Exploração de cavernas submersas favorece relíquias Incomum / Rara / Épica!
			local boost = if relic.Rarity == "Common"
				then 0.45
				elseif relic.Rarity == "Uncommon" then 1.35
				elseif relic.Rarity == "Rare" then 1.9
				elseif relic.Rarity == "Epic" then 1.8
				else 1.25
			table.insert(entries, { Item = relic, Weight = relic.Weight * boost })
		end
	end
	return WeightedRandom.Pick(entries)
end

local function handleForagePrompt(player: Player, nodeModel: Model): ()
	if not RateLimiter.Check(player, "Forage", 0.4) then
		return
	end
	local data = DataService.GetData(player)
	if not data then
		return
	end

	local zoneId = nodeModel:GetAttribute("ZoneId")
	local nodeId = nodeModel.Name
	if type(zoneId) ~= "string" or not data.Progression.UnlockedZones[zoneId] then
		return
	end

	local primary = nodeModel.PrimaryPart
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not primary or not root or not root:IsA("BasePart") then
		return
	end
	if (root.Position - primary.Position).Magnitude > 22 then
		return
	end

	-- Verifica cooldown por jogador (assim cada jogador do servidor pode coletar na caverna!)
	local now = os.clock()
	local map = playerNodeCooldowns[player]
	if not map then
		map = {}
		playerNodeCooldowns[player] = map
	end
	local readyAt = map[nodeId] or 0
	if now < readyAt then
		local rem = math.ceil(readyAt - now)
		Remotes.Get("SalvageResult"):FireClient(player, {
			Status = "Info",
			Message = `🫧 Este ponto submerso se regenera em {rem}s — explore outras grutas!`,
		})
		return
	end

	if DataService.CountRelics(player) >= data.Inventory.MaxRelics then
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.8 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Status = "Error",
			Message = `🎒 Mochila cheia ({data.Inventory.MaxRelics}/{data.Inventory.MaxRelics})! Guarde no Barco ou venda!`,
		})
		return
	end

	local relicDef = rollUnderwaterRelic(zoneId)
	if not relicDef then
		return
	end

	map[nodeId] = now + NODE_COOLDOWN_SECONDS

	local weight = math.floor(
		(relicDef.MinKg + math.random() * (relicDef.MaxKg - relicDef.MinKg)) * 10 + 0.5
	) / 10
	local mutId: string? = nil
	if math.random() < 0.22 then
		local mutEntries: { { Item: MutationsConfig.MutationDef, Weight: number } } = {}
		for _, m in ipairs(MutationsConfig.List) do
			table.insert(mutEntries, { Item = m, Weight = m.Weight })
		end
		local pickedMut = WeightedRandom.Pick(mutEntries)
		if pickedMut then
			mutId = pickedMut.Id
		end
	end

	local relicInstance: RelicInstance = {
		Guid = HttpService:GenerateGUID(false),
		RelicId = relicDef.Id,
		MutationId = mutId,
		WeightKg = weight,
		CaughtAt = os.time(),
		Origin = "Gameplay",
		Locked = relicDef.Rarity == "Legendary" or relicDef.Rarity == "Mythic",
	}

	if DataService.AddRelic(player, relicInstance) then
		local sellVal = RelicValueCalc.GetSellValue(relicInstance)
		local xpGain = if relicDef.Rarity == "Epic" or relicDef.Rarity == "Legendary"
			then 65
			elseif relicDef.Rarity == "Rare" then 42
			else 24
		DataService.AddXP(player, xpGain)
		local pearlBonus = if relicDef.Rarity == "Rare"
			then 1
			elseif relicDef.Rarity == "Epic" then 2
			elseif relicDef.Rarity == "Legendary" or relicDef.Rarity == "Mythic" then 4
			else 0
		if pearlBonus > 0 then
			DataService.AddCurrency(player, "Pearls", pearlBonus, "UnderwaterForage", relicDef.Id)
		end

		local cueKind = if relicDef.Rarity == "Legendary" or relicDef.Rarity == "Mythic"
			then "CatchMythic"
			elseif relicDef.Rarity == "Rare" or relicDef.Rarity == "Epic" then "CatchRare"
			else "CatchCommon"
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = cueKind, Intensity = 1.0 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Success = true,
			Name = `🫧 {relicDef.Name} (Submerso)`,
			Rarity = relicDef.Rarity,
			MutationName = if mutId and MutationsConfig.ById[mutId]
				then MutationsConfig.ById[mutId].Name
				else nil,
			Relic = relicInstance,
			SellValue = sellVal,
			PearlsAwarded = pearlBonus,
		})
	end
end

function ForagingService.Init(): ()
	-- Sem dependências síncronas
end

function ForagingService.Start(): ()
	local world = workspace:FindFirstChild("AbyssalWorld")
	local forageFolder = if world then world:FindFirstChild("ForageNodes") else nil
	if forageFolder then
		for _, node in ipairs(forageFolder:GetChildren()) do
			if node:IsA("Model") then
				local prompt = node:FindFirstChild("ForagePrompt", true)
				if prompt and prompt:IsA("ProximityPrompt") then
					prompt.Triggered:Connect(function(player: Player)
						handleForagePrompt(player, node)
					end)
				end
			end
		end
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		playerNodeCooldowns[player] = nil
	end)
end

return ForagingService
