--!strict

export type SkillNodeDef = {
	Id: string,
	Name: string,
	Icon: string,
	Description: string,
	Branch: "Core" | "Navigation" | "Economy" | "Fishing",
	Q: number, -- Coordenada axial hexagonal Q
	R: number, -- Coordenada axial hexagonal R
	ParentId: string?,
	CostPearls: number,
	ColorHex: string,
	Effects: {
		BoatSpeedMult: number?,
		BoatCargoBonus: number?,
		BackpackBonus: number?,
		SellValueMult: number?,
		GalleryIncomeMult: number?,
		BarBonus: number?,
		MutationBonus: number?,
		WeightBonus: number?,
		LuckBonus: number?,
		OxygenBonusSeconds: number?,
	},
}

export type SkillBonuses = {
	BoatSpeedMult: number,
	BoatCargoBonus: number,
	BackpackBonus: number,
	SellValueMult: number,
	GalleryIncomeMult: number,
	BarBonus: number,
	MutationBonus: number,
	WeightBonus: number,
	LuckBonus: number,
	OxygenBonusSeconds: number,
}

local NODES: { SkillNodeDef } = {
	{
		Id = "Core",
		Name = "Estrela do Navegador",
		Icon = "⭐",
		Description = "Ponto inicial da Árvore de Evolução. Use Pérolas ganhas em Níveis, Segredos e Raros!",
		Branch = "Core",
		Q = 0,
		R = 0,
		ParentId = nil,
		CostPearls = 0,
		ColorHex = "#38BDF8",
		Effects = {},
	},

	-- RAMO NAVEGAÇÃO (Direita / Topo-Direita — Ciano & Turquesa)
	{
		Id = "SailSpeed1",
		Name = "Velas Ágeis I",
		Icon = "⛵",
		Description = "+12% Velocidade em todos os Barcos.",
		Branch = "Navigation",
		Q = 1,
		R = -1,
		ParentId = "Core",
		CostPearls = 2,
		ColorHex = "#22D3EE",
		Effects = { BoatSpeedMult = 0.12 },
	},
	{
		Id = "SailSpeed2",
		Name = "Velas Ágeis II",
		Icon = "💨",
		Description = "+14% Velocidade adicional nos Barcos.",
		Branch = "Navigation",
		Q = 2,
		R = -2,
		ParentId = "SailSpeed1",
		CostPearls = 5,
		ColorHex = "#06B6D4",
		Effects = { BoatSpeedMult = 0.14 },
	},
	{
		Id = "SailSpeed3",
		Name = "Turbina Abissal",
		Icon = "🚀",
		Description = "+20% Velocidade máxima nos Barcos.",
		Branch = "Navigation",
		Q = 2,
		R = -1,
		ParentId = "SailSpeed2",
		CostPearls = 12,
		ColorHex = "#0284C7",
		Effects = { BoatSpeedMult = 0.20 },
	},
	{
		Id = "BoatCargo1",
		Name = "Porão Reforçado I",
		Icon = "📦",
		Description = "+2 espaços extras no Baú de todos os Barcos.",
		Branch = "Navigation",
		Q = 1,
		R = 0,
		ParentId = "Core",
		CostPearls = 3,
		ColorHex = "#14B8A6",
		Effects = { BoatCargoBonus = 2 },
	},
	{
		Id = "BoatCargo2",
		Name = "Porão Reforçado II",
		Icon = "🧰",
		Description = "+4 espaços extras no Baú dos Barcos.",
		Branch = "Navigation",
		Q = 2,
		R = 0,
		ParentId = "BoatCargo1",
		CostPearls = 7,
		ColorHex = "#0D9488",
		Effects = { BoatCargoBonus = 4 },
	},
	{
		Id = "BoatCargo3",
		Name = "Casco de Carga",
		Icon = "🚢",
		Description = "+8 espaços extras no Baú dos Barcos!",
		Branch = "Navigation",
		Q = 3,
		R = -1,
		ParentId = "BoatCargo2",
		CostPearls = 15,
		ColorHex = "#0F766E",
		Effects = { BoatCargoBonus = 8 },
	},

	-- RAMO MOCHILA & ECONOMIA (Esquerda / Topo-Esquerda — Ouro & Esmeralda)
	{
		Id = "Backpack1",
		Name = "Mochila Ampla I",
		Icon = "🎒",
		Description = "+2 espaços na Mochila (leva mais relíquias!).",
		Branch = "Economy",
		Q = -1,
		R = 0,
		ParentId = "Core",
		CostPearls = 2,
		ColorHex = "#4ADE80",
		Effects = { BackpackBonus = 2 },
	},
	{
		Id = "Backpack2",
		Name = "Mochila Ampla II",
		Icon = "🧳",
		Description = "+2 espaços adicionais na Mochila.",
		Branch = "Economy",
		Q = -2,
		R = 0,
		ParentId = "Backpack1",
		CostPearls = 6,
		ColorHex = "#22C55E",
		Effects = { BackpackBonus = 2 },
	},
	{
		Id = "Backpack3",
		Name = "Mochila Dimensional",
		Icon = "💠",
		Description = "+4 espaços adicionais na Mochila!",
		Branch = "Economy",
		Q = -2,
		R = 1,
		ParentId = "Backpack2",
		CostPearls = 14,
		ColorHex = "#16A34A",
		Effects = { BackpackBonus = 4 },
	},
	{
		Id = "Merchant1",
		Name = "Olho de Mercador I",
		Icon = "💰",
		Description = "+12% Moedas ao vender qualquer Relíquia.",
		Branch = "Economy",
		Q = -1,
		R = 1,
		ParentId = "Core",
		CostPearls = 3,
		ColorHex = "#FACC15",
		Effects = { SellValueMult = 0.12 },
	},
	{
		Id = "Merchant2",
		Name = "Olho de Mercador II",
		Icon = "👑",
		Description = "+18% Moedas adicionais em todas as vendas.",
		Branch = "Economy",
		Q = -1,
		R = 2,
		ParentId = "Merchant1",
		CostPearls = 9,
		ColorHex = "#F59E0B",
		Effects = { SellValueMult = 0.18 },
	},
	{
		Id = "Gallery1",
		Name = "Curador da Marina",
		Icon = "🏛️",
		Description = "+30% Renda Passiva nos pedestais da Galeria.",
		Branch = "Economy",
		Q = 0,
		R = -1,
		ParentId = "Core",
		CostPearls = 4,
		ColorHex = "#FBBF24",
		Effects = { GalleryIncomeMult = 0.30 },
	},
	{
		Id = "Gallery2",
		Name = "Museu Imperial",
		Icon = "✨",
		Description = "+45% Renda Passiva adicional na Galeria!",
		Branch = "Economy",
		Q = -1,
		R = -1,
		ParentId = "Gallery1",
		CostPearls = 10,
		ColorHex = "#D97706",
		Effects = { GalleryIncomeMult = 0.45 },
	},

	-- RAMO PESCA & SORTE (Sul — Roxo & Magenta)
	{
		Id = "ReelBar1",
		Name = "Carretilha Firme I",
		Icon = "🎣",
		Description = "+6% largura na barra verde do minigame.",
		Branch = "Fishing",
		Q = 0,
		R = 1,
		ParentId = "Core",
		CostPearls = 2,
		ColorHex = "#C084FC",
		Effects = { BarBonus = 0.06 },
	},
	{
		Id = "ReelBar2",
		Name = "Carretilha Firme II",
		Icon = "⚡",
		Description = "+8% largura adicional na barra do minigame.",
		Branch = "Fishing",
		Q = 0,
		R = 2,
		ParentId = "ReelBar1",
		CostPearls = 6,
		ColorHex = "#A855F7",
		Effects = { BarBonus = 0.08 },
	},
	{
		Id = "MutLuck1",
		Name = "Ímã de Mutações I",
		Icon = "🧬",
		Description = "+15% chance extra de Relíquias Mutadas.",
		Branch = "Fishing",
		Q = 1,
		R = 1,
		ParentId = "ReelBar1",
		CostPearls = 5,
		ColorHex = "#E879F9",
		Effects = { MutationBonus = 0.15 },
	},
	{
		Id = "GiantWeight1",
		Name = "Caçador de Gigantes",
		Icon = "🐋",
		Description = "+25% peso (kg) médio das Relíquias pescadas.",
		Branch = "Fishing",
		Q = 1,
		R = 2,
		ParentId = "MutLuck1",
		CostPearls = 11,
		ColorHex = "#EC4899",
		Effects = { WeightBonus = 0.25 },
	},
	{
		Id = "AbyssBlessing",
		Name = "Bênção Abissal",
		Icon = "🌌",
		Description = "NÓ SUPREMO: +40% Sorte Global & +15% Valor de Venda!",
		Branch = "Fishing",
		Q = 0,
		R = 3,
		ParentId = "ReelBar2",
		CostPearls = 20,
		ColorHex = "#F43F5E",
		Effects = { LuckBonus = 0.40, SellValueMult = 0.15 },
	},
	{
		Id = "DiveLung1",
		Name = "Fôlego de Mergulhador I",
		Icon = "🫧",
		Description = "+12s de Fôlego submerso p/ explorar grutas no fundo do mar!",
		Branch = "Navigation",
		Q = 2,
		R = -2,
		ParentId = "BoatSpeed1",
		CostPearls = 3,
		ColorHex = "#38BDF8",
		Effects = { OxygenBonusSeconds = 12 },
	},
	{
		Id = "DiveLung2",
		Name = "Pulmões Abissais II",
		Icon = "🤿",
		Description = "+20s extras de Fôlego submerso + 8% sorte em mergulhos!",
		Branch = "Navigation",
		Q = 3,
		R = -2,
		ParentId = "DiveLung1",
		CostPearls = 8,
		ColorHex = "#0EA5E9",
		Effects = { OxygenBonusSeconds = 20, LuckBonus = 0.08 },
	},
}

