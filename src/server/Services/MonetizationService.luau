--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.Net.RateLimiter)
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)

local DataService = require(script.Parent.DataService)
local PolicyComplianceService = require(script.Parent.PolicyComplianceService)
local WeatherService = require(script.Parent.WeatherService)
local AnnouncementService = require(script.Parent.AnnouncementService)
local TelemetryService = require(script.Parent.TelemetryService)

local MonetizationService = {}

local ownedPassCache: { [Player]: { [string]: boolean } } = {}
local pendingGiftTarget: { [Player]: { PassKey: string, TargetUserId: number } } = {}
local serverLuckEndsAt = 0

local function trimOldReceipts(receipts: { [string]: number }, maxEntries: number): ()
	local keys: { string } = {}
	for k in pairs(receipts) do
		table.insert(keys, k)
	end
	if #keys <= maxEntries then
		return
	end
	table.sort(keys, function(a, b)
		return (receipts[a] or 0) < (receipts[b] or 0)
	end)
	local toRemove = #keys - maxEntries
	for i = 1, toRemove do
		receipts[keys[i]] = nil
	end
end

local function ensureForeverPackDay(player: Player): ()
	local data = DataService.GetData(player)
	if not data then
		return
	end
	local today = math.floor(os.time() / 86400)
	if data.Entitlements.ForeverPackDay ~= today then
		data.Entitlements.ForeverPackDay = today
		data.Entitlements.ForeverPackStep = 1
		DataService.SyncSection(player, "Entitlements")
	end
end

local function grantProductByKey(player: Player, productKey: string): boolean
	local data = DataService.GetData(player)
	if not data then
		return false
	end

	if productKey == "StarterPack" then
		if data.Entitlements.Flags.BoughtStarterPack then
			return true
		end
		data.Entitlements.Flags.BoughtStarterPack = true
		data.Inventory.Rods.CopperGrapple = true
		data.Inventory.EquippedRod = "CopperGrapple"
		DataService.SyncSection(player, "Entitlements")
		DataService.SyncSection(player, "Inventory")
		DataService.AddCurrency(player, "Coins", 2500, "DevProduct", "StarterPack")
		DataService.GrantBoost(player, "PersonalLuck2x", 900)
		return true
	elseif productKey == "ServerLuck2x" then
		local now = os.time()
		serverLuckEndsAt = math.max(now, serverLuckEndsAt) + 1800
		AnnouncementService.BroadcastServerBoost(player, "Sorte 2x no Servidor (30 min)")
		TelemetryService.LogCustom(player, "ServerLuckActivated", 1)
		return true
	elseif productKey == "Summon_LunarEclipse" then
		WeatherService.SummonWeather(player, "LunarEclipse")
		TelemetryService.LogCustom(player, "WeatherSummoned", 1, { Weather = "LunarEclipse" })
		return true
	elseif productKey == "Summon_CosmicStorm" then
		WeatherService.SummonWeather(player, "CosmicStorm")
		TelemetryService.LogCustom(player, "WeatherSummoned", 1, { Weather = "CosmicStorm" })
		return true
	elseif productKey == "SeasonPassPremium" then
		local seasonKey = tostring(data.Retention.SeasonId)
		data.Retention.PremiumSeasons[seasonKey] = true
		DataService.SyncSection(player, "Retention")
		return true
	elseif productKey == "ForeverPack_Tier1" or productKey == "ForeverPack_Tier2" then
		ensureForeverPackDay(player)
		local step = data.Entitlements.ForeverPackStep
		local tier = MonetizationConfig.ForeverPack[step]
		if not tier or tier.ProductKey ~= productKey then
			return false
		end
		DataService.AddCurrency(player, "Coins", tier.RewardCoins, "ForeverPack", productKey)
		if tier.RewardBoostId and tier.RewardBoostSeconds then
			DataService.GrantBoost(player, tier.RewardBoostId, tier.RewardBoostSeconds)
		end
		data.Entitlements.ForeverPackStep = step + 1
		DataService.SyncSection(player, "Entitlements")
		return true
	end

	return false
end

local function findProductKeyById(productId: number): string?
	for _, prod in ipairs(MonetizationConfig.Products) do
		if prod.ProductId == productId and productId > 0 then
			return prod.Key
		end
	end
	return nil
end

local function findGiftPassByProductId(productId: number): string?
	for _, pass in ipairs(MonetizationConfig.Passes) do
		if pass.GiftProductId == productId and productId > 0 then
			return pass.Key
		end
	end
	return nil
end

