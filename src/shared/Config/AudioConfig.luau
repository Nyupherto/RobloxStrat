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
-- CONFIGURAÇÃO CENTRAL DE ÁUDIO (v0.9.1 — Música Única Equilibrada + SFX Suaves)
-- Todos os IDs são públicos oficiais do Roblox / APM (sem copyright).
-- =============================================================================
local AudioConfig = {}

-- Música única relaxante para todo o mundo (sem trocas discrepantes entre áreas!)
AudioConfig.GlobalMusic = {
	SoundId = "rbxassetid://1848354536", -- Tema costeiro solar calmo (APM/Roblox)
	Volume = 0.22,
	PlaybackSpeed = 1.0,
} :: TrackDef

-- Som contínuo suave das ondas do mar + rastro dinâmico do barco
AudioConfig.OceanBase = {
	SoundId = "rbxassetid://9112765319",
	Volume = 0.14,
	PlaybackSpeed = 0.95,
} :: TrackDef

AudioConfig.BoatWake = {
	SoundId = "rbxassetid://9112765319",
	Volume = 0.22,
	PlaybackSpeed = 1.25,
} :: TrackDef

-- Biblioteca de Efeitos Sonoros (SFX) normalizados e suaves (zero estouros!)
AudioConfig.SFX = {
	CastWhoosh = { SoundId = "rbxassetid://9119713951", Volume = 0.24, Pitch = 1.15 },
	WaterSplash = { SoundId = "rbxassetid://142431247", Volume = 0.28, Pitch = 1.05 }, -- Splash aquático suave!
	BiteAlert = { SoundId = "rbxassetid://9119720940", Volume = 0.28, Pitch = 1.25 },
	CatchCommon = { SoundId = "rbxassetid://9119707213", Volume = 0.26, Pitch = 1.05 },
	CatchRare = { SoundId = "rbxassetid://9120386436", Volume = 0.32, Pitch = 1.08 },
	CatchMythic = { SoundId = "rbxassetid://9120386860", Volume = 0.36, Pitch = 1.0 },
	Purchase = { SoundId = "rbxassetid://9119713951", Volume = 0.28, Pitch = 1.32 },
	CoinGain = { SoundId = "rbxassetid://9119720940", Volume = 0.24, Pitch = 1.12 },
	CargoTransfer = { SoundId = "rbxassetid://9114127078", Volume = 0.26, Pitch = 1.0 },
	Error = { SoundId = "rbxassetid://9119707213", Volume = 0.20, Pitch = 0.68 },
} :: { [string]: SfxDef }

return AudioConfig
