--!strict

export type SecretPropKind =
	"Telescope"
	| "Book"
	| "Coin"
	| "PearlClam"
	| "Crystal"
	| "Seashell"
	| "Brazier"
	| "RuneStone"
	| "Key"
	| "Lotus"
	| "Astrolabe"
	| "Heart"

export type SecretDef = {
	Id: string,
	Name: string,
	ZoneId: string,
	Position: Vector3,
	PropKind: SecretPropKind,
	Hint: string,
	Lore: string,
	RewardCoins: number,
	RewardXP: number,
	ColorHex: string,
}

export type AreaEventTemplate = {
	Id: string,
	ZoneId: string,
	Name: string,
	SpawnPositions: { Vector3 },
	Radius: number,
	DurationSeconds: number,
	LuckMultiplier: number,
	BoostedMutationId: string?,
	ColorHex: string,
}

-- 15 Segredos posicionados em pontos físicos exploráveis + snap automático de solo via Raycast!
local SECRET_LIST: { SecretDef } = {
	-- BIOMA 1: PORTO DE SOLIS & ARQUIPÉLAGO (3 Segredos)
	{
		Id = "S01",
		Name = "Lente do Faroleiro Antigo",
		ZoneId = "Shallows",
		Position = Vector3.new(-108, 39.0, 128),
		PropKind = "Telescope",
		Hint = "Suba os degraus da montanha Oeste até o mirante do Farol de Solis.",
		Lore = "Guiou os primeiros navegadores antes do Grande Eclipse.",
		RewardCoins = 120,
		RewardXP = 75,
		ColorHex = "#FACC15",
	},
	{
		Id = "S02",
		Name = "Códice da Cachoeira",
		ZoneId = "Shallows",
		Position = Vector3.new(104, 7.0, 118),
		PropKind = "Book",
		Hint = "Atravesse a cortina d'água na Gruta Costeira a Leste da praia.",
		Lore = "Relata uma catedral estrelada oculta além do Templo Abissal.",
		RewardCoins = 140,
		RewardXP = 90,
		ColorHex = "#38BDF8",
	},
	{
		Id = "S03",
		Name = "Moeda do Primeiro Capitão",
		ZoneId = "Shallows",
		Position = Vector3.new(196, 4.8, 18),
		PropKind = "Coin",
		Hint = "Siga até a ponta final do píer da Marina das Galerias a Leste.",
		Lore = "Cunhada com o brasão perdido de Solis.",
		RewardCoins = 110,
		RewardXP = 70,
		ColorHex = "#F59E0B",
	},

	-- BIOMA 2: CAVERNA DE CRISTAIS & RUÍNAS DE ATLANTE (4 Segredos)
	{
		Id = "S04",
		Name = "Pérola de Atlante",
		ZoneId = "CoralReef",
		Position = Vector3.new(98, 9.2, -425),
		PropKind = "PearlClam",
		Hint = "No altar central da Rotunda de Mármore na ilha Leste da Caverna.",
		Lore = "Pulsa no ritmo das marés antigas.",
		RewardCoins = 650,
		RewardXP = 160,
		ColorHex = "#2DD4BF",
	},
	{
		Id = "S05",
		Name = "Cristal da Crista Coralina",
		ZoneId = "CoralReef",
		Position = Vector3.new(-92, 11.5, -350),
		PropKind = "Crystal",
		Hint = "Suba a rampa rochosa sob o Grande Arco de Cristal Oeste.",
		Lore = "Um cristal marinho que nunca perde o brilho.",
		RewardCoins = 720,
		RewardXP = 175,
		ColorHex = "#F472B6",
	},
	{
		Id = "S06",
		Name = "Concha Sussurrante",
		ZoneId = "CoralReef",
		Position = Vector3.new(-144, 6.0, -530),
		PropKind = "Seashell",
		Hint = "Escondida entre as pedras na enseada sudoeste da Caverna de Cristais.",
		Lore = "Quem a ouve escuta ecos das profundezas.",
		RewardCoins = 680,
		RewardXP = 165,
		ColorHex = "#22D3EE",
	},
	{
		Id = "S07",
		Name = "Diário do Mergulhador",
		ZoneId = "CoralReef",
		Position = Vector3.new(98, 6.2, -580), -- Firme SOBRE a ilha sudeste (X=120, raio=52 -> X=68..172!)
		PropKind = "Book",
		Hint = "Sobre caixotes náufragos na ilha sudeste antes da Comporta Vulcânica.",
		Lore = "Último registro da expedição que desceu à Caldeira.",
		RewardCoins = 820,
		RewardXP = 190,
		ColorHex = "#60A5FA",
	},

	-- BIOMA 3: CALDEIRA TERMAL DE OBSIDIANA (4 Segredos)
	{
		Id = "S08",
		Name = "Brasa Primordial",
		ZoneId = "VolcanicCaldera",
		Position = Vector3.new(-118, 9.5, -870),
		PropKind = "Brazier",
		Hint = "No interior das Ruínas da Forja Titânica, atrás da grande bigorna.",
		Lore = "Chama que arde mesmo submersa há milênios.",
		RewardCoins = 3200,
		RewardXP = 320,
		ColorHex = "#F97316",
	},
	{
		Id = "S09",
		Name = "Runa de Magma",
		ZoneId = "VolcanicCaldera",
		Position = Vector3.new(138, 6.2, -830),
		PropKind = "RuneStone",
		Hint = "Na plataforma de basalto ao lado da cascata termal Leste.",
		Lore = "Gravada pelos mestres ferreiros de Ignis.",
		RewardCoins = 3600,
		RewardXP = 340,
		ColorHex = "#EF4444",
	},
	{
		Id = "S10",
		Name = "Selo Hexagonal",
		ZoneId = "VolcanicCaldera",
		Position = Vector3.new(-74, 12.5, -735),
		PropKind = "RuneStone",
		Hint = "Suba os pilares hexagonais de basalto ao Norte da caldeira.",
		Lore = "Fragmento magnético usado para estabilizar sondas pesadas.",
		RewardCoins = 3400,
		RewardXP = 320,
		ColorHex = "#FB923C",
	},
	{
		Id = "S11",
		Name = "Chave de Ferro Negro",
		ZoneId = "VolcanicCaldera",
		Position = Vector3.new(98, 6.5, -1012), -- Firme sobre a ilha sul-leste da caldeira!
		PropKind = "Key",
		Hint = "Na ilha de basalto ao Sul antes do Portão Gótico do Eclipse.",
		Lore = "Forjada para abrir criptas esquecidas.",
		RewardCoins = 4200,
		RewardXP = 380,
		ColorHex = "#F59E0B",
	},

	-- BIOMA 4: TRINCHEIRA ABISSAL (3 Segredos)
	{
		Id = "S12",
		Name = "Tomo do Eclipse",
		ZoneId = "AbyssalTrench",
		Position = Vector3.new(-46, 13.5, -1492),
		PropKind = "Book",
		Hint = "Atrás da pira violeta na ala Oeste elevada do Templo do Eclipse.",
		Lore = "Revela que 8 relíquias de conhecimento rompem o selo astral.",
		RewardCoins = 14000,
		RewardXP = 580,
		ColorHex = "#A855F7",
	},
	{
		Id = "S13",
		Name = "Flor Bioluminescente",
		ZoneId = "AbyssalTrench",
		Position = Vector3.new(146, 7.5, -1310),
		PropKind = "Lotus",
		Hint = "Entre as raízes da grande Árvore Bioluminescente na ilha Leste.",
		Lore = "Floresce apenas na escuridão eterna da fenda.",
		RewardCoins = 14000,
		RewardXP = 580,
		ColorHex = "#38BDF8",
	},
	{
		Id = "S14",
		Name = "Astrolábio do Vazio",
		ZoneId = "AbyssalTrench",
		Position = Vector3.new(46, 13.5, -1492),
		PropKind = "Astrolabe",
		Hint = "Na ala Leste elevada do Templo Gótico do Eclipse.",
		Lore = "Aponta diretamente para o Santuário sob a montanha.",
		RewardCoins = 18000,
		RewardXP = 640,
		ColorHex = "#C084FC",
	},

	-- BIOMA 5: SANTUÁRIO ASTRAL (1 Segredo Supremo)
	{
		Id = "S15",
		Name = "Coração do Arquiteto",
		ZoneId = "AstralSanctuary",
		Position = Vector3.new(0, 12.5, -1905),
		PropKind = "Heart",
		Hint = "No Trono Astral ao extremo Sul da catedral subterrânea secreta.",
		Lore = "A centelha primordial que deu origem às mutações cósmicas.",
		RewardCoins = 65000,
		RewardXP = 1500,
		ColorHex = "#EC4899",
	},
}

