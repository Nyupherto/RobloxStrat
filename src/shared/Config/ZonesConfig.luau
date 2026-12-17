--!strict

export type ZoneDef = {
	Id: string,
	Name: string,
	Description: string,
	UnlockCost: number,
	Center: Vector3,
	Radius: number,
	WaterColorHex: string,
	AccentColorHex: string,
}

local ZONE_LIST: { ZoneDef } = {
	{
		Id = "Shallows",
		Name = "Águas Rasas",
		Description = "Baía calma ao redor do Cais Central.",
		UnlockCost = 0,
		Center = Vector3.new(0, 0, -95),
		Radius = 70,
		WaterColorHex = "#0EA5E9",
		AccentColorHex = "#38BDF8",
	},
	{
		Id = "CoralReef",
		Name = "Recife Coralino",
		Description = "Corais luminosos ricos em relíquias raras.",
		UnlockCost = 450,
		Center = Vector3.new(135, 0, -145),
		Radius = 75,
		WaterColorHex = "#06B6D4",
		AccentColorHex = "#2DD4BF",
	},
	{
		Id = "AbyssalTrench",
		Name = "Fenda Abissal",
		Description = "Profundezas místicas onde repousa o Núcleo Celestial.",
		UnlockCost = 3200,
		Center = Vector3.new(-135, 0, -165),
		Radius = 80,
		WaterColorHex = "#312E81",
		AccentColorHex = "#A855F7",
	},
}

local BY_ID: { [string]: ZoneDef } = {}
for _, zone in ipairs(ZONE_LIST) do
	table.freeze(zone)
	BY_ID[zone.Id] = zone
end

local ZonesConfig = table.freeze({
	List = table.freeze(ZONE_LIST),
	ById = table.freeze(BY_ID),
})

return ZonesConfig
