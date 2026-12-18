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

-- Mantido como no-op compatível: agora usamos música única global equilibrada!
function AudioController.SetBiome(_zoneId: string): ()
	-- Sem troca abrupta de música entre áreas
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

function AudioController.Init(): ()
	groups.Music = createSoundGroup("AbyssalMusic", volumes.Music)
	groups.Ambience = createSoundGroup("AbyssalAmbience", volumes.Ambience)
	groups.SFX = createSoundGroup("AbyssalSFX", volumes.SFX)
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

	-- 3. Som dinâmico da água no casco do barco
	local wake = makeLoopSound("BoatWakeLoop", AudioConfig.BoatWake, groups.Ambience)
	pcall(function()
		wake:Play()
	end)
	boatWakeSound = wake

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