local BY_ID: { [string]: SkillNodeDef } = {}
for _, node in ipairs(NODES) do
	table.freeze(node.Effects)
	table.freeze(node)
	BY_ID[node.Id] = node
end

local SkillTreeConfig = {}
SkillTreeConfig.List = table.freeze(NODES)
SkillTreeConfig.ById = table.freeze(BY_ID)

function SkillTreeConfig.ComputeBonuses(unlocked: { [string]: boolean }?): SkillBonuses
	local result: SkillBonuses = {
		BoatSpeedMult = 0,
		BoatCargoBonus = 0,
		BackpackBonus = 0,
		SellValueMult = 0,
		GalleryIncomeMult = 0,
		BarBonus = 0,
		MutationBonus = 0,
		WeightBonus = 0,
		LuckBonus = 0,
		OxygenBonusSeconds = 0,
	}
	if not unlocked then
		return result
	end
	for id, isOwned in pairs(unlocked) do
		if isOwned then
			local node = BY_ID[id]
			if node then
				local fx = node.Effects
				if fx.BoatSpeedMult then
					result.BoatSpeedMult += fx.BoatSpeedMult
				end
				if fx.BoatCargoBonus then
					result.BoatCargoBonus += fx.BoatCargoBonus
				end
				if fx.BackpackBonus then
					result.BackpackBonus += fx.BackpackBonus
				end
				if fx.SellValueMult then
					result.SellValueMult += fx.SellValueMult
				end
				if fx.GalleryIncomeMult then
					result.GalleryIncomeMult += fx.GalleryIncomeMult
				end
				if fx.BarBonus then
					result.BarBonus += fx.BarBonus
				end
				if fx.MutationBonus then
					result.MutationBonus += fx.MutationBonus
				end
				if fx.WeightBonus then
					result.WeightBonus += fx.WeightBonus
				end
				if fx.LuckBonus then
					result.LuckBonus += fx.LuckBonus
				end
				if fx.OxygenBonusSeconds then
					result.OxygenBonusSeconds += fx.OxygenBonusSeconds
				end
			end
		end
	end
	return result
end

return SkillTreeConfig
