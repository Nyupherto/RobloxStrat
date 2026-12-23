--!strict

export type BoatDef = {
	Id: string,
	Name: string,
	PriceCoins: number,
	MaxSpeed: number,
	TurnSpeed: number,
	CargoCapacity: number,
	DeckSize: Vector3,
	HullColorHex: string,
	DeckColorHex: string,
	AccentColorHex: string,
	Description: string,
}

local BoatsConfig = {}

BoatsConfig.List = {
	{
		Id = "WoodSkiff",
		Name = "Bote do Pescador",
		PriceCoins = 320,
		MaxSpeed = 24,
		TurnSpeed = 1.9,
		CargoCapacity = 4,
		DeckSize = Vector3.new(6.8, 1.0, 11.5),
		HullColorHex = "#784824",
		DeckColorHex = "#9C6638",
		AccentColorHex = "#F59E0B",
		Description = "1º barco: bote de madeira c/ remos e baú p/ 4 relíquias extras. Essencial p/ explorar!",
	},
	{
		Id = "CoralSpeedboat",
		Name = "Lancha Coralina",
		PriceCoins = 3800,
		MaxSpeed = 44,
		TurnSpeed = 2.3,
		CargoCapacity = 10,
		DeckSize = Vector3.new(8.2, 1.1, 14.5),
		HullColorHex = "#F1F5F9",
		DeckColorHex = "#CBD5E1",
		AccentColorHex = "#14B8A6",
		Description = "Lancha esportiva c/ para-brisa turquesa (44/s) e porão p/ 10 relíquias.",
	},
	{
		Id = "ObsidianShip",
		Name = "Navio de Obsidiana",
		PriceCoins = 32000,
		MaxSpeed = 62,
		TurnSpeed = 1.9,
		CargoCapacity = 20,
		DeckSize = Vector3.new(10.5, 1.3, 19.0),
		HullColorHex = "#1E293B",
		DeckColorHex = "#334155",
		AccentColorHex = "#F97316",
		Description = "Caravela blindada c/ mastro, vela e cabine (62/s) + porão p/ 20 relíquias.",
	},
	{
		Id = "AstralYacht",
		Name = "Iate Astral",
		PriceCoins = 190000,
		MaxSpeed = 84,
		TurnSpeed = 2.2,
		CargoCapacity = 40,
		DeckSize = Vector3.new(12.2, 1.5, 23.0),
		HullColorHex = "#0F172A",
		DeckColorHex = "#1E1B4B",
		AccentColorHex = "#E879F9",
		Description = "Iate de 2 deques c/ ponte de vidro (84/s) e porão gigante p/ 40 relíquias!",
	},
} :: { BoatDef }

BoatsConfig.ById = {} :: { [string]: BoatDef }
for _, boat in ipairs(BoatsConfig.List) do
	BoatsConfig.ById[boat.Id] = boat
end

return BoatsConfig