local function processReceipt(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local data = DataService.GetData(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- 1. Idempotência absoluta por PurchaseId
	local purchaseId = tostring(receiptInfo.PurchaseId)
	if data.Entitlements.ProcessedReceipts[purchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local productId = receiptInfo.ProductId :: number
	local granted = false

	-- 2. Verifica se é Gift de Gamepass
	local giftPassKey = findGiftPassByProductId(productId)
	if giftPassKey then
		local pending = pendingGiftTarget[player]
		local target = if pending and pending.PassKey == giftPassKey
			then Players:GetPlayerByUserId(pending.TargetUserId)
			else nil
		if target then
			granted = DataService.GrantGiftedPass(target, giftPassKey)
			pendingGiftTarget[player] = nil
			if granted then
				AnnouncementService.Broadcast(
					`[PRESENTE] {player.DisplayName} presenteou {target.DisplayName} com {giftPassKey}!`,
					"ServerBoost"
				)
			end
		end
	else
		local productKey = findProductKeyById(productId)
		if productKey then
			local ok, result = pcall(grantProductByKey, player, productKey)
			granted = ok and result == true
		end
	end

	if not granted then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- 3. Registra recibo + salva ProfileStore imediatamente
	data.Entitlements.ProcessedReceipts[purchaseId] = os.time()
	trimOldReceipts(data.Entitlements.ProcessedReceipts, 100)
	DataService.SyncSection(player, "Entitlements")

	local profileHandle = DataService.GetProfileHandle(player)
	if profileHandle and profileHandle.Save then
		profileHandle:Save()
	end

	Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.3 })
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.HasPass(player: Player, passKey: string): boolean
	local data = DataService.GetData(player)
	if data and data.Entitlements.GiftedPasses[passKey] then
		return true
	end

	local cache = ownedPassCache[player]
	if cache and cache[passKey] ~= nil then
		return cache[passKey]
	end

	local def = MonetizationConfig.PassesByKey[passKey]
	if not def or def.GamePassId <= 0 then
		return false
	end

	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, def.GamePassId)
	end)
	local result = ok and owns == true
	if not ownedPassCache[player] then
		ownedPassCache[player] = {}
	end
	ownedPassCache[player][passKey] = result
	return result
end

function MonetizationService.GetServerLuckMultiplier(): number
	return if os.time() < serverLuckEndsAt then 2.0 else 1.0
end

local function handleMonetizationAction(
	player: Player,
	action: unknown,
	arg1: unknown,
	arg2: unknown
): ()
	if not RateLimiter.Check(player, "MonetizationAction", 0.4) then
		return
	end
	if type(action) ~= "string" then
		return
	end

	if action == "BuyPass" and type(arg1) == "string" then
		local def = MonetizationConfig.PassesByKey[arg1]
		if not def then
			return
		end
		if def.GamePassId > 0 then
			MarketplaceService:PromptGamePassPurchase(player, def.GamePassId)
		elseif RunService:IsStudio() then
			-- Simulação segura offline no Roblox Studio enquanto IDs reais são 0
			DataService.GrantGiftedPass(player, def.Key)
			Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.2 })
		end
	elseif action == "GiftPass" and type(arg1) == "string" and type(arg2) == "number" then
		local def = MonetizationConfig.PassesByKey[arg1]
		local target = Players:GetPlayerByUserId(arg2)
		if not def or not target or target == player then
			return
		end
		pendingGiftTarget[player] = { PassKey = def.Key, TargetUserId = arg2 }
		if def.GiftProductId > 0 then
			MarketplaceService:PromptProductPurchase(player, def.GiftProductId)
		elseif RunService:IsStudio() then
			DataService.GrantGiftedPass(target, def.Key)
			pendingGiftTarget[player] = nil
		end
	elseif action == "BuyProduct" and type(arg1) == "string" then
		local def = MonetizationConfig.ProductsByKey[arg1]
		if not def then
			return
		end
		if def.IsPaidRandom and not PolicyComplianceService.CanBuyPaidRandom(player) then
			return
		end
		if def.Key == "StarterPack" then
			local data = DataService.GetData(player)
			if data and data.Entitlements.Flags.BoughtStarterPack then
				return
			end
		end

		if def.ProductId > 0 then
			MarketplaceService:PromptProductPurchase(player, def.ProductId)
		elseif RunService:IsStudio() then
			if grantProductByKey(player, def.Key) then
				Remotes.Get("FeedbackCue")
					:FireClient(player, { Kind = "Purchase", Intensity = 1.2 })
			end
		end
	elseif action == "ClaimFreeForeverPack" then
		ensureForeverPackDay(player)
		local data = DataService.GetData(player)
		if not data then
			return
		end
		local step = data.Entitlements.ForeverPackStep
		local tier = MonetizationConfig.ForeverPack[step]
		if not tier or not tier.IsFree then
			return
		end
		DataService.AddCurrency(player, "Coins", tier.RewardCoins, "ForeverPackFree", `Step_{step}`)
		data.Entitlements.ForeverPackStep = step + 1
		DataService.SyncSection(player, "Entitlements")
		Remotes.Get("FeedbackCue"):FireClient(player, { Kind = "Purchase", Intensity = 1.0 })
	end
end

function MonetizationService.Init(): ()
	MarketplaceService.ProcessReceipt = processReceipt
end

function MonetizationService.Start(): ()
	Remotes.Get("MonetizationAction").OnServerEvent:Connect(handleMonetizationAction)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, gamePassId: number, wasPurchased: boolean)
			if not wasPurchased then
				return
			end
			for _, def in ipairs(MonetizationConfig.Passes) do
				if def.GamePassId == gamePassId then
					if not ownedPassCache[player] then
						ownedPassCache[player] = {}
					end
					ownedPassCache[player][def.Key] = true
					Remotes.Get("FeedbackCue")
						:FireClient(player, { Kind = "Purchase", Intensity = 1.3 })
					break
				end
			end
		end
	)

	Players.PlayerRemoving:Connect(function(player: Player)
		ownedPassCache[player] = nil
		pendingGiftTarget[player] = nil
	end)
end

return MonetizationService
