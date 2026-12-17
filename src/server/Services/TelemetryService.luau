--!strict

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local TelemetryService = {}

-- Evita duplicação de eventos do funil na mesma sessão
local loggedOnboardingSteps: { [Player]: { [number]: boolean } } = {}

function TelemetryService.Init(): ()
	-- Sem dependências síncronas
end

function TelemetryService.Start(): ()
	Players.PlayerRemoving:Connect(function(player: Player)
		loggedOnboardingSteps[player] = nil
	end)
end

function TelemetryService.LogOnboardingStep(player: Player, step: number): ()
	local stepName = GameConfig.ONBOARDING_STEPS[step]
	if not stepName then
		return
	end

	local playerSteps = loggedOnboardingSteps[player]
	if not playerSteps then
		playerSteps = {}
		loggedOnboardingSteps[player] = playerSteps
	end

	if playerSteps[step] then
		return
	end
	playerSteps[step] = true

	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
end

function TelemetryService.LogEconomy(
	player: Player,
	flowType: Enum.AnalyticsEconomyFlowType,
	currencyType: string,
	amount: number,
	endingBalance: number,
	transactionType: string,
	itemSku: string?
): ()
	pcall(function()
		AnalyticsService:LogEconomyEvent(
			player,
			flowType,
			currencyType,
			amount,
			endingBalance,
			transactionType,
			itemSku
		)
	end)
end

function TelemetryService.LogCustom(
	player: Player,
	eventName: string,
	value: number?,
	customFields: { [string]: any }?
): ()
	pcall(function()
		AnalyticsService:LogCustomEvent(player, eventName, value or 1, customFields)
	end)
end

return TelemetryService
