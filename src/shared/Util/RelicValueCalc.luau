--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local MutationsConfig = require(ReplicatedStorage.Shared.Config.MutationsConfig)

type RelicInstance = Types.RelicInstance

local RelicValueCalc = {}

function RelicValueCalc.GetSellValue(relic: RelicInstance): number
	local def = RelicsConfig.ById[relic.RelicId]
	if not def then
		return 10
	end

	local avgWeight = math.max(1, (def.MinKg + def.MaxKg) * 0.5)
	local weightFactor = math.clamp(relic.WeightKg / avgWeight, 0.5, 4.5)

	local mutationMult = 1.0
	if relic.MutationId then
		local mutDef = MutationsConfig.ById[relic.MutationId]
		if mutDef then
			mutationMult = mutDef.ValueMultiplier
		end
	end

	return math.max(1, math.floor(def.BaseValue * weightFactor * mutationMult + 0.5))
end

-- Renda passiva calibrada da Galeria Flutuante (~2.2% do valor de venda por minuto p/ não ofuscar a pesca ativa!)
function RelicValueCalc.GetIncomePerSecond(relic: RelicInstance): number
	local sellValue = RelicValueCalc.GetSellValue(relic)
	return math.max(0.25, (sellValue * 0.022) / 60)
end

function RelicValueCalc.FormatNumber(amount: number): string
	local absVal = math.abs(amount)
	if absVal >= 1e9 then
		return string.format("%.2fB", amount / 1e9)
	elseif absVal >= 1e6 then
		return string.format("%.2fM", amount / 1e6)
	elseif absVal >= 1e3 then
		return string.format("%.1fK", amount / 1e3)
	end
	return tostring(math.floor(amount))
end

return RelicValueCalc
