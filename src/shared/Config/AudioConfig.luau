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

export type BiomeAudioDef = {
	AmbienceLoop: TrackDef,
	ReverbEnabled: boolean,
	ReverbDecay: number,
	ReverbWetLevel: number,
	LowPassGain: number, -- 0 = normal, negativo = abafado/subaquático
	DistantOneShotId: string?,
	DistantOneShotVolume: number?,
	DistantOneShotPitch: number?,
	DistantMinInterval: number?,
	DistantMaxInterval: number?,
}

-- =============================================================================
-- CONFIGURAÇÃO CENTRAL DE ÁUDIO (v1.1 — 100% IDs Verificados ProSoundEffects / Creator Store)
-- Sem buzinas, sem tiros estourados, sem copyright.
-- =============================================================================
local AudioConfig = {}

-- Música única relaxante para todo o mundo (APM / Roblox oficial)
AudioConfig.GlobalMusic = {
	SoundId = "rbxassetid://1848354536",
	Volume = 0.21,
	PlaybackSpeed = 1.0,
} :: TrackDef

-- Camada base suave das ondas do mar + rastro dinâmico do barco + roldana do minigame + mergulho
AudioConfig.OceanBase = {
	SoundId = "rbxassetid://9119677305", -- ProSoundEffects Surf Ocean Wave Loop (40s)
	Volume = 0.09,
	PlaybackSpeed = 0.90,
} :: TrackDef

AudioConfig.BoatWake = {
	SoundId = "rbxassetid://9112854613", -- ProSoundEffects Water Splash/Flow Loop (36s)
	Volume = 0.16,
	PlaybackSpeed = 1.15,
} :: TrackDef

AudioConfig.ReelLoop = {
	SoundId = "rbxassetid://9112908235", -- ProSoundEffects Mechanical Gear/Ratchet Loop (36s)
	Volume = 0.17,
	PlaybackSpeed = 1.05,
} :: TrackDef

AudioConfig.UnderwaterLoop = {
	SoundId = "rbxassetid://9120348233", -- ProSoundEffects Underwater Movement Bubbles (4.4s)
	Volume = 0.22,
	PlaybackSpeed = 0.95,
} :: TrackDef

-- Paisagem Sonora Ambiente + Acústica Real (Reverb/EQ) + Sons ao Longe por Bioma!
AudioConfig.BiomeAmbience = {
	Shallows = {
		AmbienceLoop = {
			SoundId = "rbxassetid://9112828911", -- ProSoundEffects Marina/Bay Ambience (36s)
			Volume = 0.11,
			PlaybackSpeed = 1.0,
		},
		ReverbEnabled = false,
		ReverbDecay = 0.4,
		ReverbWetLevel = -40,
		LowPassGain = 0,
		DistantOneShotId = nil,
	},
	CoralReef = {
		-- Bioma 2: Caverna de Cristais (mais escura, com ECO real e brilhos cristalinos ao longe!)
		AmbienceLoop = {
			SoundId = "rbxassetid://9112775175", -- ProSoundEffects Eerie Hollow Cave Presence (56s)
			Volume = 0.14,
			PlaybackSpeed = 0.96,
		},
		ReverbEnabled = true,
		ReverbDecay = 2.6,
		ReverbWetLevel = -6,
		LowPassGain = -2,
		DistantOneShotId = "rbxassetid://9126183577", -- ProSoundEffects Reverberant Cave Water Drip
		DistantOneShotVolume = 0.14,
		DistantOneShotPitch = 1.05,
		DistantMinInterval = 6,
		DistantMaxInterval = 13,
	},
	VolcanicCaldera = {
		-- Bioma 3: Caldeira Termal (borbulhar de magma + vapor + eco curto de cânion)
		AmbienceLoop = {
			SoundId = "rbxassetid://9112823197", -- ProSoundEffects Lava Rumble/Bubble Loop (51s)
			Volume = 0.14,
			PlaybackSpeed = 0.95,
		},
		ReverbEnabled = true,
		ReverbDecay = 1.15,
		ReverbWetLevel = -12,
		LowPassGain = -1,
		DistantOneShotId = "rbxassetid://9125393230", -- ProSoundEffects Distant Muffled Rock Rumble
		DistantOneShotVolume = 0.09,
		DistantOneShotPitch = 0.85,
		DistantMinInterval = 12,
		DistantMaxInterval = 22,
	},
	AbyssalTrench = {
		-- Bioma 4: Trincheira Abissal (drone profundo + filtro subaquático + eco longo)
		AmbienceLoop = {
			SoundId = "rbxassetid://9112795463", -- ProSoundEffects Hollow Deep Rumble (106s)
			Volume = 0.14,
			PlaybackSpeed = 0.92,
		},
		ReverbEnabled = true,
		ReverbDecay = 3.2,
		ReverbWetLevel = -5,
		LowPassGain = -6,
		DistantOneShotId = "rbxassetid://9126183577",
		DistantOneShotVolume = 0.10,
		DistantOneShotPitch = 0.65,
		DistantMinInterval = 10,
		DistantMaxInterval = 18,
	},
	AstralSanctuary = {
		-- Bioma 5: Santuário Astral (harmonia etérea de catedral estrelada + sinos ao longe)
		AmbienceLoop = {
			SoundId = "rbxassetid://9112777364", -- ProSoundEffects Ethereal Energy Presence (41s)
			Volume = 0.13,
			PlaybackSpeed = 1.05,
		},
		ReverbEnabled = true,
		ReverbDecay = 3.8,
		ReverbWetLevel = -4,
		LowPassGain = 0,
		DistantOneShotId = "rbxassetid://135385970610304", -- Distant Ethereal Sparkle Chime
		DistantOneShotVolume = 0.11,
		DistantOneShotPitch = 0.88,
		DistantMinInterval = 8,
		DistantMaxInterval = 16,
	},
} :: { [string]: BiomeAudioDef }

