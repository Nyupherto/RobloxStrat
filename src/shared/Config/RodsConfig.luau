--!strict

export type RodDef = {
	Id: string,
	Name: string,
	Description: string,
	Cost: number,
	LuckMultiplier: number,
	BarSize: number, -- Largura normalizada da zona verde no minigame (0.20..0.60)
	MaxKg: number,
	ReelSpeed: number,
	ColorHex: string,
}

export type EnchantDef = {
	Id: string,
	Name: string,
	Description: string,
	LuckBonus: number,
	BarBonus: number,
	WeightBonus: number,
	Weight: number,
}

local ROD_LIST: { RodDef } = {
	{
		Id = "StarterProbe",
		Name = "Sonda Inicial",
		Description = "Sonda confiável para águas rasas.",
		Cost = 0,
		LuckMultiplier = 1.0,
		BarSize = 0.28,
		MaxKg = 50,
		ReelSpeed = 1.0,
		ColorHex = "#94A3B8",
	},
	{
		Id = "CopperGrapple",
		Name = "Gancho de Cobre",
		Description = "Maior controle na barra e +35% sorte.",
		Cost = 110,
		LuckMultiplier = 1.35,
		BarSize = 0.34,
		MaxKg = 120,
		ReelSpeed = 1.15,
		ColorHex = "#D97706",
	},
	{
		Id = "CoralHarpoon",
		Name = "Arpão Coralino",
		Description = "Ideal para o Recife Coralino (+85% sorte).",
		Cost = 950,
		LuckMultiplier = 1.85,
		BarSize = 0.40,
		MaxKg = 280,
		ReelSpeed = 1.30,
		ColorHex = "#06B6D4",
	},
	{
		Id = "TrenchWinch",
		Name = "Guincho da Fenda",
		Description = "Cabo reforçado para relíquias pesadas da Fenda.",
		Cost = 4800,
		LuckMultiplier = 2.60,
		BarSize = 0.46,
		MaxKg = 620,
		ReelSpeed = 1.45,
		ColorHex = "#6366F1",
	},
	{
		Id = "AbyssalSovereign",
		Name = "Soberana Abissal",
		Description = "Sonda suprema com +280% sorte e controle máximo.",
		Cost = 22000,
		LuckMultiplier = 3.80,
		BarSize = 0.54,
		MaxKg = 1500,
		ReelSpeed = 1.65,
		ColorHex = "#EC4899",
	},
}

local ENCHANT_LIST: { EnchantDef } = {
	{
		Id = "Lucky",
		Name = "Afortunada",
		Description = "+25% Sorte de raridade e mutação",
		LuckBonus = 0.25,
		BarBonus = 0,
		WeightBonus = 0,
		Weight = 35,
	},
	{
		Id = "Steady",
		Name = "Estável",
		Description = "+0.08 largura na barra do minigame",
		LuckBonus = 0,
		BarBonus = 0.08,
		WeightBonus = 0,
		Weight = 35,
	},
	{
		Id = "Titan",
		Name = "Titânica",
		Description = "+35% peso médio nas relíquias extraídas",
		LuckBonus = 0.10,
		BarBonus = 0,
		WeightBonus = 0.35,
		Weight = 20,
	},
	{
		Id = "AbyssalBlessing",
		Name = "Bênção Abissal",
		Description = "+55% Sorte, +0.06 Barra e +25% Peso",
		LuckBonus = 0.55,
		BarBonus = 0.06,
		WeightBonus = 0.25,
		Weight = 10,
	},
}

local RODS_BY_ID: { [string]: RodDef } = {}
for _, rod in ipairs(ROD_LIST) do
	table.freeze(rod)
	RODS_BY_ID[rod.Id] = rod
end

local ENCHANTS_BY_ID: { [string]: EnchantDef } = {}
for _, enchant in ipairs(ENCHANT_LIST) do
	table.freeze(enchant)
	ENCHANTS_BY_ID[enchant.Id] = enchant
end

local RodsConfig = table.freeze({
	List = table.freeze(ROD_LIST),
	ById = table.freeze(RODS_BY_ID),
	Enchants = table.freeze(ENCHANT_LIST),
	EnchantsById = table.freeze(ENCHANTS_BY_ID),
	EnchantRollCost = 750, -- Coin Sink saudável
})

return RodsConfig
