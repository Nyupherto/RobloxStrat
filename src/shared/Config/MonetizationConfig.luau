--!strict

export type PassDef = {
	Key: string,
	Name: string,
	Description: string,
	GamePassId: number, -- Substituir pelo ID real criado no Creator Hub
	GiftProductId: number, -- DevProduct correspondente para presentear
	DisplayRobux: number,
}

export type ProductDef = {
	Key: string,
	Name: string,
	Description: string,
	ProductId: number, -- Substituir pelo ID real criado no Creator Hub
	DisplayRobux: number,
	IsPaidRandom: boolean,
}

export type ForeverPackTier = {
	Step: number,
	IsFree: boolean,
	ProductKey: string?,
	DisplayRobux: number,
	RewardLabel: string,
	RewardCoins: number,
	RewardBoostId: string?,
	RewardBoostSeconds: number?,
}

-- IDs em 0 ativam modo de simulação seguro no Roblox Studio (IsStudio = true)
local PASSES: { PassDef } = {
	{
		Key = "RemoteSell",
		Name = "Mercador Portátil",
		Description = "Venda todas as relíquias da mochila de qualquer lugar do oceano!",
		GamePassId = 0,
		GiftProductId = 0,
		DisplayRobux = 149,
	},
	{
		Key = "FastBoatTeleport",
		Name = "Teleporte & Barco 2x",
		Description = "Teleporte instantâneo para zonas desbloqueadas.",
		GamePassId = 0,
		GiftProductId = 0,
		DisplayRobux = 149,
	},
	{
		Key = "AutoReelAssist",
		Name = "Assistente de Sonda",
		Description = "Barra de tensão +45% mais larga no minigame.",
		GamePassId = 0,
		GiftProductId = 0,
		DisplayRobux = 249,
	},
	{
		Key = "GalleryExpansion",
		Name = "Galeria Expandida (12 Slots)",
		Description = "Expande os pedestais da balsa de 6 para 12.",
		GamePassId = 0,
		GiftProductId = 0,
		DisplayRobux = 299,
	},
	{
		Key = "MutationLuck",
		Name = "Sorte de Mutação 1.5x",
		Description = "+50% de peso para mutações raras em toda extração.",
		GamePassId = 0,
		GiftProductId = 0,
		DisplayRobux = 399,
	},
	{
		Key = "VIP",
		Name = "Clube VIP",
		Description = "+20% moedas, +10% sorte, skin Real e baú VIP diário.",
		GamePassId = 0,
		GiftProductId = 0,
		DisplayRobux = 499,
	},
	{
		Key = "DeepRadar",
		Name = "Radar das Profundezas",
		Description = "Preview da raridade na fisgada + 2x chance Peso Gigante.",
		GamePassId = 0,
		GiftProductId = 0,
		DisplayRobux = 799,
	},
}

local PRODUCTS: { ProductDef } = {
	{
		Key = "StarterPack",
		Name = "Pacote Inicial",
		Description = "Oferta única: Gancho de Cobre + 2.500 Moedas + Sorte 15m.",
		ProductId = 0,
		DisplayRobux = 49,
		IsPaidRandom = false,
	},
	{
		Key = "ServerLuck2x",
		Name = "Sorte 2x no Servidor (30m)",
		Description = "Ativa 2x sorte para TODOS os jogadores do servidor.",
		ProductId = 0,
		DisplayRobux = 99,
		IsPaidRandom = false,
	},
	{
		Key = "Summon_LunarEclipse",
		Name = "Invocar Eclipse Lunar",
		Description = "Inicia Eclipse Lunar (10m) no servidor + bônus pessoal.",
		ProductId = 0,
		DisplayRobux = 149,
		IsPaidRandom = false,
	},
	{
		Key = "Summon_CosmicStorm",
		Name = "Invocar Tempestade Cósmica",
		Description = "Inicia Tempestade Cósmica (12m) com mutação Cósmica 10x.",
		ProductId = 0,
		DisplayRobux = 249,
		IsPaidRandom = false,
	},
	{
		Key = "SeasonPassPremium",
		Name = "Passe de Temporada Premium",
		Description = "Libera todas as recompensas da trilha Premium.",
		ProductId = 0,
		DisplayRobux = 399,
		IsPaidRandom = false,
	},
	{
		Key = "ForeverPack_Tier1",
		Name = "Forever Pack — Degrau 1",
		Description = "Pacote progressivo determinístico (prêmio visível).",
		ProductId = 0,
		DisplayRobux = 49,
		IsPaidRandom = false,
	},
	{
		Key = "ForeverPack_Tier2",
		Name = "Forever Pack — Degrau 2",
		Description = "Pacote progressivo determinístico (prêmio visível).",
		ProductId = 0,
		DisplayRobux = 99,
		IsPaidRandom = false,
	},
}

-- Escada determinística (100% compliance-safe: jogador sempre vê o prêmio exato)
local FOREVER_PACK: { ForeverPackTier } = {
	{
		Step = 1,
		IsFree = true,
		ProductKey = nil,
		DisplayRobux = 0,
		RewardLabel = "120 Moedas",
		RewardCoins = 120,
		RewardBoostId = nil,
		RewardBoostSeconds = nil,
	},
	{
		Step = 2,
		IsFree = false,
		ProductKey = "ForeverPack_Tier1",
		DisplayRobux = 49,
		RewardLabel = "1.500 Moedas + Poção Sorte 15m",
		RewardCoins = 1500,
		RewardBoostId = "PersonalLuck2x",
		RewardBoostSeconds = 900,
	},
	{
		Step = 3,
		IsFree = true,
		ProductKey = nil,
		DisplayRobux = 0,
		RewardLabel = "600 Moedas",
		RewardCoins = 600,
		RewardBoostId = nil,
		RewardBoostSeconds = nil,
	},
	{
		Step = 4,
		IsFree = false,
		ProductKey = "ForeverPack_Tier2",
		DisplayRobux = 99,
		RewardLabel = "4.500 Moedas + Poção Sorte 30m",
		RewardCoins = 4500,
		RewardBoostId = "PersonalLuck2x",
		RewardBoostSeconds = 1800,
	},
}

local PASSES_BY_KEY: { [string]: PassDef } = {}
for _, p in ipairs(PASSES) do
	table.freeze(p)
	PASSES_BY_KEY[p.Key] = p
end

local PRODUCTS_BY_KEY: { [string]: ProductDef } = {}
for _, p in ipairs(PRODUCTS) do
	table.freeze(p)
	PRODUCTS_BY_KEY[p.Key] = p
end

for _, tier in ipairs(FOREVER_PACK) do
	table.freeze(tier)
end

local MonetizationConfig = table.freeze({
	Passes = table.freeze(PASSES),
	PassesByKey = table.freeze(PASSES_BY_KEY),
	Products = table.freeze(PRODUCTS),
	ProductsByKey = table.freeze(PRODUCTS_BY_KEY),
	ForeverPack = table.freeze(FOREVER_PACK),
})

return MonetizationConfig
