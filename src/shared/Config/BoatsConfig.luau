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
		PriceCoins = 150,
		MaxSpeed = 24,
		TurnSpeed = 1.9,
		CargoCapacity = 4,
		DeckSize = Vector3.new(6.8, 1.0, 11.5),
		HullColorHex = "#784824",
		DeckColorHex = "#9C6638",
		AccentColorHex = "#F59E0B",
		Description = "1º barco: lento (24/s) e com baú p/ 4 relíquias extras. Essencial p/ explorar novos mares!",
	},
	{
		Id = "CoralSpeedboat",
		Name = "Lancha Coralina",
		PriceCoins = 1200,
		MaxSpeed = 44,
		TurnSpeed = 2.3,
		CargoCapacity = 10,
		DeckSize = Vector3.new(8.2, 1.1, 14.5),
		HullColorHex = "#F1F5F9",
		DeckColorHex = "#CBD5E1",
		AccentColorHex = "#14B8A6",
		Description = "Casco esportivo ágil (44/s) com baú de carga para 10 relíquias.",
	},
	{
		Id = "ObsidianShip",
		Name = "Navio de Obsidiana",
		PriceCoins = 6500,
		MaxSpeed = 62,
		TurnSpeed = 1.9,
		CargoCapacity = 20,
		DeckSize = Vector3.new(10.5, 1.3, 19.0),
		HullColorHex = "#1E293B",
		DeckColorHex = "#334155",
		AccentColorHex = "#F97316",
		Description = "Casco blindado (62/s) com baú amplo para 20 relíquias — perfeito p/ expedições longas.",
	},
	{
		Id = "AstralYacht",
		Name = "Iate Astral",
		PriceCoins = 28000,
		MaxSpeed = 84,
		TurnSpeed = 2.2,
		CargoCapacity = 40,
		DeckSize = Vector3.new(12.2, 1.5, 23.0),
		HullColorHex = "#0F172A",
		DeckColorHex = "#1E1B4B",
		AccentColorHex = "#E879F9",
		Description = "Iate de luxo (84/s) com porão gigante para 40 relíquias!",
	},
} :: { BoatDef }

BoatsConfig.ById = {} :: { [string]: BoatDef }
for _, boat in ipairs(BoatsConfig.List) do
	BoatsConfig.ById[boat.Id] = boat
end

return BoatsConfig
