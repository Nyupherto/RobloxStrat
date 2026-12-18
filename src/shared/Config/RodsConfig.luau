--!strict

export type RodDef = {
	Id: string,
	Name: string,
	Description: string,
	Cost: number,
	RequiredSecrets: number,
	LuckMultiplier: number,
	BarSize: number,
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
		Description = "Sonda confiável para a Baía Dourada.",
		Cost = 0,
		RequiredSecrets = 0,
		LuckMultiplier = 1.0,
		BarSize = 0.28,
		MaxKg = 55,
		ReelSpeed = 1.0,
		ColorHex = "#94A3B8",
	},
	{
		Id = "CopperGrapple",
		Name = "Gancho de Cobre",
		Description = "Maior controle na barra e +35% sorte.",
		Cost = 110,
		RequiredSecrets = 0,
		LuckMultiplier = 1.35,
		BarSize = 0.34,
		MaxKg = 140,
		ReelSpeed = 1.15,
		ColorHex = "#D97706",
	},
	{
		Id = "CoralHarpoon",
		Name = "Arpão de Atlante",
		Description = "Forjado para o Lagoon de Coral (+85% sorte).",
		Cost = 950,
		RequiredSecrets = 0,
		LuckMultiplier = 1.85,
		BarSize = 0.40,
		MaxKg = 310,
		ReelSpeed = 1.30,
		ColorHex = "#06B6D4",
	},
	{
		Id = "ObsidianWinch",
		Name = "Guincho Vulcânico",
		Description = "Suporta o calor extremo da Caldeira de Obsidiana.",
		Cost = 4200,
		RequiredSecrets = 0,
		LuckMultiplier = 2.55,
		BarSize = 0.45,
		MaxKg = 680,
		ReelSpeed = 1.45,
		ColorHex = "#F97316",
	},
	{
		Id = "AbyssalSovereign",
		Name = "Soberana do Eclipse",
		Description = "Domina relíquias colossais da Trincheira Abissal.",
		Cost = 18500,
		RequiredSecrets = 0,
		LuckMultiplier = 3.70,
		BarSize = 0.52,
		MaxKg = 1400,
		ReelSpeed = 1.60,
		ColorHex = "#A855F7",
	},
	{
		Id = "AstralScepter",
		Name = "Cetro Astral (Secreto)",
		Description = "Relíquia dos exploradores: exige 8 Segredos descobertos.",
		Cost = 65000,
		RequiredSecrets = 8,
		LuckMultiplier = 5.50,
		BarSize = 0.58,
		MaxKg = 2500,
		ReelSpeed = 1.80,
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
	EnchantRollCost = 750,
})

return RodsConfig
