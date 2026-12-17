--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local MutationsConfig = require(ReplicatedStorage.Shared.Config.MutationsConfig)
local RodsConfig = require(ReplicatedStorage.Shared.Config.RodsConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local RetentionConfig = require(ReplicatedStorage.Shared.Config.RetentionConfig)
local WeightedRandom = require(ReplicatedStorage.Shared.Util.WeightedRandom)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)

local DataService = require(script.Parent.DataService)
local WeatherService = require(script.Parent.WeatherService)
local AnnouncementService = require(script.Parent.AnnouncementService)

type RelicInstance = Types.RelicInstance

type PendingSession = {
	Token: string,
	ZoneId: string,
	RelicDef: RelicsConfig.RelicDef,
	MutationDef: MutationsConfig.MutationDef?,
	WeightKg: number,
	StartedAt: number,
	MinDuration: number,
}

local SalvageService = {}

local activeSessions: { [Player]: PendingSession } = {}
local rng = Random.new()

-- Hooks injetados por MonetizationService, RetentionService e TradeService (sem require circular)
local passChecker: ((player: Player, passKey: string) -> boolean)? = nil
local serverLuckGetter: (() -> number)? = nil
local friendBoostGetter: ((player: Player) -> number)? = nil
local tradeLockChecker: ((player: Player) -> boolean)? = nil

function SalvageService.SetHooks(hooks: {
	HasPass: ((Player, string) -> boolean)?,
	GetServerLuck: (() -> number)?,
	GetFriendBoost: ((Player) -> number)?,
	IsInTrade: ((Player) -> boolean)?,
}): ()
	passChecker = hooks.HasPass
	serverLuckGetter = hooks.GetServerLuck
	friendBoostGetter = hooks.GetFriendBoost
	tradeLockChecker = hooks.IsInTrade
end

local function hasPass(player: Player, key: string): boolean
	if passChecker then
		return passChecker(player, key)
	end
	local data = DataService.GetData(player)
	return data ~= nil and data.Entitlements.GiftedPasses[key] == true
end

local function isInTrade(player: Player): boolean
	return if tradeLockChecker then tradeLockChecker(player) else false
end

local function resolveBestZoneForPlayer(
	player: Player,
	requestedZoneId: unknown
): ZonesConfig.ZoneDef?
	local data = DataService.GetData(player)
	if not data then
		return nil
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local playerPos = if root and root:IsA("BasePart") then root.Position else Vector3.new(0, 5, 0)

	-- Se o cliente informou uma zona específica, valida desbloqueio e distância
	if type(requestedZoneId) == "string" then
		local zone = ZonesConfig.ById[requestedZoneId]
		if zone and data.Progression.UnlockedZones[zone.Id] then
			local dist = (Vector3.new(playerPos.X, 0, playerPos.Z) - Vector3.new(
				zone.Center.X,
				0,
				zone.Center.Z
			)).Magnitude
			if dist <= zone.Radius + 65 then
				return zone
			end
		end
	end

	-- Fallback: seleciona a zona desbloqueada mais próxima dentro do alcance
	local closestZone: ZonesConfig.ZoneDef? = nil
	local closestDist = math.huge
	for _, zone in ipairs(ZonesConfig.List) do
		if data.Progression.UnlockedZones[zone.Id] then
			local dist = (Vector3.new(playerPos.X, 0, playerPos.Z) - Vector3.new(
				zone.Center.X,
				0,
				zone.Center.Z
			)).Magnitude
			if dist < closestDist then
				closestDist = dist
				closestZone = zone
			end
		end
	end

	-- Permite pescar em Águas Rasas a partir de qualquer ponto do Cais Central (FTUE sem atrito)
	if closestZone and (closestDist <= closestZone.Radius + 90 or closestZone.Id == "Shallows") then
		return closestZone
	end

	return ZonesConfig.ById.Shallows
end

