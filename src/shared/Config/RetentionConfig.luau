--!strict

export type SessionChestDef = {
	Id: string,
	RequiredSeconds: number,
	Label: string,
	RewardCoins: number,
	BoostId: string?,
	BoostSeconds: number?,
}

export type CodeDef = {
	Code: string,
	RewardCoins: number,
	BoostId: string?,
	BoostSeconds: number?,
	AttributionTag: string,
	Active: boolean,
}

export type TotemSinkDef = {
	Id: string,
	Name: string,
	Description: string,
	CostCoins: number,
	BoostId: string,
	DurationSeconds: number,
}

export type SeasonTierDef = {
	Tier: number,
	RequiredXP: number,
	FreeCoins: number,
	PremiumCoins: number,
	PremiumTitle: string?,
}

local DAILY_STREAK_COINS: { number } = table.freeze({
	150, -- Dia 1
	300, -- Dia 2
	550, -- Dia 3
	900, -- Dia 4
	1400, -- Dia 5
	2200, -- Dia 6
	4500, -- Dia 7
})

local SESSION_CHESTS: { SessionChestDef } = {
	{
		Id = "Chest5m",
		RequiredSeconds = 300,
		Label = "5 min",
		RewardCoins = 120,
		BoostId = nil,
		BoostSeconds = nil,
	},
	{
		Id = "Chest15m",
		RequiredSeconds = 900,
		Label = "15 min",
		RewardCoins = 320,
		BoostId = nil,
		BoostSeconds = nil,
	},
	{
		Id = "Chest30m",
		RequiredSeconds = 1800,
		Label = "30 min",
		RewardCoins = 750,
		BoostId = "PersonalLuck2x",
		BoostSeconds = 600,
	},
	{
		Id = "Chest60m",
		RequiredSeconds = 3600,
		Label = "60 min",
		RewardCoins = 1800,
		BoostId = "PersonalLuck2x",
		BoostSeconds = 1200,
	},
}

local CODES: { [string]: CodeDef } = {
	RELEASE = {
		Code = "RELEASE",
		RewardCoins = 250,
		BoostId = "PersonalLuck2x",
		BoostSeconds = 600,
		AttributionTag = "Launch",
		Active = true,
	},
	COSMIC = {
		Code = "COSMIC",
		RewardCoins = 400,
		BoostId = "PersonalLuck2x",
		BoostSeconds = 900,
		AttributionTag = "ShortFormVideo",
		Active = true,
	},
	ABYSSAL = {
		Code = "ABYSSAL",
		RewardCoins = 300,
		BoostId = nil,
		BoostSeconds = nil,
		AttributionTag = "Community",
		Active = true,
	},
}

-- Coin Sinks recorrentes (evita inflação de moedas no D14+)
local TOTEM_SINKS: { TotemSinkDef } = {
	{
		Id = "LuckTotem10m",
		Name = "Totem de Sorte (10m)",
		Description = "+2x sorte pessoal por 10 minutos.",
		CostCoins = 1200,
		BoostId = "PersonalLuck2x",
		DurationSeconds = 600,
	},
	{
		Id = "WeightTotem10m",
		Name = "Totem Titânico (10m)",
		Description = "+50% peso nas relíquias extraídas por 10m.",
		CostCoins = 1800,
		BoostId = "WeightBoost",
		DurationSeconds = 600,
	},
}

-- Season Pass de 30 níveis gerado deterministicamente
local SEASON_TIERS: { SeasonTierDef } = {}
for tier = 1, 30 do
	table.insert(
		SEASON_TIERS,
		table.freeze({
			Tier = tier,
			RequiredXP = tier * 200,
			FreeCoins = 150 * tier,
			PremiumCoins = 350 * tier,
			PremiumTitle = if tier == 30
				then "Soberano do Abismo"
				elseif tier == 15 then "Caçador Cósmico"
				else nil,
		})
	)
end

for _, c in ipairs(SESSION_CHESTS) do
	table.freeze(c)
end
for _, codeDef in pairs(CODES) do
	table.freeze(codeDef)
end
for _, sink in ipairs(TOTEM_SINKS) do
	table.freeze(sink)
end

local RetentionConfig = table.freeze({
	DailyStreakCoins = DAILY_STREAK_COINS,
	SessionChests = table.freeze(SESSION_CHESTS),
	Codes = table.freeze(CODES),
	TotemSinks = table.freeze(TOTEM_SINKS),
	SeasonTiers = table.freeze(SEASON_TIERS),
	GroupChestCoins = 350,
	VipDailyCoins = 1000,
})

return RetentionConfig
