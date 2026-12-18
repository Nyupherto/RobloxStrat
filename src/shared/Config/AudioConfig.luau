--!strict

export type TrackDef = {
	SoundId: string,
	Volume: number,
	PlaybackSpeed: number?,
}

export type SfxDef = {
	SoundId: string,
	Volume: number,
	Pitch: number,
}

-- =============================================================================
-- CONFIGURAÇÃO CENTRAL DE ÁUDIO (100% IDs Públicos Oficiais Roblox / APM — Sem Copyright)
-- Você pode trocar qualquer ID aqui em 10 segundos pelo Toolbox -> Audio (Roblox/APM).
-- =============================================================================
local AudioConfig = {}

AudioConfig.CrossfadeSeconds = 2.5

-- Trilha musical contínua por Bioma (crossfade suave ao atravessar portões!)
AudioConfig.BiomeMusic = {
	Shallows = {
		SoundId = "rbxassetid://1848354536", -- Tema costeiro solar calmo (APM/Roblox)
		Volume = 0.24,
		PlaybackSpeed = 1.0,
	},
	CoralReef = {
		SoundId = "rbxassetid://1837879082", -- Tema tropical cristalino (APM/Roblox)
		Volume = 0.25,
		PlaybackSpeed = 1.0,
	},
	VolcanicCaldera = {
		SoundId = "rbxassetid://1836798374", -- Trilha épica dramática de forja (APM/Roblox)
		Volume = 0.26,
		PlaybackSpeed = 0.96,
	},
	AbyssalTrench = {
		SoundId = "rbxassetid://1841647093", -- Atmosfera abissal misteriosa (APM/Roblox)
		Volume = 0.26,
		PlaybackSpeed = 0.95,
	},
	AstralSanctuary = {
		SoundId = "rbxassetid://1843497734", -- Tema celestial etéreo (APM/Roblox)
		Volume = 0.28,
		PlaybackSpeed = 1.0,
	},
} :: { [string]: TrackDef }

-- Camada de ambiência ambiental por Bioma (crossfade em paralelo à música)
AudioConfig.BiomeAmbience = {
	Shallows = {
		SoundId = "rbxassetid://9112765319", -- Ondas suaves do oceano (Roblox oficial)
		Volume = 0.22,
		PlaybackSpeed = 1.0,
	},
	CoralReef = {
		SoundId = "rbxassetid://9112854440", -- Ressonância aquática suave (Roblox oficial)
		Volume = 0.20,
		PlaybackSpeed = 1.0,
	},
	VolcanicCaldera = {
		SoundId = "rbxassetid://9114221580", -- Rumble vulcânico distante (Roblox oficial)
		Volume = 0.24,
		PlaybackSpeed = 0.9,
	},
	AbyssalTrench = {
		SoundId = "rbxassetid://9112854440", -- Profundezas oceânicas (Roblox oficial)
		Volume = 0.22,
		PlaybackSpeed = 0.78,
	},
	AstralSanctuary = {
		SoundId = "rbxassetid://9114488953", -- Brisa etérea de catedral estelar (Roblox oficial)
		Volume = 0.20,
		PlaybackSpeed = 0.95,
	},
} :: { [string]: TrackDef }

-- Som contínuo do mar + rastro dinâmico do barco (escala com velocidade)
AudioConfig.OceanBase = {
	SoundId = "rbxassetid://9112765319",
	Volume = 0.14,
	PlaybackSpeed = 0.95,
} :: TrackDef

AudioConfig.BoatWake = {
	SoundId = "rbxassetid://9112765319",
	Volume = 0.30,
	PlaybackSpeed = 1.32,
} :: TrackDef

-- Biblioteca de Efeitos Sonoros (SFX) com variação aleatória de pitch (±6%)
AudioConfig.SFX = {
	CastWhoosh = { SoundId = "rbxassetid://9119713951", Volume = 0.42, Pitch = 1.15 },
	WaterSplash = { SoundId = "rbxassetid://9114224721", Volume = 0.68, Pitch = 1.0 },
	BiteAlert = { SoundId = "rbxassetid://9119720940", Volume = 0.56, Pitch = 1.28 },
	CatchCommon = { SoundId = "rbxassetid://9119707213", Volume = 0.48, Pitch = 1.05 },
	CatchRare = { SoundId = "rbxassetid://9120386436", Volume = 0.58, Pitch = 1.08 },
	CatchMythic = { SoundId = "rbxassetid://9120386860", Volume = 0.70, Pitch = 1.0 },
	Purchase = { SoundId = "rbxassetid://9119713951", Volume = 0.50, Pitch = 1.35 },
	CoinGain = { SoundId = "rbxassetid://9119720940", Volume = 0.46, Pitch = 1.12 },
	CargoTransfer = { SoundId = "rbxassetid://9114127078", Volume = 0.48, Pitch = 1.0 },
	Error = { SoundId = "rbxassetid://9119707213", Volume = 0.35, Pitch = 0.65 },
} :: { [string]: SfxDef }

return AudioConfig
