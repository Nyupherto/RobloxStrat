--!strict

export type MutationDef = {
	Id: string,
	Name: string,
	ValueMultiplier: number,
	Weight: number,
	ColorHex: string,
	Material: Enum.Material,
	LightRange: number,
	ParticleRate: number,
	WeatherBoostId: string?,
	WeatherBoostMult: number?,
}

local MUTATION_LIST: { MutationDef } = {
	{
		Id = "Golden",
		Name = "Dourada",
		ValueMultiplier = 1.8,
		Weight = 40,
		ColorHex = "#FACC15",
		Material = Enum.Material.Metal,
		LightRange = 8,
		ParticleRate = 6,
		WeatherBoostId = "GoldenTide",
		WeatherBoostMult = 3.0,
	},
	{
		Id = "Crystal",
		Name = "Cristalizada",
		ValueMultiplier = 2.2,
		Weight = 28,
		ColorHex = "#38BDF8",
		Material = Enum.Material.Glass,
		LightRange = 10,
		ParticleRate = 8,
		WeatherBoostId = nil,
		WeatherBoostMult = nil,
	},
	{
		Id = "Voltaic",
		Name = "Voltaica",
		ValueMultiplier = 2.8,
		Weight = 18,
		ColorHex = "#A855F7",
		Material = Enum.Material.Neon,
		LightRange = 12,
		ParticleRate = 12,
		WeatherBoostId = "VoltaicStorm",
		WeatherBoostMult = 4.0,
	},
	{
		Id = "Ruby",
		Name = "Rubi",
		ValueMultiplier = 3.2,
		Weight = 14,
		ColorHex = "#EF4444",
		Material = Enum.Material.Glass,
		LightRange = 12,
		ParticleRate = 10,
		WeatherBoostId = nil,
		WeatherBoostMult = nil,
	},
	{
		Id = "Abyssal",
		Name = "Abissal",
		ValueMultiplier = 4.5,
		Weight = 7,
		ColorHex = "#4338CA",
		Material = Enum.Material.ForceField,
		LightRange = 15,
		ParticleRate = 16,
		WeatherBoostId = "LunarEclipse",
		WeatherBoostMult = 5.0,
	},
	{
		Id = "Cosmic",
		Name = "Cósmica",
		ValueMultiplier = 6.5,
		Weight = 2,
		ColorHex = "#EC4899",
		Material = Enum.Material.Neon,
		LightRange = 18,
		ParticleRate = 24,
		WeatherBoostId = "CosmicStorm",
		WeatherBoostMult = 10.0,
	},
}

local BY_ID: { [string]: MutationDef } = {}
for _, mut in ipairs(MUTATION_LIST) do
	table.freeze(mut)
	BY_ID[mut.Id] = mut
end

local MutationsConfig = table.freeze({
	BaseMutationChance = 0.24,
	List = table.freeze(MUTATION_LIST),
	ById = table.freeze(BY_ID),
})

return MutationsConfig
