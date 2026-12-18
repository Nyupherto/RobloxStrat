--!strict

local HapticService = game:GetService("HapticService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

type FeedbackKind = Types.FeedbackKind
type FeedbackEventPayload = Types.FeedbackEventPayload

local FeedbackController = {}

local SOUND_IDS: { [FeedbackKind]: string } = {
	Cast = "",
	CatchCommon = "",
	CatchRare = "",
	CatchMythic = "",
	Purchase = "",
	Error = "",
}

local overlayStroke: UIStroke? = nil
local overlayFrame: Frame? = nil

local function ensureOverlay(): ()
	if overlayStroke and overlayFrame then
		return
	end
	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "FeedbackVisualOverlay"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 40
	gui.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.Name = "EdgePulse"
	frame.Size = UDim2.new(1, -12, 1, -12)
	frame.Position = UDim2.fromOffset(6, 6)
	frame.BackgroundTransparency = 1
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Transparency = 1
	stroke.Color = Color3.fromRGB(56, 189, 248)
	stroke.Parent = frame

	overlayFrame = frame
	overlayStroke = stroke
end

local function triggerHapticPulse(strength: number, durationSeconds: number): ()
	local okSupported, supported = pcall(function()
		return HapticService:IsVibrationSupported(Enum.UserInputType.Gamepad1)
			and HapticService:IsMotorSupported(
				Enum.UserInputType.Gamepad1,
				Enum.VibrationMotor.Small
			)
	end)

	if not okSupported or not supported then
		return
	end

	pcall(function()
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, strength)
	end)
	task.delay(durationSeconds, function()
		pcall(function()
			HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, 0)
		end)
	end)
end

-- Pulso visual suave e positivo (sem vibração violenta de câmera!)
local function playPositiveGlow(color: Color3, duration: number, thickness: number): ()
	ensureOverlay()
	if not overlayStroke then
		return
	end
	overlayStroke.Color = color
	overlayStroke.Thickness = thickness
	overlayStroke.Transparency = 0.25
	TweenService:Create(
		overlayStroke,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1 }
	):Play()
end

-- Feedback visual negativo sutil (borda vermelha breve + leve tremor apenas no HUD de alerta)
local function playErrorFlash(): ()
	ensureOverlay()
	if not overlayStroke or not overlayFrame then
		return
	end
	overlayStroke.Color = Color3.fromRGB(239, 68, 68)
	overlayStroke.Thickness = 3.5
	overlayStroke.Transparency = 0.32
	TweenService:Create(
		overlayStroke,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1 }
	):Play()
end

function FeedbackController.PlaySound(kind: FeedbackKind, pitch: number?): ()
	local assetId = SOUND_IDS[kind]
	if not assetId or assetId == "" then
		return
	end

	local sound = Instance.new("Sound")
	sound.SoundId = assetId
	sound.PlaybackSpeed = pitch or 1
	sound.Volume = 0.65
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

function FeedbackController.PlayCue(kind: FeedbackKind, intensity: number?): ()
	local level = math.clamp(intensity or 1, 0.2, 1.5)

	if kind == "Cast" then
		FeedbackController.PlaySound("Cast", 1.0)
		triggerHapticPulse(0.15 * level, 0.06)
	elseif kind == "CatchCommon" then
		FeedbackController.PlaySound("CatchCommon", 1.05)
		playPositiveGlow(Color3.fromRGB(52, 211, 153), 0.35, 3)
		triggerHapticPulse(0.18, 0.08)
	elseif kind == "CatchRare" then
		FeedbackController.PlaySound("CatchRare", 1.12)
		playPositiveGlow(Color3.fromRGB(56, 189, 248), 0.48, 4.5)
		triggerHapticPulse(0.25, 0.10)
	elseif kind == "CatchMythic" then
		FeedbackController.PlaySound("CatchMythic", 1.0)
		playPositiveGlow(Color3.fromRGB(250, 204, 21), 0.65, 6)
		triggerHapticPulse(0.35, 0.14)
	elseif kind == "Purchase" then
		FeedbackController.PlaySound("Purchase", 1.1)
		playPositiveGlow(Color3.fromRGB(74, 222, 128), 0.42, 4)
		triggerHapticPulse(0.18, 0.08)
	elseif kind == "Error" then
		FeedbackController.PlaySound("Error", 0.9)
		playErrorFlash()
		triggerHapticPulse(0.22, 0.08)
	end
end

function FeedbackController.Init(): ()
	-- Sem dependências síncronas
end

function FeedbackController.Start(): ()
	ensureOverlay()
	Remotes.Get("FeedbackCue").OnClientEvent:Connect(function(payload: FeedbackEventPayload)
		if type(payload) ~= "table" or type(payload.Kind) ~= "string" then
			return
		end
		FeedbackController.PlayCue(payload.Kind, payload.Intensity)
	end)
end

return FeedbackController
