--!strict

local HapticService = game:GetService("HapticService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

type FeedbackKind = Types.FeedbackKind
type FeedbackEventPayload = Types.FeedbackEventPayload

local FeedbackController = {}

-- Substituir pelos AssetIds de áudio escolhidos no Creator Store (sem scripts!)
local SOUND_IDS: { [FeedbackKind]: string } = {
	Cast = "",
	CatchCommon = "",
	CatchRare = "",
	CatchMythic = "",
	Purchase = "",
	Error = "",
}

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

local function triggerCameraShake(magnitude: number, durationSeconds: number): ()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local startTime = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startTime
		if elapsed >= durationSeconds then
			if conn then
				conn:Disconnect()
			end
			return
		end

		local alpha = 1 - (elapsed / durationSeconds)
		local offset = Vector3.new(
			(math.random() - 0.5) * 2 * magnitude * alpha,
			(math.random() - 0.5) * 2 * magnitude * alpha,
			0
		)
		camera.CFrame = camera.CFrame * CFrame.new(offset)
	end)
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
	local level = math.clamp(intensity or 1, 0.2, 2.0)

	if kind == "Cast" then
		FeedbackController.PlaySound("Cast", 1.0)
		triggerHapticPulse(0.25 * level, 0.08)
	elseif kind == "CatchCommon" then
		FeedbackController.PlaySound("CatchCommon", 1.05)
		triggerHapticPulse(0.35, 0.12)
	elseif kind == "CatchRare" then
		FeedbackController.PlaySound("CatchRare", 1.15)
		triggerHapticPulse(0.55, 0.18)
		triggerCameraShake(0.18, 0.20)
	elseif kind == "CatchMythic" then
		FeedbackController.PlaySound("CatchMythic", 1.0)
		triggerHapticPulse(0.9, 0.35)
		triggerCameraShake(0.45, 0.40)
	elseif kind == "Purchase" then
		FeedbackController.PlaySound("Purchase", 1.1)
		triggerHapticPulse(0.4, 0.14)
	elseif kind == "Error" then
		FeedbackController.PlaySound("Error", 0.9)
		triggerHapticPulse(0.2, 0.08)
	end
end

function FeedbackController.Init(): ()
	-- Sem dependências síncronas
end

function FeedbackController.Start(): ()
	Remotes.Get("FeedbackCue").OnClientEvent:Connect(function(payload: FeedbackEventPayload)
		if type(payload) ~= "table" or type(payload.Kind) ~= "string" then
			return
		end
		FeedbackController.PlayCue(payload.Kind, payload.Intensity)
	end)
end

return FeedbackController
