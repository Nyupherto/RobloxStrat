--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)

export type AudioChannel = "Music" | "Ambience" | "SFX"

local localPlayer = Players.LocalPlayer

local AudioController = {}

local groups: { [AudioChannel]: SoundGroup } = {}
local volumes: { [AudioChannel]: number } = {
	Music = 0.75,
	Ambience = 0.65,
	SFX = 0.75,
}
local mutedChannels: { [AudioChannel]: boolean } = {
	Music = false,
	Ambience = false,
	SFX = false,
}

local boatWakeSound: Sound? = nil
local reelSound: Sound? = nil
local underwaterSound: Sound? = nil
local isReeling = false
local isUnderwater = false

local currentBiomeId: string = "Shallows"
local biomeLoops: { [string]: Sound } = {}
local ambienceReverb: ReverbSoundEffect? = nil
local sfxReverb: ReverbSoundEffect? = nil
local ambienceEq: EqualizerSoundEffect? = nil

local function createSoundGroup(name: string, initialVolume: number): SoundGroup
	local existing = SoundService:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		existing.Volume = initialVolume
		return existing
	end
	local sg = Instance.new("SoundGroup")
	sg.Name = name
	sg.Volume = initialVolume
	sg.Parent = SoundService
	return sg
end

local function applyChannelVolume(channel: AudioChannel): ()
	local grp = groups[channel]
	if not grp then
		return
	end
	local target = if mutedChannels[channel] then 0 else volumes[channel]
	TweenService:Create(grp, TweenInfo.new(0.15), { Volume = target }):Play()
end

local function makeLoopSound(name: string, track: AudioConfig.TrackDef, group: SoundGroup?): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = track.SoundId
	s.Looped = true
	s.Volume = 0
	s.PlaybackSpeed = track.PlaybackSpeed or 1
	s.SoundGroup = group
	s.Parent = SoundService
	return s
end

-- Crossfade suave de 2.5s na paisagem sonora ambiente + Acústica Real (Reverb/Eco/EQ) por bioma!
-- Mantém a música global relaxante sem cortes abruptos.
function AudioController.SetBiome(zoneId: string): ()
	local targetId = if AudioConfig.BiomeAmbience[zoneId] then zoneId else "Shallows"
	currentBiomeId = targetId
	local def = AudioConfig.BiomeAmbience[targetId]
	if not def then
		return
	end

	local tweenInfo = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

	for id, loopSound in pairs(biomeLoops) do
		local bDef = AudioConfig.BiomeAmbience[id]
		local targetVol = if id == targetId and bDef then bDef.AmbienceLoop.Volume else 0
		TweenService:Create(loopSound, tweenInfo, { Volume = targetVol }):Play()
	end

	if ambienceReverb then
		ambienceReverb.Enabled = def.ReverbEnabled
		if def.ReverbEnabled then
			TweenService:Create(ambienceReverb, tweenInfo, {
				DecayTime = def.ReverbDecay,
				WetLevel = def.ReverbWetLevel,
			}):Play()
		end
	end
	if sfxReverb then
		sfxReverb.Enabled = def.ReverbEnabled
		if def.ReverbEnabled then
			TweenService:Create(sfxReverb, tweenInfo, {
				DecayTime = math.min(def.ReverbDecay, 2.4),
				WetLevel = math.min(def.ReverbWetLevel - 4, -8),
			}):Play()
		end
	end
	if ambienceEq then
		local targetHigh = if isUnderwater then -18 else def.LowPassGain
		TweenService:Create(ambienceEq, tweenInfo, { HighGain = targetHigh }):Play()
	end
end

function AudioController.SetUnderwater(active: boolean): ()
	if isUnderwater == active then
		return
	end
	isUnderwater = active
	if underwaterSound then
		TweenService:Create(underwaterSound, TweenInfo.new(0.45), {
			Volume = if active then AudioConfig.UnderwaterLoop.Volume else 0,
		}):Play()
	end
	if ambienceEq then
		local def = AudioConfig.BiomeAmbience[currentBiomeId]
		local targetHigh = if active then -18 else (if def then def.LowPassGain else 0)
		TweenService:Create(ambienceEq, TweenInfo.new(0.4), { HighGain = targetHigh }):Play()
	end
end

-- Som contínuo de roldana / carretilha mecânica durante o minigame (com pitch dinâmico!)
function AudioController.StartReelLoop(): ()
	if not reelSound then
		return
	end
	isReeling = true
	reelSound.PlaybackSpeed = AudioConfig.ReelLoop.PlaybackSpeed or 1.05
	reelSound.Volume = 0
	if not reelSound.IsPlaying then
		pcall(function()
			(reelSound :: Sound):Play()
		end)
	end
	TweenService:Create(reelSound, TweenInfo.new(0.14), { Volume = AudioConfig.ReelLoop.Volume })
		:Play()