local function computeLuckProfile(player: Player): (number, number, number, number)
	local data = DataService.GetData(player)
	if not data then
		return 1, 0.28, 1, 50
	end

	local rod = RodsConfig.ById[data.Inventory.EquippedRod] or RodsConfig.ById.StarterProbe
	local enchantId = data.Inventory.RodEnchants[rod.Id]
	local enchant = if enchantId then RodsConfig.EnchantsById[enchantId] else nil

	local luck = rod.LuckMultiplier + (if enchant then enchant.LuckBonus else 0)
	local barSize = rod.BarSize + (if enchant then enchant.BarBonus else 0)
	local weightMult = 1.0 + (if enchant then enchant.WeightBonus else 0)

	local weather = WeatherService.GetCurrentDef()
	luck *= weather.LuckMultiplier
	weightMult *= weather.WeightMultiplier

	if WeatherService.GetCurrentState().SummonedByUserId == player.UserId then
		luck *= 1.25
	end

	if DataService.HasActiveBoost(player, "PersonalLuck2x") then
		luck *= 2.0
	end
	if DataService.HasActiveBoost(player, "WeightBoost") then
		weightMult *= 1.5
	end

	if hasPass(player, "VIP") then
		luck *= 1.10
	end
	if hasPass(player, "AutoReelAssist") then
		barSize = math.min(0.68, barSize * 1.45)
	end
	if hasPass(player, "DeepRadar") then
		weightMult *= 1.35
	end

	if friendBoostGetter then
		luck *= (1 + friendBoostGetter(player))
	end
	if serverLuckGetter then
		luck *= serverLuckGetter()
	end

	return luck, math.clamp(barSize, 0.20, 0.72), weightMult, rod.MaxKg
end

local function clearHeldRelic(player: Player): ()
	local character = player.Character
	if not character then
		return
	end
	local existing = character:FindFirstChild("HeldRelicVisual")
	if existing then
		existing:Destroy()
	end
end