local AREA_EVENTS: { AreaEventTemplate } = {
	{
		Id = "GoldenShoal",
		ZoneId = "Shallows",
		Name = "Cardume Real Dourado",
		SpawnPositions = {
			Vector3.new(-38, 0.5, -82),
			Vector3.new(42, 0.5, -108),
			Vector3.new(0, 0.5, -135),
		},
		Radius = 36,
		DurationSeconds = 150,
		LuckMultiplier = 2.0,
		BoostedMutationId = "Golden",
		ColorHex = "#FACC15",
	},
	{
		Id = "BiolumRift",
		ZoneId = "CoralReef",
		Name = "Maré Cristalina",
		SpawnPositions = {
			Vector3.new(-35, 0.5, -395),
			Vector3.new(35, 0.5, -455),
			Vector3.new(0, 0.5, -510),
		},
		Radius = 38,
		DurationSeconds = 160,
		LuckMultiplier = 2.4,
		BoostedMutationId = "Crystal",
		ColorHex = "#2DD4BF",
	},
	{
		Id = "ThermalEruption",
		ZoneId = "VolcanicCaldera",
		Name = "Chuva de Magma Termal",
		SpawnPositions = {
			Vector3.new(-30, 0.5, -830),
			Vector3.new(36, 0.5, -900),
			Vector3.new(0, 0.5, -960),
		},
		Radius = 38,
		DurationSeconds = 160,
		LuckMultiplier = 2.6,
		BoostedMutationId = "Ruby",
		ColorHex = "#F97316",
	},
	{
		Id = "KrakenAnomaly",
		ZoneId = "AbyssalTrench",
		Name = "Redemoinho do Kraken",
		SpawnPositions = {
			Vector3.new(-42, 0.5, -1275),
			Vector3.new(40, 0.5, -1355),
			Vector3.new(0, 0.5, -1410),
		},
		Radius = 40,
		DurationSeconds = 170,
		LuckMultiplier = 3.0,
		BoostedMutationId = "Abyssal",
		ColorHex = "#A855F7",
	},
	{
		Id = "StellarConvergence",
		ZoneId = "AstralSanctuary",
		Name = "Chuva de Estrelas",
		SpawnPositions = {
			Vector3.new(-28, 0.5, -1720),
			Vector3.new(28, 0.5, -1785),
		},
		Radius = 40,
		DurationSeconds = 180,
		LuckMultiplier = 3.5,
		BoostedMutationId = "Cosmic",
		ColorHex = "#EC4899",
	},
}

local SECRETS_BY_ID: { [string]: SecretDef } = {}
for _, s in ipairs(SECRET_LIST) do
	table.freeze(s)
	SECRETS_BY_ID[s.Id] = s
end

for _, ev in ipairs(AREA_EVENTS) do
	table.freeze(ev)
end

local ExplorationConfig = table.freeze({
	Secrets = table.freeze(SECRET_LIST),
	SecretsById = table.freeze(SECRETS_BY_ID),
	TotalSecrets = #SECRET_LIST,
	LuckBonusPerSecret = 0.05, -- +5% sorte permanente por segredo (até +75%)
	SecretsRequiredForAstral = 8,
	AreaEvents = table.freeze(AREA_EVENTS),
	AreaEventIntervalSeconds = 75,
})

return ExplorationConfig
