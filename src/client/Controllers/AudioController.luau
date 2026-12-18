--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)

local localPlayer = Players.LocalPlayer

local AudioController = {}

local musicGroup: SoundGroup? = nil
local ambienceGroup: SoundGroup? = nil
local sfxGroup: SoundGroup? = nil

local activeMusicSound: Sound? = nil
local activeAmbienceSound: Sound? = nil
local boatWakeSound: Sound? = nil

local currentBiomeId: string? = nil
local isMuted = false

local function createSoundGroup(name: string): SoundGroup
	local existing = SoundService:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local sg = Instance.new("SoundGroup")
	sg.Name = name
	sg.Volume = 1
	sg.Parent = SoundService
	return sg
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

-- Crossfade suave sem corte abrupto entre faixa antiga e nova (2.5s)
local function crossfadeTrack(
	oldSound: Sound?,
	newTrack: AudioConfig.TrackDef?,
	group: SoundGroup?,
	name: string
): Sound?
	local dur = AudioConfig.CrossfadeSeconds
	if oldSound and oldSound.Parent then
		local fadeOut = TweenService:Create(
			oldSound,
			TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
			{ Volume = 0 }
		)
		fadeOut:Play()
		task.delay(dur + 0.15, function()
			if oldSound.Parent then
				oldSound:Stop()
				oldSound:Destroy()
			end
		end)
	end

	if not newTrack or newTrack.SoundId == "" then
		return nil
	end

	local nextSound = makeLoopSound(name, newTrack, group)
	pcall(function()
		nextSound:Play()
	end)
	TweenService:Create(
		nextSound,
		TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ Volume = newTrack.Volume }
	):Play()

	return nextSound
end

function AudioController.SetBiome(zoneId: string): ()
	if zoneId == currentBiomeId then
		return
	end
	currentBiomeId = zoneId

	local musicTrack = AudioConfig.BiomeMusic[zoneId] or AudioConfig.BiomeMusic.Shallows
	local ambTrack = AudioConfig.BiomeAmbience[zoneId] or AudioConfig.BiomeAmbience.Shallows

	activeMusicSound = crossfadeTrack(activeMusicSound, musicTrack, musicGroup, `Music_{zoneId}`)
	activeAmbienceSound =
		crossfadeTrack(activeAmbienceSound, ambTrack, ambienceGroup, `Ambience_{zoneId}`)
end

function AudioController.PlaySFX(key: string, pitchOverride: number?): ()
	if isMuted then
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
	-- Pequena variação orgânica de pitch (±6%) para ações repetidas não ficarem mecânicas
	local jitter = 0.94 + math.random() * 0.12
	s.PlaybackSpeed = (pitchOverride or def.Pitch) * jitter
	s.SoundGroup = sfxGroup
	s.Parent = SoundService

	pcall(function()
		s:Play()
	end)
	s.Ended:Once(function()
		if s.Parent then
			s:Destroy()
		end
	end)
	task.delay(6, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

function AudioController.IsMuted(): boolean
	return isMuted
end

function AudioController.ToggleMute(): boolean
	isMuted = not isMuted
	local targetVol = if isMuted then 0 else 1
	for _, grp in ipairs({ musicGroup, ambienceGroup, sfxGroup }) do
		if grp then
			TweenService:Create(grp, TweenInfo.new(0.25), { Volume = targetVol }):Play()
		end
	end
	return isMuted
end

function AudioController.Init(): ()
	musicGroup = createSoundGroup("AbyssalMusic")
	ambienceGroup = createSoundGroup("AbyssalAmbience")
	sfxGroup = createSoundGroup("AbyssalSFX")
end

function AudioController.Start(): ()
	-- Camada base contínua de ondas do oceano
	local ocean = makeLoopSound("OceanBaseLoop", AudioConfig.OceanBase, ambienceGroup)
	pcall(function()
		ocean:Play()
	end)
	TweenService:Create(ocean, TweenInfo.new(2.0), { Volume = AudioConfig.OceanBase.Volume }):Play()

	-- Camada dinâmica de água cortando o casco do barco (sobe suavemente conforme velocidade)
	local wake = makeLoopSound("BoatWakeLoop", AudioConfig.BoatWake, ambienceGroup)
	pcall(function()
		wake:Play()
	end)
	boatWakeSound = wake

	-- Inicia automaticamente na trilha do Porto de Solis
	AudioController.SetBiome("Shallows")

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
			boatWakeSound.PlaybackSpeed = 1.0 + alpha * 0.45
		else
			boatWakeSound.Volume = 0
		end
	end)
end

return AudioController