local function applyHeldRelicVisual(player: Player, relic: RelicInstance?): ()
	clearHeldRelic(player)
	if not relic then
		return
	end

	local character = player.Character
	if not character then
		return
	end

	local hand = character:FindFirstChild("RightHand")
		or character:FindFirstChild("Right Arm")
		or character:FindFirstChild("HumanoidRootPart")
	if not hand or not hand:IsA("BasePart") then
		return
	end

	local def = RelicsConfig.ById[relic.RelicId]
	if not def then
		return
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local relicsFolder = if assets then assets:FindFirstChild("Relics") else nil
	local template = if relicsFolder then relicsFolder:FindFirstChild(relic.RelicId) else nil

	local avgWeight = math.max(1, (def.MinKg + def.MaxKg) * 0.5)
	local scaleFactor = math.clamp((relic.WeightKg / avgWeight) ^ 0.42, 0.72, 2.35)

	local rootVisual: Instance
	local primaryPart: BasePart
	if template and template:IsA("Model") then
		local cloned = template:Clone()
		cloned.Name = "HeldRelicVisual"
		cloned:ScaleTo(scaleFactor)
		primaryPart = (cloned.PrimaryPart or cloned:FindFirstChildWhichIsA("BasePart")) :: BasePart
		cloned:PivotTo(hand.CFrame * CFrame.new(0, 0, -1.6 * scaleFactor))
		for _, d in ipairs(cloned:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.Massless = true
				d.Anchored = false
				if d ~= primaryPart then
					local w = Instance.new("WeldConstraint")
					w.Part0 = primaryPart
					w.Part1 = d
					w.Parent = d
				end
			end
		end
		rootVisual = cloned
	else
		local fallback = Instance.new("Part")
		fallback.Name = "HeldRelicVisual"
		fallback.Size = Vector3.new(1.8, 1.8, 1.8) * scaleFactor
		fallback.Shape = Enum.PartType.Ball
		fallback.Color = Color3.fromHex(def.BaseColorHex)
		fallback.CanCollide = false
		fallback.Massless = true
		fallback.Anchored = false
		fallback.CFrame = hand.CFrame * CFrame.new(0, 0, -1.6 * scaleFactor)
		rootVisual = fallback
		primaryPart = fallback
	end

	if relic.MutationId then
		local mut = MutationsConfig.ById[relic.MutationId]
		if mut then
			local mutColor = Color3.fromHex(mut.ColorHex)
			if rootVisual:IsA("BasePart") then
				rootVisual.Color = mutColor
				rootVisual.Material = mut.Material
			else
				for _, d in ipairs(rootVisual:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Color = mutColor
						d.Material = mut.Material
					end
				end
			end
			local light = Instance.new("PointLight")
			light.Color = mutColor
			light.Range = mut.LightRange
			light.Brightness = 2
			light.Parent = primaryPart
		end
	end

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = primaryPart
	weld.Parent = primaryPart
	rootVisual.Parent = character
end

local function handleCast(player: Player, requestedZoneId: unknown): ()
	if not RateLimiter.Check(player, "SalvageCast", 0.6) then
		return
	end
	if isInTrade(player) or activeSessions[player] then
		return
	end

	local data = DataService.GetData(player)
	if not data then
		return
	end

	if DataService.CountRelics(player) >= data.Inventory.MaxRelics then
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 1 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Success = false,
			Reason = "Inventário cheio! Venda relíquias no Cais ou coloque na Galeria.",
		})
		return
	end

	local zone = resolveBestZoneForPlayer(player, requestedZoneId)
	if not zone then
		return
	end

	local pool = RelicsConfig.ByZone[zone.Id]
	if not pool or #pool == 0 then
		return
	end

	local luck, barSize, weightMult, maxKg = computeLuckProfile(player)
	local weatherDef = WeatherService.GetCurrentDef()

	-- Sorte impulsiona itens de menor peso de spawn (mais raros)
	local pickedRelic = WeightedRandom.Pick(pool, function(def: RelicsConfig.RelicDef)
		if def.Rarity == "Common" then
			return def.Weight
		elseif def.Rarity == "Uncommon" then
			return def.Weight * (1 + (luck - 1) * 0.35)
		elseif def.Rarity == "Rare" then
			return def.Weight * (1 + (luck - 1) * 0.65)
		else
			return def.Weight * luck
		end
	end, rng)

	if not pickedRelic then
		return
	end

	-- Rolagem de Mutação
	local mutationChance = math.min(
		0.85,
		MutationsConfig.BaseMutationChance + weatherDef.MutationChanceBonus + ((luck - 1) * 0.04)
	)
	local pickedMutation: MutationsConfig.MutationDef? = nil
	if rng:NextNumber() <= mutationChance then
		local passMutMult = if hasPass(player, "MutationLuck") then 1.5 else 1.0
		pickedMutation = WeightedRandom.Pick(
			MutationsConfig.List,
			function(mut: MutationsConfig.MutationDef)
				local w = mut.Weight
				if mut.WeatherBoostId == weatherDef.Id and mut.WeatherBoostMult then
					w *= mut.WeatherBoostMult
				end
				if mut.ValueMultiplier >= 2.8 then
					w *= passMutMult
				end
				return w
			end,
			rng
		)
	end

	-- Rolagem de Peso (curva skewed com chance de Peso Gigante)
	local giantRoll = if rng:NextNumber()
			< (if hasPass(player, "DeepRadar") then 0.14 else 0.07)
		then 1.85
		else 1.0
	local rawKg = rng:NextNumber(pickedRelic.MinKg, pickedRelic.MaxKg) * weightMult * giantRoll
	local clampedKg = math.floor(math.min(rawKg, maxKg) * 10) / 10

	local token = HttpService:GenerateGUID(false)
	activeSessions[player] = {
		Token = token,
		ZoneId = zone.Id,
		RelicDef = pickedRelic,
		MutationDef = pickedMutation,
		WeightKg = clampedKg,
		StartedAt = os.clock(),
		MinDuration = GameConfig.MIN_SALVAGE_DURATION_SECONDS,
	}

	DataService.SetTutorialStep(player, 2)
	Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Cast", Intensity = 1 })

	-- Client NUNCA recebe RelicId; apenas dificuldade, barra e preview se possuir DeepRadar
	Remotes.Get("SalvageCast"):FireClient(player, {
		Token = token,
		ZoneName = zone.Name,
		Difficulty = pickedRelic.Difficulty,
		BarSize = barSize,
		MinDuration = GameConfig.MIN_SALVAGE_DURATION_SECONDS,
		RadarRarity = if hasPass(player, "DeepRadar") then pickedRelic.Rarity else nil,
		RadarMutation = if hasPass(player, "DeepRadar") and pickedMutation
			then pickedMutation.Name
			else nil,
	})
end

