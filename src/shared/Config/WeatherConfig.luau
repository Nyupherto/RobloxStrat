--!strict

export type WeatherDef = {
	Id: string,
	Name: string,
	DurationSeconds: number,
	LuckMultiplier: number,
	MutationChanceBonus: number,
	WeightMultiplier: number,
	AmbientHex: string,
	FogColorHex: string,
	ClockTime: number,
	Brightness: number,
	IsNaturalCycle: boolean,
}

local WEATHER_LIST: { WeatherDef } = {
	{
		Id = "Clear",
		Name = "Pôr do Sol Tropical",
		DurationSeconds = 900,
		LuckMultiplier = 1.0,
		MutationChanceBonus = 0,
		WeightMultiplier = 1.0,
		AmbientHex = "#E8B996",
		FogColorHex = "#FFD4AE",
		ClockTime = 17.1,
		Brightness = 2.55,
		IsNaturalCycle = true,
	},
	{
		Id = "GoldenTide",
		Name = "Maré Dourada",
		DurationSeconds = 480,
		LuckMultiplier = 1.35,
		MutationChanceBonus = 0.12,
		WeightMultiplier = 1.15,
		AmbientHex = "#FDE68A",
		FogColorHex = "#FCD34D",
		ClockTime = 17.6,
		Brightness = 2.8,
		IsNaturalCycle = true,
	},
	{
		Id = "VoltaicStorm",
		Name = "Tempestade Voltaica",
		DurationSeconds = 480,
		LuckMultiplier = 1.65,
		MutationChanceBonus = 0.20,
		WeightMultiplier = 1.25,
		AmbientHex = "#6D28D9",
		FogColorHex = "#3B0764",
		ClockTime = 20.5,
		Brightness = 1.4,
		IsNaturalCycle = true,
	},
	{
		Id = "LunarEclipse",
		Name = "Eclipse Lunar",
		DurationSeconds = 600,
		LuckMultiplier = 2.1,
		MutationChanceBonus = 0.30,
		WeightMultiplier = 1.35,
		AmbientHex = "#312E81",
		FogColorHex = "#1E1B4B",
		ClockTime = 23.0,
		Brightness = 1.1,
		IsNaturalCycle = true,
	},
	{
		Id = "CosmicStorm",
		Name = "Tempestade Cósmica",
		DurationSeconds = 720,
		LuckMultiplier = 3.0,
		MutationChanceBonus = 0.45,
		WeightMultiplier = 1.65,
		AmbientHex = "#BE185D",
		FogColorHex = "#500724",
		ClockTime = 0.5,
		Brightness = 1.6,
		IsNaturalCycle = false,
	},
}

local BY_ID: { [string]: WeatherDef } = {}
local NATURAL_CYCLE: { WeatherDef } = {}

for _, w in ipairs(WEATHER_LIST) do
	table.freeze(w)
	BY_ID[w.Id] = w
	if w.IsNaturalCycle then
		table.insert(NATURAL_CYCLE, w)
	end
end

local WeatherConfig = table.freeze({
	List = table.freeze(WEATHER_LIST),
	ById = table.freeze(BY_ID),
	NaturalCycle = table.freeze(NATURAL_CYCLE),
	NaturalIntervalSeconds = 2700, -- 45 min ciclo determinístico
})

return WeatherConfig
