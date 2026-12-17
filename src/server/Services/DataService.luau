--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local PolicyComplianceService = require(script.Parent.PolicyComplianceService)
local TelemetryService = require(script.Parent.TelemetryService)

type PlayerProfile = Types.PlayerProfile
type CurrencyKind = Types.CurrencyKind

local PROFILE_STORE_NAME = "AbyssalSalvage_PlayerData_v1"

local function createDefaultProfile(): PlayerProfile
	return {
		SchemaVersion = 2,
		Currency = {
			Coins = 0,
			Pearls = 0,
		},
		Inventory = {
			Relics = {},
			Rods = {
				StarterProbe = true,
			},
			RodEnchants = {},
			EquippedRod = "StarterProbe",
			EquippedRelicGuid = nil,
			MaxRelics = 50,
		},
		ActiveBoosts = {},
		Gallery = {
			Pedestals = {},
			UnclaimedIncome = 0,
			LastIncomeTick = os.time(),
			RaftSkin = "DefaultRaft",
		},
		Catalog = {
			DiscoveredRelics = {},
			DiscoveredMutations = {},
		},
		Progression = {
			UnlockedZones = {
				Shallows = true,
			},
			Level = 1,
			XP = 0,
			TutorialStep = 1,
		},
		Entitlements = {
			GiftedPasses = {},
			ProcessedReceipts = {},
			Flags = {},
		},
		Retention = {
			LoginStreak = 1,
			LastLoginDay = math.floor(os.time() / 86400),
			RedeemedCodes = {},
			AttributedSource = nil,
			SeasonId = 1,
			SeasonXP = 0,
			ClaimedFreeTiers = {},
			ClaimedPremiumTiers = {},
		},
	}
end

local function isValidPositiveAmount(amount: number): boolean
	return type(amount) == "number"
		and amount > 0
		and amount == amount
		and amount ~= math.huge
end

local DataService = {}

local profileStore: any = nil
local activeProfiles: { [Player]: any } = {}
local memoryFallback: { [Player]: PlayerProfile } = {}

local function tryLoadProfileStore(): ()
	local serverPackages = ServerScriptService:FindFirstChild("ServerPackages")
	local module = if serverPackages then serverPackages:FindFirstChild("ProfileStore") else nil
	if module and module:IsA("ModuleScript") then
		local ok, lib = pcall(require, module)
		if ok and lib and lib.New then
			profileStore = lib.New(PROFILE_STORE_NAME, createDefaultProfile())
			return
		end
	end
	warn("[DataService] ProfileStore não encontrado em ServerPackages; usando memória local (dev).")
end

local function onPlayerAdded(player: Player): ()
	local policyFlags = PolicyComplianceService.LoadForPlayer(player)
	local profileData: PlayerProfile

	if profileStore then
		local profile = profileStore:StartSessionAsync(`Player_{player.UserId}`, {
			Cancel = function()
				return player.Parent ~= Players
			end,
		})

		if not profile then
			player:Kick("Falha ao carregar seus dados com segurança. Tente reconectar.")
			return
		end

		profile:AddUserId(player.UserId)
		profile:Reconcile()
		profile.OnSessionEnd:Connect(function()
			activeProfiles[player] = nil
			if player.Parent == Players then
				player:Kick("Sessão encerrada em outro servidor.")
			end
		end)

		if player.Parent ~= Players then
			profile:EndSession()
			return
		end

		activeProfiles[player] = profile
		profileData = profile.Data :: PlayerProfile
	else
		profileData = createDefaultProfile()
		memoryFallback[player] = profileData
	end

	-- Passo 1 do funil de onboarding no Creator Hub -> Analytics
	TelemetryService.LogOnboardingStep(player, 1)

	Remotes.Get("StateSnapshot"):FireClient(player, {
		Profile = profileData,
		Policy = policyFlags,
	})
end

local function onPlayerRemoving(player: Player): ()
	local profile = activeProfiles[player]
	if profile then
		profile:EndSession()
		activeProfiles[player] = nil
	end
	memoryFallback[player] = nil
end

function DataService.Init(): ()
	tryLoadProfileStore()
end

function DataService.Start(): ()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end

	game:BindToClose(function()
		for _, profile in pairs(activeProfiles) do
			if profile and profile.EndSession then
				profile:EndSession()
			end
		end
	end)
end

function DataService.GetData(player: Player): PlayerProfile?
	local profile = activeProfiles[player]
	if profile then
		return profile.Data :: PlayerProfile
	end
	return memoryFallback[player]
end

function DataService.GetProfileHandle(player: Player): any
	return activeProfiles[player]
end

function DataService.AddCurrency(
	player: Player,
	currency: CurrencyKind,
	amount: number,
	transactionType: string?,
	itemSku: string?
): boolean
	if not isValidPositiveAmount(amount) then
		return false
	end

	local data = DataService.GetData(player)
	if not data then
		return false
	end

	local rounded = math.floor(amount)
	if rounded <= 0 then
		return false
	end

	data.Currency[currency] += rounded
	Remotes.Get("StateDelta"):FireClient(player, "Currency", data.Currency)

	TelemetryService.LogEconomy(
		player,
		Enum.AnalyticsEconomyFlowType.Source,
		currency,
		rounded,
		data.Currency[currency],
		transactionType or "Gameplay",
		itemSku
	)
	return true
end

function DataService.SpendCurrency(
	player: Player,
	currency: CurrencyKind,
	amount: number,
	transactionType: string?,
	itemSku: string?
): boolean
	if not isValidPositiveAmount(amount) then
		return false
	end

	local data = DataService.GetData(player)
	if not data then
		return false
	end

	local rounded = math.floor(amount)
	if rounded <= 0 or data.Currency[currency] < rounded then
		return false
	end

	data.Currency[currency] -= rounded
	Remotes.Get("StateDelta"):FireClient(player, "Currency", data.Currency)

	TelemetryService.LogEconomy(
		player,
		Enum.AnalyticsEconomyFlowType.Sink,
		currency,
		rounded,
		data.Currency[currency],
		transactionType or "Shop",
		itemSku
	)
	return true
end

function DataService.SetTutorialStep(player: Player, step: number): ()
	local data = DataService.GetData(player)
	if not data then
		return
	end
	if step > data.Progression.TutorialStep then
		data.Progression.TutorialStep = step
		Remotes.Get("StateDelta"):FireClient(player, "Progression", data.Progression)
		TelemetryService.LogOnboardingStep(player, step)
	end
end

function DataService.GrantGiftedPass(player: Player, passKey: string): boolean
	local data = DataService.GetData(player)
	if not data or type(passKey) ~= "string" or #passKey == 0 then
		return false
	end
	data.Entitlements.GiftedPasses[passKey] = true
	Remotes.Get("StateDelta"):FireClient(player, "Entitlements", data.Entitlements)
	return true
end

-- Exclusivo para testes de conta zerada (FTUE) dentro do Roblox Studio
function DataService.ResetProfileForDev(player: Player): boolean
	if not RunService:IsStudio() then
		return false
	end

	local fresh = createDefaultProfile()
	local profile = activeProfiles[player]
	if profile then
		profile.Data = fresh
		profile:Save()
	else
		memoryFallback[player] = fresh
	end

	Remotes.Get("StateSnapshot"):FireClient(player, {
		Profile = fresh,
		Policy = PolicyComplianceService.GetFlags(player),
	})
	return true
end

return DataService
