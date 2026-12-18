--!strict

export type BoatDef = {
	Id: string,
	Name: string,
	PriceCoins: number,
	MaxSpeed: number,
	TurnSpeed: number,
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
		PriceCoins = 0,
		MaxSpeed = 36,
		TurnSpeed = 2.0,
		DeckSize = Vector3.new(6.8, 1.0, 11.5),
		HullColorHex = "#784824",
		DeckColorHex = "#9C6638",
		AccentColorHex = "#F59E0B",
		Description = "Barco inicial de madeira com lanterna na proa — ideal p/ Eventos no mar!",
	},
	{
		Id = "CoralSpeedboat",
		Name = "Lancha Coralina",
		PriceCoins = 1200,
		MaxSpeed = 54,
		TurnSpeed = 2.4,
		DeckSize = Vector3.new(8.2, 1.1, 14.5),
		HullColorHex = "#F1F5F9",
		DeckColorHex = "#CBD5E1",
		AccentColorHex = "#14B8A6",
		Description = "Casco esportivo ágil com rastro de espuma luminosa turquesa.",
	},
	{
		Id = "ObsidianShip",
		Name = "Navio de Obsidiana",
		PriceCoins = 6500,
		MaxSpeed = 70,
		TurnSpeed = 1.9,
		DeckSize = Vector3.new(10.5, 1.3, 19.0),
		HullColorHex = "#1E293B",
		DeckColorHex = "#334155",
		AccentColorHex = "#F97316",
		Description = "Casco blindado escuro com braseiros laranjas — deque amplo p/ 4 jogadores.",
	},
	{
		Id = "AstralYacht",
		Name = "Iate Astral",
		PriceCoins = 28000,
		MaxSpeed = 92,
		TurnSpeed = 2.2,
		DeckSize = Vector3.new(12.2, 1.5, 23.0),
		HullColorHex = "#0F172A",
		DeckColorHex = "#1E1B4B",
		AccentColorHex = "#E879F9",
		Description = "Iate de luxo em mármore negro, ouro e neon magenta — status máximo!",
	},
} :: { BoatDef }

BoatsConfig.ById = {} :: { [string]: BoatDef }
for _, boat in ipairs(BoatsConfig.List) do
	BoatsConfig.ById[boat.Id] = boat
end

return BoatsConfig