local function handleComplete(player: Player, token: unknown, succeeded: unknown): ()
	if not RateLimiter.Check(player, "SalvageComplete", 0.3) then
		return
	end

	local session = activeSessions[player]
	if not session then
		return
	end
	activeSessions[player] = nil

	if type(token) ~= "string" or token ~= session.Token then
		return
	end

	if succeeded ~= true then
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Error", Intensity = 0.8 })
		Remotes.Get("SalvageResult"):FireClient(player, {
			Success = false,
			Reason = "A relíquia escapou! Mantenha o indicador na zona verde.",
		})
		return
	end

	-- Validação anti-exploit de tempo mínimo
	local elapsed = os.clock() - session.StartedAt
	if elapsed < (session.MinDuration - 0.25) then
		return
	end

	local relic: RelicInstance = {
		Guid = HttpService:GenerateGUID(false),
		RelicId = session.RelicDef.Id,
		MutationId = if session.MutationDef then session.MutationDef.Id else nil,
		WeightKg = session.WeightKg,
		CaughtAt = os.time(),
		Origin = "Gameplay",
		Locked = session.RelicDef.Rarity == "Legendary" or session.RelicDef.Rarity == "Mythic",
	}

	if not DataService.AddRelic(player, relic) then
		return
	end

	DataService.SetTutorialStep(player, 3)
	DataService.AddSeasonXP(
		player,
		if session.RelicDef.Rarity == "Mythic"
			then 120
			elseif session.RelicDef.Rarity == "Legendary" then 65
			else 20
	)

	local feedbackKind: Types.FeedbackKind = "CatchCommon"
	if session.RelicDef.Rarity == "Mythic" or session.RelicDef.Rarity == "Legendary" then
		feedbackKind = "CatchMythic"
		AnnouncementService.BroadcastMythicCatch(
			player,
			session.RelicDef.Name,
			if session.MutationDef then session.MutationDef.Name else nil,
			relic.WeightKg
		)
	elseif
		session.RelicDef.Rarity == "Epic"
		or session.RelicDef.Rarity == "Rare"
		or session.MutationDef ~= nil
	then
		feedbackKind = "CatchRare"
	end

	Remotes.Get("FeedbackCue"):FireClient(player, { Kind = feedbackKind, Intensity = 1 })
	Remotes.Get("SalvageResult"):FireClient(player, {
		Success = true,
		Relic = relic,
		Name = session.RelicDef.Name,
		Rarity = session.RelicDef.Rarity,
		MutationName = if session.MutationDef then session.MutationDef.Name else nil,
		SellValue = RelicValueCalc.GetSellValue(relic),
	})
end

local function handleHoldRelic(player: Player, guid: unknown): ()
	if not RateLimiter.Check(player, "HoldRelicRequest", 0.25) then
		return
	end
	local data = DataService.GetData(player)
	if not data then
		return
	end

	if guid == nil or guid == "" then
		data.Inventory.EquippedRelicGuid = nil
		clearHeldRelic(player)
		DataService.SyncSection(player, "Inventory")
		return
	end

	if type(guid) ~= "string" then
		return
	end

	local relic = data.Inventory.Relics[guid]
	if not relic then
		return
	end

	if data.Inventory.EquippedRelicGuid == guid then
		data.Inventory.EquippedRelicGuid = nil
		clearHeldRelic(player)
	else
		data.Inventory.EquippedRelicGuid = guid
		applyHeldRelicVisual(player, relic)
	end
	DataService.SyncSection(player, "Inventory")
end