end

function AudioController.UpdateReelLoop(inGreenZone: boolean, progressAlpha: number): ()
	if not isReeling or not reelSound then
		return
	end
	local clamped = math.clamp(progressAlpha, 0, 1)
	local targetPitch = if inGreenZone then (1.0 + clamped * 0.48) else 0.62
	local targetVol = if inGreenZone
		then AudioConfig.ReelLoop.Volume
		else AudioConfig.ReelLoop.Volume * 0.68
	reelSound.PlaybackSpeed = reelSound.PlaybackSpeed
		+ (targetPitch - reelSound.PlaybackSpeed) * 0.18
	reelSound.Volume = reelSound.Volume + (targetVol - reelSound.Volume) * 0.18
end

function AudioController.StopReelLoop(): ()
	if not isReeling and (not reelSound or not reelSound.IsPlaying) then
		return
	end
	isReeling = false
	local s = reelSound
	if not s then
		return
	end
	local tw = TweenService:Create(s, TweenInfo.new(0.12), { Volume = 0 })
	tw:Play()
	tw.Completed:Once(function()
		if not isReeling and s.IsPlaying then
			s:Stop()
		end
	end)
end

function AudioController.GetChannelState(channel: AudioChannel): (number, boolean)
	return volumes[channel] or 0.75, mutedChannels[channel] == true
end

function AudioController.SetChannelVolume(channel: AudioChannel, value: number): number
	local clamped = math.clamp(math.floor(value * 100 + 0.5) / 100, 0, 1)
	volumes[channel] = clamped
	if clamped > 0 and mutedChannels[channel] then
		mutedChannels[channel] = false
	end
	applyChannelVolume(channel)
	return clamped
end

function AudioController.ToggleChannelMute(channel: AudioChannel): boolean
	mutedChannels[channel] = not mutedChannels[channel]
	applyChannelVolume(channel)
	return mutedChannels[channel]
end

function AudioController.IsAllMuted(): boolean
	return mutedChannels.Music and mutedChannels.Ambience and mutedChannels.SFX
end