-- Biblioteca de SFX verificados no Creator Store (ProSoundEffects + criadores verificados)
AudioConfig.SFX = {
	CastWhoosh = { SoundId = "rbxassetid://9120972321", Volume = 0.25, Pitch = 1.15 }, -- ProSoundEffects Wood Whoosh
	WaterSplash = { SoundId = "rbxassetid://9125702803", Volume = 0.27, Pitch = 1.05 }, -- ProSoundEffects Shallow Water Splash
	CrystalChime = { SoundId = "rbxassetid://132410977371284", Volume = 0.12, Pitch = 1.25 }, -- Distant Crystal Shimmer
	CatchCommon = { SoundId = "rbxassetid://96659579913194", Volume = 0.28, Pitch = 1.05 }, -- PathComplete Chime
	CatchRare = { SoundId = "rbxassetid://85188102085028", Volume = 0.32, Pitch = 1.05 }, -- LevelUp Sparkle Chime
	CatchMythic = { SoundId = "rbxassetid://120005759558278", Volume = 0.36, Pitch = 1.0 }, -- Milestone Fanfare
	Purchase = { SoundId = "rbxassetid://1169806635", Volume = 0.28, Pitch = 1.12 }, -- Coin Collect SFX
	CoinGain = { SoundId = "rbxassetid://1169806635", Volume = 0.24, Pitch = 1.0 }, -- Coin Collect SFX
	CargoTransfer = { SoundId = "rbxassetid://9120873789", Volume = 0.30, Pitch = 1.05 }, -- ProSoundEffects Wooden Chest
	GateOpen = { SoundId = "rbxassetid://9125393230", Volume = 0.36, Pitch = 0.78 }, -- ProSoundEffects Heavy Stone Rumble
	UIClick = { SoundId = "rbxassetid://17779566040", Volume = 0.18, Pitch = 1.10 }, -- Minimal Pop Click UI
	SkillUnlock = { SoundId = "rbxassetid://98646737427339", Volume = 0.30, Pitch = 1.05 }, -- Objective Complete Chime
	ComboUp = { SoundId = "rbxassetid://135385970610304", Volume = 0.24, Pitch = 1.12 }, -- Twinkle Sparkle
	BubbleBreath = { SoundId = "rbxassetid://9120348019", Volume = 0.24, Pitch = 1.10 }, -- ProSoundEffects Underwater Bubbles
	Error = { SoundId = "rbxassetid://17779566040", Volume = 0.20, Pitch = 0.52 }, -- Soft low pop (não irrita!)
} :: { [string]: SfxDef }

return AudioConfig
