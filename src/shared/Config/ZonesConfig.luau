--!strict

export type ZoneDef = {
	Id: string,
	Order: number,
	Name: string,
	Description: string,
	UnlockCost: number,
	RequiredSecrets: number, -- >0 significa desbloqueio exclusivo por exploração!
	ZMax: number, -- Limite Norte do bioma
	ZMin: number, -- Limite Sul do bioma
	XHalfWidth: number,
	GateZ: number?, -- Coordenada Z do Portão Místico que dá acesso a este bioma
	Center: Vector3, -- Centro da bacia de água do bioma
	Radius: number, -- Raio da bacia de água
	TeleportPos: Vector3, -- Ponto seguro no píer/margem do bioma
	WaterColorHex: string,
	AccentColorHex: string,
	AtmosphereColorHex: string,
	AtmosphereDecayHex: string,
	ClockTime: number,
}

local ZONE_LIST: { ZoneDef } = {
	{
		Id = "Shallows",
		Order = 1,
		Name = "Porto de Solis & Baía Dourada",
		Description = "Vila portuária vibrante, Farol costeiro, Gruta da Cachoeira e águas calmas.",
		UnlockCost = 0,
		RequiredSecrets = 0,
		ZMax = 240,
		ZMin = -210,
		XHalfWidth = 220,
		GateZ = nil,
		Center = Vector3.new(0, 0, -95),
		Radius = 115,
		TeleportPos = Vector3.new(0, 5.5, 10),
		WaterColorHex = "#0EA5E9",
		AccentColorHex = "#38BDF8",
		AtmosphereColorHex = "#BAE6FD",
		AtmosphereDecayHex = "#60A5FA",
		ClockTime = 14.6,
	},
	{
		Id = "CoralReef",
		Order = 2,
		Name = "Lagoon de Coral & Ruínas de Atlante",
		Description = "Atol turquesa cercado por arcos gigantes de coral e colunas de mármore.",
		UnlockCost = 450,
		RequiredSecrets = 0,
		ZMax = -210,
		ZMin = -645,
		XHalfWidth = 230,
		GateZ = -210,
		Center = Vector3.new(0, 0, -430),
		Radius = 165,
		TeleportPos = Vector3.new(0, 5.5, -242),
		WaterColorHex = "#06B6D4",
		AccentColorHex = "#2DD4BF",
		AtmosphereColorHex = "#99F6E4",
		AtmosphereDecayHex = "#0D9488",
		ClockTime = 15.4,
	},
	{
		Id = "VolcanicCaldera",
		Order = 3,
		Name = "Caldeira de Obsidiana",
		Description = "Desfiladeiro vulcânico com rios de magma, águas termais e a Forja Titânica.",
		UnlockCost = 2200,
		RequiredSecrets = 0,
		ZMax = -645,
		ZMin = -1095,
		XHalfWidth = 235,
		GateZ = -645,
		Center = Vector3.new(0, 0, -870),
		Radius = 170,
		TeleportPos = Vector3.new(0, 5.5, -678),
		WaterColorHex = "#EA580C",
		AccentColorHex = "#F97316",
		AtmosphereColorHex = "#FED7AA",
		AtmosphereDecayHex = "#9A3412",
		ClockTime = 17.8,
	},
	{
		Id = "AbyssalTrench",
		Order = 4,
		Name = "Trincheira Abissal & Templo do Eclipse",
		Description = "Penhascos noturnos, bosque bioluminescente e o monumental Templo Gótico.",
		UnlockCost = 9500,
		RequiredSecrets = 0,
		ZMax = -1095,
		ZMin = -1560,
		XHalfWidth = 245,
		GateZ = -1095,
		Center = Vector3.new(0, 0, -1320),
		Radius = 175,
		TeleportPos = Vector3.new(0, 5.5, -1128),
		WaterColorHex = "#312E81",
		AccentColorHex = "#A855F7",
		AtmosphereColorHex = "#C4B5FD",
		AtmosphereDecayHex = "#1E1B4B",
		ClockTime = 21.2,
	},
	{
		Id = "AstralSanctuary",
		Order = 5,
		Name = "Santuário Astral (Secreto)",
		Description = "Catedral subterrânea estrelada aberta apenas aos grandes exploradores (8 Segredos).",
		UnlockCost = 0,
		RequiredSecrets = 8,
		ZMax = -1560,
		ZMin = -1960,
		XHalfWidth = 210,
		GateZ = -1560,
		Center = Vector3.new(0, 0, -1755),
		Radius = 145,
		TeleportPos = Vector3.new(0, 5.5, -1592),
		WaterColorHex = "#BE185D",
		AccentColorHex = "#EC4899",
		AtmosphereColorHex = "#FBCFE8",
		AtmosphereDecayHex = "#4C0519",
		ClockTime = 0.5,
	},
}

local BY_ID: { [string]: ZoneDef } = {}
for _, zone in ipairs(ZONE_LIST) do
	table.freeze(zone)
	BY_ID[zone.Id] = zone
end

local function getZoneAtPosition(pos: Vector3): ZoneDef
	-- Marina Leste pertence sempre ao Porto de Solis
	if pos.Z >= -210 then
		return BY_ID.Shallows
	end
	for _, zone in ipairs(ZONE_LIST) do
		if pos.Z <= zone.ZMax and pos.Z > zone.ZMin then
			return zone
		end
	end
	return BY_ID.AstralSanctuary
end

local ZonesConfig = table.freeze({
	List = table.freeze(ZONE_LIST),
	ById = table.freeze(BY_ID),
	GetZoneAtPosition = getZoneAtPosition,
})

return ZonesConfig
