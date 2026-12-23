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
-- CONFIGURAÇÃO CENTRAL DE ÁUDIO (v1.0 — 100% IDs Verificados Creator Store / ProSoundEffects)
-- Sem buzinas, sem tiros estourados, sem copyright.
-- =============================================================================
local AudioConfig = {}

-- Música única relaxante para todo o mundo (APM / Roblox oficial)
AudioConfig.GlobalMusic = {
	SoundId = "rbxassetid://1848354536",
	Volume = 0.22,
	PlaybackSpeed = 1.0,
} :: TrackDef

-- Camada contínua suave das ondas do mar + rastro dinâmico do barco (ProSoundEffects)
AudioConfig.OceanBase = {
	SoundId = "rbxassetid://9119677305", -- ProSoundEffects Surf Ocean Wave Loop (40s)
	Volume = 0.10,
	PlaybackSpeed = 0.90,
} :: TrackDef

AudioConfig.BoatWake = {
	SoundId = "rbxassetid://9112854613", -- ProSoundEffects Water Splash/Flow Loop (36s)
	Volume = 0.16,
	PlaybackSpeed = 1.15,
} :: TrackDef

-- Biblioteca de SFX verificados no Creator Store (ProSoundEffects + criadores verificados)
AudioConfig.SFX = {
	CastWhoosh = { SoundId = "rbxassetid://9120972321", Volume = 0.26, Pitch = 1.15 }, -- ProSoundEffects Wood Whoosh
	WaterSplash = { SoundId = "rbxassetid://9125702803", Volume = 0.28, Pitch = 1.05 }, -- ProSoundEffects Shallow Water Splash
	BiteAlert = { SoundId = "rbxassetid://132410977371284", Volume = 0.30, Pitch = 1.18 }, -- Sparkle Chime
	CatchCommon = { SoundId = "rbxassetid://96659579913194", Volume = 0.30, Pitch = 1.05 }, -- PathComplete Chime
	CatchRare = { SoundId = "rbxassetid://85188102085028", Volume = 0.34, Pitch = 1.05 }, -- LevelUp Sparkle Chime
	CatchMythic = { SoundId = "rbxassetid://120005759558278", Volume = 0.38, Pitch = 1.0 }, -- Milestone Fanfare
	Purchase = { SoundId = "rbxassetid://1169806635", Volume = 0.30, Pitch = 1.12 }, -- Coin Collect SFX
	CoinGain = { SoundId = "rbxassetid://1169806635", Volume = 0.26, Pitch = 1.0 }, -- Coin Collect SFX
	CargoTransfer = { SoundId = "rbxassetid://9120873789", Volume = 0.32, Pitch = 1.05 }, -- ProSoundEffects Wooden Chest
	UIClick = { SoundId = "rbxassetid://17779566040", Volume = 0.20, Pitch = 1.10 }, -- Minimal Pop Click UI
	SkillUnlock = { SoundId = "rbxassetid://98646737427339", Volume = 0.32, Pitch = 1.05 }, -- Objective Complete Chime
	ComboUp = { SoundId = "rbxassetid://135385970610304", Volume = 0.26, Pitch = 1.12 }, -- Twinkle Sparkle
	Error = { SoundId = "rbxassetid://17779566040", Volume = 0.22, Pitch = 0.52 }, -- Soft low pop (não irrita!)
} :: { [string]: SfxDef }

return AudioConfig
