--!strict

export type ZoneDef = {
	Id: string,
	Order: number,
	Name: string,
	Description: string,
	UnlockCost: number,
	RequiredLevel: number,
	RequiredSecrets: number, -- >0 significa exigência de segredos de exploração!
	ZMax: number, -- Limite Norte do bioma
	ZMin: number, -- Limite Sul do bioma
	XHalfWidth: number,
	GateZ: number?, -- Coordenada Z do Portão Físico que dá acesso a este bioma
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
		Name = "Porto de Solis & Arquipélago Dourado",
		Description = "Vila portuária tropical ao pôr do sol, Farol, Gruta da Cachoeira e ilhotas.",
		UnlockCost = 0,
		RequiredLevel = 1,
		RequiredSecrets = 0,
		ZMax = 260,
		ZMin = -210,
		XHalfWidth = 480,
		GateZ = nil,
		Center = Vector3.new(0, 0, -95),
		Radius = 135,
		TeleportPos = Vector3.new(0, 5.5, 10),
		WaterColorHex = "#1498C8",
		AccentColorHex = "#38BDF8",
		AtmosphereColorHex = "#FFD4AE",
		AtmosphereDecayHex = "#DA8058",
		ClockTime = 17.1,
	},
	{
		Id = "CoralReef",
		Order = 2,
		Name = "Caverna de Cristais & Ruínas de Atlante",
		Description = "Gruta marítima escura com claraboias, cristais suaves, eco e ruínas submersas.",
		UnlockCost = 1200,
		RequiredLevel = 3,
		RequiredSecrets = 0,
		ZMax = -210,
		ZMin = -645,
		XHalfWidth = 300,
		GateZ = -210,
		Center = Vector3.new(0, 0, -430),
		Radius = 165,
		TeleportPos = Vector3.new(0, 5.5, -242),
		WaterColorHex = "#0B7A8C",
		AccentColorHex = "#2DD4BF",
		AtmosphereColorHex = "#67E8F9",
		AtmosphereDecayHex = "#0A2F3D",
		ClockTime = 20.6,
	},
	{
		Id = "VolcanicCaldera",
		Order = 3,
		Name = "Caldeira Termal de Obsidiana",
		Description = "Fonte termal vulcânica com vapor na água, chuva de magma e a Forja Titânica.",
		UnlockCost = 12000,
		RequiredLevel = 7,
		RequiredSecrets = 0,
		ZMax = -645,
		ZMin = -1095,
		XHalfWidth = 300,
		GateZ = -645,
		Center = Vector3.new(0, 0, -870),
		Radius = 170,
		TeleportPos = Vector3.new(0, 5.5, -678),
		WaterColorHex = "#6E351A",
		AccentColorHex = "#F97316",
		AtmosphereColorHex = "#FDBA74",
		AtmosphereDecayHex = "#7C2D12",
		ClockTime = 18.4,
	},
	{
		Id = "AbyssalTrench",
		Order = 4,
		Name = "Trincheira Abissal & Templo do Eclipse",
		Description = "Penhascos noturnos, bosque bioluminescente e o Templo Gótico monumental.",
		UnlockCost = 85000,
		RequiredLevel = 12,
		RequiredSecrets = 3,
		ZMax = -1095,
		ZMin = -1560,
		XHalfWidth = 300,
		GateZ = -1095,
		Center = Vector3.new(0, 0, -1320),
		Radius = 175,
		TeleportPos = Vector3.new(0, 5.5, -1128),
		WaterColorHex = "#1E1B4B",
		AccentColorHex = "#A855F7",
		AtmosphereColorHex = "#A78BFA",
		AtmosphereDecayHex = "#0F0A28",
		ClockTime = 22.8,
	},
	{
		Id = "AstralSanctuary",
		Order = 5,
		Name = "Santuário Astral (Secreto)",
		Description = "Catedral subterrânea estrelada aberta apenas aos grandes exploradores (8 Segredos).",
		UnlockCost = 250000,
		RequiredLevel = 15,
		RequiredSecrets = 8,
		ZMax = -1560,
		ZMin = -1960,
		XHalfWidth = 240,
		GateZ = -1560,
		Center = Vector3.new(0, 0, -1755),
		Radius = 145,
		TeleportPos = Vector3.new(0, 5.5, -1592),
		WaterColorHex = "#4A0E4E",
		AccentColorHex = "#EC4899",
		AtmosphereColorHex = "#F472B6",
		AtmosphereDecayHex = "#1E0526",
		ClockTime = 0.5,
	},
}

local BY_ID: { [string]: ZoneDef } = {}
for _, zone in ipairs(ZONE_LIST) do
	table.freeze(zone)
	BY_ID[zone.Id] = zone
end

local function getZoneAtPosition(pos: Vector3): ZoneDef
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