function AudioController.PlaySFX(key: string, pitchOverride: number?): ()
	if mutedChannels.SFX or volumes.SFX <= 0.01 then
		return
	end
	local def = AudioConfig.SFX[key]
	if not def or def.SoundId == "" then
		return
	end

	local s = Instance.new("Sound")
	s.Name = `SFX_{key}`
	s.SoundId = def.SoundId
	s.Volume = def.Volume
	local jitter = 0.94 + math.random() * 0.12
	s.PlaybackSpeed = (pitchOverride or def.Pitch) * jitter
	s.SoundGroup = groups.SFX
	s.Parent = SoundService

	pcall(function()
		s:Play()
	end)
	s.Ended:Once(function()
		if s.Parent then
			s:Destroy()
		end
	end)
	task.delay(5, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

local function spawnDistantBiomeEcho(): ()
	if mutedChannels.Ambience or volumes.Ambience <= 0.02 or isUnderwater then
		return
	end
	local def = AudioConfig.BiomeAmbience[currentBiomeId]
	if not def then
		return
	end

	-- Na Caverna de Cristais alterna gotas ecoando + brilhos cristalinos suaves ao longe!
	local soundId = def.DistantOneShotId
	local vol = def.DistantOneShotVolume or 0.12
	local pitch = def.DistantOneShotPitch or 1.0
	if currentBiomeId == "CoralReef" and math.random() < 0.45 then
		soundId = AudioConfig.SFX.CrystalChime.SoundId
		vol = 0.10
		pitch = 1.15 + math.random() * 0.25
	end
	if not soundId then
		return
	end

	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		-- Som posicional 3D a 40–65 studs de distância para sensação autêntica de profundidade!
		local angle = math.random() * math.pi * 2
		local dist = 42 + math.random() * 24
		local emitterPart = Instance.new("Part")
		emitterPart.Name = "DistantEchoAnchor"
		emitterPart.Size = Vector3.new(1, 1, 1)
		emitterPart.Anchored = true
		emitterPart.CanCollide = false
		emitterPart.Transparency = 1
		emitterPart.Position = root.Position
			+ Vector3.new(math.cos(angle) * dist, 6, math.sin(angle) * dist)
		emitterPart.Parent = workspace

		local s = Instance.new("Sound")
		s.SoundId = soundId
		s.Volume = vol
		s.PlaybackSpeed = pitch * (0.92 + math.random() * 0.16)
		s.RollOffMinDistance = 12
		s.RollOffMaxDistance = 120
		s.SoundGroup = groups.Ambience
		s.Parent = emitterPart
		pcall(function()
			s:Play()
		end)
		task.delay(4.5, function()
			if emitterPart.Parent then
				emitterPart:Destroy()
			end
		end)
	end
end

function AudioController.Init(): ()
	groups.Music = createSoundGroup("AbyssalMusic", volumes.Music)
	groups.Ambience = createSoundGroup("AbyssalAmbience", volumes.Ambience)
	groups.SFX = createSoundGroup("AbyssalSFX", volumes.SFX)

	-- Efeitos acústicos reais (Eco de Caverna / Catedral + Filtro Subaquático)
	local aRev = Instance.new("ReverbSoundEffect")
	aRev.Name = "BiomeReverb"
	aRev.DryLevel = 0
	aRev.WetLevel = -40
	aRev.DecayTime = 0.4
	aRev.Enabled = false
	aRev.Parent = groups.Ambience
	ambienceReverb = aRev

	local sRev = Instance.new("ReverbSoundEffect")
	sRev.Name = "SfxBiomeReverb"
	sRev.DryLevel = 0
	sRev.WetLevel = -40
	sRev.DecayTime = 0.4
	sRev.Enabled = false
	sRev.Parent = groups.SFX
	sfxReverb = sRev

	local eq = Instance.new("EqualizerSoundEffect")
	eq.Name = "DepthEqualizer"
	eq.HighGain = 0
	eq.MidGain = 0
	eq.LowGain = 0
	eq.Parent = groups.Ambience
	ambienceEq = eq
end

function AudioController.Start(): ()
	-- 1. Música única global contínua e relaxante
	local music = makeLoopSound("GlobalOceanMusic", AudioConfig.GlobalMusic, groups.Music)
	pcall(function()
		music:Play()
	end)
	TweenService:Create(music, TweenInfo.new(2.0), { Volume = AudioConfig.GlobalMusic.Volume })
		:Play()

	-- 2. Camada base suave das ondas do mar
	local ocean = makeLoopSound("OceanBaseLoop", AudioConfig.OceanBase, groups.Ambience)
	pcall(function()
		ocean:Play()
	end)
	TweenService:Create(ocean, TweenInfo.new(2.0), { Volume = AudioConfig.OceanBase.Volume }):Play()

	-- 3. Camadas de ambiente específicas por bioma (crossfade suave em SetBiome!)
	for zoneId, bDef in pairs(AudioConfig.BiomeAmbience) do
		local loopSound = makeLoopSound(`BiomeAmb_{zoneId}`, bDef.AmbienceLoop, groups.Ambience)
		pcall(function()
			loopSound:Play()
		end)
		biomeLoops[zoneId] = loopSound
	end
	AudioController.SetBiome("Shallows")

	-- 4. Som dinâmico da água no casco do barco
	local wake = makeLoopSound("BoatWakeLoop", AudioConfig.BoatWake, groups.Ambience)
	pcall(function()
		wake:Play()
	end)
	boatWakeSound = wake

	-- 5. Loop de roldana / carretilha do minigame (ligado ao canal SFX!)
	reelSound = makeLoopSound("MinigameReelLoop", AudioConfig.ReelLoop, groups.SFX)

	-- 6. Loop abafado de bolhas subaquáticas (ligado ao mergulho do Sprint D!)
	local under =
		makeLoopSound("UnderwaterBubblesLoop", AudioConfig.UnderwaterLoop, groups.Ambience)
	pcall(function()
		under:Play()
	end)
	underwaterSound = under

	-- 7. Loop agendado de ecos / brilhos distantes por bioma
	task.spawn(function()
		while true do
			local def = AudioConfig.BiomeAmbience[currentBiomeId]
			local minWait = if def and def.DistantMinInterval then def.DistantMinInterval else 8
			local maxWait = if def and def.DistantMaxInterval then def.DistantMaxInterval else 16
			task.wait(minWait + math.random() * math.max(1, maxWait - minWait))
			spawnDistantBiomeEcho()
		end
	end)

	RunService.Heartbeat:Connect(function()
		if not boatWakeSound then
			return
		end
		local character = localPlayer.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local seat = if humanoid then humanoid.SeatPart else nil
		if seat and seat:IsA("VehicleSeat") then
			local speed = seat.AssemblyLinearVelocity.Magnitude
			local alpha = math.clamp(speed / 50, 0, 1)
			boatWakeSound.Volume = alpha * AudioConfig.BoatWake.Volume
			boatWakeSound.PlaybackSpeed = 1.0 + alpha * 0.35
		else
			boatWakeSound.Volume = 0
		end
	end)
end

return AudioController