local function handleShopAction(player: Player, action: unknown, payload: unknown): ()
	if not RateLimiter.Check(player, "ShopAction", 0.2) then
		return
	end
	if type(action) ~= "string" or isInTrade(player) then
		return
	end

	local data = DataService.GetData(player)
	if not data then
		return
	end

	local vipMult = if hasPass(player, "VIP") then 1.2 else 1.0

	if action == "SellOne" and type(payload) == "string" then
		local relic = data.Inventory.Relics[payload]
		if not relic or relic.Locked then
			return
		end
		local sellValue = math.floor(RelicValueCalc.GetSellValue(relic) * vipMult)
		if DataService.RemoveRelic(player, payload) then
			DataService.AddCurrency(player, "Coins", sellValue, "SellRelic", relic.RelicId)
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 0.8 })
		end
	elseif action == "SellAllUnlocked" then
		-- Nunca vende itens travados (Locked) ou atualmente exibidos em Pedestais da Galeria
		local inPedestal: { [string]: boolean } = {}
		for _, placedGuid in pairs(data.Gallery.Pedestals) do
			inPedestal[placedGuid] = true
		end

		local toSell: { string } = {}
		local totalCoins = 0
		for guid, relic in pairs(data.Inventory.Relics) do
			if not relic.Locked and not inPedestal[guid] then
				table.insert(toSell, guid)
				totalCoins += math.floor(RelicValueCalc.GetSellValue(relic) * vipMult)
			end
		end

		if #toSell > 0 and totalCoins > 0 then
			for _, guid in ipairs(toSell) do
				data.Inventory.Relics[guid] = nil
				if data.Inventory.EquippedRelicGuid == guid then
					data.Inventory.EquippedRelicGuid = nil
					clearHeldRelic(player)
				end
			end
			DataService.SyncSection(player, "Inventory")
			DataService.AddCurrency(player, "Coins", totalCoins, "SellAllRelics", "Batch")
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.0 })
		end
	elseif action == "ToggleLock" and type(payload) == "string" then
		local relic = data.Inventory.Relics[payload]
		if relic then
			relic.Locked = not relic.Locked
			DataService.SyncSection(player, "Inventory")
		end
	elseif action == "BuyRod" and type(payload) == "string" then
		local rod = RodsConfig.ById[payload]
		if not rod or data.Inventory.Rods[rod.Id] then
			return
		end
		if DataService.SpendCurrency(player, "Coins", rod.Cost, "BuyRod", rod.Id) then
			data.Inventory.Rods[rod.Id] = true
			data.Inventory.EquippedRod = rod.Id
			DataService.SyncSection(player, "Inventory")
			DataService.SetTutorialStep(player, 4)
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.2 })
		end
	elseif action == "EquipRod" and type(payload) == "string" then
		if data.Inventory.Rods[payload] then
			data.Inventory.EquippedRod = payload
			DataService.SyncSection(player, "Inventory")
		end
	elseif action == "UnlockZone" and type(payload) == "string" then
		local zone = ZonesConfig.ById[payload]
		if not zone or data.Progression.UnlockedZones[zone.Id] then
			return
		end
		if DataService.SpendCurrency(player, "Coins", zone.UnlockCost, "UnlockZone", zone.Id) then
			data.Progression.UnlockedZones[zone.Id] = true
			DataService.SyncSection(player, "Progression")
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.2 })
		end
	elseif action == "TeleportZone" and type(payload) == "string" then
		local zone = ZonesConfig.ById[payload]
		if not zone or not data.Progression.UnlockedZones[zone.Id] then
			return
		end
		-- Teleporte livre para Águas Rasas (Cais) ou com FastBoatTeleport para zonas avançadas
		if zone.Id ~= "Shallows" and not hasPass(player, "FastBoatTeleport") then
			return
		end
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			local targetPos = if zone.Id == "Shallows"
				then Vector3.new(0, 8, -12)
				else zone.Center + Vector3.new(0, 10, zone.Radius * 0.65)
			root.CFrame = CFrame.new(targetPos)
		end
	elseif action == "EnchantRod" then
		local rodId = data.Inventory.EquippedRod
		if
			DataService.SpendCurrency(
				player,
				"Coins",
				RodsConfig.EnchantRollCost,
				"EnchantRod",
				rodId
			)
		then
			local picked = WeightedRandom.Pick(
				RodsConfig.Enchants,
				function(e: RodsConfig.EnchantDef)
					return e.Weight
				end,
				rng
			)
			if picked then
				data.Inventory.RodEnchants[rodId] = picked.Id
				DataService.SyncSection(player, "Inventory")
				Remotes.Get("FeedbackCue")
					:FireClient(player, { Kind = "CatchRare", Intensity = 1.0 })
			end
		end
	elseif action == "BuyTotem" and type(payload) == "string" then
		for _, totem in ipairs(RetentionConfig.TotemSinks) do
			if totem.Id == payload then
				if
					DataService.SpendCurrency(
						player,
						"Coins",
						totem.CostCoins,
						"BuyTotem",
						totem.Id
					)
				then
					DataService.GrantBoost(player, totem.BoostId, totem.DurationSeconds)
					Remotes.Get("FeedbackCue")
						:FireClient(player, { Kind = "Purchase", Intensity = 1.0 })
				end
				break
			end
		end
	end
end

function SalvageService.Init(): ()
	-- Sem dependências síncronas
end

function SalvageService.Start(): ()
	Remotes.Get("SalvageCast").OnServerEvent:Connect(handleCast)
	Remotes.Get("SalvageComplete").OnServerEvent:Connect(handleComplete)
	Remotes.Get("HoldRelicRequest").OnServerEvent:Connect(handleHoldRelic)
	Remotes.Get("ShopAction").OnServerEvent:Connect(handleShopAction)

	-- Conecta o ProximityPrompt físico do Balcão do Mercador (Mobile + PC)
	local world = workspace:FindFirstChild("AbyssalWorld")
	local stand = if world then world:FindFirstChild("MerchantStand") else nil
	local prompt = if stand then stand:FindFirstChild("QuickSellPrompt") else nil
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(player: Player)
			handleShopAction(player, "SellAllUnlocked", nil)
		end)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		activeSessions[player] = nil
	end)
end

return SalvageService
