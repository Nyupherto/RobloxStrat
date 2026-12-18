--!strict

export type SecretDef = {
	Id: string,
	Name: string,
	ZoneId: string,
	Position: Vector3,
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

-- 15 Segredos posicionados em pontos físicos exploráveis construídos pelo WorldBootstrapService
local SECRET_LIST: { SecretDef } = {
	-- BIOMA 1: PORTO DE SOLIS (3 Segredos)
	{
		Id = "S01",
		Name = "Lente do Faroleiro Antigo",
		ZoneId = "Shallows",
		Position = Vector3.new(-108, 39.5, 128),
		Hint = "Suba os degraus da montanha Oeste até o mirante do Farol de Solis.",
		Lore = "Guiou os primeiros navegadores antes do Grande Eclipse.",
		RewardCoins = 160,
		RewardXP = 80,
		ColorHex = "#FACC15",
	},
	{
		Id = "S02",
		Name = "Códice da Cachoeira",
		ZoneId = "Shallows",
		Position = Vector3.new(104, 6.5, 118),
		Hint = "Atravesse a cortina d'água na Gruta Costeira a Leste da praia.",
		Lore = "Relata uma catedral estrelada oculta além do Templo Abissal.",
		RewardCoins = 200,
		RewardXP = 100,
		ColorHex = "#38BDF8",
	},
	{
		Id = "S03",
		Name = "Moeda do Primeiro Capitão",
		ZoneId = "Shallows",
		Position = Vector3.new(196, 4.8, 18),
		Hint = "Siga até a ponta final do píer da Marina das Galerias a Leste.",
		Lore = "Cunhada com o brasão perdido de Solis.",
		RewardCoins = 150,
		RewardXP = 75,
		ColorHex = "#F59E0B",
	},

	-- BIOMA 2: LAGOON DE CORAL (4 Segredos)
	{
		Id = "S04",
		Name = "Pérola de Atlante",
		ZoneId = "CoralReef",
		Position = Vector3.new(98, 7.5, -425),
		Hint = "No altar central da Rotunda de Mármore na ilha Leste do Lagoon.",
		Lore = "Pulsa no ritmo das marés antigas.",
		RewardCoins = 380,
		RewardXP = 140,
		ColorHex = "#2DD4BF",
	},
	{
		Id = "S05",
		Name = "Cristal da Crista Coralina",
		ZoneId = "CoralReef",
		Position = Vector3.new(-92, 11.5, -350),
		Hint = "Suba a rampa rochosa sob o Grande Arco de Coral Oeste.",
		Lore = "Um coral cristalizado que nunca perde o brilho.",
		RewardCoins = 420,
		RewardXP = 150,
		ColorHex = "#F472B6",
	},
	{
		Id = "S06",
		Name = "Concha Sussurrante",
		ZoneId = "CoralReef",
		Position = Vector3.new(-132, 5.5, -525),
		Hint = "Escondida na alcova costeira sudoeste do Lagoon de Coral.",
		Lore = "Quem a ouve escuta ecos das profundezas.",
		RewardCoins = 360,
		RewardXP = 140,
		ColorHex = "#22D3EE",
	},
	{
		Id = "S07",
		Name = "Diário do Mergulhador",
		ZoneId = "CoralReef",
		Position = Vector3.new(64, 5.5, -595),
		Hint = "Junto às colunas caídas antes do desfiladeiro vulcânico.",
		Lore = "Último registro da expedição que desceu à Caldeira.",
		RewardCoins = 460,
		RewardXP = 170,
		ColorHex = "#60A5FA",
	},

	-- BIOMA 3: CALDEIRA DE OBSIDIANA (4 Segredos)
	{
		Id = "S08",
		Name = "Brasa Primordial",
		ZoneId = "VolcanicCaldera",
		Position = Vector3.new(-118, 9.5, -870),
		Hint = "No interior das Ruínas da Forja Titânica, atrás da grande bigorna.",
		Lore = "Chama que arde mesmo submersa há milênios.",
		RewardCoins = 950,
		RewardXP = 260,
		ColorHex = "#F97316",
	},
	{
		Id = "S09",
		Name = "Runa de Magma",
		ZoneId = "VolcanicCaldera",
		Position = Vector3.new(128, 8.5, -830),
		Hint = "Na plataforma de basalto ao lado da cascata de lava Leste.",
		Lore = "Gravada pelos mestres ferreiros de Ignis.",
		RewardCoins = 1100,
		RewardXP = 280,
		ColorHex = "#EF4444",
	},
	{
		Id = "S10",
		Name = "Selo Hexagonal",
		ZoneId = "VolcanicCaldera",
		Position = Vector3.new(-74, 12.5, -735),
		Hint = "Suba os pilares hexagonais de basalto ao Norte da caldeira.",
		Lore = "Fragmento magnético usado para estabilizar sondas pesadas.",
		RewardCoins = 980,
		RewardXP = 260,
		ColorHex = "#FB923C",
	},
	{
		Id = "S11",
		Name = "Chave de Ferro Negro",
		ZoneId = "VolcanicCaldera",
		Position = Vector3.new(44, 5.5, -1045),
		Hint = "Na margem escura ao lado da ponte que leva à Trincheira Abissal.",
		Lore = "Forjada para abrir criptas esquecidas.",
		RewardCoins = 1250,
		RewardXP = 320,
		ColorHex = "#F59E0B",
	},

	-- BIOMA 4: TRINCHEIRA ABISSAL (3 Segredos)
	{
		Id = "S12",
		Name = "Tomo do Eclipse",
		ZoneId = "AbyssalTrench",
		Position = Vector3.new(-52, 13.5, -1505),
		Hint = "Atrás da pira de fogo roxo na ala Oeste do Templo do Eclipse.",
		Lore = "Revela que 8 relíquias de conhecimento rompem o selo astral.",
		RewardCoins = 2500,
		RewardXP = 480,
		ColorHex = "#A855F7",
	},
	{
		Id = "S13",
		Name = "Flor Bioluminescente",
		ZoneId = "AbyssalTrench",
		Position = Vector3.new(134, 7.5, -1310),
		Hint = "Entre as raízes da grande Árvore Bioluminescente na encosta Leste.",
		Lore = "Floresce apenas na escuridão eterna da fenda.",
		RewardCoins = 2500,
		RewardXP = 480,
		ColorHex = "#38BDF8",
	},
	{
		Id = "S14",
		Name = "Astrolábio do Vazio",
		ZoneId = "AbyssalTrench",
		Position = Vector3.new(52, 13.5, -1505),
		Hint = "Na ala Leste elevada do Templo Gótico do Eclipse.",
		Lore = "Aponta diretamente para o Santuário sob a montanha.",
		RewardCoins = 3000,
		RewardXP = 550,
		ColorHex = "#C084FC",
	},

	-- BIOMA 5: SANTUÁRIO ASTRAL (1 Segredo Supremo)
	{
		Id = "S15",
		Name = "Coração do Arquiteto",
		ZoneId = "AstralSanctuary",
		Position = Vector3.new(0, 11.5, -1905),
		Hint = "No Trono Astral ao extremo Sul da catedral subterrânea secreta.",
		Lore = "A centelha primordial que deu origem às mutações cósmicas.",
		RewardCoins = 8500,
		RewardXP = 1200,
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
		Name = "Fenda Bioluminescente",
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
		Name = "Erupção Termal",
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
		Name = "Anomalia do Kraken",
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
		Name = "Convergência Estelar",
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
